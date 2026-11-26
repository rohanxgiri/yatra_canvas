import asyncio
import logging
import threading
import time
from base64 import urlsafe_b64encode
from datetime import datetime, timezone
from functools import lru_cache
from typing import Annotated
from uuid import UUID, uuid4

from fastapi import APIRouter, Depends, HTTPException, Query, Response, status
from pydantic import Field
from sqlalchemy import event
from sqlalchemy.engine import Engine
from sqlalchemy.exc import IntegrityError
from sqlmodel import Session, col, select

from app.core.config import Settings, get_settings
from app.core.request_context import get_request_id, resolve_request_id
from app.database import get_session
from app.models import City, Place, PlaceSource
from app.schemas import (
    DiscoveryCategory,
    PlaceCreate,
    PlacePrefetchRequest,
    PlacePrefetchResponse,
    PlaceRead,
    PlaceResolveRequest,
    PlaceSearchResult,
    RecommendationRead,
    RecommendationRequest,
)
from app.services.audiala_places_provider import AudialaPlacesProvider
from app.services.canonical_place_service import CanonicalPlaceService
from app.services.city_place_prefetch_service import (
    SHALLOW_PREFETCH_CATEGORIES,
    PrefetchStage,
)
from app.services.durable_place_refresh_service import (
    DurablePlaceRefreshService,
    RefreshJobState,
)
from app.services.geoapify_places_provider import GeoapifyPlacesProvider
from app.services.geoapify_service import GeoapifyService
from app.services.openstreetmap_discovery_service import (
    OpenStreetMapDiscoveryService,
)
from app.services.openstreetmap_places_service import (
    OpenStreetMapPlacesRateLimitError,
    OpenStreetMapPlacesService,
    OpenStreetMapPlacesTimeoutError,
    OpenStreetMapPlacesUnavailableError,
)
from app.services.persisted_place_reader import (
    PersistedCandidateSnapshot,
    PersistedPlaceReader,
)
from app.services.place_category_normalizer import normalize_place_category
from app.services.place_deduplication_service import (
    haversine_distance_meters,
    normalize_name_for_dedupe,
)
from app.services.place_image_service import (
    build_place_reads,
    get_cached_place_images,
    schedule_place_image_enrichment,
)
from app.services.provider_circuit_breaker import ProviderCircuitBreaker
from app.services.recommendation_service import RecommendationService

logger = logging.getLogger(__name__)

router = APIRouter(tags=["places"])
SessionDependency = Annotated[Session, Depends(get_session)]
SettingsDependency = Annotated[Settings, Depends(get_settings)]


class _CityNotFoundError(Exception):
    pass


def _load_city_identity(engine: Engine, city_id: UUID) -> tuple[UUID, str]:
    with Session(engine) as worker_session:
        city = worker_session.get(City, city_id)
        if city is None:
            raise _CityNotFoundError
        return city.id, city.name


def _recommend_in_worker(
    engine: Engine,
    city_id: UUID,
    request: RecommendationRequest,
    recommendation: RecommendationService,
) -> tuple[str, list[RecommendationRead], PersistedCandidateSnapshot]:
    query_count = 0
    worker_thread_id = threading.get_ident()

    def count_query(*_args) -> None:
        nonlocal query_count
        if threading.get_ident() == worker_thread_id:
            query_count += 1

    started = time.monotonic()
    event.listen(engine, "before_cursor_execute", count_query)
    try:
        with Session(engine) as worker_session:
            city_started = time.monotonic()
            read_city_candidates = getattr(
                recommendation,
                "read_persisted_city_candidates",
                None,
            )
            preloaded_snapshot = (
                read_city_candidates(
                    session=worker_session,
                    city_id=city_id,
                    request=request,
                )
                if callable(read_city_candidates)
                else None
            )
            city = (
                preloaded_snapshot.city
                if preloaded_snapshot is not None
                else worker_session.get(City, city_id)
            )
            city_lookup_ms = (time.monotonic() - city_started) * 1000
            if city is None:
                raise _CityNotFoundError
            recommendation_started = time.monotonic()
            if hasattr(recommendation, "recommend_with_snapshot"):
                result, snapshot = asyncio.run(
                    recommendation.recommend_with_snapshot(
                        session=worker_session,
                        city=city,
                        request=request,
                        candidate_snapshot=preloaded_snapshot,
                    )
                )
            else:
                result = asyncio.run(
                    recommendation.recommend(
                        session=worker_session,
                        city=city,
                        request=request,
                    )
                )
                read_persisted = getattr(recommendation, "read_persisted_candidates", None)
                snapshot = (
                    read_persisted(
                        session=worker_session,
                        city=city,
                        request=request,
                    )
                    if callable(read_persisted)
                    else PersistedPlaceReader().read(
                        session=worker_session,
                        city_id=city.id,
                        categories=list(request.categories),
                    )
                )
            recommendation_ms = (time.monotonic() - recommendation_started) * 1000
            logger.info(
                "RECOMMEND_DB request_id=%s city_id=%s query_count=%d "
                "city_lookup_ms=%.1f recommendation_ms=%.1f elapsed_ms=%.1f",
                get_request_id(),
                city_id,
                query_count,
                city_lookup_ms,
                recommendation_ms,
                (time.monotonic() - started) * 1000,
            )
            return city.name, result, snapshot
    finally:
        event.remove(engine, "before_cursor_execute", count_query)


def get_geoapify_service(settings: SettingsDependency) -> GeoapifyService:
    return GeoapifyService(
        settings.geoapify_api_key_value,
        base_url=settings.geoapify_base_url,
        timeout_seconds=settings.geoapify_timeout_seconds,
        cache_ttl_seconds=settings.geoapify_autocomplete_cache_ttl_seconds,
    )


GeoapifyDependency = Annotated[GeoapifyService, Depends(get_geoapify_service)]


@lru_cache(maxsize=8)
def _get_overpass_circuit_breaker(
    failure_threshold: int,
    cooldown_seconds: float,
) -> ProviderCircuitBreaker:
    """Share provider health across requests with the active settings."""

    return ProviderCircuitBreaker(
        name="overpass",
        failure_threshold=failure_threshold,
        cooldown_seconds=cooldown_seconds,
    )


def get_openstreetmap_places_service(
    settings: SettingsDependency,
) -> OpenStreetMapPlacesService:
    category_radii = {
        DiscoveryCategory.TOURISM: settings.overpass_tourism_radius_meters,
        DiscoveryCategory.HERITAGE: settings.overpass_heritage_radius_meters,
        DiscoveryCategory.RELIGIOUS: settings.overpass_religious_radius_meters,
        DiscoveryCategory.FOOD: settings.overpass_food_radius_meters,
        DiscoveryCategory.CAFES: settings.overpass_cafe_radius_meters,
    }
    category_limits = {
        DiscoveryCategory.TOURISM: settings.overpass_tourism_limit,
        DiscoveryCategory.HERITAGE: settings.overpass_heritage_limit,
        DiscoveryCategory.RELIGIOUS: settings.overpass_religious_limit,
        DiscoveryCategory.FOOD: settings.overpass_food_limit,
        DiscoveryCategory.CAFES: settings.overpass_cafe_limit,
    }
    return OpenStreetMapPlacesService(
        settings.overpass_api_url,
        timeout_seconds=settings.overpass_timeout_seconds,
        radius_meters=settings.overpass_radius_meters,
        category_radii=category_radii,
        category_limits=category_limits,
        circuit_breaker=_get_overpass_circuit_breaker(
            settings.overpass_circuit_breaker_threshold,
            settings.overpass_circuit_breaker_cooldown_seconds,
        ),
    )


OpenStreetMapPlacesDependency = Annotated[
    OpenStreetMapPlacesService, Depends(get_openstreetmap_places_service)
]


def get_audiala_places_provider(
    settings: SettingsDependency,
) -> AudialaPlacesProvider:
    return AudialaPlacesProvider(settings.audiala_dataset_path)


AudialaPlacesDependency = Annotated[
    AudialaPlacesProvider, Depends(get_audiala_places_provider)
]


def get_geoapify_places_provider(
    settings: SettingsDependency,
) -> GeoapifyPlacesProvider:
    return GeoapifyPlacesProvider(
        settings.geoapify_api_key_value,
        base_url=settings.geoapify_base_url,
        timeout_seconds=settings.geoapify_timeout_seconds,
    )


GeoapifyPlacesDependency = Annotated[
    GeoapifyPlacesProvider, Depends(get_geoapify_places_provider)
]


def get_canonical_place_service() -> CanonicalPlaceService:
    return CanonicalPlaceService()


CanonicalPlaceDependency = Annotated[
    CanonicalPlaceService, Depends(get_canonical_place_service)
]


def get_openstreetmap_discovery_service(
    settings: SettingsDependency,
    provider: OpenStreetMapPlacesDependency,
    audiala_provider: AudialaPlacesDependency,
    canonical_service: CanonicalPlaceDependency,
    geoapify_provider: GeoapifyPlacesDependency,
) -> OpenStreetMapDiscoveryService:
    return OpenStreetMapDiscoveryService(
        settings,
        provider,
        audiala_provider,
        canonical_service=canonical_service,
        geoapify_provider=geoapify_provider,
    )


OpenStreetMapDiscoveryDependency = Annotated[
    OpenStreetMapDiscoveryService,
    Depends(get_openstreetmap_discovery_service),
]


def get_recommendation_service(
    discovery: OpenStreetMapDiscoveryDependency,
) -> RecommendationService:
    return RecommendationService(discovery)


RecommendationDependency = Annotated[
    RecommendationService, Depends(get_recommendation_service)
]


def get_durable_place_refresh_service(
    session: SessionDependency,
    discovery: OpenStreetMapDiscoveryDependency,
) -> DurablePlaceRefreshService:
    return DurablePlaceRefreshService(
        engine=session.get_bind(),
        discovery=discovery,
    )


PlaceRefreshDependency = Annotated[
    DurablePlaceRefreshService,
    Depends(get_durable_place_refresh_service),
]


@router.post("/places", response_model=PlaceRead, status_code=status.HTTP_201_CREATED)
def create_place(place_data: PlaceCreate, session: SessionDependency) -> PlaceRead:
    """Create a place after verifying that its parent city exists."""

    if session.get(City, place_data.city_id) is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="City not found.",
        )

    place = Place.model_validate(place_data)
    session.add(place)
    try:
        session.commit()
    except IntegrityError as exc:
        session.rollback()
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="The place could not be created because it conflicts with existing data.",
        ) from exc

    session.refresh(place)
    result, _ = build_place_reads(session, [place])
    return result[0]


@router.get("/cities/{city_id}/places", response_model=list[PlaceRead])
def list_city_places(
    city_id: UUID,
    session: SessionDependency,
    offset: Annotated[int, Query(ge=0)] = 0,
    limit: Annotated[int, Query(ge=1, le=500)] = 100,
) -> list[PlaceRead]:
    """Return the places belonging to a city."""

    if session.get(City, city_id) is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="City not found.",
        )

    statement = (
        select(Place)
        .where(Place.city_id == city_id)
        .order_by(Place.name)
        .offset(offset)
        .limit(limit)
    )
    places = list(session.exec(statement).all())
    result, _ = build_place_reads(session, places)
    return result


@router.get(
    "/cities/{city_id}/discover-places",
    response_model=list[PlaceRead],
)
async def discover_city_places(
    city_id: UUID,
    category: Annotated[DiscoveryCategory, Query()],
    session: SessionDependency,
    discovery: OpenStreetMapDiscoveryDependency,
) -> list[PlaceRead]:
    """Return cached places or refresh one city/category from OpenStreetMap."""

    city = session.get(City, city_id)
    if city is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="City not found.",
        )

    try:
        places = await discovery.discover(
            session=session,
            city=city,
            category=category,
        )
        result, refresh = build_place_reads(session, places)
        schedule_place_image_enrichment(refresh, engine=session.get_bind())
        return result
    except OpenStreetMapPlacesRateLimitError as exc:
        session.rollback()
        headers = {"Retry-After": exc.retry_after} if exc.retry_after else None
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=str(exc),
            headers=headers,
        ) from exc
    except OpenStreetMapPlacesTimeoutError as exc:
        session.rollback()
        raise HTTPException(
            status_code=status.HTTP_504_GATEWAY_TIMEOUT,
            detail=str(exc),
        ) from exc
    except OpenStreetMapPlacesUnavailableError as exc:
        session.rollback()
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(exc),
        ) from exc
    except IntegrityError as exc:
        session.rollback()
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Nearby places could not be saved because of conflicting data.",
        ) from exc


@router.post(
    "/cities/{city_id}/recommendations",
    response_model=list[RecommendationRead],
)
async def recommend_city_places(
    city_id: UUID,
    recommendation_request: RecommendationRequest,
    session: SessionDependency,
    recommendation: RecommendationDependency,
    refresh_service: PlaceRefreshDependency,
    response: Response,
) -> list[RecommendationRead]:
    """Return cached/available places without joining background prefetch."""

    request_id = resolve_request_id()
    request_started = time.monotonic()
    logger.info(
        "RECOMMEND_START request_id=%s city_id=%s trip_id=%s categories=%s",
        request_id,
        city_id,
        recommendation_request.trip_id,
        [category.value for category in recommendation_request.categories],
    )
    try:
        _city_name, result, candidate_snapshot = await asyncio.to_thread(
            _recommend_in_worker,
            session.get_bind(),
            city_id,
            recommendation_request,
            recommendation,
        )
        schedule_place_image_enrichment(
            [
                item.id
                for item in result
                if item.id in candidate_snapshot.image_refresh_ids
            ],
            engine=session.get_bind(),
            correlation_id=request_id,
        )
        refresh_categories = candidate_snapshot.refresh_categories
        refresh_state = "idle"
        if refresh_categories:
            schedule_refresh = getattr(
                refresh_service,
                "schedule_refresh_request",
                None,
            )
            if callable(schedule_refresh):
                refresh_request = schedule_refresh(
                    city_id=city_id,
                    categories=refresh_categories,
                    stage=PrefetchStage.INTERESTS_CONFIRMED,
                    correlation_id=request_id,
                )
            else:
                refresh_request = refresh_service.request_refresh(
                    city_id=city_id,
                    categories=refresh_categories,
                    stage=PrefetchStage.INTERESTS_CONFIRMED,
                    correlation_id=request_id,
                )
            refresh_state = refresh_request.state
        response.headers["X-Refresh-State"] = refresh_state
        response.headers["X-Stale-Categories"] = ",".join(
            category.value for category in refresh_categories
        )
        logger.info(
            "RECOMMEND_RESULT request_id=%s city_id=%s stored_count=%d "
            "returned_count=%d refresh_state=%s elapsed_ms=%.1f",
            request_id,
            city_id,
            candidate_snapshot.stored_count,
            len(result),
            refresh_state,
            (time.monotonic() - request_started) * 1000,
        )
        if len(result) == recommendation_request.limit:
            next_offset = recommendation_request.cursor_offset + len(result)
            response.headers["X-Next-Cursor"] = urlsafe_b64encode(
                str(next_offset).encode("ascii")
            ).decode("ascii")
        return result
    except _CityNotFoundError as exc:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="City not found.",
        ) from exc
    except OpenStreetMapPlacesRateLimitError as exc:
        session.rollback()
        headers = {"Retry-After": exc.retry_after} if exc.retry_after else None
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=str(exc),
            headers=headers,
        ) from exc
    except OpenStreetMapPlacesTimeoutError as exc:
        session.rollback()
        raise HTTPException(
            status_code=status.HTTP_504_GATEWAY_TIMEOUT,
            detail=str(exc),
        ) from exc
    except OpenStreetMapPlacesUnavailableError as exc:
        session.rollback()
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(exc),
        ) from exc
    except IntegrityError as exc:
        session.rollback()
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Recommendations could not be prepared because of conflicting data.",
        ) from exc


@router.post(
    "/places/prefetch",
    response_model=PlacePrefetchResponse,
    status_code=status.HTTP_202_ACCEPTED,
)
async def prefetch_city_places(
    prefetch_request: PlacePrefetchRequest,
    session: SessionDependency,
    refresh_service: PlaceRefreshDependency,
) -> PlacePrefetchResponse:
    """Enqueue staged prefetch and return before provider work completes."""

    background_engine = session.get_bind()
    try:
        city_id, city_name = await asyncio.to_thread(
            _load_city_identity,
            background_engine,
            prefetch_request.city_id,
        )
    except _CityNotFoundError as exc:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="City not found.",
        ) from exc

    stage = PrefetchStage(prefetch_request.stage)

    cat_enums: list[DiscoveryCategory] | None = None
    if prefetch_request.categories:
        cat_enums = []
        for c_str in prefetch_request.categories:
            try:
                cat_enums.append(DiscoveryCategory(c_str))
            except ValueError:
                pass

    if (
        stage == PrefetchStage.DESTINATION_CONFIRMED
        or stage == PrefetchStage.INTERESTS_CONFIRMED
    ):
        requested_categories = cat_enums or list(SHALLOW_PREFETCH_CATEGORIES)
    else:
        requested_categories = []

    refresh_request = (
        refresh_service.request_refresh(
            city_id=city_id,
            categories=requested_categories,
            stage=stage,
            correlation_id=get_request_id(),
        )
        if requested_categories
        else None
    )
    poi_count = len(
        session.exec(select(Place.id).where(Place.city_id == city_id)).all()
    )
    return PlacePrefetchResponse(
        city_id=city_id,
        city_name=city_name,
        stage=stage.value,
        categories_requested=[category.value for category in requested_categories],
        status="fetching" if refresh_request else "partially_ready",
        categories_enqueued=(
            refresh_request.queued_categories if refresh_request else []
        ),
        categories_reused=(
            refresh_request.reused_categories if refresh_request else []
        ),
        poi_count=poi_count,
        last_updated=datetime.now(timezone.utc),
    )


@router.get(
    "/places/prefetch/{city_id}",
    response_model=PlacePrefetchResponse,
)
def get_prefetch_state(
    city_id: UUID,
    session: SessionDependency,
    refresh_service: PlaceRefreshDependency,
) -> PlacePrefetchResponse:
    city = session.get(City, city_id)
    if city is None:
        raise HTTPException(status_code=404, detail="City not found.")
    jobs = refresh_service.get_city_jobs(city_id)
    active_jobs = [
        job
        for job in jobs
        if job.state in {RefreshJobState.QUEUED.value, RefreshJobState.RUNNING.value}
    ]
    completed_jobs = [
        job for job in jobs if job.state == RefreshJobState.COMPLETED.value
    ]
    failed_jobs = [job for job in jobs if job.state == RefreshJobState.FAILED.value]
    if active_jobs:
        current_status = "fetching"
    elif completed_jobs and failed_jobs:
        current_status = "partially_ready"
    elif completed_jobs:
        current_status = "ready"
    elif failed_jobs:
        current_status = "failed"
    else:
        current_status = "idle"
    poi_count = len(
        session.exec(select(Place.id).where(Place.city_id == city_id)).all()
    )
    return PlacePrefetchResponse(
        city_id=city.id,
        city_name=city.name,
        stage=PrefetchStage.DESTINATION_CONFIRMED.value,
        categories_requested=[],
        status=current_status,
        categories_enqueued=[
            job.versioned_category.split(":")[-1] for job in active_jobs
        ],
        categories_loaded=[
            job.versioned_category.split(":")[-1] for job in completed_jobs
        ],
        failed_stages=["provider_refresh"] if failed_jobs else [],
        poi_count=poi_count,
        started_at=min(
            (job.last_started_at for job in jobs if job.last_started_at is not None),
            default=None,
        ),
        last_updated=max(
            (job.updated_at for job in jobs if job.updated_at is not None),
            default=None,
        ),
    )


@router.get(
    "/cities/{city_id}/places/search",
    response_model=list[PlaceSearchResult],
)
async def search_city_places(
    city_id: UUID,
    query: Annotated[str, Query(min_length=1, max_length=160)],
    session: SessionDependency,
    geoapify_service: GeoapifyDependency,
    limit: Annotated[int, Query(ge=1, le=20)] = 10,
) -> list[PlaceSearchResult]:
    """Search for places within or near a city using database and Geoapify."""
    city = session.get(City, city_id)
    if city is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="City not found.",
        )

    clean_query = " ".join(query.split())
    if not clean_query:
        return []

    results: list[PlaceSearchResult] = []
    seen_names: set[str] = set()

    # 1. Search existing stored places for this city
    db_places = session.exec(
        select(Place)
        .where(Place.city_id == city_id)
        .where(Place.moderation_status == "ACTIVE")
        .where(col(Place.name).ilike(f"%{clean_query}%"))
        .limit(limit)
    ).all()
    db_images, db_refresh = get_cached_place_images(
        session, [place.id for place in db_places]
    )
    schedule_place_image_enrichment(db_refresh, engine=session.get_bind())

    for p in db_places:
        norm = normalize_name_for_dedupe(p.name)
        seen_names.add(norm)
        dist = haversine_distance_meters(
            city.latitude, city.longitude, p.latitude, p.longitude
        )
        results.append(
            PlaceSearchResult(
                name=p.name,
                address=None,
                latitude=p.latitude,
                longitude=p.longitude,
                category=p.category,
                distance_meters=round(dist, 1),
                place_id=p.id,
                source="database",
                normalized_category=normalize_place_category(
                    p.category, name=p.name
                ).value,
                image=db_images.get(p.id),
            )
        )

    # 2. Query Geoapify autocomplete if remaining capacity
    remaining = limit - len(results)
    if remaining > 0 and len(clean_query) >= 3:
        try:
            geo_limit = max(1, min(10, remaining))
            geo_results = await geoapify_service.autocomplete(
                clean_query,
                country_code="in",
                latitude=city.latitude,
                longitude=city.longitude,
                limit=geo_limit,
            )
            for g in geo_results:
                norm = normalize_name_for_dedupe(g.name)
                if norm in seen_names:
                    continue
                dist = haversine_distance_meters(
                    city.latitude, city.longitude, g.latitude, g.longitude
                )
                # Keep within destination radius (~50km)
                if dist > 50000.0:
                    continue
                seen_names.add(norm)
                results.append(
                    PlaceSearchResult(
                        name=g.name,
                        address=g.formatted_address,
                        latitude=g.latitude,
                        longitude=g.longitude,
                        category="sightseeing",
                        distance_meters=round(dist, 1),
                        place_id=None,
                        external_place_id=g.provider_place_id,
                        source="geoapify",
                        normalized_category="landmark",
                    )
                )
                if len(results) >= limit:
                    break
        except Exception as exc:
            logger.warning("Geoapify place search failed gracefully: %s", exc)

    return results[:limit]


@router.post(
    "/cities/{city_id}/places/resolve",
    response_model=PlaceRead,
    status_code=status.HTTP_200_OK,
)
def resolve_manual_place(
    city_id: UUID,
    request: PlaceResolveRequest,
    session: SessionDependency,
    canonical_service: CanonicalPlaceDependency,
) -> PlaceRead:
    """Resolve or create a canonical Place entity from a search result."""
    city = session.get(City, city_id)
    if city is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="City not found.",
        )

    cat_str = request.category or "sightseeing"
    try:
        disc_cat = DiscoveryCategory(cat_str)
    except ValueError:
        disc_cat = DiscoveryCategory.TOURISM

    ext_id = request.external_place_id or f"manual:{uuid4()}"
    src_name = "geoapify" if request.external_place_id else "manual"
    licence = "Commercial" if request.external_place_id else "Proprietary"

    place, _ = canonical_service.resolve_or_create_place(
        session=session,
        city=city,
        category=disc_cat,
        name=request.name.strip(),
        latitude=request.latitude,
        longitude=request.longitude,
        external_place_id=ext_id,
        source_name=src_name,
        licence_identifier=licence,
    )
    session.commit()
    session.refresh(place)
    result, _ = build_place_reads(session, [place])
    return result[0]


class PublishedPlaceDetails(PlaceRead):
    address: str | None = None
    website: str | None = None
    field_sources: dict[str, str] = Field(default_factory=dict)
    osm_id: str | None = None


@router.get("/cities/{city_id}/places/{place_id}", response_model=PublishedPlaceDetails)
def get_published_place_details(
    city_id: UUID, place_id: UUID, session: SessionDependency,
) -> PublishedPlaceDetails:
    place = session.get(Place, place_id)
    if place is None or place.city_id != city_id or place.moderation_status != "ACTIVE":
        raise HTTPException(status_code=404, detail="Place not found.")
    reads, refresh = build_place_reads(session, [place])
    schedule_place_image_enrichment(refresh, engine=session.get_bind())
    result = PublishedPlaceDetails.model_validate(reads[0].model_dump())
    sources = session.exec(select(PlaceSource).where(
        PlaceSource.place_id == place_id,
        col(PlaceSource.licence_identifier).ilike("ODbL%"),
    ).order_by(col(PlaceSource.last_fetched_at).desc())).all()
    for source in sources:
        if result.osm_id is None and source.source in {"osm", "openstreetmap"}:
            result.osm_id = source.external_place_id
        for field in ("address", "website"):
            value = getattr(source, field)
            if value and not getattr(result, field):
                setattr(result, field, value)
                result.field_sources[field] = source.source_url or "https://www.openstreetmap.org/copyright"
    return result

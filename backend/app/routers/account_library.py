"""Owner-scoped account library. No guest migration or canonical pack writes."""
import copy
import json
from datetime import datetime, timezone
from typing import Annotated, Literal
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, ConfigDict, Field, field_validator
from sqlalchemy import String, cast, func, literal, union_all
from sqlalchemy.exc import IntegrityError
from sqlmodel import Session, select
from app.core.auth import get_current_user
from app.database import get_session
from app.models import City, Trip, TripDay, TripPreference, User, UserSavedPlace
from app.models.account_library import AccountPreferences, AccountTripEntry
from app.services.trip_service import TripService, TripServiceError

router = APIRouter(prefix="/api/account", tags=["account library"])
DB = Annotated[Session, Depends(get_session)]


def traveller(user: Annotated[User, Depends(get_current_user)]) -> User:
    if user.role != "USER":
        raise HTTPException(403, "A traveller account is required.")
    return user


Owner = Annotated[User, Depends(traveller)]


class PreferencesUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    expected_revision: int = Field(ge=0)
    favorites: list[str] | None = Field(default=None, max_length=200)
    interests: list[str] | None = Field(default=None, max_length=30)
    pace: Literal["Relaxed", "Balanced", "Packed"] | None = None

    @field_validator("favorites", "interests")
    @classmethod
    def names(cls, values):
        if values is None:
            return values
        if any(not v.strip() or len(v.strip()) > 120 for v in values):
            raise ValueError("Names must contain 1 to 120 characters.")
        return list(dict.fromkeys(v.strip() for v in values))


class SnapshotUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    expected_revision: int = Field(ge=0)
    payload: dict


class EntryUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    expected_revision: int = Field(ge=0)
    state: Literal["active", "archived", "deleted"] | None = None
    title: str | None = Field(default=None, min_length=1, max_length=160)

    @field_validator("title")
    @classmethod
    def title_text(cls, value):
        if value is not None and not value.strip():
            raise ValueError("Enter a trip name.")
        return value.strip() if value is not None else None


class DuplicateRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    request_id: UUID


def conflict():
    raise HTTPException(409, "A newer account version exists. Refresh before saving.")


def commit(db):
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        conflict()


def entry(db, owner, trip_id):
    return db.exec(select(AccountTripEntry).where(
        AccountTripEntry.user_id == owner.id, AccountTripEntry.trip_id == trip_id
    ).with_for_update()).first()


def online(db, owner, trip_id):
    try:
        trip = db.get(Trip, UUID(trip_id))
    except ValueError:
        trip = None
    if trip is None or trip.user_id != owner.id:
        raise HTTPException(404, "Trip not found.")
    return trip


def owned(db, owner, trip_id):
    row = entry(db, owner, trip_id)
    trip = None if trip_id.startswith("offline_") else online(db, owner, trip_id)
    if trip is None and (row is None or row.payload is None):
        raise HTTPException(404, "Trip not found.")
    return row, trip


def check_revision(row, expected):
    if (row.revision if row else 0) != expected:
        conflict()


def validate_snapshot(trip_id, payload):
    try:
        UUID(trip_id.removeprefix("offline_"))
        trip, days, saved = payload["trip"], payload["days"], payload["saved"]
        if not trip_id.startswith("offline_") or trip["trip_id"] != trip_id:
            raise ValueError()
        if str(payload["request"]["request_id"]) != trip_id[8:]:
            raise ValueError()
        if not isinstance(trip["city_id"], str) or not 1 <= trip["days"] <= 30:
            raise ValueError()
        if len(days) != trip["days"] or len(saved) > 50:
            raise ValueError()
        for i, day in enumerate(days, 1):
            if day["trip_id"] != trip_id or day["day_number"] != i or day["id"] != f"{trip_id}:day:{i}":
                raise ValueError()
        day_ids = {d["id"] for d in days}
        for place in saved:
            if place["trip_id"] != trip_id or not isinstance(place["place_id"], str):
                raise ValueError()
            if place.get("assigned_day_id") is not None and place["assigned_day_id"] not in day_ids:
                raise ValueError()
        if len(json.dumps(payload, ensure_ascii=False).encode("utf-8")) > 2_000_000:
            raise ValueError()
    except (KeyError, ValueError, TypeError):
        raise HTTPException(422, "Invalid or oversized offline trip backup.") from None


@router.get("/preferences")
def preferences(owner: Owner, db: DB):
    row = db.get(AccountPreferences, owner.id)
    return {"favorites": row.favorites, "interests": row.interests, "pace": row.pace, "revision": row.revision} if row else {
        "favorites": [], "interests": [], "pace": "Balanced", "revision": 0}


@router.patch("/preferences")
def update_preferences(payload: PreferencesUpdate, owner: Owner, db: DB):
    row = db.exec(select(AccountPreferences).where(AccountPreferences.user_id == owner.id).with_for_update()).first()
    check_revision(row, payload.expected_revision)
    if row is None:
        row = AccountPreferences(user_id=owner.id)
    for key in ("favorites", "interests", "pace"):
        value = getattr(payload, key)
        if value is not None:
            setattr(row, key, value)
    row.revision += 1
    db.add(row)
    commit(db)
    return preferences(owner, db)


@router.put("/trips/{trip_id}/backup")
def backup(trip_id: str, payload: SnapshotUpdate, owner: Owner, db: DB):
    validate_snapshot(trip_id, payload.payload)
    row = entry(db, owner, trip_id)
    check_revision(row, payload.expected_revision)
    if row is None:
        row = AccountTripEntry(user_id=owner.id, trip_id=trip_id)
    row.payload = payload.payload
    row.revision += 1
    row.updated_at = datetime.now(timezone.utc)
    db.add(row)
    commit(db)
    return {"revision": row.revision, "state": row.state, "title": row.title}


@router.get("/trips/{trip_id}/backup")
def read_backup(trip_id: str, owner: Owner, db: DB):
    row, trip = owned(db, owner, trip_id)
    if trip is not None or row.state == "deleted":
        raise HTTPException(404, "Backup not found.")
    return {"payload": row.payload, "revision": row.revision, "state": row.state, "title": row.title}


@router.get("/trips")
def list_trips(owner: Owner, db: DB, offset: int = Query(0, ge=0), limit: int = Query(25, ge=1, le=100)):
    canonical = select(cast(Trip.id, String).label("trip_id"), Trip.created_at.label("stamp"), literal("online").label("kind")).where(Trip.user_id == owner.id)
    offline = select(AccountTripEntry.trip_id.label("trip_id"), AccountTripEntry.updated_at.label("stamp"), literal("offline").label("kind")).where(AccountTripEntry.user_id == owner.id, AccountTripEntry.trip_id.startswith("offline_"), AccountTripEntry.payload.is_not(None))
    combined = union_all(canonical, offline).subquery()
    rows = db.exec(select(combined.c.trip_id, combined.c.stamp, combined.c.kind).order_by(combined.c.stamp.desc(), combined.c.trip_id).offset(offset).limit(limit + 1)).all()
    selected = [(str(UUID(key)) if kind == "online" else key, stamp, kind) for key, stamp, kind in rows[:limit]]
    ids = [key for key, _, _ in selected]
    online_ids = [UUID(key) for key, _, kind in selected if kind == "online"]
    metadata_rows = db.exec(select(AccountTripEntry.trip_id, AccountTripEntry.state, AccountTripEntry.title, AccountTripEntry.revision, AccountTripEntry.payload['trip'].label('trip')).where(AccountTripEntry.user_id == owner.id, AccountTripEntry.trip_id.in_(ids))).all() if ids else []
    metadata_by_id = {row.trip_id: dict(row._mapping) for row in metadata_rows}
    canonical_rows = db.exec(select(Trip, City).join(City, City.id == Trip.city_id, isouter=True).where(Trip.user_id == owner.id, Trip.id.in_(online_ids))).all() if online_ids else []
    canonical_by_id = {str(trip.id): (trip, city) for trip, city in canonical_rows}
    preference_rows = db.exec(select(TripPreference).where(TripPreference.trip_id.in_(online_ids))).all() if online_ids else []
    preferences_by_id = {}
    for pref in preference_rows:
        preferences_by_id.setdefault(str(pref.trip_id), []).append(pref.preference)
    items = []
    for record in selected:
        trip_id, _, kind = record
        if kind == "online":
            trip_id = str(UUID(trip_id))
        metadata = metadata_by_id.get(trip_id)
        if kind == "offline":
            value = metadata["trip"]
        else:
            legacy, city = canonical_by_id[trip_id]
            try:
                value = TripService._to_trip_read(legacy, preferences_by_id.get(trip_id, []), city).model_dump(mode="json")
            except TripServiceError:
                value = {**legacy.model_dump(mode="json"), "trip_id": trip_id,
                         "city": city.model_dump(mode="json") if city else None,
                         "preferences": [], "incomplete": True}
        title = metadata["title"] if kind == "offline" and metadata and metadata["title"] else value.get("trip_name")
        items.append({"id": trip_id, "kind": kind, "trip": value, "title": title, "state": metadata["state"] if metadata else "active", "revision": metadata["revision"] if metadata else 0})
    return {"items": items, "has_more": len(rows) > limit, "next_offset": offset + len(items)}


@router.patch("/trips/{trip_id}")
def update_entry(trip_id: str, payload: EntryUpdate, owner: Owner, db: DB):
    row, trip = owned(db, owner, trip_id)
    check_revision(row, payload.expected_revision)
    if row is None:
        row = AccountTripEntry(user_id=owner.id, trip_id=trip_id)
    if payload.state is not None:
        row.state = payload.state
    if payload.title is not None:
        row.title = payload.title
        if trip is not None:
            trip.trip_name = payload.title
            db.add(trip)
    row.revision += 1
    row.updated_at = datetime.now(timezone.utc)
    db.add(row)
    commit(db)
    return {"revision": row.revision, "state": row.state, "title": row.title}


@router.post("/trips/{trip_id}/duplicate", status_code=201)
def duplicate(trip_id: str, payload: DuplicateRequest, owner: Owner, db: DB):
    try:
        return _duplicate(trip_id, payload, owner, db)
    except IntegrityError:
        # Another retry may have committed the same copy while this transaction
        # was inserting its Trip or metadata. Recover only this owner's source.
        db.rollback()
        new_id = f"offline_{payload.request_id}" if trip_id.startswith("offline_") else str(payload.request_id)
        existing = entry(db, owner, new_id)
        if existing is not None and existing.copied_from == trip_id:
            return {"trip_id": new_id}
        conflict()


def _duplicate(trip_id, payload, owner, db):
    metadata, trip = owned(db, owner, trip_id)
    if metadata and metadata.state == "deleted":
        raise HTTPException(404, "Restore the trip first.")
    new_id = f"offline_{payload.request_id}" if trip is None else str(payload.request_id)
    existing = entry(db, owner, new_id)
    if existing:
        if existing.copied_from != trip_id:
            conflict()
        return {"trip_id": new_id}
    title = ((trip.trip_name or 'Trip' if trip else metadata.title or metadata.payload['trip'].get('trip_name') or 'Trip')[:150] + ' (copy)')
    row = AccountTripEntry(user_id=owner.id, trip_id=new_id, title=title, copied_from=trip_id)
    if trip is None:
        def remap(value):
            if isinstance(value, dict):
                return {k: remap(v) for k, v in value.items()}
            if isinstance(value, list):
                return [remap(v) for v in value]
            if isinstance(value, str) and (value == trip_id or value.startswith(trip_id + ':')):
                return new_id + value[len(trip_id):]
            return value
        snapshot = remap(copy.deepcopy(metadata.payload))
        snapshot['request']['request_id'] = str(payload.request_id)
        snapshot['request']['trip_name'] = title
        snapshot['trip']['request_id'] = str(payload.request_id)
        snapshot['trip']['trip_name'] = title
        snapshot['route'] = None
        snapshot['stale'] = True
        validate_snapshot(new_id, snapshot)
        row.payload = snapshot
        row.revision = 1
    else:
        if db.get(Trip, payload.request_id) is not None:
            existing = entry(db, owner, new_id)
            if existing is not None and existing.copied_from == trip_id:
                return {"trip_id": new_id}
            conflict()
        clone = Trip(**{**trip.model_dump(exclude={'id', 'created_at'}), 'id': payload.request_id, 'trip_name': title})
        db.add(clone)
        db.flush()
        mapping = {}
        for day in db.exec(select(TripDay).where(TripDay.trip_id == trip.id)).all():
            new_day = TripDay(**{**day.model_dump(exclude={'id', 'created_at'}), 'trip_id': clone.id})
            db.add(new_day)
            mapping[day.id] = new_day.id
        db.flush()
        for pref in db.exec(select(TripPreference).where(TripPreference.trip_id == trip.id)).all():
            db.add(TripPreference(**{**pref.model_dump(exclude={'id'}), 'trip_id': clone.id}))
        for place in db.exec(select(UserSavedPlace).where(UserSavedPlace.trip_id == trip.id)).all():
            db.add(UserSavedPlace(**{**place.model_dump(exclude={'id', 'created_at'}), 'trip_id': clone.id, 'assigned_day_id': mapping.get(place.assigned_day_id)}))
    db.add(row)
    db.commit()
    return {"trip_id": new_id}

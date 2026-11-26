# Architectural decisions

## ADR-037, Keep copilot suggestions in the existing itinerary workflow

- **Status** [IMPLEMENTED] for deterministic local suggestions and the existing
  confirmable replan flow.
- **Decision** Read the current Discover trip context and approved pack
  fields. Use typed proposal intent to offer the existing planner review.
  Bind local confirmation to the reviewed schedule and pack revision.
  Keep speculative stop changes in the assistant as suggestions.
- **Evidence** [Phase 7 verification](OFFLINE_INTELLIGENCE_PHASE_SEVEN.md).

## ADR-036, Signed curator activation for isolated release candidates

- **Status:** [IMPLEMENTED] for preflight, signature verification and isolated
  fixture staging. Activation of real packs is [PARTIAL] pending decisions.
- **Decision:** Keep contributor labels in the Lab as local review metadata.
  Authorized activation requires an independently maintained trust list and
  a signature over the exact review statement. Keep archived share-alike
  matches in rights review and outside the training corpus.
- **Evidence:** [Phase 5 verification](OFFLINE_INTELLIGENCE_PHASE_FIVE.md).

## ADR-035, Resumable evidence jobs and source-supported coverage

- **Status:** [IMPLEMENTED] for bounded collection, revision audit and review
  restoration. Real training and distribution remain [PARTIAL].
- **Decision:** Treat exact archive support, curator approval, release readiness
  and training eligibility as separate facts. Keep Wikivoyage recovery
  receipts in local review. Keep attributed structured renderings outside the
  existing exact-excerpt training policy.
- **Decision:** Resume from cached evidence under the original release and
  inventory. Freeze a generated review queue by plan digest.
- **Evidence:** [Phase 4 audit](OFFLINE_INTELLIGENCE_PHASE_FOUR.md).

## ADR-034, Canonical field eligibility and provenance recovery

- **Status:** [IMPLEMENTED] for audited eligibility and curator-gated recovery.
  Real corpus preparation is [PARTIAL] pending approved sources.
- **Decision:** Treat a place reference and a field source receipt as distinct.
  Approve an exact existing description against a verified revision through
  the same immutable repair workflow used for reviewed new fields.
- **Decision:** Keep structured heritage renderings attributable and outside
  the current exact-excerpt corpus policy. The verified local teacher terms
  exception retains its existing scope.
- **Evidence:** [Phase 3 audit and selected sources](OFFLINE_INTELLIGENCE_PHASE_THREE.md).

## ADR-033, Supplemental excerpts and constrained student evaluation

- **Status:** [IMPLEMENTED] for supplemental review and fixture evaluation.
  [PARTIAL] for real-corpus and device acceptance.
- **Decision:** Preserve canonical IDs and pack schema 1. Use repair ZIP schema 3
  for per-field batch approvals. Store supplemental values in canonical provenance
  and project reviewed excerpts into the optional checksummed assistant sidecar.
- **Model experiment:** Keep the typed answer contract and compare raw and constrained
  output against deterministic retrieval. Retain separate format, grounding, and
  fallback metrics. The app answer path continues to read the pack.
- **Evidence:** [Phase 2 workflow and results](OFFLINE_INTELLIGENCE_PHASE_TWO.md).

## ADR-032, Review-gated offline travel intelligence

- **Status:** Accepted for the repository implementation, [IMPLEMENTED] for reviewed
  description export and the opt-in deterministic assistant. Training is [PARTIAL].
- **Date:** 2026-11-22.
- **Decision:** Keep DataFactory as the canonical release owner and CityPack Lab as the
  human review surface. Carry approved description references in an optional checksummed
  app-pack artifact keyed by canonical place ID. Answer from immutable SQLite, reviewed
  descriptions and the active itinerary. Leave evidence gaps explicit.
- **Compatibility:** Legacy version 1 runtime packs and schema 1 manual repair ZIPs
  continue to work. A different repair schema prevents earlier importers from treating an
  enrichment approval as an ordinary manual patch. No backend API or migration is required.
- **Evidence:** [Implementation and verification](OFFLINE_TRAVEL_INTELLIGENCE.md).

Last reviewed: 2026-09-27

## ADR-031, Hosted Android testing with the existing local-first boundary

- **Status:** Accepted from the user's 2026-10-14 implementation request; `[IMPLEMENTED]`
  client/build/local history changes, `[PARTIAL]` complete deployed/device acceptance.
- **Decision:** Keep the existing public `API_BASE_URL` define. Release defaults to Render
  and development targets retain their local defaults. Retry GET at most once within
  caller deadlines; respect cooldowns, retain correlation, and send mutations once.
  Permit a cold-start budget only on initial city search, with cancellation and explicit retry.
- **Offline:** Prepared cities stay local even online, using the existing pack/SQLite/planner
  contracts. Read persisted current-account local trips into the existing history screen;
  do not invent server history, sync, road tiles, weather or OR-Tools parity offline.
- **Release:** Keep package IDs/flavors and development signing for internal phone testing.
  Archive previous APKs, record the public origin/hash, install with upgrade semantics and
  retain app data. Store distribution signing remains separate reviewed work.
- **Evidence:** `test/api_config_test.dart`, `test/backend_client_test.dart`,
  `test/offline_trip_history_test.dart`, `test/offline_city_pack_test.dart`, the opt-in
  GET-only `test/production_api_smoke_test.dart`, and [deployment validation](ANDROID_PRODUCTION_DEPLOYMENT.md).

## ADR-024 — Canonical city identity and cache coverage have one persisted decision boundary

- **Status:** Accepted and `[IMPLEMENTED]` in repository and the configured development database.
- **Date:** 2026-09-27.
- **Decision:** Identify a canonical city by normalized `(name, state, country)` and preserve each
  provider identity separately as `(source, external_city_id)` in `city_sources`. Make
  `PersistedPlaceReader` the single category coverage decision point for recommendations and
  prefetch. A successful fresh cache row with usable persisted places is authoritative even when a
  small destination returns fewer than the configured acquisition target. Stale, expired,
  insufficient, and missing states schedule work but do not hide otherwise eligible persisted
  rows. Failed durable refreshes observe a configurable cooldown before requeue.
- **Consequences:** Repeated provider resolution cannot multiply a city identity, small cities do
  not enter an endless rediscovery loop, and request traffic cannot immediately retry the same
  failed provider job. Other deployments still need the reviewed city identity and opening-hour
  parity migrations before this contract is fully live.
- **Evidence:** `backend/app/routers/cities.py`, `PersistedPlaceReader`,
  `CityPlacePrefetchService`, `DurablePlaceRefreshService`, model/migration parity tests, and
  `docs/BACKEND_CACHE_PERSISTENCE_ROOT_CAUSE_AND_FIX.md`, and the 2026-09-27 configured-database
  backup/migration verification recorded there.

## ADR-023 — One bounded correlation ID follows the trip/Discover flow

- **Status:** Accepted and `[IMPLEMENTED]` for the trip creation, Discover recommendation,
  category refresh, and image-enrichment paths. Centralized log aggregation/retention remains
  `[UNKNOWN]`.
- **Date:** 2026-09-21.
- **Decision:** Flutter creates a random, non-identifying request UUID for a trip draft and reuses
  that flow ID for trip creation, staged prefetch, recommendation synchronization, and client image
  warming. Each backend request accepts `X-Request-ID` only when it is 1–128 characters and matches
  the restricted alphanumeric/`._:-` format; absent or unsafe values are replaced by a UUID. Bind
  the resolved value in request context, return it as `X-Request-ID`, and explicitly copy it into
  refresh and image background tasks. Log request IDs with operational fields, but never log
  authorization headers, provider keys, raw request headers, or full user payloads.
- **Consequences:** A trip-to-Discover incident can be followed across the foreground response and
  background work without embedding identity in the correlation token. Concurrent requests and
  background tasks have isolated context. Operators still need a deployment-level retention,
  sampling, and access policy before treating logs as a production observability system.
- **Evidence:** `backend/app/core/request_context.py`, `backend/app/main.py`, refresh/image/provider
  services, `lib/services/request_correlation.dart`, the trip/Discover Flutter services, and
  `backend/tests/test_request_correlation.py`.

## ADR-022 — Discover data completeness and refresh activity are independent UI state

- **Status:** Accepted and `[IMPLEMENTED]` in Flutter; physical-device verification remains
  `[PARTIAL]`.
- **Date:** 2026-09-21.
- **Decision:** Model recommendation data as `cold`, `cached`, `partial`, or `complete`, separately
  from refresh activity as `idle`, `queued`, `refreshing`, or `refreshFailed`. Parse the existing
  additive refresh headers, leave the full skeleton once any usable cards exist, and never replace a
  non-empty local snapshot with an empty server response. When data is empty but refresh is active,
  show an honest preparation state and poll at most three times; cancel polling when the app leaves
  the resumed lifecycle and expose explicit retry after the bound. Keep cards visible with a
  non-blocking notice after refresh/network failure.
- **Consequences:** Users can distinguish preparation from a terminal empty result, cached and
  partial content stays interactive during background work, and an immediate backend failure cannot
  race an in-progress local-cache read. Polling is neither infinite nor navigation/lifecycle blind.
- **Evidence:** `lib/services/recommendation_service.dart`,
  `lib/screens/place_discovery/place_discovery_screen.dart`,
  `test/place_discovery_progressive_state_test.dart`, the Discover regression suite, and a Pixel 10
  emulator run that transitioned from the initial skeleton to 10 Jaipur cards.

## ADR-021 — Wikimedia enrichment uses shared cooldowns and bounded priority waves

- **Status:** Accepted and `[IMPLEMENTED]` in repository; deployment migration remains
  `[PARTIAL]`.
- **Date:** 2026-09-20.
- **Decision:** Keep images optional and outside foreground POI reads. Serialize Wikimedia Action
  API requests across concurrent batches in one process and persist a provider-wide cooldown when
  any worker observes HTTP 429, honoring `Retry-After` before later requests. Retry a transient
  network/5xx failure at most once at the failed request stage. Preserve recommendation order,
  warm images in 10-item waves, and cap one schedule at 20 IDs. Flutter tries a resolved network
  image, then a licensed exact place photo from a city scoped bundle, then a semantically valid
  bundled category asset, then a guaranteed neutral gradient/icon.
- **Consequences:** A large or repeated Discover load cannot amplify one Wikimedia 429 into dozens
  of immediate retries, while missing images remain independent from POI availability. Existing
  positive/negative/failure image TTLs remain authoritative. Cross-worker cooldown requires the
  reviewed `provider_cooldowns` migration; process-local serialization still protects an
  unmigrated single worker.
- **Evidence:** `backend/app/services/provider_rate_control.py`, image provider/cache tests,
  `lib/widgets/place_image.dart`, `lib/utils/place_image_fallbacks.dart`, the Jaipur city pack,
  and `test/place_image_test.dart`. Wikimedia rate-limit and
  Action API etiquette guidance verified 2026-09-20 at
  <https://www.mediawiki.org/wiki/Wikimedia_APIs/Rate_limits> and
  <https://www.mediawiki.org/wiki/API:Etiquette>.

## ADR-020 — Discover Places foreground reads are isolated from provider acquisition

- **Status:** Accepted and `[IMPLEMENTED]` in repository; deployment migration, always-on job
  delivery, and configured PostgreSQL/device timing are `[PARTIAL]`.
- **Date:** 2026-09-19.
- **Decision:** Recommendation responses read eligible persisted rows only and never call or join
  provider discovery. Cache freshness controls durable per-category refresh scheduling, never POI
  display eligibility. Prefetch and Discover share an atomic expiring database lease keyed by
  `(city_id, versioned_category)`. Persist versioned Flutter city/profile snapshots in SQLite, render them before the
  network completes, merge by canonical place ID, and request deterministic 10-item pages with an
  opaque cursor. Keep external image providers outside the POI response and count outer-budget
  Overpass cancellation as circuit-breaker failure.
- **Consequences:** Repeat visits can paint without a provider round trip; old and partial rows
  survive refresh failure; separate workers coalesce category work. External queue delivery,
  web-local storage, configured PostgreSQL plans/timings, and physical-device verification remain open.
- **Evidence:** `backend/app/routers/places.py`, recommendation/prefetch/provider services,
  `lib/services/recommendation_cache.dart`, `lib/screens/place_discovery/place_discovery_screen.dart`,
  targeted Flutter tests, the 73-row/229-hour Shillong fixture with zero foreground provider
  calls, and [the implementation report](DISCOVER_PIPELINE_IMPLEMENTATION_REPORT.md).

These records describe accepted direction without claiming all consequences are implemented.
Changing an accepted decision requires a new or amended record plus updates to architecture,
provider, environment, and data-model documentation.

## UI scope decision — preserve approved Home and Explore

- **Status:** Accepted user constraint; `[IMPLEMENTED]` scoped presentation system,
  `[PARTIAL]` account-screen integration.
- **Date:** 2026-09-13.
- **Decision:** Extend the approved Home/Explore typography, accent, imagery and
  surface vocabulary through locally scoped planning/account widgets. Keep their
  visual components and golden references protected. Resolve the explicit
  navigation constraint before wiring Saved/Profile placeholders.
- **Data boundary:** Reuse existing backend services. Session trip history records
  successful-save snapshots only; it does not imply authentication or durable
  account storage. Remove pretend sign-in choices from the legacy entry path.
- **Evidence:** [UI redesign audit](UI_REDESIGN.md), Flutter regression tests and
  screen goldens. No provider, schema, environment or migration change.

## ADR-001 — PostgreSQL is canonical; Supabase Auth is the target identity layer

- **Status:** Accepted direction; `[IMPLEMENTED]` PostgreSQL, `[PLANNED]` Supabase Auth/RLS.
- **Date:** 2026-08-31.
- **Context:** FastAPI and SQLModel already read/write PostgreSQL. `Trip.user_id` is a UUID but
  has no verified identity or foreign key. Flutter has only a phone-entry UI.
- **Decision:** Keep canonical trip/place/application data in PostgreSQL. Use Supabase Auth for
  identity and verified JWTs when implemented. Keep FastAPI as the provider/orchestration and
  authorization boundary. Direct Supabase client data access is permitted only with versioned,
  tested grants and RLS.
- **Consequences:** `DATABASE_URL` remains required. Supabase URL/public/service-role variables
  are not added before an SDK/auth path exists. Auth, profiles, ownership, RLS, and migrations
  remain explicit roadmap work.
- **Evidence:** `backend/app/database.py`, `backend/app/models/entities.py`,
  `lib/screens/onboarding/login_screen.dart`; [Supabase database](https://supabase.com/docs/guides/database/overview),
  [Auth](https://supabase.com/docs/guides/auth), and
  [RLS](https://supabase.com/docs/guides/database/postgres/row-level-security), last verified
  2026-08-31.

## ADR-002 — FSQ Open Source Places is a batch dataset, not a runtime Places API

- **Status:** Accepted and `[IMPLEMENTED]` for local CSV/JSONL import; portal automation is absent.
- **Date:** 2026-08-31.
- **Context:** Launch-city POIs benefit from open bulk data, while a proprietary Foursquare API
  would add runtime key, pricing, and lock-in concerns. The official OS schema does not list
  proprietary ratings, popularity, tips, or photos.
- **Decision:** Operators obtain a bounded FSQ OS Places extract and feed the backend importer.
  Persist only documented fields with `Apache-2.0` provenance. Never fabricate premium fields or
  make the proprietary Foursquare Places API a required dependency without a new decision.
- **Consequences:** Portal access tokens remain outside current app configuration. The importer
  must track deltas/closures more fully before automation; existing canonical places remain usable
  without portal/API availability.
- **Evidence:** `backend/app/importers/fsq_os_places.py`, `backend/app/cli.py`, importer tests;
  [official access](https://docs.foursquare.com/data-products/docs/access-fsq-os-places) and
  [schema](https://docs.foursquare.com/data-products/docs/places-os-data-schema), last verified
  2026-08-31.

## ADR-003 — Geoapify has a narrow runtime autocomplete/geocoding role

- **Status:** Accepted; `[IMPLEMENTED]` for destination and arrival/location autocomplete,
  `[PARTIAL]` for durable non-Google city identity.
- **Date:** 2026-08-31.
- **Context:** A user typing an airport, station, address, or city needs current geocoding, while
  POI acquisition, routing, and map rendering have different cost, cache, and data-quality needs.
- **Decision:** Use Geoapify behind FastAPI for runtime autocomplete/geocoding. Do not expand it by
  default into POI discovery, routing, weather, or map rendering. Flutter consumes an
  application-owned response and displays required Geoapify/OSM attribution.
- **Consequences:** `GEOAPIFY_API_KEY` stays backend-only. Current in-memory caching is adequate
  only for early development. Other geographic responsibilities require their own decisions.
- **Evidence:** `backend/app/services/location_autocomplete_provider.py`,
  `backend/app/services/geoapify_service.py`, `backend/app/routers/locations.py`, Flutter location
  service/tests; [official autocomplete](https://apidocs.geoapify.com/docs/geocoding/address-autocomplete/)
  and [terms](https://www.geoapify.com/terms-and-conditions/), last verified 2026-08-31.

## ADR-004 — openrouteservice is the target routing/matrix provider

- **Status:** Superseded for the normal development path by ADR-008; openrouteservice remains a
  `[PLANNED]` production-quality routing candidate and Google Routes is legacy `[DEPRECATED]`.
- **Date:** 2026-08-31.
- **Context:** The optimizer needs distance/duration matrices. It now uses local estimates for
  keyless development; the target production architecture favors an OSM-based provider with hosted and self-hosted
  options, but those deployment modes have different limits and capabilities.
- **Decision:** Keep routing and matrix requests behind an application-owned interface and evaluate
  openrouteservice for production-grade routes. Select hosted versus self-hosted operation only
  after capacity, attribution, cost, and support evaluation. Do not make Google a normal-flow
  prerequisite.
- **Consequences:** No openrouteservice key/config is added yet. The current local estimates are
  explicitly approximate. Cache rows or keys may need a provider/version dimension through a
  reversible migration. Multi-day planning is separate and must also be completed.
- **Evidence:** `backend/app/services/google_routes_service.py`,
  `backend/app/services/route_matrix_service.py`, optimizer tests;
  [openrouteservice API docs](https://openrouteservice.org/dev/#/api-docs) and
  [endpoint reference](https://giscience.github.io/openrouteservice/api-reference/endpoints/),
  last verified 2026-08-31.

## ADR-005 — Google Places is transitional, not a target required dependency

- **Status:** `[DEPRECATED]` for normal flows; legacy adapter and endpoints remain `[IMPLEMENTED]`.
- **Date:** 2026-08-31.
- **Context:** The normal Flutter destination flow uses Geoapify and recommendations now use
  OpenStreetMap/Overpass. Google Places retains legacy city autocomplete/details and discovery
  endpoints. Durable non-Google city identity is not yet complete. Cities retain nullable
  legacy Google IDs and a uniqueness constraint.
- **Decision:** Avoid new Google Places responsibilities. Replace city resolution and discovery
  incrementally, verify launch-city coverage, retain provenance/legacy IDs, and disable Places
  only after a test deployment works without its key and a rollback release exists.
- **Consequences:** Legacy Google settings remain documented but may be empty for the normal
  journey. Current Google storage/attribution terms require review during backfill. No column or
  constraint is dropped merely because the target provider changes.
- **Evidence:** `backend/app/services/google_places_service.py`, `place_discovery_service.py`,
  `backend/app/routers/cities.py`, `City.google_place_id`, Google service tests;
  [Places API overview](https://developers.google.com/maps/documentation/places/web-service/overview),
  [Autocomplete](https://developers.google.com/maps/documentation/places/web-service/place-autocomplete),
  and [Nearby Search](https://developers.google.com/maps/documentation/places/web-service/nearby-search),
  last verified 2026-08-31.

## ADR-006 — Map rendering is evaluated independently from Places

- **Status:** Accepted; map implementation `[PLANNED]`, Google Maps SDK not present.
- **Date:** 2026-08-31.
- **Context:** Places API, Routes API, and platform map SDKs are separate products. This Flutter
  app has no map package or Android/iOS map key configuration; decorative map art and attribution
  labels do not constitute an interactive renderer.
- **Decision:** Choose the Flutter renderer, tile provider, SDK, offline/cache behavior, supported
  platforms, accessibility, and attribution as a separate architecture decision. Never remove or
  add a Maps SDK solely because the Places provider changed.
- **Consequences:** No Maps SDK key is requested today. If Google Maps or an open renderer is
  adopted, its configuration, platform manifests, restrictions, licensing, tests, and failure
  behavior must be documented independently.
- **Evidence:** `pubspec.yaml`, `android/app/src/main/AndroidManifest.xml`, Flutter screen search;
  [Google Maps Platform documentation](https://developers.google.com/maps/documentation), last
  verified 2026-08-31.

## ADR-007 — Preserve provider provenance and require explicit verification

- **Status:** Accepted and `[PARTIAL]`.
- **Date:** 2026-08-31.
- **Context:** External datasets may conflict, become stale, close, merge, use different IDs, or
  carry field-specific licenses. Current `PlaceSource`, `PlaceCategory`, and
  `PlaceImportReview` provide a foundation, but canonical fields lack full verification/audit
  history and the admin UI is a mock.
- **Decision:** Treat provider records as candidates. Retain provider namespace/ID, source URL,
  licence, fetch/provider timestamps, unresolved flags, and match evidence. Ambiguous matches go
  to review. A source must not silently overwrite curated canonical fields.
- **Consequences:** New sources need lifecycle, deletion/update, attribution, and dedupe rules.
  Human verification needs authorized APIs and actor/before/after audit history. A boolean on a
  provider response is not sufficient proof of canonical quality.
- **Evidence:** `backend/app/models/entities.py`, `backend/app/importers/fsq_os_places.py`,
  `backend/tests/test_fsq_importer.py`, and [Data model](DATA_MODEL.md).

## ADR-008 — Normal development flows must not require paid provider keys

- **Status:** Accepted and `[PARTIAL]`.
- **Date:** 2026-09-01.
- **Context:** Google-backed fakes passed tests while a keyless running app failed at destination,
  recommendation, and route-matrix boundaries. The product constraint is to avoid paid runtime
  services.
- **Decision:** The normal destination and arrival flow uses the existing Geoapify development
  key for now, POI recommendations use bounded cached OpenStreetMap/Overpass queries, and route
  ordering uses clearly labelled local coordinate estimates. Google adapters remain legacy and
  must not be dependencies of the normal Flutter journey. For production scale, use reviewed
  regional OSM extracts or a self-hosted Overpass deployment rather than assuming a public
  instance is an SLA-backed service.
- **Consequences:** POI results carry OpenStreetMap element provenance and `ODbL-1.0`; the UI
  displays attribution. Local route times are approximate and do not claim road/traffic accuracy.
  The development default uses the documented public FOSSGIS `lz4` Overpass endpoint after the
  load-balanced endpoint repeatedly returned upstream 504 responses for bounded Manali queries;
  deployments may override it with `OVERPASS_API_URL`. Geoapify remains a freemium dependency to
  remove for a strict provider-free destination flow.
- **Evidence:** `backend/app/services/openstreetmap_places_service.py`,
  `backend/app/services/openstreetmap_discovery_service.py`,
  `backend/app/services/local_routes_service.py`, related tests;
  [Overpass API](https://wiki.openstreetmap.org/wiki/Overpass_API) and
  [OpenStreetMap copyright/licence](https://www.openstreetmap.org/copyright), last verified
  2026-09-01.

## ADR-009 — Real road-route geometry via open-data routing providers (openrouteservice and OSRM)

- **Status:** Accepted and `[IMPLEMENTED]`.
- **Date:** 2026-09-02.
- **Context:** Previous map implementation displayed a placeholder noting road geometry was not yet
  available. Presenting fake straight-line routes is unacceptable under project policy. Route
  geometry requires actual road-following polylines without introducing paid proprietary dependencies
  like Google Maps Directions or SDKs.
- **Decision:** Implement a provider-neutral route geometry service (`RouteGeometryService`) with
  adapter implementations for both openrouteservice (ORS Directions v2 GeoJSON) and Open Source
  Routing Machine (OSRM driving routing). The service structures road coordinates by day based on
  persisted `TripItinerary` visit orders and `Trip.start_location`. Polylines are cached in memory
  using coordinate fingerprints (`trip_id:day_number:coords_hash`) with a configurable TTL
  (`ROUTE_GEOMETRY_CACHE_TTL_MINUTES`, default 60 min). The Flutter `TripMapScreen` renders real
  road geometry via `PolylineLayer`, updates dynamically with Day 1 / Day 2 filtering, fits camera
  bounds to route waypoints, and gracefully degrades to markers if routing services are unavailable.
- **Consequences:** No proprietary Google Maps SDK or paid routing APIs are introduced. Both hosted
  and self-hosted routing options (ORS and OSRM) are supported via environment configuration.
  `RouteMatrixCache` schema remains preserved for matrix TSP solving without modification.
- **Evidence:** `backend/app/services/route_geometry_service.py`,
  `backend/app/routers/route_geometry.py`, `lib/models/route_geometry.dart`,
  `lib/services/route_geometry_service.dart`, `lib/screens/trip_map/trip_map_screen.dart`,
  `backend/tests/test_route_geometry.py`, `test/trip_map_test.dart`,
  [openrouteservice documentation](https://openrouteservice.org/dev/#/api-docs), and
  [OSRM project](https://project-osrm.org/), verified 2026-09-02.

## ADR-010 — Google OR-Tools VRPTW Solver for Multi-Day Itinerary Optimization

- **Status:** Original OR-Tools integration `[IMPLEMENTED]`; day/window/lock/objective details superseded by ADR-015.
- **Date:** 2026-09-03.
- **Context:** Previous itinerary ordering used a greedy nearest-neighbor heuristic that lacked formal
  constraint handling. Multi-day trips with restricted venue opening hours, varying visit durations,
  lunch breaks, pinned positions, and must-visit rules require formal combinatorial optimization
  to generate feasible, realistic, and optimal travel timetables.
- **Decision:** Implement a multi-vehicle Vehicle Routing Problem with Time Windows (VRPTW) solver
  (`VrptwSolverService`) backed by Google OR-Tools (`ortools.constraint_solver`). Vehicles represent
  trip days ($1 \dots \text{days}$) operating between daily touring hours (`09:00–19:00`) starting and
  ending at the trip start depot. Time windows model opening hours and weekday closures; category heuristics
  model service durations; vehicle break intervals schedule midday lunch (`12:30–14:00`, 60 min);
  pinned slots enforce locked place positions; and disjunctions with scaled drop penalties guarantee
  must-visit place preservation and drop low-priority places first under time budget constraints.
  The optimization response automatically integrates with `RouteGeometryService` to prefetch and
  attach road-following route polylines.
- **Consequences:** `ortools>=9.9.0` is added as a backend dependency. Existing pairwise distance/duration
  estimates in `RouteMatrixCache` are fully reused without schema migration. The solver executes in
  under 100ms for typical trip sizes ($\le 24$ places) and degrades safely with descriptive validation
  errors when constraints are unsatisfiable.
- **Evidence:** `backend/app/services/vrptw_solver_service.py`, `backend/app/services/route_optimization_service.py`,
  `backend/app/routers/route_optimization.py`, `backend/app/schemas/route_optimization.py`,
  `backend/tests/test_vrptw_solver.py`, `backend/tests/test_route_optimization.py`, and
  [Google OR-Tools Routing documentation](https://developers.google.com/optimization/routing/vrptw),
  verified 2026-09-03.

## ADR-011 — Weather-Aware Trip Assistance via Open-Meteo and itinerary-aware advisory engine

- **Status:** Accepted and `[IMPLEMENTED]`.
- **Date:** 2026-09-02.
- **Context:** Travellers need awareness when adverse weather (extreme heat, heavy rain, storms, wind)
  threatens their outdoor touring plans. A generic weather forecast screen is unhelpful and clutters the UI.
  The system must never silently alter an itinerary because of weather. The default user action must
  always be "Continue as planned".
- **Decision:** Implement a provider-neutral `WeatherProvider` protocol with `OpenMeteoWeatherProvider`
  adapter fetching only required variables (temperature, apparent temperature, precipitation, precipitation
  probability, weather code, wind speed/gusts). Forecasts are cached in memory (`WEATHER_CACHE_TTL_MINUTES`,
  default 60 min) without adding database tables. The `WeatherAdvisoryService` applies centralized thresholds
  requiring adverse conditions to persist for $\ge 2$ consecutive hours during touring hours (09:00–18:00)
  and checks for overlap specifically with outdoor-exposed venues identified by a deterministic
  `PlaceEnvironmentClassifier`. Sheltered indoor venues (museums, malls) do not trigger adverse warnings.
  The `WeatherAlternativeService` scores candidate indoor venues matching user preferences, creates
  a non-persisted day rearrangement preview protecting `must_visit` and `is_locked` constraints, and
  transactionally updates the itinerary only when the user explicitly clicks "Apply changes".
  Users can suppress future weather advisories for the trip, stored in `TripPreference`.
- **Consequences:** Open-Meteo free tier has non-commercial restrictions and requires CC BY 4.0 attribution;
  commercial deployment requires a paid customer-endpoint key or self-hosted container.
  Trips outside the 16-day forecast horizon return status `no_forecast_available` without fabricating weather.
  Weather failure degrades safely (`weather_unavailable`) and never disrupts trip or map viewing.
- **Evidence:** `backend/app/core/weather_constants.py`, `backend/app/services/weather_service.py`,
  `backend/app/services/place_environment_classifier.py`, `backend/app/services/weather_advisory_service.py`,
  `backend/app/services/weather_alternative_service.py`, `backend/app/routers/weather_advisories.py`,
  `lib/models/weather_advisory.dart`, `lib/services/weather_advisory_service.dart`,
  `lib/screens/place_discovery/widgets/weather_advisory_card.dart`,
  `backend/tests/test_weather_advisories.py`, `test/weather_advisory_test.dart`,
  [Open-Meteo API docs](https://open-meteo.com/en/docs), and
  [Open-Meteo Terms](https://open-meteo.com/en/terms), verified 2026-09-02.

## ADR-012 — Canonical Multi-Source Place Identity and Provenance Resolution

- **Status:** Accepted and `[IMPLEMENTED]`.
- **Date:** 2026-09-04.
- **Context:** Multiple providers (OpenStreetMap, Audiala seed dataset, Geoapify) provide overlapping POI coverage.
  Without an explicit canonical resolution system, items from different sources duplicate or corrupt canonical fields,
  and provider provenance/licensing is lost.
- **Decision:** Implement `CanonicalPlaceService` as the authoritative resolution layer mapping provider records
  into single canonical `Place` database rows with linked `PlaceSource` provenance. Apply a 4-rule hierarchy:
  (1) Deterministic lookup by `(source, external_place_id)` for idempotency; (2) Shared global identifier (Wikidata QID)
  cross-provider matching; (3) Conservative geographic ($\le 100$m), category-compatible, and tokenized name variant
  matching with strict disqualifiers (e.g. gates, directional terms); (4) New canonical `Place` creation.
  Attribution and licensing (`ODbL-1.0` for OSM, `CC BY 4.0` for Audiala) are preserved on `PlaceSource`.
- **Consequences:** Prevents duplicate places in database while preserving provider metadata and legal attribution.
  Downstream presentation deduplication (`deduplicate_places`) handles unresolved cosmetic variations and caps multi-outlet chains.
- **Evidence:** `backend/app/services/canonical_place_service.py`, `backend/tests/test_canonical_place_service.py`,
  `docs/DATA_MODEL.md`, `docs/ARCHITECTURE.md`.

## ADR-013 — POI Prefetch and Cache-First Live Discovery Reliability

- **Status:** Accepted historically; foreground joining, process-local ownership, and the
  seven-day display cutoff are superseded by ADR-020.
- **Date:** 2026-09-04.
- **Context:** Live Overpass/OSM queries on the critical discovery path frequently timed out or returned HTTP 504
  gateway errors, causing blocking error screens for users.
- **Decision:** Implement 3-tier cache semantics (`FRESH` $\le 24$h, `STALE_USABLE` $\le 168$h, `MISSING`) with versioned `(city_id, category)` keys. A process-wide `ProgressivePrefetchCoordinator` accepts destination, dates, interests, and start-location stages. `POST /places/prefetch` returns HTTP 202 before provider work, workers run outside the request event loop with independent database sessions, active `(city_id, category)` work is reused, and foreground recommendation requests join matching work. Flutter fires these requests without awaiting navigation. Dates/start stages make no speculative weather, image, route, or matrix calls; destination prefetch avoids Overpass; interest enrichment reuses fresh coverage and refreshes only missing/stale categories.
  Implement a provider hierarchy: Cached DB $\to$ `GeoapifyPlacesProvider` $\to$ `AudialaPlacesProvider` $\to$ `OpenStreetMapPlacesService`.
  Protect Overpass with an in-memory circuit breaker (`OVERPASS_CIRCUIT_BREAKER_THRESHOLD=3`, `OVERPASS_CIRCUIT_BREAKER_COOLDOWN_SECONDS=60s`). Run category-specific calls in waves no larger than the default breaker threshold and cap the complete Overpass phase with `DISCOVERY_INTERACTIVE_TIMEOUT_SECONDS` (default 12 seconds), allowing queued categories to be skipped once the circuit opens.
- **Consequences:** The original process-local coordinator established non-blocking staged prefetch
  but did not provide cross-worker ownership. ADR-020 now keeps all eligible persisted rows
  displayable and gives refresh ownership to a durable per-versioned-category lease; external
  provider failures cannot remove persisted recommendation rows. Always-on external delivery
  remains `[PARTIAL]`.
- **Evidence:** `backend/app/services/city_place_prefetch_service.py`, `backend/app/services/provider_circuit_breaker.py`,
  `backend/app/services/geoapify_places_provider.py`, `backend/tests/test_live_discovery_reliability.py`,
  `backend/tests/test_openstreetmap_places_service.py`, `backend/tests/test_live_discovery_resilience.py`,
  `docs/live_discovery_reliability.md`.

## ADR-014 — Core Trip Flow Hardening (Logical Day Invariant, Destination-Scoped Manual Search, Frame-1 Progressive Map)

- **Status:** Accepted and `[IMPLEMENTED]`.
- **Date:** 2026-09-05.
- **Context:** Real manual testing revealed three core trip flow defects: (1) Days with 0 stops disappeared in multi-day trips
  (e.g. Day 2 missing from a 3-day trip); (2) Manual place search was a placeholder stub; (3) Interactive map took seconds
  to open behind a full-screen blocking spinner while recalculating routes.
- **Decision:**
  1. **Logical Day Invariant**: Canonical logical day sequence is $\{1 \dots N\}$ derived from trip dates. `RouteOptimizationRead`
     returns explicit `total_days=trip.days`. Models normalize sparse schedules to empty lists (`[]`), rendering clear empty-day
     cards in the itinerary and non-empty day selections in map filters.
  2. **Manual Place Search**: Implement 350ms debounced destination-scoped search (`GET /cities/{city_id}/places/search`) querying
     local places and concurrent Geoapify Autocomplete within 50km destination radius, resolving candidates through `CanonicalPlaceService`
     (`POST /cities/{city_id}/places/resolve`), preventing duplicates, and marking places route-eligible.
  3. **Progressive Map Performance**: Pre-pass known trip state (`initialStartLocation`, `initialSavedPlaces`, `initialOptimizedRoute`,
     `initialRouteGeometry`, `initialDurationDays`) to `TripMapScreen`. Render base map and markers immediately on Frame 1 ($12-25\text{ ms}$).
     Fetch route geometry asynchronously in background with a non-blocking indicator, and reuse pre-calculated route state (0 network calls on open).
- **Consequences:** Trips of any duration ($1, 2, 3, 5, 7$ days) preserve full day integrity. Map opens instantly. Users can manually
  search and add attractions with guaranteed route participation.
- **Evidence:** `backend/app/services/route_optimization_service.py`, `backend/app/routers/places.py`, `lib/models/optimized_route.dart`,
  `lib/screens/place_discovery/place_discovery_screen.dart`, `lib/screens/trip_map/trip_map_screen.dart`,
  `backend/tests/test_core_trip_flow_hardening.py`, `test/core_trip_flow_hardening_test.dart`, `docs/core_trip_flow_hardening.md`.

## ADR-015 — TripDay-aware, time-feasible partial itinerary generation

- **Status:** `[IMPLEMENTED]` (planner regressions pass; unrelated repository failures documented in the implementation report).
- **Date:** 2026-09-07.
- **Decision:** Extend the existing VRPTW solver and matrix/depot architecture. Each usable
  non-REST TripDay maps to a route with its own time window and original output day number.
  Native vehicle-variable domains enforce day locks. Disjoint route time bands preserve exact
  weekday interval unions and visit completion before closing without duplicating selections.
  UNKNOWN hours remain schedulable and explicitly unverified. Preserve existing duration and
  priority models, strengthen lock retention, remove hard priority ordering and return structured
  unscheduled results rather than failing overpacked trips. Balance softly against individual
  time capacities, with no place-count quotas or automatic recommendations.
- **Consequences:** Optimization and full-trip preview load the same persisted constraints.
  Additive response/Flutter models carry unscheduled reasons; scheduled rows alone persist.
  Existing return-depot assumption (zero return leg), five-second search budget, and matrix
  caching are retained. Selection cap rises from 24 to 50. No schema migration or provider call
  is introduced for opening hours. Exact global optimality and durable result snapshots remain
  outside this phase.
- **Evidence:** `backend/tests/test_day_aware_planner.py`, route optimization integration tests,
  `test/day_aware_planner_test.dart`, [implementation report](PLANNER_IMPLEMENTATION.md), and
  [official OR-Tools routing API reference](https://or-tools.github.io/docs/python/classortools_1_1constraint__solver_1_1pywrapcp_1_1RoutingModel.html),
  verified 2026-09-07 against local OR-Tools 9.15.6755. Vehicle-domain removal avoids the
  installed Windows SetAllowedVehiclesForIndex Python span-binding error.
# ADR-016 — Core trip flow reliability and persisted map reads

- **Status:** Accepted and `[IMPLEMENTED]` in repository tests.
- **Date:** 2026-09-07.
- **Context:** Cross-layer verification found that deep map loading could regenerate an itinerary, map
  mutations did not update the parent itinerary, TripDay dates and REST exclusions were missing from the
  POI sheet, and UI status actions did not match backend move rules.
- **Decision:** Treat explicit optimization as a planning action. Map entry reads the persisted itinerary,
  POI presentation consumes existing in-memory state, TripDay data determines weekday hours and move

- **Status:** Accepted and `[IMPLEMENTED]`.
- **Date:** 2026-09-05.
- **Context:** Real manual testing revealed three core trip flow defects: (1) Days with 0 stops disappeared in multi-day trips
  (e.g. Day 2 missing from a 3-day trip); (2) Manual place search was a placeholder stub; (3) Interactive map took seconds
  to open behind a full-screen blocking spinner while recalculating routes.
- **Decision:**
  1. **Logical Day Invariant**: Canonical logical day sequence is $\{1 \dots N\}$ derived from trip dates. `RouteOptimizationRead`
     returns explicit `total_days=trip.days`. Models normalize sparse schedules to empty lists (`[]`), rendering clear empty-day
     cards in the itinerary and non-empty day selections in map filters.
  2. **Manual Place Search**: Implement 350ms debounced destination-scoped search (`GET /cities/{city_id}/places/search`) querying
     local places and concurrent Geoapify Autocomplete within 50km destination radius, resolving candidates through `CanonicalPlaceService`
     (`POST /cities/{city_id}/places/resolve`), preventing duplicates, and marking places route-eligible.
  3. **Progressive Map Performance**: Pre-pass known trip state (`initialStartLocation`, `initialSavedPlaces`, `initialOptimizedRoute`,
     `initialRouteGeometry`, `initialDurationDays`) to `TripMapScreen`. Render base map and markers immediately on Frame 1 ($12-25\text{ ms}$).
     Fetch route geometry asynchronously in background with a non-blocking indicator, and reuse pre-calculated route state (0 network calls on open).
- **Consequences:** Trips of any duration ($1, 2, 3, 5, 7$ days) preserve full day integrity. Map opens instantly. Users can manually
  search and add attractions with guaranteed route participation.
- **Evidence:** `backend/app/services/route_optimization_service.py`, `backend/app/routers/places.py`, `lib/models/optimized_route.dart`,
  `lib/screens/place_discovery/place_discovery_screen.dart`, `lib/screens/trip_map/trip_map_screen.dart`,
  `backend/tests/test_core_trip_flow_hardening.py`, `test/core_trip_flow_hardening_test.dart`, `docs/core_trip_flow_hardening.md`.

## ADR-015 — TripDay-aware, time-feasible partial itinerary generation

- **Status:** `[IMPLEMENTED]` (planner regressions pass; unrelated repository failures documented in the implementation report).
- **Date:** 2026-09-07.
- **Decision:** Extend the existing VRPTW solver and matrix/depot architecture. Each usable
  non-REST TripDay maps to a route with its own time window and original output day number.
  Native vehicle-variable domains enforce day locks. Disjoint route time bands preserve exact
  weekday interval unions and visit completion before closing without duplicating selections.
  UNKNOWN hours remain schedulable and explicitly unverified. Preserve existing duration and
  priority models, strengthen lock retention, remove hard priority ordering and return structured
  unscheduled results rather than failing overpacked trips. Balance softly against individual
  time capacities, with no place-count quotas or automatic recommendations.
- **Consequences:** Optimization and full-trip preview load the same persisted constraints.
  Additive response/Flutter models carry unscheduled reasons; scheduled rows alone persist.
  Existing return-depot assumption (zero return leg), five-second search budget, and matrix
  caching are retained. Selection cap rises from 24 to 50. No schema migration or provider call
  is introduced for opening hours. Exact global optimality and durable result snapshots remain
  outside this phase.
- **Evidence:** `backend/tests/test_day_aware_planner.py`, route optimization integration tests,
  `test/day_aware_planner_test.dart`, [implementation report](PLANNER_IMPLEMENTATION.md), and
  [official OR-Tools routing API reference](https://or-tools.github.io/docs/python/classortools_1_1constraint__solver_1_1pywrapcp_1_1RoutingModel.html),
  verified 2026-09-07 against local OR-Tools 9.15.6755. Vehicle-domain removal avoids the
  installed Windows SetAllowedVehiclesForIndex Python span-binding error.
# ADR-016 — Core trip flow reliability and persisted map reads

- **Status:** Accepted and `[IMPLEMENTED]` in repository tests.
- **Date:** 2026-09-07.
- **Context:** Cross-layer verification found that deep map loading could regenerate an itinerary, map
  mutations did not update the parent itinerary, TripDay dates and REST exclusions were missing from the
  POI sheet, and UI status actions did not match backend move rules.
- **Decision:** Treat explicit optimization as a planning action. Map entry reads the persisted itinerary,
  POI presentation consumes existing in-memory state, TripDay data determines weekday hours and move
  targets, and map mutations publish the backend response to the parent screen. Enforce COMPLETED and
  SKIPPED as terminal statuses while permitting MISSED to become SKIPPED or move through partial replanning.
- **Consequences:** Viewing a map no longer mutates the itinerary or refreshes its matrix. UI and API
  lifecycle rules agree, REST targets are removed before interaction, and parent/map state converges on the
  same server response. Route geometry may still use its configured provider when geometry is absent.
- **Evidence:** `backend/tests/test_trip_flow_e2e.py`, `backend/tests/test_partial_replanning.py`,
  `test/trip_map_test.dart`, `test/poi_bottom_sheet_test.dart`, and
  [`CORE_TRIP_FLOW_RELIABILITY.md`](CORE_TRIP_FLOW_RELIABILITY.md).

## ADR-017 — Role-based admin authentication, centralized POI moderation, and web dashboard

- **Status:** Accepted and `[IMPLEMENTED]` in repository.
- **Date:** 2026-09-14.
- **Context:** Administrative oversight and data quality moderation were unauthenticated or mocked. Poor quality POIs (restricted campuses, student messes, duplicates) required hardcoded conditionals in business logic. External provider health had zero administrative visibility.
- **Decision:**
  1. Add `User` model with `UserRole` enum (`USER`, `ADMIN`), salted `bcrypt` password hashing, and signed JWT access tokens (`POST /api/auth/login`, `GET /api/auth/me`).
  2. Implement backend authorization dependency `require_admin` verifying `current_user.role == UserRole.ADMIN.value`.
  3. Provide an idempotent admin bootstrapping script (`app.scripts.create_admin`) allowing initial creation of `admin@yatracanvas.com` via CLI or environment variables without committing plaintext passwords.
  4. Implement `/api/admin/*` endpoints for operational metrics, user status management (with self-deactivation guard), destination curation, POI moderation, read-only trip inspection, traveler place report triage, and provider diagnostics with secret redaction.
  5. Centralize POI moderation on `Place.moderation_status` (`ACTIVE`, `HIDDEN`, `RESTRICTED`, `DUPLICATE`, `INVALID`) and filter queries uniformly in candidate discovery, recommendation scoring, and manual search.
  6. Serve a responsive, information-dense administrative web dashboard directly via FastAPI at `/admin` (HTML5, Vanilla CSS, reactive Vanilla JS) preserving the traveler Flutter application intact.
- **Consequences:**
  - Standard traveler flows and tests remain 100% backward-compatible (all 217 Flutter tests and 382 backend tests pass).
  - Admin access is strictly role-governed on the backend; spoofing emails or client headers is impossible.
  - Moderated places are completely suppressed from traveler discovery and recommendations without ad-hoc code filtering.
- **Evidence:** `backend/tests/test_admin_api.py`, `backend/sql/add_admin_auth_and_moderation.sql`, `backend/app/static/admin/`, and [`ADMIN_ARCHITECTURE.md`](ADMIN_ARCHITECTURE.md).

## ADR-018 — Place images are optional cached enrichment, never flow-critical data

- **Status:** Accepted and `[IMPLEMENTED]` in repository; production migration application and
  multi-process job delivery remain `[PARTIAL]`.
- **Date:** 2026-09-18.
- **Context:** Place cards and map sheets need useful imagery without coupling trip creation,
  recommendation, routing, or itinerary reads to volatile third-party latency. Geoapify payloads
  may already contain Wikimedia identifiers; notable places can use Wikimedia metadata; current
  venue photos may be available from Foursquare. Wrong-branch photos and missing attribution are
  worse than an honest neutral placeholder.
- **Decision:** Define one optional `image` response object and one normalized category vocabulary.
  Batch-read a one-row-per-place persistent cache on API paths and schedule provider work outside
  the response. Resolve category-aware chains with bounded concurrency and a shared batch client.
  Reuse Geoapify payload metadata before Place Details, prefer direct Wikimedia identifiers before
  conservative contextual matching, and enable the Foursquare Places API only when
  `FOURSQUARE_API_KEY` is present and the candidate passes name/distance/category/locality checks.
  Store positive, not-found, and failed outcomes with different TTLs under the canonical place ID.
  Search with exact place/city/state/country context, validate returned image media before storing
  it, and invalidate an older row when new image-capable provider provenance arrives. Flutter
  always reserves the image region, tracks explicit image states, precaches only valid HTTP(S)
  URLs with error handling, and falls back to a neutral gradient/category icon rather than an
  unrelated photograph.
- **Consequences:** This narrows ADR-002 only for optional photo enrichment: FSQ OS Places remains
  the batch POI source, while the proprietary API is not required and cannot create/rank places.
  It also expands ADR-003 only for image metadata/details after existing payload reuse; Geoapify is
  still not a routing/map/weather provider. No provider key is shipped to Flutter. Image outages
  are visually graceful and do not fail core flows. A production deployment must review provider
  terms/quotas and apply `add_place_image_cache.sql` through its controlled migration process.
- **Evidence:** `backend/app/services/place_image_service.py`, the three image provider adapters,
  `backend/tests/test_*_image_provider.py`, `backend/tests/test_place_image_cache.py`,
  `lib/widgets/place_image.dart`, and `test/place_image_test.dart`; official Geoapify Place Details,
  Wikimedia Action API imageinfo/pageimages, and Foursquare authentication/search/photos docs,
  verified 2026-09-18 and linked in `API_AND_DATA_SOURCES.md`.

## ADR-019 — Feasible-day balancing and fetch-driven place/itinerary skeletons

- **Status:** Accepted and `[IMPLEMENTED]` in repository tests.
- **Date:** 2026-09-19.
- **Context:** The VRPTW objective combined travel minimization with a fixed vehicle activation
  cost but had no visit-count balancing term. It could therefore pack feasible saved POIs into
  fewer day vehicles, making an active `FULL_DAY` look like an implicit rest day. Place and route
  fetches also used generic progress treatments that did not resemble their final layouts.
- **Decision:** Remove the route activation cost; retain `VisitCount` as a secondary signal; and
  balance a `DayLoad` dimension containing service plus travel minutes normalized by usable day
  duration. After the initial solve, a bounded repair pass first considers unscheduled feasible POIs,
  then movable POIs from overloaded nearby days. Proposed moves are temporary assignment locks in a
  fresh full constraint solve and are accepted only when scheduled count is preserved and utilization
  improves. Keep opening hours, day windows, visit durations, explicit assignments, and locks as hard
  constraints; never invent or duplicate POIs. Preserve the existing `TripDay` model: only
  `day_type=REST` is a rest day, while an empty active day is presented as light/flexible time. Add
  debug-only per-day capacity/load/empty-reason records. Flutter renders
  recommendation-card and itinerary-day skeletons only while their actual Futures are pending,
  uses one reduced-motion-aware pulse per composition, and resolves remote photos independently
  behind a stable image-region placeholder and bundled WebP fallback.
- **Consequences:** Feasible 5/10/15/20-place five-day inputs populate active days with reasonable
  capacity-aware loads; two places across five days remain two unique visits with the other days
  truthfully flexible. Route quality may legitimately produce unequal counts, and hard constraints
  may still require empty days. No schema, provider, Discover Places, Home, or Explore architecture
  change is introduced.
- **Evidence:** `backend/app/services/vrptw_solver_service.py`,
  `backend/tests/test_day_aware_planner.py`,
  `lib/screens/place_discovery/place_discovery_screen.dart`,
  `lib/widgets/place_image.dart`, `lib/widgets/yc_skeleton.dart`,
  `test/place_discovery_test.dart`, and `test/place_image_test.dart`.

## Bundled city-data loop — 2026-10-04

### ADR-025 — Immutable bundled SQLite city packs and reviewed field repair

- **Status:** Accepted from the user's implementation request; `[IMPLEMENTED]` repository workflow,
  `[PARTIAL]` physical-device acceptance.
- **Date:** 2026-10-04.
- **Decision:** DataFactory owns canonical immutable releases; City Lab owns human overlays and
  checksummed base-bound patches; YatraCanvas owns read-only runtime SQLite projections and separate
  enrichment/trip databases. Prepared cities are usable without internet; other cities retain APIs.
- **Consequences:** Field-level repair checks stale base values before a new release, preserves
  audit provenance, and never applies production migrations. Test-only photos remain opt-in and
  outside strict licensed-media readiness. The local bounded scheduler uses verified weekly hours
  as hard windows, unverified hours as preferences and unknown hours as usable uncertainty.
- **Limits:** Coordinate travel estimates are not road routing/OR-Tools parity; offline tiles and
  weather are unavailable. See [offline architecture](OFFLINE_CITY_PACK_ARCHITECTURE.md).

### ADR-026 — Starting location leads trip setup

- **Status:** Accepted from the user's 2026-10-04 correction; `[IMPLEMENTED]` in the app and tests.
- **Decision:** Require a confirmed geographic origin, not a transport mode or a separate station.
  Use bundled places, device GPS, a point tapped on the coordinate view, manually entered
  coordinates, or an explicitly selected city centre from destination metadata. Travel method
  stays optional and never changes or clears that origin.
- **Rationale:** The offline adapter omitted fields required by the location model. The UI also
  appended transport terms to queries and blocked independent starts on a required arrival field.
- **Compatibility:** Reuse the existing start-location schema and populate required legacy arrival
  fields with the chosen origin. Keep provider identity only for real provider/pack selections.
- **Limits:** Pack coverage is incomplete. Offline landmarks do not include street-map imagery.
  See [evidence and testing](OFFLINE_START_LOCATION_FIX.md).

`[IMPLEMENTED]` Android SQLite compatibility: when FTS5 is unavailable, local searches fall back
to parameterized matching over ordinary name, normalized-name and alias columns. Category/hotel
filters, limits and ordering still apply. This path was reproduced on the Android emulator; desktop
SQLite alone did not expose the missing module. The immutable pack does not need replacement.

### ADR-027 — Visible, explicitly approximate offline routes

- **Status:** `[IMPLEMENTED]`, accepted 2026-10-04.
- **Decision:** Derive a day-specific coordinate overview from the persisted itinerary, connecting
  the chosen origin and ordered non-skipped stops. Label it as an offline overview and reserve a
  separate explanatory panel so map controls remain usable with large text. Offer an explicit
  planning action when saved places have no itinerary; keep map reads free of optimization writes.
- **Search/data:** Optional methods filter unconfirmed prepared-city suggestions. Hotel browsing
  starts immediately. Add missing source-reviewed locations through new immutable canonical releases,
  rather than hard-coding fictional coordinates into the client. Jaipur Junction uses Wikidata CC0
  evidence, verified 2026-10-04; the old release is preserved.
- **Media:** For canonical pack IDs without exact-place photos, show an identifiable, non-photographic
  placeholder. Existing verified/bundled photos and their attribution still take priority.
- **Limits:** `[PARTIAL]` No offline street tiles, road graph, turn-by-turn directions, weather feed,
  or OR-Tools parity. Coordinate lines must not be presented as road geometry.

### ADR-028 — Integrated local JWT authentication and operational admin

- **Status:** Accepted, `[IMPLEMENTED]` authentication/role/ownership and admin APIs;
  `[PARTIAL]` City Lab adapters and production identity lifecycle. Date 2026-10-07.
- **Decision:** Extend existing bcrypt/JWT accounts and Flutter ChangeNotifier/Navigator.
  One central gate constructs the correct experience directly and resets history on identity
  transitions. Native secure storage persists token/profile, web sessions remain memory only.
  Unknown roles fail closed; admins require an online role check after restart. This is an
  incremental implementation under ADR-001; Supabase Auth remains the production direction.
- **Ownership:** Verified travellers own online trip resources. The legacy default UUID is
  restored for default token-free guest planning by the 2026-10-12 correction below. Legacy data is preserved, never
  reassigned automatically. Native offline trip files are separated by account identity.
- **Admin data:** Read immutable DataFactory releases, reuse its existing functions and
  consume version matched City Lab score/gate exports. Human reviews are backend overlays
  with evidence and audited transitions. Export the existing base bound patch contract;
  canonical apply/image import remain in existing tooling. Remote publishing/auto merge
  are not inferred capabilities. No installed app JSON is a canonical write target.
- **Security:** Server live role/activity checks guard all privileged endpoints. Demo admin
  remains ephemeral and explicitly opt in, forbidden in staging/production. Startup metadata
  creation is limited to explicit development/test. Reviewed additive schema scripts include
  archival rollback and are not applied to production during repository work.
- **Evidence:** `backend/tests/test_integrated_auth_admin.py`,
  `backend/tests/test_admin_datafactory_integration.py`, `test/auth_controller_test.dart`,
  `test/auth_gate_test.dart`, `test/admin_panel_test.dart`, and
  [delivery report](AUTH_ADMIN_IMPLEMENTATION.md).

## ADR-029 — Admin evaluation evidence and operational scope

- **Status:** Accepted, `[IMPLEMENTED]` in code and regression tests. Date 2026-10-12.
- **Decision:** Reuse registered bcrypt/JWT accounts and existing bootstrap tooling. Retain
  the fixed local showcase identity at the user's explicit 2026-10-12 request. It requires
  ENABLE_DEV_ADMIN and development/test, never shadows registered accounts and is blocked
  in staging/production. Load operational/canonical
  summaries independently and identify the source, freshness and incomplete inventories.
  Reject stale report/moderation decisions and responses belonging to a previous identity.
- **Evidence:** Reuse the actual CityPack Lab schema 1 export and its score/gate vocabulary;
  validate identity, version, finite scores and review/check consistency. No new quality
  algorithm is introduced. `[PARTIAL]` The export does not contain a canonical content
  fingerprint, so its reported READY is an evaluation, not certification of configured bytes.
  No release file or publication gate is modified to compensate for that missing contract.
- **Consequences:** Local showcases may use the explicit demo; deployed admin uses registered accounts. Optional adapter
  failures do not hide backend operations. Canonical ownership, reviewed overlays, immutable
  releases and explicit publication remain unchanged. See [delivery report](ADMIN_IMPLEMENTATION_REPORT.md).

### ADR-030 — Explicit offline admin credential workspace

- **Status:** `[IMPLEMENTED]` in Flutter and regression tests, accepted from the user's
  explicit offline credential login correction on 2026-10-13.
- **Decision:** Validate the public local showcase credential only in explicit Offline
  admin mode. Store a versioned device mode marker, with no password, JWT or server role.
  Read installed packs through the existing read only repository. Keep online login,
  live role checks and privileged APIs unchanged, with no automatic local fallback.
- **Evidence:** `lib/services/offline_admin_access.dart`, `AuthController`, `AuthGate`,
  `OfflineAdminScreen` and `test/offline_admin_login_test.dart`. Targeted authentication,
  admin and offline pack checks pass. Physical verification is recorded separately in
  the [delivery spec](specs/0002-offline-admin-login.md).
- **Limits:** `[PARTIAL]` The device workspace does not supply server user management,
  moderation, provider status, canonical corrections or publication. This local demo
  unlock is not a production identity. No backend migration or provider is introduced.

### Guest mode correction accepted 2026-10-12

`[IMPLEMENTED]` The user's latest correction supersedes compulsory traveller sign-in.
Preserve the existing four-screen onboarding; completion and Skip open guest Home and clear
onboarding history. Account entry is optional. The original server-owned guest UUID handles
token-free traveller requests without a flag, preserving legacy guest trips. Existing account
ownership checks and live admin role/activity checks remain intact; invalid supplied tokens
are rejected rather than downgraded. Guest online storage shares the existing guest namespace.
Native guest SQLite records remain device local; session presentation history is not durable.
Further authentication development is postponed. This correction adds no schema, pipeline,
provider or deployment change. Admin presentation changes use local tokens and existing APIs.

### Account development resumed, 2026-11-14

`[IMPLEMENTED]` The user's new account/profile request resumes the bounded local JWT
slice under ADR-028. Optional guest planning remains available. Profile editing uses
the existing registered `users.name` field through authenticated `PATCH /api/auth/me`.
Only the caller's name is writable; role, email, password and account identity cannot
be changed through that endpoint. The ephemeral showcase principal stays read only.
The dedicated online admin form checks the returned role before saving a session;
server live role/activity checks remain authoritative. No identity provider, table,
migration, environment variable or production deployment is introduced.
`[PARTIAL]` Production identity lifecycle remains separate. Synced preferences follow below.

### Account library accepted direction, 2026-11-15

`[IMPLEMENTED]` Release review requires explicit RLS and revoked Supabase API-role
privileges for these private tables, including fresh metadata creation. FastAPI's
local JWT accounts remain the ownership boundary; no `auth.uid()` policy is invented.
The user's later instruction to push and apply the changes authorizes the separate
deployment task, including its backed-up additive migration. This does not change the
rule against applying production migrations during ordinary repository development.

`[IMPLEMENTED]` The user's approval of My Trips and durable preferences extends the
current local JWT architecture. Keep existing canonical Trip IDs; store owner scoped
library state and private native prepared city snapshots in additive account tables.
Pack string identities must not be converted into canonical provider records. Preserve
guest/device namespaces without implicit account adoption. Expected revisions reject
competing writes; dirty local records survive failed upload. Offer explicit preservation
of a device copy or replacement from the account. Trash is recoverable metadata, never
physical row deletion. Copy identities are retry safe and clear route/execution state.
Favourites retain existing destination names. Account preference writes require connection;
native guest values persist separately. This introduces no provider or environment variable.
`[IMPLEMENTED]` The separately authorized migration and hosted release are recorded in
[release verification](RELEASE_2026-11-15.md).
`[PARTIAL]` Physical multi device checks remain open.
See [spec](specs/0003-account-library.md) and [evidence](ACCOUNT_LIBRARY_IMPLEMENTATION.md).

## Phase 8 runtime decisions

- `[IMPLEMENTED]` Preserve local canonical place IDs and trip ownership. Store online payloads
  and provider aliases outside immutable CityPacks. Prefer a conservative unambiguous merge
  using exact name or alias, category and proximity when provider IDs are unavailable.
- `[IMPLEMENTED]` Use the current Flutter Map renderer for a compact region of vector street
  linework from raw OSM data. Package hashes and existing attribution make the download path
  independent of public tile requests. Preserve the existing coordinate overview behind these
  data sources.
- `[IMPLEMENTED]` Keep the four tab navigation layout. Use separate Assistant entry points and
  the existing local planner transaction to validate and apply reviewed suggestions.
- `[PARTIAL]` Use configured server routing and a device cache for roads. A local routing
  graph requires routable topology, access and turn constraints beyond the current linework.

## Original YatraCanvas UI and UX, 2026-11-26

`[IMPLEMENTED]` The original Flutter design is the accepted product baseline. The
Stageshow redesign was evaluated in a separate Android build named YatraCanvas Studio.
The user chose the original layout, visual style, and interaction patterns after that
comparison.

Keep the approved floating glass navigation, including its existing tab order and
Create Trip action. Extend the original UI when adding features such as the Assistant,
offline data and trip maps. Keep the Studio source and APK in the experiment workspace.

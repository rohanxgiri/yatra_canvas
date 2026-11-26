# YatraCanvas roadmap

## Offline intelligence phase seven, 2026-11-24

[IMPLEMENTED] Contextual copilot answers, deterministic mixed interest ranking,
and confirmed local replan previews. Updated curator queues carry additional
government sources for identity review. [PARTIAL] Physical Android acceptance
and approved destination data remain open. [PLANNED] Validate preview clarity
on phones, gather road timing evidence, and certify a candidate from signed
curator decisions. [Phase 7 results](OFFLINE_INTELLIGENCE_PHASE_SEVEN.md)

## Offline intelligence phase six, 2026-11-22

[IMPLEMENTED] A signed Android test APK, scoped device diagnostics, CityPack
restart and recovery coverage, contextual assistant improvements, planner fixes,
and curator queues with official inventory cross-checks. [PARTIAL] Device
acceptance, signed real-world data approval and rights clearance remain open.
[PLANNED] Validate the Android test APK on physical hardware and certify a
candidate from signed decisions before expanding the training corpus.
[Phase 6 results](OFFLINE_INTELLIGENCE_PHASE_SIX.md)

## Offline intelligence phase five, 2026-11-22

[IMPLEMENTED] Replay-based preflight, signed isolated release candidates,
archived-prose rights review, corroborated source identity, and a verified
Android test APK. [PARTIAL] Real approval, certified publication and a first
eligible corpus require curator decisions. [PLANNED] Complete phone acceptance
and obtain broad held-out evidence before testing an Android student runtime.
[Phase 5 results](OFFLINE_INTELLIGENCE_PHASE_FIVE.md)

## Offline intelligence phase four, 2026-11-22

[IMPLEMENTED] Bounded evidence collection, historical listing recovery, saved
batch review sessions, rotating corpus audits and expanded offline answers.
[PARTIAL] Real data review awaits curator decisions and review of share-alike
attribution obligations. [PLANNED] Build a diverse approved corpus and make
training and Android runtime decisions against held-out evidence.
[Phase 4 results](OFFLINE_INTELLIGENCE_PHASE_FOUR.md)

## Offline intelligence phase three, 2026-11-22

[IMPLEMENTED] Per-field eligibility reporting, revision-bound Wikidata replay,
provenance-only review, and additional deterministic pack questions. [PARTIAL]
Four existing descriptions have exact current source matches awaiting curator
review across the three audited cities. [PLANNED] Curate sufficiently diverse
approved records, evaluate real held-out cities, and test an optional native
Android runtime. [Phase 3 results](OFFLINE_INTELLIGENCE_PHASE_THREE.md)

## Offline intelligence phase two, 2026-11-22

[IMPLEMENTED] Batch checkpoints, multi-field review, approved excerpt projection,
and additional deterministic assistant answers. [PARTIAL] Structured student
evaluation and model artifact verification have fixture evidence. [PLANNED] Approve
licensed records across real city splits, benchmark an instruction-tuned student
and its quantizations, and validate a native runtime on Android.
[Measurements and next milestone](OFFLINE_INTELLIGENCE_PHASE_TWO.md)

## Offline travel intelligence, 2026-11-22

[IMPLEMENTED] The first slice covers evidence-bound description drafts, curator review,
immutable pack export, and an opt-in deterministic assistant in native Discover.
[PARTIAL] Student dataset and evaluation tools exist. Training and Android inference have
no acceptance evidence. [PLANNED] Extend field coverage, curate approved multi-city training
records, and validate optional model packaging on supported devices. See
[delivery and verification](OFFLINE_TRAVEL_INTELLIGENCE.md).

Last reviewed: 2026-10-15

## Account library slice, 2026-11-15

`[IMPLEMENTED]` The authorized release applied the additive account migration with a
private backup and PostgreSQL permission/concurrency checks. Publication and hosted
acceptance are recorded in [release verification](RELEASE_2026-11-15.md); historical
unapplied migration notes below describe the preceding repository-only stage.

`[IMPLEMENTED]` Owner scoped My Trips, pagination, rename, archive, recoverable Trash,
retry safe duplication and durable favourites/pace/interests are in repository. Native
prepared city backups preserve selections/day windows/routes; revision conflicts retain
device data and offer explicit recovery. Guest data remains separate. See
[delivery evidence](ACCOUNT_LIBRARY_IMPLEMENTATION.md).
`[IMPLEMENTED]` Hosted migration, backend publication, API acceptance and a hosted Android
release build are recorded in the release verification above. Isolated PostgreSQL tests
covered migration permissions and concurrent copies.
`[PARTIAL]` Physical multi device acceptance remains open. This advances the account lifecycle
portion of Phase 2 and supersedes the older open server history/preferences notes below;
the whole phase remains partial. `[PLANNED]` Managed identity, email reset, sharing,
notification delivery, permanent deletion and a versioned migration runner remain separate.

## Hosted Android testing slice, 2026-10-14

`[IMPLEMENTED]` Hosted release API defaults, safe GET retry, reproducible regular APK build,
data-preserving ADB install and existing-screen local history restoration are delivered.
`[PARTIAL]` Galaxy S23 checks passed for hosted guest flows over Wi-Fi and mobile data and for
prepared Jaipur planning without internet. Direct use after physically unplugging USB, broader
device coverage, and current Render auth/admin parity remain open. See the measured results in
[Android deployment](ANDROID_PRODUCTION_DEPLOYMENT.md).
This slice adds no provider, migration, canonical data release or mandatory authentication.

## Discover Places data-loading reliability — September 2026

Status: `[IMPLEMENTED]` in repository, backend tests, configured PostgreSQL, and Flutter tests;
always-on job delivery and physical-device performance verification remain `[PARTIAL]`.
Recommendation responses no longer join background prefetch, partial and stale-usable rows render
immediately, and prefetch/Discover share durable per-category leases across workers. Flutter uses
versioned SQLite snapshots and 10-place cursor pages append progressively. Provider/image failures
remain non-blocking. The client now treats data completeness separately from refresh activity,
exits the full skeleton as soon as any cards exist, and uses bounded lifecycle-aware polling only
for empty queued/refreshing responses. Pixel 10 emulator verification covered skeleton-to-card
transition for a Jaipur trip; physical-device timing remains open. See
[the implementation report](DISCOVER_PIPELINE_IMPLEMENTATION_REPORT.md). `[IMPLEMENTED]` Request
correlation now preserves or generates a bounded `X-Request-ID`, reuses one Flutter trip-flow ID,
and follows refresh/provider/image work without logging authorization or provider secrets.
Repository code now also uses one coverage decision model, provider-neutral city identities, and a
failed-refresh cooldown. A 2026-09-27 configured-database run persisted Ziro plus four Geoapify
places and reused the same city ID on repeat. On 2026-09-27 a verified database-side recovery
snapshot was created and both reviewed parity migrations were permanently applied. Cached
recommendations now use two database queries, with measured warm HTTP responses of about 3.39
seconds for Jaipur and 1.71-1.76 seconds for Ziro from this remote-database host.

This roadmap is sequenced for reversible, testable changes. A phase is not complete until its
acceptance criteria pass in a local/test environment and the source-of-truth documents are
updated. It is not a release-date commitment.

## UI cohesion update — September 2026

Status: `[PARTIAL]`. Approved Home/Explore remain the visual reference. Shared
planning foundations, unified onboarding, responsive trip creation, discovery,
day planning, map/POI refinements, and session account screens are implemented.
Saved/Profile navigation integration is implemented; broader physical-device acceptance
testing remains open. `[IMPLEMENTED]` Local JWT authentication, role routing, and device local
trip history restoration now exist. Server backed account history and notification delivery
remain separate work. See [screen audit and evidence](UI_REDESIGN.md).

## Phase 1 — Source of truth and configuration alignment

Status: `[IMPLEMENTED]` (reconciled, verified, and passing documentation consistency tests).

Scope: document repository reality, provider responsibilities, model/migration constraints, and
the exact existing environment contract. Label old UI documentation as historical and add a
lightweight consistency test.

Acceptance criteria:

- Root `AGENTS.md` points future agents to the dated source-of-truth documents.
- Root README describes actual capabilities without presenting partial features as complete.
- Every Pydantic environment alias and Flutter's `API_BASE_URL` appears in
  `backend/.env.example` where applicable and in `docs/ENVIRONMENT_VARIABLES.md`.
- Backend/Flutter tests, analysis, secret scan, link/path check, and `git diff --check` are run or
  explicitly reported unavailable.

## Phase 2 — Versioned migrations, identity, and complete trip lifecycle

`[IMPLEMENTED]` Admin usability delivery, 2026-11-15: action first dashboard,
unresolved report and failed job queues, wide review panes, named destination filters,
clearer account details and operator reasons reuse existing protected APIs. No migration,
provider or publication workflow is introduced. `[PLANNED]` Task assignment, saved views,
bulk actions, job retries and planner replay remain separate backend work.

### Integrated admin delivery, 2026-10-07

`[IMPLEMENTED]` Login/signup, honest password reset entry, role gate, native secure sessions,
guest-compatible online trips, account ownership checks and responsive admin navigation are available. Dashboard, users,
read only trips, quality/QA overlays, research review, pack validation/build adapters, health
and audit use backend data. Home and Explore visual files are preserved.

`[PARTIAL]` City Lab certification needs a matching desktop export; image import and canonical
application remain in their existing tooling. Remote publish, automatic merges, reset email,
Supabase identity, session revocation and a migration runner
remain explicit work. Do not mark the whole phase production ready from this delivery.
See [implementation report](AUTH_ADMIN_IMPLEMENTATION.md).

Status: `[PARTIAL]`. The current authenticated local JWT slices implement trip create/get/patch plus the
normal Flutter handoff into persistent saved-place list/add/update/reorder/delete operations.
The returned real `trip_id` is retained in memory and every saved-place mutation uses it.
`[IMPLEMENTED]` Local JWT signup/login, secure native session restoration, traveller ownership,
account separated offline trip persistence and device local history restoration are available.
`[IMPLEMENTED]` The subsequent account library slice supplies server trip listing/history
and recoverable Trash. `[PLANNED]` Supabase identity, permanent deletion and a versioned
migration runner remain separate.

`[IMPLEMENTED]` Priority correction, 2026-10-12: guest planning is the default after onboarding,
without tokens or `ALLOW_DEV_GUEST`. Admin authorization remains separate. Current delivery
focuses on admin UI usability, preserving Home, Explore, the backend planner and offline packs.
`[IMPLEMENTED]` The 2026-11-14 user request resumes a bounded account slice: guest
account entry repair, explicit online admin entry, persisted display name editing, and
profile UI improvements. It reuses local JWT accounts and adds no migration or provider.
`[IMPLEMENTED]` The subsequent account library slice adds synced travel preferences.
`[PLANNED]` Broader production identity lifecycle remains open.

Scope: adopt an ordered migration workflow; integrate Supabase Auth; add an application profile
only if product needs require it; create authenticated trip create/read/update flows; persist
dates, arrival point, purpose, and preferences. Do not enable direct Flutter database access
without tested RLS/grants.

Acceptance criteria:

- Fresh and upgraded test databases reach identical schemas through versioned migrations.
- Migrations include rollback/roll-forward notes and preserve nullable legacy Google IDs.
- FastAPI verifies Supabase JWTs and derives `user_id` rather than trusting request data.
- Trip ownership has positive/negative API tests; RLS is versioned and tested if tables are
  exposed through Supabase APIs.
- The normal Flutter create flow receives and retains a real trip ID and survives app restart.

## Phase 3 — Provider-neutral place ingestion foundation

Status: `[PARTIAL]` (`PlaceSource`, `PlaceCategory`, `PlaceImportReview`, and FSQ importer exist).

Scope: formalize ingestion-run tracking, source update/deletion behavior, canonical field
provenance/verification, and operator dry-run reports. Extend FSQ input only from the officially
documented OS schema; do not infer proprietary attributes.

Acceptance criteria:

- A bounded city extract can be imported idempotently with counts, provenance, licence ID, and
  unresolved flags retained.
- Add/update/close/merge or source-removal semantics are tested and documented.
- Ambiguous deduplication never overwrites canonical data and produces an auditable review task.
- Import-run status and failure recovery are visible without storing portal credentials in app
  configuration.

## Phase 4 — OSM/Overpass supplemental ingestion

Status: `[PARTIAL]`. A bounded, cached runtime Overpass slice now supplies normal POI
recommendations without a paid key. Extract-based ingestion, update/deletion lifecycle,
production hosting policy, and broader provenance review remain planned.

Scope: choose bounded regional extracts versus a compliant Overpass/self-hosted workflow,
normalize selected OSM tags through the same provenance boundary, and preserve ODbL attribution.
Do not use a public Overpass instance as an unbounded per-user runtime backend.

Acceptance criteria:

- A provider adapter/importer has fixtures, timeouts, rate limiting, retry/backoff, and a stable
  source/external-ID namespace.
- Host usage policy and commercial suitability are documented and approved.
- OSM attribution appears wherever OSM-derived data/maps are displayed.
- Cross-source matching routes ambiguity to review and has deletion/update semantics.

## Phase 5 — Wikimedia enrichment

Status: `[PARTIAL]`. Provider-neutral place images, POI-specific cache identity, contextual
provider queries, candidate URL validation, direct-identifier-first Wikimedia lookup, item
attribution/license storage, durable TTL cache, shared/durable 429 cooldown, bounded priority
batches, client precaching, explicit Flutter image states, licensed exact-place Jaipur city pack
fallbacks, semantically correct bundled category fallbacks, and neutral non-photographic failure
presentation are `[IMPLEMENTED]`. Descriptions,
revision-aware refresh, operator batch controls, and media-removal reconciliation remain
`[PLANNED]`.

Scope: enrich reviewed notable places with descriptions and images through a backend batch job.
Store revision/source identifiers and item-level creator/license/attribution, not merely an image
URL. Use a meaningful application User-Agent/contact.

Acceptance criteria:

- Enrichment cannot promote an unreviewed provider record to canonical without policy.
- Every displayed media item can render its required attribution and source link.
- Refresh/revision and removal behavior is tested; missing/ambiguous content is safely omitted.
- Requests follow current Wikimedia API etiquette and backoff guidance.

The implemented runtime/background image slice does not promote or merge canonical places and
does not block recommendation or itinerary APIs. Its process-local task dispatch remains
`[PARTIAL]`; a durable multi-process job queue is still future work.

## Phase 6 — Geoapify completion and Google Places exit readiness

Status: `[IMPLEMENTED]` (destination and arrival autocomplete use Geoapify; Geoapify Places fallback and destination-scoped manual search `GET /cities/{city_id}/places/search` are operational; dead Google Places discovery service `place_discovery_service.py` has been purged).

Scope: use the existing provider-neutral location boundary for city and arrival geocoding where
product tests prove parity. Build discovery from reviewed canonical ingestion rather than a new
Geoapify POI dependency. Backfill a non-Google canonical city identity strategy while preserving
legacy IDs.

Acceptance criteria:

- Destination and arrival flows work through application-owned schemas without a Google Places
  call and retain required Geoapify/OSM attribution.
- City resolution is idempotent without requiring `google_place_id`.
- Stored place coverage meets defined launch-city quality thresholds with review reports.
- Turning off Google Places in a test environment passes city/discovery tests and has a rollback
  flag/release plan.

## Phase 7 — openrouteservice and provider parity

Status: `[IMPLEMENTED]` for Google OR-Tools multi-day VRPTW itinerary optimization (`VrptwSolverService`) with opening hours, category visit durations, multi-day vehicle partitioning, midday lunch breaks, locked places, priority/must-visit rules, deterministic logical day sequences (`total_days=trip.days`), and road-route geometry integration (`RouteGeometryService`). Matrix provider migration for TSP route solving remains `[PARTIAL]`.

Scope: introduce a provider-neutral directions/matrix interface, select hosted versus self-hosted
openrouteservice, migrate cache semantics, and implement actual multi-day scheduling. Keep Google
Routes available until parity and fallback tests pass.

Acceptance criteria:

- Directions/matrix adapter fixtures cover partial elements, no-route, timeout, rate limit, and
  malformed responses without changing the public REST schema.
- Cache keys include provider/version/mode as needed; static versus volatile expiry is explicit.
- Optimizer respects trip days, locked/must-visit/priority rules, start point, opening hours, lunch breaks, and deterministic
  ordering in tests.
- A test deployment can disable Google Routes with complete cached/static fallback and explicit
  failure for missing legs.

## Phase 8 — Weather-aware trip assistance, realistic itinerary timing, smart re-planning, recommendation quality, and core trip flow hardening

Status: `[IMPLEMENTED]`. Weather-aware trip assistance is implemented with provider-neutral
`WeatherProvider` protocol, `OpenMeteoWeatherProvider` adapter, in-memory TTL caching, itinerary-aware
overlap evaluation, deterministic place environment classifier, non-persisted rearrange preview,
transactional schedule update, and Flutter `WeatherAdvisoryCard` with default continue path.
Realistic itinerary timing is implemented with `ItineraryTimingService`, centralized daily touring
windows (`09:00–19:00`), midday lunch breaks (`12:30–13:30`), category-based visit duration
heuristics, opening-hours awareness, must-visit preservation, and Flutter time-window and break cards.
Smart re-planning is implemented with `SmartReplanningService`, centralized invalidation rules,
selective `RouteMatrixCache` purging (`start_only` vs. `all`), non-persisted preview diffs,
and atomic apply transactions.
Place discovery and recommendation quality is implemented with `RecommendationService`,
canonical and spatial deduplication (`deduplicate_places`), general context-based traveller
suitability filtering (`is_traveller_suitable`) excluding institutional canteens and staff cafeterias,
and centralized trip purpose and interest weighting (`preference_model.py`) with primary purpose (2.5x)
dominance, secondary interest (1.0x) balancing, low-relevance cutoff filtering, explicit non-destructive
category filtering, soft diversity interleaving, and truthful natural-language recommendation reasons.
Core trip flow hardening is implemented with:
- Multi-day day-sequence invariant: `RouteOptimizationRead.total_days` guarantees all logical days ($1 \dots N$) exist in models, map day filters, and itinerary views. Capacity-normalized service/travel load, a secondary visit-count signal, and bounded constraint-preserving repair populate feasible non-REST days without overriding time windows or locks; genuinely empty active days render as light/flexible time, not user-selected REST.
- Fetch-driven loading UX: recommendation loading uses responsive card-shaped skeletons, route generation uses a day/stop-shaped skeleton, and remote place photos resolve independently inside stable image regions with neutral non-photographic failure placeholders. No artificial delay is used.
- Manual place search: 350ms debounced destination-scoped search (`GET /cities/{city_id}/places/search`) across Geoapify (50km radius) and local DB, canonical resolution (`POST /cities/{city_id}/places/resolve`) via `CanonicalPlaceService`, duplicate prevention, and route eligibility.
- Progressive interactive map rendering: pre-passes trip state to `TripMapScreen`, rendering base map and markers on Frame 1 ($12-25\text{ ms}$) without blocking on route recalculation, with non-blocking asynchronous route polyline loading.
Currency conversion has been removed from the active roadmap.

Scope: make a commercial-use/licensing decision for Open-Meteo before commercial deployment;
dated forecast caching and CC BY 4.0 attribution are documented. Time-aware itinerary scheduling
uses route matrix travel times and deterministic category visit heuristics with opening-hours awareness.
Re-planning engine calculates diffs without destructively modifying saved itineraries until user approval.
Recommendation engine filters internal institutional dining while preserving separate branches of the same chain,
and prioritizes user purpose and interests deterministically.

Acceptance criteria:

- Approved Open-Meteo deployment mode, terms, attribution, key/base URL, and cache policy are
  documented; commercial production requires a paid endpoint or self-hosted container.
- Forecast responses evaluate actual touring hours against outdoor places and degrade safely to
  `no_forecast_available` outside horizon or `weather_unavailable` without failing trips or maps.
- Daily itineraries calculate realistic arrival and departure timestamps with midday breaks and
  opening-hour checks without silently dropping must-visit places.
- Trip edits evaluate precise invalidation impact, reuse valid pairwise route matrix rows, show
  transparent change previews, and apply updates transactionally.
- Place discovery eliminates institutional dining, resolves node/way duplicates, preserves distinct
  chain branches, and provides explainable recommendation reasons without fabricating popularity.
- Logical day sequence ($1 \dots N$) is strictly preserved in optimizer, itinerary, and map navigation.
- No secrets are shipped to Flutter.

## Phase 9 — Authorized admin verification tools

`[IMPLEMENTED]` Explicit user correction, 2026-10-13: native Offline admin credential
login, restart restoration and installed dataset inspection work without the backend.
This bounded device workflow does not advance server moderation, publication, managed
identity or release certification. `[PARTIAL]` Those operations retain their existing
online and tooling dependencies. See [spec](specs/0002-offline-admin-login.md).

Status: `[PARTIAL]`. Role based local JWT authentication, the protected `/api/admin/*` suite,
destination management, POI moderation, read only trip inspection, report triage, provider
diagnostics, the integrated Flutter Admin Studio and the FastAPI served web dashboard are
`[IMPLEMENTED]`. Durable actor and before/after correction history exists in backend audit
events. `[PLANNED]` Merge/unmerge recovery and broader bulk moderation remain open.
`[PARTIAL]` City Lab content binding/certification import and the reproducible planner test
workspace still need integration. The 2026-10-12 slice adds scoped live Overview, online
place/report workflows, stale decision guards and explicit incomplete inventory evidence.

Scope: replace hard-coded admin data with authenticated, role-authorized APIs for import review,
dedupe, corrections, source-quality decisions, and audit history.

Acceptance criteria:

- Non-admin users cannot read or mutate review/admin resources.
- Every canonical correction records actor, timestamp, before/after values, reason, and evidence.
- Merge/unmerge and destructive actions have preview, confirmation, and recovery behavior.
- Admin dashboards use real paginated data and expose ingestion/source health without secrets.

## Phase 10 — Verified Google retirement and map-rendering decision

Status: `[PARTIAL]`. Interactive map progressive rendering using FlutterMap with OpenStreetMap tiles and
real road-route geometry `PolylineLayer` is `[IMPLEMENTED]`. Dead Google Places discovery code has been
purged. Full retirement of retained legacy Google Routes adapters remains `[PLANNED]`.

Scope: retire Google Places and Routes independently after their replacements pass acceptance.
Separately choose a Flutter map renderer, tile provider, attribution, key restrictions, and
offline/cache policy. The current repo has no Google Maps SDK to migrate.

Acceptance criteria:

- Usage telemetry and code search show no call to the API being disabled; test deployment works
  without its key and a rollback release exists.
- Legacy IDs remain nullable provenance through the agreed retention period; any later deletion
  has verified backup/backfill and reversible migration review.
- Google Cloud APIs are disabled only after external deployment owners confirm no other consumer.
- The chosen map implementation renders place/route data, handles permissions and failures, and
  displays all required tile/data attribution on supported platforms.

## Cross-cutting work

Every phase must add structured, privacy-safe logging and metrics appropriate to its new paths,
keep provider payloads behind application schemas, update provider/license/environment docs, and
avoid production migrations or paid API probes during repository development. CI/deployment,
backup objectives, and production observability remain `[UNKNOWN]` until their infrastructure is
placed in scope.

## Day-aware planner slice — 2026-09-07

`[IMPLEMENTED]` Verified actual TripDay routes, day locks, normalized
split opening hours, capacity- and visit-count-based soft balancing, partial results and Flutter model support.
This slice extends Phase 7/8 infrastructure only. No completed/missed/skipped states, missed-stop
movement, partial/live replanning, map bottom sheet, deep links, automatic hours enrichment,
recommendation changes or final day-planning UI are included. See
[implementation report](PLANNER_IMPLEMENTATION.md).
# Reliability milestone (2026-09-07)

- `[IMPLEMENTED]` Core trip-flow end-to-end hardening, provider-call audit, cache verification, map/itinerary
  state synchronization, terminal status enforcement, and realistic planner benchmarks.
- `[PARTIAL]` Apply the reviewed opening-hours and itinerary-status migrations through an environment-aware
  deployment process, then repeat PostgreSQL/RLS integration checks in staging.

## Bundled city-data loop — 2026-10-04

`[IMPLEMENTED]` Generic SQLite app export, safe one-command sync, prepared-city local
discovery/search/details, persistent local trips/TripDays/itineraries, immediate fallback media and
base-bound City Lab repair import are in repository. The Suraj Pol acceptance repair was applied
to `v4-citylab-offline-01`, leaving previous canonical releases intact.
`[PARTIAL]` Physical-phone airplane-mode and performance acceptance remain outstanding because no
Android device was connected. Local route distance is approximate; online OR-Tools/providers remain
available. This section supplements the product roadmap, not a replacement scope.
See [developer loop](CITY_DATA_DEV_LOOP.md) and [verification report](CITY_DATA_IMPLEMENTATION_REPORT.md).

### Offline starting point correction (2026-10-04)

- `[IMPLEMENTED]` Complete offline location-result contract, optional travel method, full-width
  starting options, hotel/GPS starts without a second arrival, and direct point selection.
- `[PARTIAL]` Physical-phone acceptance and offline street-map coverage remain separate follow-up
  work. The current landmark picker does not bundle street tiles.
- Evidence: [starting point verification](OFFLINE_START_LOCATION_FIX.md).

## Offline testing correction, 2026-10-04

`[IMPLEMENTED]` Jaipur setup browses lodging/stations/airports by selection and resolves the newly
bundled Jaipur Junction alias. Android ordinary-column search covers devices without FTS5. Local
planning now produces visible ordered route connections from a freely chosen origin, including an
explicit planning action when opening a map with only saved places. Pack places without a real photo
use labelled placeholders rather than repeating a category photograph.

`[PARTIAL]` Offline planning uses approximate coordinate travel estimates. Downloadable street maps,
road-following offline navigation, broader transport coverage and wider real-photo coverage remain
future data/engineering work. Latest changes have automated widget/SQLite evidence; final physical
phone acceptance and measured motion performance remain unverified. See [report](OFFLINE_ROUTE_SEARCH_FIX.md).

## Phase 8 acceptance

`[PARTIAL]` Hybrid Discover, device street maps and the Assistant are integrated. Release,
provider and physical device evidence are tracked in the
[Phase 8 audit and acceptance](OFFLINE_INTELLIGENCE_PHASE_EIGHT.md). Model training remains
deferred. Follow-up acceptance includes hosted road routing and physical device coverage.

## Product UI direction, 2026-11-26

`[IMPLEMENTED]` The original Flutter UI and interaction patterns remain the baseline
for upcoming product work. The Phase 8 controls extend that UI, including separate
Assistant entry points and Offline data. The protected floating glass navigation
continues to use the approved design. See [the decision](DECISIONS.md#original-yatracanvas-ui-and-ux-2026-11-26).

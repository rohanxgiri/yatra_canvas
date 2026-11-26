# YatraCanvas architecture

## Offline intelligence phase seven, 2026-11-24

[IMPLEMENTED] Discover passes its current selections and trip days to the
offline assistant alongside preferences and the itinerary. The assistant
queries the installed pack, ranks candidate visits and uses recorded
planner outcomes for explanations. Suggested changes carry an intent and
can open the existing replan confirmation flow. The local planner computes
that preview and rejects a reviewed plan that changed before confirmation.
[PARTIAL] Physical Android tests and authorization of new CityPack content
remain open. [Phase 7 verification](OFFLINE_INTELLIGENCE_PHASE_SEVEN.md)

## Offline intelligence phase six, 2026-11-22

[IMPLEMENTED] The CityPack repository validates and hashes installed SQLite files
with streaming reads. The deterministic assistant discards replies when its
context changes. The offline planner reserves midday travel windows, preserves
unaffected days during replanning and uses opening hours with verified status.
Android test builds can emit allowlisted startup, backend and pack events.
DataFactory and Lab carry official inventory cross-checks on blocked proposals.
[PARTIAL] Physical acceptance and verified road timings remain open.
[Phase 6 verification](OFFLINE_INTELLIGENCE_PHASE_SIX.md)

## Offline intelligence phase five, 2026-11-22

[IMPLEMENTED] Phase 5 inspects pending drafts by replaying source receipts.
Lab displays readiness separately from the curator decision. The local
activation tool verifies the signed statement against an operator-managed
OpenSSH allowlist and stages the approved repair in an isolated release root.
The application continues to use installed CityPacks and deterministic answers.
[Phase 5 activation and Android results](OFFLINE_INTELLIGENCE_PHASE_FIVE.md)

## Offline intelligence phase four, 2026-11-22

[IMPLEMENTED] DataFactory binds evidence collection jobs to canonical releases,
replays cached snapshots, and separates source support, review, training, and
publication decisions. CityPack Lab can restore saved decisions for the exact
batch and release. The deterministic assistant reads approved architecture and
interest fields through the existing checksummed sidecar.
[Phase 4 workflow and measurements](OFFLINE_INTELLIGENCE_PHASE_FOUR.md)

## Offline intelligence phase three, 2026-11-22

[IMPLEMENTED] DataFactory explains eligibility at canonical release, place, and
field levels. An opt-in capture command supplies revision-bound Wikidata
evidence. CityPack Lab imports coverage and routes curator decisions through
the existing immutable repair flow. Discover uses local pack categories,
estimated visit durations and reviewed fields to answer more trip questions.
[Workflow and verification](OFFLINE_INTELLIGENCE_PHASE_THREE.md)

## Offline intelligence phase two, 2026-11-22

[IMPLEMENTED] Evidence batches checkpoint proposals against canonical release
fingerprints. The Lab exports field decisions and DataFactory applies approved
repairs through the existing immutable release flow. Discover can read reviewed
supplemental excerpts from the checksummed assistant sidecar.

[PARTIAL] The student experiment scores raw JSON, grounding, and fallback
separately. The constrained decoder selects among existing contextual responses.
The optional model artifact store verifies installs. Native runtime binding and
real-city student acceptance remain open. [Phase 2 workflow](OFFLINE_INTELLIGENCE_PHASE_TWO.md)

## Offline travel intelligence, 2026-11-22

[IMPLEMENTED] The optional native Discover assistant uses indexed reads from the installed
CityPack and reads an already generated itinerary when one is available. It bypasses the
runtime enrichment cache for factual answers. A reviewed description needs an exact match
between the SQLite value and the optional checksummed provenance artifact. Legacy packs
support place discovery and category answers with an explicit missing-description fallback.

[IMPLEMENTED] DataFactory and CityPack Lab use the existing immutable release boundaries
for approved description repairs. Drafting is an explicit batch-side CLI operation. Pending
and rejected drafts have no application read path. FastAPI still serves discovery, cache
refresh and the deterministic planner through its existing contracts.

[PARTIAL] Student dataset preparation, supervised LoRA and evaluation are experimental.
Runtime model integration and phone performance remain open. See the
[developer workflow and verification](OFFLINE_TRAVEL_INTELLIGENCE.md).

Last reviewed: 2026-09-27

## Account library, 2026-11-15

`[IMPLEMENTED]` Release review added PostgreSQL RLS without client policies and revoked
`PUBLIC`, `anon` and `authenticated` table privileges for account preferences/snapshots.
The backend database role owns or bypasses RLS and still enforces local JWT ownership.
The same guards run after fresh PostgreSQL metadata creation. Concurrent duplicate
inserts recover their owner scoped provenance after rollback. See
[release verification](RELEASE_2026-11-15.md).

`[IMPLEMENTED]` `LibraryController` serializes favourites, pace and interest changes.
Guests use a separate native secure storage key. Account reads hydrate an identity
scoped cache; writes require server acknowledgement and expected revisions, rolling
back optimistic values on failure. Generation/token checks reject late responses.
Web caches remain memory only; account preferences restore through the API.

`[IMPLEMENTED]` `MyTripsScreen` merges paged owned online headers with private prepared
city backups and local records. `TripLibraryService` downloads snapshots only when
needed and requires the matching installed pack. `OfflineTripStore` retains request,
day windows, selections and itinerary in its existing JSON payload. A private `_library`
envelope holds revision, dirty state, title and lifecycle state. Changes commit before
debounced upload; process death or connection failure retains dirty data. Uploads
coalesce per account and compare digests before marking records clean. Competing
revisions preserve both versions, offering explicit device copy or account replacement.
No backup records become canonical backend POIs. Guests are never silently uploaded.

`[IMPLEMENTED]` Additive account tables use the live USER principal. A combined paged
query reads owned Trip rows and offline snapshot headers without full itineraries.
Trash changes metadata only; traveller guards hide deleted online resources until
restored. Copies use retry UUIDs, remap day locks and clear route/execution history.
`[IMPLEMENTED]` The authorized hosted release applied `add_account_library.sql` and
passed 26 hosted checks recorded in the release verification above. Other existing
databases need the reviewed migration before this backend version. Archival rollback
preserves data and requires the preceding app version.
`[PARTIAL]` Physical multi device acceptance remains open. This section supersedes historical
claims below that server account history is unavailable. See [evidence](ACCOUNT_LIBRARY_IMPLEMENTATION.md).

## Android hosted-backend delivery, 2026-10-14

`[IMPLEMENTED]` `ApiConfig` uses the public Render origin by default in release builds,
retains development defaults and explicit `API_BASE_URL` overrides, and rejects malformed or
credential-bearing origins. Existing services and admin/auth repositories share that setting.
`BackendClient` uses the installed HTTP library's retry wrapper for GET only, with one retry
after one second for connection failures and 429/500/502/503/504. Longer or date-form
`Retry-After` values suppress automatic retry. Mutation requests are sent once. Existing
service deadlines remain, except the first canonical city search permits 65 seconds for a
Render cold start and aborts network work when its deadline expires. No health gate is added.

`[IMPLEMENTED]` Existing Trip History reads up to 100 recent persisted native offline trips
from the current account's existing SQLite file when opened. It merges them into presentation
state without removing current plans, retains original creation IDs, exposes storage retry,
and rejects responses after an identity transition. Existing trip detail/map services reopen
the persisted itinerary. Home/Explore layouts and canonical city packs are unchanged.
`[PARTIAL]` This does not restore remote account/guest history or provide cross-device sync.
See [Android deployment and actual validation](ANDROID_PRODUCTION_DEPLOYMENT.md).

`[IMPLEMENTED]` Online map tile failure now displays one nonblocking notice per failed attempt,
retains markers/itinerary geometry, and reloads tile images only on explicit Retry tiles.
Disposed/late retry actions are ignored. Local maps instantiate no tile layer and keep their
existing explicit offline-overview explanation. Physical mobile-data trip creation, live places,
server optimization/road map, and Jaipur offline process-restart recovery passed on a Galaxy S23.
`[PARTIAL]` Full device/network/performance and privileged deployment acceptance remain separate.

## Discover Places cache-first data loading — 2026-09-19

`[IMPLEMENTED]` Foreground recommendations read and rank eligible PostgreSQL rows without invoking
place or image providers. Cache age is reported separately and queues refresh; it never removes
otherwise displayable POIs. Prefetch and Discover use the same durable
`(city_id, versioned_category)` refresh job/lease, so provider work is coalesced across workers and
never joined by the HTTP read. Local task delivery remains `[PARTIAL]` across process restarts;
queued jobs and expired leases are recovered when another refresh request observes them.

`[IMPLEMENTED]` City resolution first reuses explicit `(provider, external_city_id)` provenance,
then the normalized `(name, state, country)` identity. Provider IDs are stored in `city_sources`
instead of being assigned new meaning in the legacy `google_place_id` field. The normalized unique
index and existing-row consolidation migration were applied to the configured development database
on 2026-09-27 after a database-side recovery snapshot and row-count verification.

`[IMPLEMENTED]` The foreground recommendation path reads the city/candidate/tag/source/image
snapshot in one joined query and category coverage in one query. Ranking and serialization reuse
that snapshot, so the cached path performs two database round trips and zero provider awaits.
Durable refresh execution and image enrichment run their synchronous database work in worker
threads, preserving event-loop responsiveness while provider work remains background-only.

`[IMPLEMENTED]` Flutter stores versioned city/profile recommendation snapshots in SQLite via
`sqflite`, renders usable snapshots before backend synchronization completes, merges refreshed
metadata by canonical place ID, and appends 10-item cursor pages without clearing current cards or
selection state. See [Discover Places data loading](DISCOVER_PLACES_DATA_LOADING.md).

`[IMPLEMENTED]` Discover presentation has two independent state axes. Data is `cold`, `cached`,
`partial`, or `complete`; background work is `idle`, `queued`, `refreshing`, or `refreshFailed`,
parsed from additive recommendation response headers. Any non-empty data ends the full-card
skeleton. Empty responses with queued/refreshing work show a preparation state and poll at most
three times, pausing outside the resumed app lifecycle. Existing cards survive refresh and network
failures with a non-blocking notice, and only non-empty server results replace the durable snapshot.
The cache read and backend request still start together; backend failures are captured immediately
so a fast failure cannot escape while the local snapshot is being read.

`[IMPLEMENTED]` Browser Discover correction, 2026-10-12: CORS exposes only the non-secret
request correlation, refresh state, stale category and next cursor response headers. Flutter
maps the backend's asynchronous `scheduled` enqueue state to active preparation, preserving
the existing bounded polling behavior instead of treating the first empty read as final.

`[IMPLEMENTED]` A non-identifying flow correlation ID links trip creation, staged prefetch,
recommendation reads, durable refresh dispatch, provider work, and image enrichment. Flutter keeps
one safe `X-Request-ID` for the trip/Discover flow. FastAPI retains an incoming ID only when it
matches the bounded application format, otherwise generates a UUID, binds it through a
`ContextVar`, and returns it in every response. Background refresh and image tasks explicitly copy
the correlation into their own context. Request logging records method, path, status, elapsed time,
and pipeline fields; it never records request headers, tokens, API keys, or user payloads.

The production Discover call graphs are:

```mermaid
flowchart LR
    F[Flutter Discover] --> LC[(SQLite snapshot)]
    F -->|X-Request-ID| API[Recommendation API]
    API --> DB[(Persisted eligible POIs)]
    DB --> R[Rank, filter, cached-image read]
    R -->|HTTP 200 + refresh headers| F
```

```mermaid
flowchart LR
    D[Stale, thin, or missing detection] --> J[(Durable category refresh job)]
    J -->|atomic lease| W[Background worker]
    W --> P[Audiala / Geoapify / Overpass]
    P --> C[Canonical DB update]
    C --> J
```

Status labels are defined in [Project context](PROJECT_CONTEXT.md). This document separates
repository reality from the intended provider architecture.

## Current architecture

`[IMPLEMENTED]` Admin usability update, 2026-11-15: Overview prioritizes actionable
review queues, keeps count cards compact, and opens matching report/job filters.
Collection screens retain phone navigation and add wide list/detail panes for users,
trips, online places and reports. Returning/closing details refreshes the current query.
Backend destination selection uses names while retaining the canonical backend ID.
Account changes capture an operator reason using the existing audited user API.
See [delivery and validation](ADMIN_USABILITY_UPDATE.md).

### Flutter

`[IMPLEMENTED]` The September 2026 UI redesign adds locally scoped `YCStyle`,
`YCScaffold`, a unified four-moment onboarding story, responsive trip-creation
surfaces, and refined discovery/day/map/POI presentations. `[IMPLEMENTED]` The corrected
2026-10-12 startup shows the existing four onboarding screens to signed-out users, then
opens guest Home on completion or Skip. Sign-in is optional. Restored
sessions enter the role-appropriate experience directly; traveller logout returns to guest Home. Home
and Explore retain their approved layouts and glass components. See
[UI redesign](UI_REDESIGN.md) and [UX/UI polish](YATRACANVAS_UX_UI_POLISH.md).

`[IMPLEMENTED]` The interaction layer centralizes durations, easing, reduced-motion
handling, and page-transition patterns in `YCMotion`. Ripple-free `YCPressable`
surfaces provide consistent pointer and keyboard behavior for planning selections;
trip creation uses an honest destination-led wait state without fabricated progress,
and POI sheets share drag/scroll physics with their selected map marker. See
[UX and motion polish](UX_MOTION_POLISH.md).

`[PARTIAL]` `YatraSession` is an in-memory presentation store for successful trip
save snapshots, preferred name, and default pace. Profile, Saved, session history,
summary, and settings screens exist; their protected Home/Explore navigation
handlers remain placeholders pending explicit navigation authorization. There is
no authenticated account trip list, durable client store, or notification delivery.
Summary screens call the existing day/saved-place services and retain independent
results when one request fails. The legacy login screen offers guest entry, not
nonfunctional authentication buttons.

`[IMPLEMENTED]` The home presentation follows the approved Figma frame
`xgUd2FZFUscBxVEvMOT97N / 18:16` (700 x 1463), inspected read-only on 2026-09-09.
`lib/screens/home/widgets/` contains the width-scaled header, search entry, continuation
card, creation card, destination cards, backdrop, and custom floating navigation.
Inter and the original image/vector assets are bundled locally, using the existing
`flutter_svg` dependency. A sliver list scrolls beneath safe-area-aware navigation;
card text can expand with the system text scale. The global theme and other screens
are unchanged. See [home implementation and visual verification](HOME_FIGMA_IMPLEMENTATION.md).

`[IMPLEMENTED]` The Home and Explore material refinement uses `YatraRefractiveGlass`:
one cached fragment program with independent per-surface shader instances, an
Impeller-capability-gated backdrop shader, and a tightly clipped blur fallback
for web/Skia or load failure. `HomeAction` uses gesture/focus/semantics handling
and 130 ms press-scale feedback without Material ink or visual tooltips.
`YatraBottomNavigation` is shared by both pages and moves one selected glass
indicator between five fixed destinations. Favorite hearts are session-local and
shared between Home and Explore, not stored to an account. Phone constraints drive
page padding, full-width cards, destination rows, carousel sizing, and navigation
touch targets. No global theme change. See [material refinement](HOME_MATERIAL_REFINEMENT.md)
and [Home/Explore refinement validation](HOME_EXPLORE_REFINEMENT.md).

`[IMPLEMENTED]` Explore follows the approved Figma frame
`xgUd2FZFUscBxVEvMOT97N / 30:54` and its carousel children, inspected read-only on
2026-09-10. It provides the inspiration pill, editorial heading, swipeable seven-item
inspiration carousel, pagination, and Popular Destinations on the open cream-to-blue
background. It reuses bundled YatraCanvas imagery, `HomeDestinationCard`, and
`YatraFavoriteButton`; it introduces no provider claims, generated popularity data,
or backend state.

`[PARTIAL]` The approved Home and Explore content remains illustrative: Mekur, the
Ujjain trip, inspiration categories, and destination favorite states are not loaded
from an account. Local heart toggles reset when the shared Home state is disposed.
Continue retains the existing placeholder notification. Search, inspiration cards,
destination cards, and both Create entry points open the existing
`DestinationSelectionScreen`; no fake city/trip ID is created. Home and Explore switch
inside the existing shell, Home scrolls to the top when reselected, and Profile and
Saved retain availability notifications. No backend, provider, cache, persistence,
or route contract is changed by this UI slice.

`[IMPLEMENTED]` `lib/main.dart` starts the traveller application and `lib/main_admin.dart`
starts a separate admin shell. Screens call small `http` service classes using the base URL in
`lib/config/api_config.dart`. Models are local Dart value objects. Navigation and state are
primarily widget-local, with the session-only presentation store described above. Prepared city
packs and local trip drafts persist in SQLite, and native authentication markers and sessions use
secure storage. There is no router package.

`[IMPLEMENTED]` The trip-building screens share a `TripDraft`. After Preferences, `TripService`
posts the existing city/date/arrival/purpose/preference values to the backend, retains the
returned `trip_id` in that draft, and passes it plus the saved trip purposes and route-start
readiness to Place Discovery. The saved purposes automatically fetch the initial recommendation
categories. Derived categories are presented as trip context, not as manually selected optional
chips; a collapsed, neutral extra-interest panel can add per-request refinements without becoming
a second preference source. Recommendation results appear before the saved-place/route builder.
Submission has loading, validation/network/backend/malformed-response handling and a
duplicate-tap guard.

`[IMPLEMENTED]` Destination selection searches canonical `City` rows first and then calls the
provider-neutral `/locations/autocomplete` endpoint with an India/city filter. A selected
Geoapify result is normalized through `/cities/resolve`; selecting an existing city performs no
provider call. `[PARTIAL]` The canonical city row does not yet retain the Geoapify place ID.

`[IMPLEMENTED]` Arrival-point search also uses the provider-neutral Geoapify-backed location
endpoint so an arrival used as the route origin has coordinates. The Flutter query is enriched
from the selected transport (for example, `Guwahati railway station`) and does not apply the
hotel/amenity-only result filter used by hotel search. Suggestions remain selectable after the
field loses focus. Selecting a different destination clears the previous city's arrival/start
fields, and Place Discovery disables route optimization when the current in-memory draft has no
coordinate-backed start.

`[PARTIAL]` The active server `TripDraft` and its `trip_id` remain widget-local and in memory.
Server backed trip history across restart is unavailable. Offline trip drafts persist in
identity separated SQLite files, and the history screen can restore up to 100 local records after
restart. The separate admin shell still uses local presentation data; the regular app's online
Admin Studio uses the protected backend API.

`[IMPLEMENTED]` `flutter_map: ^8.3.2` provides an interactive OpenStreetMap tile map in
`trip_map_screen.dart`. It renders start/place markers, day-filtered road-following
`PolylineLayer` geometry from `RouteGeometryService`, and camera bounds fitting. No proprietary
platform Maps SDK is required. Progressive map rendering architecture pre-passes known trip state
from `PlaceDiscoveryScreen` (`initialStartLocation`, `initialSavedPlaces`, `initialOptimizedRoute`,
`initialRouteGeometry`, `initialDurationDays`), rendering the base map and markers immediately on
Frame 1 without blocking on route recalculation, while fetching missing route polylines asynchronously.
The day filter exposes every logical day in the trip ($1 \dots N$), displaying clear non-destructive empty
notices on unassigned days.

`[IMPLEMENTED]` Place imagery is presentation-supporting and never a route or recommendation
prerequisite. Flutter parses the optional provider-neutral `image` object and
`normalized_category`, then renders recommendation cards, itinerary stops, and selected map POI
sheets through one `PlaceImage` widget. `cached_network_image` supplies memory/disk-backed native
caching; the widget reserves its aspect ratio and paints a neutral image-region placeholder while a
remote image loads. When that image is absent or fails, an exact place and city match may use a
bundled licensed city pack photo with packaged author and license attribution. Jaipur currently has
this path for ten prominent places. Other places use semantically matched category art, then the
neutral YatraCanvas gradient and category icon. Exact city pack matching is scoped by city so a
same-name place elsewhere cannot receive Jaipur imagery. Returned HTTP(S) image URLs are precached
with explicit failure handling after recommendation metadata arrives. Home and Explore are unchanged
by this slice.

`[IMPLEMENTED]` Discover Places details add a small **About this place** heading below the
existing recommendation reason. The paragraph reads the already loaded `Place.description`
from a bundled city pack or cached field enrichment, normalizes whitespace and bounds long text
to 70 source words, preferring complete sentences. Shorter source descriptions remain unchanged.
Missing, blank or reason-identical text shows a muted unavailable message. Opening the sheet
does not fetch content; imagery, metadata, scrolling and itinerary actions retain their existing paths.

`[PARTIAL]` Description coverage depends on existing data: the bundled Jaipur pack has descriptions
for 108 of 685 records (read only SQLite inspection, 2026-10-12). The PostgreSQL `Place` model has no
description column and backend Wikimedia enrichment currently supplies images, not summaries.
DataFactory already owns cached Wikipedia/Wikidata description enrichment and source provenance;
missing content can be populated through that pipeline or the reviewed City Lab repair and immutable
export/sync workflow in [the developer loop](CITY_DATA_DEV_LOOP.md). This enhancement adds no provider,
database migration or pack replacement. Backend Wikipedia text enrichment remains `[PLANNED]`.

### FastAPI

`[IMPLEMENTED]` `backend/app/main.py` assembles routers for:

| Area | Current endpoints |
| --- | --- |
| Status | `GET /` |
| Authentication | `POST /api/auth/login`, `POST /api/auth/signup`, `GET /api/auth/me`, `PATCH /api/auth/me` (own display name), honest unavailable `POST /api/auth/forgot-password` |
| Admin Suite | `/api/admin/dashboard`, `/api/admin/users`, `/api/admin/destinations`, `/api/admin/places`, `/api/admin/trips`, `/api/admin/reports`, `/api/admin/provider-status` |
| Admin Web App | `GET /admin` (responsive single-page administrative dashboard served statically) |
| Cities | create/list/get/search; Geoapify autocomplete, details, and canonical resolve with provider provenance |
| Locations | Geoapify-backed `GET /locations/autocomplete` |
| Places | create/list; `[DEPRECATED]` legacy `/discover-places`; persisted-only recommendations; staged background prefetch (`POST /places/prefetch`, `GET /places/prefetch/{city_id}`); destination-scoped search (`GET /cities/{city_id}/places/search`); canonical resolution (`POST /cities/{city_id}/places/resolve`) |
| Saved places | list/create/update/reorder/delete under a trip |
| Trips | create a trip; get/update start location; list trip days (`GET /trips/{trip_id}/days`); configure individual trip day (`PATCH /trips/{trip_id}/days/{day_number}`) |
| Routing | optimize an existing trip using cached travel-time matrix and Google OR-Tools VRPTW solver with opening hours, visit durations, multi-day vehicle partitioning, lunch breaks, locked places, and priority/must-visit rules; returns `total_days` and attaches final route geometry |
| Route geometry | `GET /trips/{trip_id}/route-geometry` using OSRM or openrouteservice |
| Weather advisories | `GET /trips/{trip_id}/weather-advisories`, `GET /trips/{trip_id}/weather-alternatives`, `POST /trips/{trip_id}/rearrange-preview`, `POST /trips/{trip_id}/apply-itinerary-adjustment`, `POST /trips/{trip_id}/ignore-weather` |
| Smart re-planning | `GET /trips/{trip_id}/replan-impact`, `POST /trips/{trip_id}/replan-preview`, `POST /trips/{trip_id}/replan-apply` |

Provider errors are translated into safe HTTP failures by routers. Settings are read from
`backend/.env` or the process environment. Secrets use `SecretStr` and are unwrapped only at a
provider boundary.

`[IMPLEMENTED]` Smart re-planning invalidation engine (`SmartReplanningService`) enforces centralized change impact rules:
- `UPDATE_NOTES`: zero invalidation, saves immediately without running the optimizer.
- `ADD_PLACE`, `REMOVE_PLACE`, `REORDER_PLACES`, `UPDATE_PRIORITY`, `UPDATE_MUST_VISIT`, `UPDATE_LOCKED`: marks itinerary stale, preserves existing valid pairwise legs in `RouteMatrixCache` (requesting only missing pairs), generates a non-persisted preview diff, and applies atomically upon user confirmation.
- `UPDATE_START_LOCATION`: selectively purges only start-related directional legs (`start_only`), keeping all place-to-place matrix rows intact.
- `UPDATE_DATES`: marks weather advisories stale and realigns schedule dates without discarding route matrix rows or geometry.
- `UPDATE_CITY`: purges all route matrix cache and itinerary rows for the trip (`all`).

`[IMPLEMENTED]` Trip Day Planning Foundation (`TripDayService`):
- **Concept**: A trip consists of a sequence of configurable days (`Trip` -> `TripDay[]`). A 5-day trip does not necessarily mean 5 sightseeing days; each day has a specific `DayType` (`FULL_DAY`, `HALF_DAY`, `REST`, `TRAVEL`) and daily touring window (`start_time`, `end_time`).
- **Automatic Generation**: Newly created trips automatically generate sequential `TripDay` records defaulting to `FULL_DAY` with default touring windows (`DEFAULT_DAY_START_TIME` 09:00, `DEFAULT_DAY_END_TIME` 19:00).
- **Individual Day Configuration**: Travelers can configure days individually (`FULL_DAY` -> `REST`, `HALF_DAY`, or `TRAVEL`), adjust touring start/end times, or configure `REST` days with no sightseeing window.
- **Safe Date & Duration Reconciliation**: Updating trip dates or duration reconciles `TripDay` records safely. Expanding duration adds newly required days; shifting dates realigns day calendar dates while preserving configured day types and touring windows. If reducing trip duration would destroy existing `TripItinerary` visits or remove days that have locked places assigned to them, the operation is explicitly rejected with a clear validation error to prevent silent data destruction.
- **Optimization Role**: `[IMPLEMENTED]` TripDay windows and active-day boundaries feed VRPTW.

`[IMPLEMENTED]` Selected Place Day Assignment Foundation (`UserSavedPlace`, `SavedPlaceService`):
- **Architecture**:
  ```text
  Trip
   ├── TripDay[]
   │    ├── day_number
   │    ├── date
   │    ├── day_type
   │    ├── start_time
   │    └── end_time
   │
   └── SelectedPlace[] (UserSavedPlace)
        ├── assignment_mode = AUTO | LOCKED
        └── assigned_day_id = nullable (foreign key to TripDay)
  ```
- **Assignment Modes**:
  - `AUTO`: `assigned_day_id` is null. The place will be scheduled onto an appropriate sightseeing day by YatraCanvas during optimization.
  - `LOCKED`: `assigned_day_id` is required. The place is pinned to a specific `TripDay` belonging to the same trip that is not a `REST` day and has a usable sightseeing window.
- **Switching**: Users can freely switch places from `LOCKED` to `AUTO` (which clears `assigned_day_id` to null without deleting the place or re-running optimization) or from `AUTO` to `LOCKED`.
- **Integrity Protections**:
  - A `TripDay` update to `REST` or removal of its touring window is rejected with a 422 error if places are locked to it ("Day X cannot be changed to REST because N places are locked to this day. Move or unlock those places first.").
  - A trip duration reduction is rejected with a 422 error if places are locked to any day being eliminated.
  - Deleting a saved place never corrupts or cascades into `TripDay` records.
  - Database check constraints enforce valid modes (`ck_user_saved_places_assignment_mode`) and consistency (`ck_user_saved_places_assignment_consistency`).
- **Optimizer Integration**: `[IMPLEMENTED]` Native vehicle domains enforce assigned-day locks.

`[IMPLEMENTED]` Place Discovery & Canonical Identity Architecture:
- Canonical Multi-Source Place Identity Resolver (`CanonicalPlaceService`): Central resolution layer resolving place identity across multiple providers (OpenStreetMap, Audiala) into a single canonical `Place` database entity while maintaining complete provider-specific provenance, licensing, and metadata in `PlaceSource` records:
  - **Rule 1 (Existing Provider Identity)**: Deterministic lookup by `(source, external_place_id)` ensures 100% idempotency during repeated ingestions from the same provider.
  - **Rule 2 (Shared Global Identifier)**: Cross-provider deterministic matching via shared Wikidata QID (from Overpass `wikidata` tag or Audiala `external_place_id`) links both provider sources (e.g. OSM and Audiala) to one canonical `Place` row.
  - **Rule 3 (Conservative Fallback Matching)**: For candidates lacking strong global IDs, conservative matching requires spatial distance $\le 100$m, category compatibility (`{heritage, tourism}`, `{heritage, religious}`, `{food, cafes}`, `{food, markets}`), and strict tokenized name match with only recognized benign variants (e.g. Indian honorifics "Devi", "Mandir"). Disqualifying specifiers (e.g. "Gate 1" vs "Gate 2", "North" vs "South") and incompatible categories never merge. Prefers false negatives over incorrect merges.
  - **Rule 4 (New Place Creation)**: Creates canonical `Place` with initial `PlaceSource` provenance and category `PlaceTag`.
  - **Provenance Preservation**: Full attribution and licensing (`ODbL-1.0` for OSM, `CC BY 4.0` for Audiala) and provider URLs/contact data are fully preserved on `PlaceSource`.
- Recommendation-Level Deduplication (`deduplicate_places` in `RecommendationService`): Operates downstream of database identity as a presentation-layer filter, clustering any unmerged ambiguous items ($\le 75$m distance threshold with normalized tokenized name similarity and Levenshtein typo tolerance $\le 2$) and capping multi-outlet commercial chain brands to at most 1 representative instance so travelers never see duplicate cards or 10 identical fast-food outlets while database provenance remains completely intact.
- Traveller-Suitability & Access Confidence (`is_traveller_suitable`): general context-based evaluation classifying venues into `PUBLIC_LIKELY`, `UNKNOWN`, `RESTRICTED_LIKELY`, and `RESTRICTED`. Evaluates explicit OSM access tags, institutional `operator` values, `building` context, and non-tourist facility patterns (corporate offices, retail bank branches, ATMs). Automatically excludes student messes, institutional canteens, staff cafeterias, and restricted-access venues without blacklisting individual university/company names.
- Scoring & Diversity: deterministic scoring combining category match, access confidence, verified ratings/reviews, and bounded POI prominence scoring (`PlaceImportanceScorer` using log-normalized sitelinks & PageRank from Wikidata/Audiala, weighted at 15.0 pts within relevant candidates) without fabricated data; generates explainable recommendation reasons and flags saved places. Mixed-interest category balancing interleaves strongly requested categories without prohibitive cross-tier score dropoffs, preventing category starvation.
- `[IMPLEMENTED]` Place Image Resolution (`PlaceImageResolver`, `PlaceImageCache`): a single
  category normalizer drives provider priority and the neutral Flutter fallback icon. API serializers
  batch-read cached image rows and never await a remote image provider. Missing/expired IDs are
  scheduled after recommendation or other place reads on a separate task. Scheduling preserves
  visible result order, runs 10-item waves, and caps one navigation-triggered schedule at 20 IDs.
  Each batch shares one `httpx.AsyncClient`, uses bounded concurrency/timeouts, and tries category-aware chains:
  Geoapify/Wikimedia/Foursquare for landmarks and nature, and
  Foursquare/Geoapify/Wikimedia for businesses. Geoapify imported media is reused before Place
  Details; Wikimedia direct Commons/Wikipedia/Wikidata identifiers precede conservative fuzzy
  matching. Contextual Wikimedia results require strong name similarity or an exact distinctive
  name token within 2 km, and coordinates beyond 5 km are rejected. Optional Foursquare candidates
  must pass name, distance, category, and locality
  checks. Search adapters use `exact name, city, state, country`, with coordinates/category sent
  separately where supported, and the resolver rejects candidate URLs that do not return an image
  media type. Positive, not-found, and failed outcomes are persisted with different TTLs and
  attribution/license fields. The durable key is the canonical `Place.id`; diagnostic/provider
  identity is `provider_name + provider_place_id`, falling back to normalized name, city, and
  rounded coordinates when no provider identity exists. New image-capable provenance invalidates
  an older cache row so a valid negative result cannot mask later enrichment. Provider failure
  therefore changes only imagery, not the place-list or itinerary response. Wikimedia Action API
  calls are serialized across concurrent batches in one process. HTTP 429 records a durable
  provider-wide `Retry-After` cooldown that other workers check before I/O; transient network/5xx
  failures retry only the failed request once with bounded exponential backoff and jitter.
- `[IMPLEMENTED]` Progressive POI Prefetch & Cache-First Live Discovery Reliability (`DurablePlaceRefreshService`, `CityPlacePrefetchService`, `OpenStreetMapDiscoveryService`, `GeoapifyPlacesProvider`, `ProviderCircuitBreaker`):
  - **Canonical Coverage Semantics**: `PersistedPlaceReader` is the one decision point for `FRESH`, `STALE`, `EXPIRED`, `INSUFFICIENT`, and `MISSING`, with usable count, desired count, and last refresh time. A completed fresh query with persisted rows is authoritative even when a small city has fewer results than the configured target, preventing perpetual refetch. Rows without cache metadata are insufficient; zero usable rows are missing. Cache keys are `(city_id, PLACE_DISCOVERY_CACHE_VERSION, category)`.
  - **Stale Cache Behavior**: Any otherwise eligible stored category rows remain displayable regardless of refresh age. `fresh`, `stale`, `expired`, and `missing` control only refresh scheduling.
  - **Durable Concurrency Deduplication**: `PlaceRefreshJob` has a unique `(city_id, versioned_category)` identity and atomic expiring lease. Prefetch and Discover request the same job; separate workers may dispatch it, but only one can execute providers. Completed and failed outcomes are retained. A failed job is not requeued until `PLACE_REFRESH_FAILED_RETRY_MINUTES` elapses, preventing request-driven retry storms.
  - **Provider Hierarchy & Circuit Breaker**: Background refresh merges `AudialaPlacesProvider` (local enriched POI dataset), `GeoapifyPlacesProvider` (hosted Geoapify `/v2/places` API with bounded coordinate radius), and `OpenStreetMapPlacesService` (Overpass OSM) for deficient categories. Actual eligible Audiala/Geoapify coverage, not provider availability, decides whether Overpass is needed. Overpass is protected by an in-memory circuit breaker and a 12-second default phase budget; no provider is called by the foreground recommendation read.
  - **Background Dispatch**: `POST /places/prefetch` returns HTTP 202 after persisting refresh intent. Database/provider work runs in a worker thread with an independent session. Foreground recommendations only enqueue or observe durable work and return without joining it. `GET /places/prefetch/{city_id}` derives coarse state from durable jobs.
  - **Remote Database Efficiency**: Cache metadata, category coverage, stored places, tags, and existing provider identities are loaded in batches rather than one query per category or POI. Recommendation ranking reuses the tag batch loaded by `PersistedPlaceReader` instead of querying it twice. When a city has no stored places and all discovery categories are requested, provider candidates are canonicalized in memory and inserted as one cold-city batch while preserving provider provenance, category tags, and opening hours.
  - **Progressive Lifecycle**: destination confirmation enqueues bounded refresh jobs across all seven supported discovery categories before immediate navigation; dates and start location still avoid weather, route, or matrix calls; interests reuse fresh coverage and enrich only deficient categories. Final recommendations use the same `CityCategoryCache` and normalized `Place` rows. Image warming is a separate bounded background concern and is never joined by POI reads.
  - **Start-aware Ranking**: Once a persisted trip supplies start coordinates, recommendation scoring adds a bounded proximity signal. It uses straight-line filtering only and does not build an NxN route matrix.
  - **Durability**: `[IMPLEMENTED]` job identity, state, lease ownership, expiry, and crash recovery are durable across workers. `[PARTIAL]` delivery uses local background tasks rather than an external always-on queue; another request is currently required to recover work after total process loss.
  - **Partial Provider Success**: Individual category failures (e.g. Overpass food timeout) do not fail the request; available categories are merged, scored, and returned. Full blocking error screens appear only when genuinely 0 usable places exist across all sources.

`[IMPLEMENTED]` Place Opening Hours Ingestion & Normalization (`OpeningHoursParser`, `CanonicalPlaceService`, `PlaceOpeningHours`):
- **Architecture**:
  ```text
  Provider (OSM Overpass / Geoapify)
     ↓
  raw opening_hours string preserved
     ↓
  OpeningHoursParser
     ↓
  NormalizedOpeningHours
     ├── status (KNOWN | CLOSED | UNKNOWN)
     └── days[0..6] (day_of_week, status, intervals[])
     ↓
  Canonical Place
   └── PlaceOpeningHours (7 normalized rows per place)
        ├── day_of_week (0=Monday..6=Sunday)
        ├── status (KNOWN, CLOSED, UNKNOWN)
        └── intervals: [{"open": "09:00", "close": "11:00"}, {"open": "14:00", "close": "22:00"}]
  ```
- **Provider Extraction**:
  - OpenStreetMap: raw `opening_hours` tag is extracted and preserved in `PlaceSource.raw_opening_hours` and `Place.raw_opening_hours`.
  - Geoapify: raw `properties.opening_hours` is mapped into `tags["opening_hours"]` and preserved.
  - Providers without opening hours: no additional network calls are made automatically; status is set to `UNKNOWN` and intervals remain empty.
- **Normalization Capabilities**:
  - Single interval: `Mo-Fr 09:00-17:00`
  - Split schedules: `Mo 09:00-11:00,14:00-22:00` (supports multiple opening windows in a single day)
  - Weekday ranges: `Mo-Sa 10:00-19:00`
  - Closed / off days: `Sa-Su off` or global `closed`
  - Overnight hours: `18:00-02:00` is partitioned into `18:00-24:00` on Day $D$ and `00:00-02:00` on Day $(D+1)\%7$.
  - 24/7 hours: `24/7`, `open 24/7` normalized to `00:00-24:00` across all 7 days.
  - Malformed or invalid input: safely handled without crashing; status is marked `UNKNOWN` while preserving raw string.
- **Critical Semantic: UNKNOWN is NOT Open**:
  - `UNKNOWN` status indicates missing or unverified schedule information. It is strictly distinguished from `CLOSED` and `KNOWN`.
  - Helper functions (`isOpenAt`, `canVisitBetween`) return an indeterminate `null`/`None` result for `UNKNOWN`, never assuming open all day.
- **Public API Contract**:
  - Endpoints returning `PlaceRead` expose `opening_hours_status`, `raw_opening_hours`, and a normalized `opening_hours` dictionary mapping weekday names (`monday`..`sunday`) to lists of intervals `[{"open": "HH:MM", "close": "HH:MM"}]`.
- **Optimizer Integration**:
  - `[IMPLEMENTED]` Normalized weekday rows feed the tested day-aware solver.

`[IMPLEMENTED]` Day-aware OR-Tools VRPTW pipeline (verified 2026-09-19):

```text
TripDays
  -> Active OR-Tools routes
       |-- configured day time window and original day_number/date
       |-- AUTO / LOCKED native vehicle-domain restrictions
       |-- existing category visit duration
       |-- normalized weekday opening intervals (closed gaps retained)
       `-- existing travel-time matrix
              -> OR-Tools -> Scheduled + Unscheduled
```

- `planner_inputs.load_planner_inputs` reads TripDays and normalized `PlaceOpeningHours`
  once for optimization and full-trip replan previews. No opening-hour enrichment calls.
  Legacy trips with no TripDays use in-memory default days; partially configured trips do
  not have missing/null windows silently filled. Previews do not write TripDays.
- REST always has no route. FULL_DAY, HALF_DAY and TRAVEL require both times and end > start.
  Vehicle indices enumerate active days, while output retains original day numbers.
- Each vehicle has a separate 1,440-minute coordinate band in the Time dimension, enabling
  exact weekday-specific unions of valid start intervals on one node per selected place.
  Start/end cumuls stay inside the configured window. Travel plus origin service duration
  is the transit; closing minus visit duration bounds the last valid start.
- CLOSED removes a day; UNKNOWN applies only the sightseeing window and returns
  `is_opening_hours_known=false`. A missing normalized weekday is unverified, even when
  other weekdays are known. `24:00` interval boundaries are represented as 1,440 minutes.
- `assignment_mode=LOCKED` permits only the route matching `assigned_day_id` using native
  `VehicleVar.RemoveValue` restrictions (the OR-Tools 9.15 Windows SetAllowedVehiclesForIndex
  Python binding rejects ordinary lists). Dropping remains allowed; locks never migrate.
  Legacy `is_locked` first-position and relative ordering are conditional on activity;
  explicit day assignment takes precedence over the legacy ordering flag.
- Existing priority penalties remain 50,000 + priority * 10,000; must-visit remains
  100,000,000; locks add 1,000,000,000. These are retention preferences, not hard priority
  visit precedence. All visits remain optional to support feasible partial itineraries.
- Travel/service cost plus a soft span penalty above 75% of each individual day's capacity
  discourages heavily utilized days. `VisitCount` is a secondary balance signal; the primary
  `DayLoad` dimension normalizes visit plus travel minutes by each day's usable duration, so short
  arrival/departure windows receive proportionally less work. There is no vehicle activation cost.
  A bounded repair pass proposes unlocked feasible POIs for empty or heavily under-filled days and
  accepts a fresh constrained solve only when it schedules at least as many POIs and reduces the
  capacity-weighted deficit. This is not a hard quota: opening intervals, routing, touring windows,
  explicit assignments, and locks remain hard constraints and may produce unequal counts.
- Lunch uses the existing 60-minute duration and 12:30–14:00 start range only when a full
  break fits inside the day's window. Break transit metadata includes service times so
  lunch cannot overlap a visit. Empty routes do not emit breaks.
- Existing start node and matrix cache are reused. As in the previous solver, the synthetic
  end-depot arc is zero cost/time: return-to-hotel travel is not charged.
- PATH_CHEAPEST_ARC and GUIDED_LOCAL_SEARCH retain the five-second default solve budget;
  fractional test limits are honored in milliseconds. A repair solve is bounded to two seconds per
  attempt and at most three improving attempts. No optimality proof is promised.
- Debug-level `ITINERARY_DAY` records expose date, available/scheduled/travel minutes, stop count,
  rest/lock state, feasible unscheduled candidates, and a reason when an active day remains empty.
- Responses and replan previews add `unscheduled_places` with place ID/name, structured
  reason and optional assigned day ID. Scheduled rows retain times, leg metrics and known-hours
  state. `total_days=trip.days` preserves empty logical days. When fewer feasible saved places
  exist than active days, Flutter labels those empty active days as light/flexible time rather
  than user-selected REST. The selection cap is now 50; no recommendations are invented,
  duplicated, or fetched merely to fill an empty day.
- Scheduled rows alone are persisted in `TripItinerary`; saved selections are never deleted.
  Unscheduled reasons and known-hours state are generation-response metadata, not durable
  snapshots. No schema migration is introduced. Full-trip preview and apply share inputs;
  existing staleness detection still flags intentionally unscheduled places (technical debt).
- Geometry attachment remains best-effort after persistence. Flutter consumes optional
  unscheduled lists and existing known-hours booleans; no final itinerary UI redesign.

`[IMPLEMENTED]` Place and itinerary loading presentation uses explicit loading, loaded, empty,
and error states. Initial recommendation fetches render 4–6 scrollable skeleton cards matching
the real 4:3 image and text/action layout; route generation renders day headers, compact thumbnails,
and connector geometry. One composition-level subtle grey color pulse is disabled by the platform
reduced-motion setting. Skeletons start and stop with the actual Future and introduce no artificial
delay. Once place metadata arrives, cards render immediately while `PlaceImage` independently
resolves its cached/network photo through explicit `unknown`, `loading`, `success`, `notFound`, and
`error` presentation states.

See [planner implementation report](PLANNER_IMPLEMENTATION.md) and
[actual synthetic five-day example](PLANNER_EXAMPLE.md).

`[IMPLEMENTED]` Live Itinerary Status Handling & Partial Day Replanning (verified 2026-09-07):

```text
Existing itinerary
Day 1
  ├── completed prefix (immutable)
  └── remaining route
Missed place
      ↓
User selects target day
      ↓
Validate target (REST check, window check)
      ↓
Replan affected day(s) only (OR-Tools single-day suffix)
      ↓
Save updated itinerary
```

- **Stop Status Lifecycle**:
  - `TripItinerary.status` persisted in PostgreSQL with check constraint `ck_trip_itinerary_status IN ('PLANNED', 'COMPLETED', 'MISSED', 'SKIPPED')` and default `'PLANNED'`.
  - Immediate atomic status transition endpoints: `PATCH /trips/{trip_id}/itinerary/stops/{stop_id}` and `PATCH /trips/{trip_id}/itinerary/places/{place_id}`.
  - Marking a stop as `MISSED` records traveller execution history in place without auto-mutating future stops or days. Marking `SKIPPED` excludes the stop from subsequent route optimization while preserving its historical record.
- **Single-Day Partial Replanning**:
  - Endpoint: `POST /trips/{trip_id}/itinerary/move-place` moving a place to a user-selected target `TripDay` (by `target_day_number` or `target_day_id`).
  - **Pre-Validation**: Ensures target day exists in the same trip, is not a `REST` day, and possesses a usable sightseeing window (`end_time > start_time`). Completed and skipped places cannot be moved; moving to the same day is rejected.
  - **Target Day Feasibility Guard**: Evaluates target day insertion using an OR-Tools single-day suffix solver. If the target day's sightseeing window, opening hours, or capacity cannot accommodate all existing places plus the moved place, the request returns a structured non-destructive failure (`{"success": false, "reason": "TARGET_DAY_INFEASIBLE"}`) leaving database records completely untouched.
  - **Immutable Completed Prefix**: On both target and source days, stops with `status == 'COMPLETED'` ($1 \dots K$) are strictly preserved. Suffix re-optimization starts from `RouteNode.for_place(last_completed_place)` with `effective_start_time = max(day.start_time, last_completed_departure)`.
  - **Source Day Cleanup**: Removes the moved place from the source day and re-optimizes any remaining planned suffix stops on the source day.
  - **Locking**: Sets `assignment_mode = LOCKED` and `assigned_day_id = target_day.id` in `UserSavedPlace`.
  - **Zero Provider Spillage**: Reuses cached legs in `RouteMatrixCache` and respects unaffected days (Day 3+) byte-for-byte without triggering unnecessary route recalculations or external network calls.

`[IMPLEMENTED]` Destination-Scoped Manual Place Search & Progressive Map Performance:
- **Debounced Destination-Scoped Search**: Replaces discovery placeholders with 350ms debounced search (`GET /cities/{city_id}/places/search`). Queries local repository matches and concurrent Geoapify Autocomplete bounded to 50km destination radius, deduplicating against stored places.
- **Canonical Place Resolution**: `POST /cities/{city_id}/places/resolve` runs candidates through `CanonicalPlaceService` to link or create canonical `Place` entities before adding to `UserSavedPlace`. Deduplication protects against re-adding already-saved places.
- **Progressive Map Rendering**: Decouples base map initialization from route geometry requests. Pre-passes trip state to `TripMapScreen` to achieve Frame 1 base map and marker render, accompanied by non-blocking asynchronous route polyline loading. Route optimization is invalidated on place add/remove and reused when state is unchanged.

`[PARTIAL]` `LocationAutocompleteProvider`, `RouteGeometryProvider`, and `WeatherProvider` are
provider-neutral protocols. Normal recommendations use bounded OpenStreetMap/Overpass discovery,
road geometry uses keyless OSRM (or openrouteservice), and weather advisories use Open-Meteo with
in-memory caching and deterministic indoor/outdoor place environment classification.
Legacy Google route client code remains but is not called by the normal Flutter flow.
`[IMPLEMENTED]` Local JWT authentication, role protected admin endpoints, the web admin dashboard,
trip get and update paths, durable place refresh coordination, and Discover request correlation
exist. `[IMPLEMENTED]` Flutter accounts now bind online trips to verified local JWT identities.
`[IMPLEMENTED]` Device local trip history restores saved drafts from the current identity's SQLite
store. `[IMPLEMENTED]` Account My Trips provides server history and recoverable Trash,
with private prepared city backups. `[PARTIAL]` Supabase identity, physical multi device
acceptance, always on external job delivery and deployment level observability remain open.

### Database and schema changes

`[IMPLEMENTED]` SQLModel entities represent cities, canonical places and provenance, import
reviews, trips/preferences, saved places, route-matrix cache rows, and itinerary rows. PostgreSQL
is required by configuration; tests substitute in-memory SQLite where supported.

`[IMPLEMENTED]` FastAPI startup calls `SQLModel.metadata.create_all` only when `APP_ENV`
is explicitly `development` or `test`. Unclassified, staging and production startup does not apply schema changes.
Standalone forward SQL scripts in `backend/sql/` handle changes to existing databases. There is
no Alembic/Supabase migration history or automated schema-version check. The guarded
`backend/scripts/verify_place_image_cache.py` utility is
read-only by default and permits its temporary persistence test only when `APP_ENV` is explicitly
`development` or `test`.

## Current runtime flow

```mermaid
flowchart LR
    U[Traveller] --> F[Flutter UI]
    F -->|REST, API_BASE_URL| B[FastAPI]
    B --> DB[(PostgreSQL)]
    B -->|legacy endpoints only| GP[Google Places API New]
    B -->|destination and arrival\nautocomplete| GA[Geoapify]
    B -->|background bounded POI refresh only| OSM[OpenStreetMap / Overpass]
    B -->|offline distance estimates| LR[Local route estimator]
    DB -->|canonical cities, places,\ntrips, saved places, cache| B
```

No provider key belongs in Flutter. The backend may start with only `DATABASE_URL`; a missing
optional key disables only its provider-backed path. Stored reads and unrelated providers can
continue.

## Current offline import flow

```mermaid
flowchart LR
    P[FSQ Places Portal] -->|operator exports bounded\nCSV or JSONL| L[Local file]
    L --> C[app.cli import-fsq-places]
    C --> V[India/city/schema validation]
    V --> M{Exact name + category +\none nearby candidate?}
    M -->|yes| S[Attach PlaceSource\nand PlaceCategory]
    M -->|no or ambiguous| R[PlaceImportReview pending]
    S --> DB[(PostgreSQL)]
    R --> DB
```

`[IMPLEMENTED]` The importer streams a bounded local extract, matches conservatively, retains
FSQ IDs and source metadata, and does not call the proprietary Foursquare Places API. There is
no scheduler or remote Iceberg client in this repository. Operators obtain/export the dataset
outside the importer, so portal access-token handling is `[UNKNOWN]` here and is not an app
environment variable.

## Caching and fallback today

- `[IMPLEMENTED]` `CityCategoryCache` gives OpenStreetMap/Audiala-backed place discovery a
  configurable expiry (`PLACE_DISCOVERY_CACHE_TTL_HOURS`, default 24h).
  Canonical `Place`, `PlaceSource`, and `PlaceTag` records remain stored after refresh.
- `[IMPLEMENTED]` Geoapify autocomplete uses an in-process TTL cache. It disappears on restart,
  is not shared across replicas, and returns a recoverable provider/configuration error when it
  cannot serve a request.
- `[IMPLEMENTED]` `RouteMatrixCache` stores coordinate-based local estimates under the
  `local_estimate` mode. These are approximate straight-line-derived distances/times, not road
  directions or live traffic.
- `[IMPLEMENTED]` `RouteGeometryService` caches real road-following geometry polylines in memory
  using a coordinate fingerprint (`trip_id:day_number:coords_hash`) with a configurable TTL
  (`ROUTE_GEOMETRY_CACHE_TTL_MINUTES`, default 60 min). This avoids repeated external routing
  calls during map interactions and day filtering without altering `RouteMatrixCache`.
- `[IMPLEMENTED]` Route geometry is served through a provider-neutral abstraction
  (`RouteGeometryProvider`) supporting both the target openrouteservice directions API
  (`OpenRouteServiceGeometryProvider`) and keyless open-data OSRM (`OSRMGeometryProvider`).
- `[IMPLEMENTED]` Background OpenStreetMap discovery preserves previously persisted category rows
  when refresh is unavailable. Provider failure is recorded on the durable refresh job; it cannot
  change foreground display eligibility or turn a successful persisted read into HTTP 5xx.
- `[IMPLEMENTED]` A multi-category background refresh keeps category-specific radii and quotas
  through independent Overpass queries, launched in waves of at most three. The shared circuit
  breaker stops later waves after repeated failure, and a 12-second default phase budget cancels
  outstanding work while the foreground recommendation response remains independent.
- `[IMPLEMENTED]` Place freshness is represented at city/category and source levels, and
  `place_refresh_jobs` supplies durable per-category intent, state, lease, and outcome. `[PARTIAL]`
  delivery is still process-local rather than an always-on external queue; a general source
  deletion/tombstone workflow is also absent.
- `[PLANNED]` Target adapters must define timeout, retry/backoff, cache TTL, stale-data behavior,
  and user-visible degradation consistently. No silent cross-provider substitution is allowed.

## Target architecture

```mermaid
flowchart TB
    F[Flutter traveller/admin clients] --> A[FastAPI application API]
    A --> AU[Supabase Auth verification]
    A --> D[(Canonical PostgreSQL)]
    A --> AC[Autocomplete adapter]
    A --> RT[Routing adapter]
    A --> WA[Weather adapter]
    AC --> GEO[Geoapify]
    RT --> ORS[openrouteservice]
    WA --> OM[Open-Meteo]
    I[Reviewed ingestion workers/CLI] --> D
    FSQ[FSQ OS Places extract] --> I
    OSM[OSM extract/Overpass] --> I
    WM[Wikimedia APIs] --> I
    ADM[Admin verification workflow] --> A
```

Target responsibilities:

- Flutter renders flows, handles safe device permissions, and consumes application-owned API
  schemas. It does not become a collection of provider clients.
- FastAPI authenticates requests, enforces ownership/authorization, exposes stable schemas, and
  owns provider adapters, cache policy, orchestration, and safe error translation.
- Supabase Auth is the intended identity provider; PostgreSQL remains canonical for application
  and curated place data. Direct-client database access is allowed only after reviewed RLS.
- Batch ingestion stages open provider records with provenance before canonical merge. Human
  review resolves ambiguity and corrections.
- Geoapify handles runtime autocomplete/geocoding, not POI discovery, maps, and routing by
  default. openrouteservice handles directions/matrices. FSQ OS/OSM/Wikimedia are ingestion and
  enrichment sources. Open-Meteo and Frankfurter are narrowly scoped feature providers.
- Google Places and Routes remain temporary current adapters until replacements, data backfill,
  attribution, and rollback behavior pass acceptance tests. Map rendering is a separate decision.

## Provider-adapter boundary

Each new adapter should accept application-owned request types and return application-owned
results. Provider response objects must stop at the adapter. A production adapter needs:

1. typed configuration and backend-only secret handling;
2. explicit timeouts and classified errors;
3. tests with representative provider payloads owned by the test suite;
4. provenance and provider identifiers for persisted data;
5. cache/freshness and deletion/update semantics;
6. licensing and attribution behavior documented in
   [APIs and data sources](API_AND_DATA_SOURCES.md).

Changing the selected provider must not silently change a REST contract or canonical record.

## Security boundaries

- Flutter's `API_BASE_URL` is public configuration. Database and provider credentials are
  backend secrets. No real value belongs in source control, docs, URLs in logs, or test fixtures.
- `[IMPLEMENTED]` Local JWT accounts, admin authorization and traveller trip ownership are verified
  server side. Creation rejects client supplied identity. Every trip resource checks its owner;
  admins inspect through read only admin APIs. Token-free traveller requests use the original
  shared guest UUID without a flag. Guest requests cannot access account-owned trips or admin APIs.
  Client `request_id` remains solely a retry identity, with owner checks.
- `[UNKNOWN]` RLS status cannot be inferred from SQLModel. Before any Supabase client accesses
  exposed tables, track and test grants and RLS policies as migrations.
- Imports and admin corrections are privileged operations. They need authentication,
  authorization, audit history, bounded input, dry-run, and reviewed execution before production.
- Preserve legacy identifiers and constraints through reversible migrations and tested backfills.

## Observability expectations

`[IMPLEMENTED]` FastAPI request middleware validates or generates `X-Request-ID`, binds it per
request, returns it in the response, and resets the context after completion. Discover-specific
logs carry correlation through recommendation DB/result events, durable enqueue/lease/provider
category/completion events, image scheduling, and provider cooldowns. Flutter sends the same safe
trip-flow identifier and includes it in cache/synchronization diagnostics. Header values and full
personal payloads are deliberately not logged.

`[PARTIAL]` The log schema covers the repaired Discover pipeline, not every endpoint or batch CLI.
Provider and endpoint metrics, alerting, centralized collection, sampling, and retention policy are
`[UNKNOWN]` until deployment architecture is selected.

## Major gaps between current and target

| Concern | Current | Target |
| --- | --- | --- |
| Identity/authorization | `[IMPLEMENTED]` local JWT signup/login, Flutter role gate, native secure storage, `require_admin`, traveller ownership; `[PARTIAL]` production identity lifecycle | Supabase identity, reset delivery and session revocation infrastructure |
| Trip lifecycle | `[IMPLEMENTED]` authenticated create/read/edit, identity separated offline persistence, device local history, account listing/archive/Trash/copy and private backups; `[PARTIAL]` physical multi device acceptance | complete account trip lifecycle |
| Place acquisition | `[IMPLEMENTED]` durable background Audiala/Geoapify/OSM refresh plus local FSQ importer; `[PARTIAL]` external delivery/deletion lifecycle | reviewed extract ingestion, always-on workers, and optional Wikimedia enrichment |
| Routing | `[IMPLEMENTED]` pairwise matrix estimates, constraint-aware optimizer; real road geometry via openrouteservice/OSRM | provider-neutral openrouteservice directions/matrix and multi-day planning |
| Map | `[IMPLEMENTED]` FlutterMap with OpenStreetMap tiles, markers, and real road-route PolylineLayer | explicit renderer/tiles decision with attribution and offline policy |
| Admin | `[IMPLEMENTED]` authorized admin suite (`/api/admin/*`), POI moderation lifecycle (`ACTIVE`, `HIDDEN`, `RESTRICTED`, `DUPLICATE`, `INVALID`), destination management, trip inspector, report triage, and responsive web dashboard at `/admin` | expanded bulk-moderation tools and offline dataset export |
| Migrations | `create_all` plus SQL scripts | ordered, reversible, tested migration history |
| Operations | `[IMPLEMENTED]` SQL job/cache/image/cooldown summaries and privileged audit; `[PARTIAL]` deployment observability | measured provider health, alerts, retention, backup and incident behavior |

# Admin and moderation architecture note (2026-09-14)

## Integrated mobile admin update, 2026-10-07

### Offline credential entry, 2026-10-13

`[IMPLEMENTED]` Explicit Offline admin sign in validates the public local showcase
credential on the device and enters a distinct `AuthStatus.offlineAdmin` workspace.
It makes no authentication request and persists a versioned mode marker in the existing
native secure store. It has no `AuthSession`, bearer token, or backend ADMIN role.
The local screen reads actual bundled pack metadata, search results, visiting information
and local photos through `CityPackRepository`. Logout clears the marker and navigation.

`[IMPLEMENTED]` Online login and restored server administrators still use live backend
verification. There is no local fallback after an online rejection. `AdminRepository`
rejects local mode before issuing protected requests. `[PARTIAL]` Offline admin does not
manage server users, moderate online places, certify releases or publish canonical data.
See [offline admin login spec](specs/0002-offline-admin-login.md) and
`test/offline_admin_login_test.dart`. This is the user's explicit 2026-10-13 exception to
the postponed general authentication work, not a production identity implementation.

`[IMPLEMENTED]` Auth UI delegates to `AuthController` (ChangeNotifier), `AuthRepository`
and a platform `SessionStore`. `AuthGate` restores sessions first, then constructs the
resolved experience or the existing onboarding story before guest Home for signed-out launches. Its
Navigator key changes on identity transitions, removing the previous navigation history.
Unknown roles fail closed. Native sessions use `flutter_secure_storage`; web sessions are
memory only. Restored admins require `/api/auth/me`; unexpired offline travellers can use
native local packs. Expiry and logout return the traveller entry to guest Home; explicit account
and admin entry retain sign-in. Operation generations stop
late requests from undoing logout, and secure store deletion remains retryable.

`[IMPLEMENTED]` `AdminShell` provides five independent nested navigation stacks, mobile
destinations and a desktop rail. An injectable admin repository supplies paginated HTTP
data and safe errors. Backend `require_admin` checks the live role/activity on every request.
Traveller endpoints use one shared owner guard, including saved places, scheduling, geometry,
weather and replanning. Anonymous requests use the existing guest namespace independently of
authentication settings. This is scoped to traveller APIs. The temporary showcase principal is explicitly opt in and forbidden
in staging/production. The user reaffirmed its fixed local test credentials on 2026-10-12.
It cannot shadow a registered account; registering that email revokes existing demo sessions.
Normal authentication uses registered bcrypt/JWT accounts. Deployment signing keys require at least 32 bytes.

`[IMPLEMENTED]` Native offline trips are stored in account separated SQLite files.
Guest/legacy trips keep the original filename; no legacy row is assigned to a new account.
Canonical packs and their shared read only place database stay independent of account sessions.

`[PARTIAL]` `CityLabService` reads configured immutable DataFactory releases. Existing
DataFactory functions own research priorities, duplicate groups, field validation, release
validation and app pack construction. Its lazy settings are seeded without directory creation;
imports avoid bytecode writes to the sibling checkout. Output is restricted to backend owned
artifacts outside the canonical root and checkout. Reviews are database overlays with release
fingerprints, evidence and audit. Approved corrections export the existing schema 1 patch ZIP.
Canonical apply, image import, release deployment and automatic merge stay in their existing
workflows. Schema 1 City Lab `release.json` supplies reported gate vocabulary and scores
after city/version, score and review/check consistency validation. Its export does not bind
canonical content hashes, so a reported READY does not certify the configured canonical
bytes. Missing, invalid or contradictory evidence returns `NOT_CERTIFIED` with no score.

`[IMPLEMENTED]` The 2026-10-12 Admin Studio refinement loads Overview sources independently,
labels backend/canonical scopes and refresh times, and retains clearly marked stale results
after errors. Navigation initializes sections on first use. Online Place Manager and Place
Reports reuse existing audited APIs; report search/detail and optimistic review revisions
are additive. Unreadable release metadata is excluded with an explicit incomplete-inventory
notice. Admin JSON and media responses from a previous identity are rejected.

`[PARTIAL]` Password reset delivery, production identity/revocation, full observability,
ordered migrations, and physical device secure storage verification remain open. The new
schema is additive with a data preserving archival rollback; no remote migration was applied.
See [report](AUTH_ADMIN_IMPLEMENTATION.md) and [decision](DECISIONS.md#adr-028--integrated-local-jwt-authentication-and-operational-admin).

`[IMPLEMENTED]` The role-based administrative system and web dashboard are documented in
[`ADMIN_ARCHITECTURE.md`](ADMIN_ARCHITECTURE.md). Fast-path candidate discovery, recommendation scoring,
and destination search enforce `Place.moderation_status == 'ACTIVE'`, cleanly excluding restricted
or low-quality POIs without ad-hoc code filtering.

# Core-flow reliability note (2026-09-07)

`[IMPLEMENTED]` The integrated trip execution path is verified in
[`CORE_TRIP_FLOW_RELIABILITY.md`](CORE_TRIP_FLOW_RELIABILITY.md). Map entry reads the persisted itinerary
and never invokes full optimization as a side effect. TripDay data supplies POI weekday context and valid
move targets. Status and partial-move responses are published from the map to the parent itinerary so both
screens share the backend response as their source of truth.

## Bundled city-data loop — 2026-10-04

`[IMPLEMENTED]` Prepared-city services dispatch through `LocalFirstClient` to a read-only
`CityPackRepository`; unsupported cities/server trips retain HTTP. Pack installation verifies assets,
uses versioned atomic SQLite copies and separates enrichment/trip databases. Media uses the existing
fallback library. City Lab patches are base-bound, checksummed and applied to NEW immutable releases.
See [the schema, boundaries and limitations](OFFLINE_CITY_PACK_ARCHITECTURE.md).
`[PARTIAL]` The bounded local greedy scheduler estimates coordinate travel; backend OR-Tools remains
the online solver. Offline map tiles, road routing and weather are not supplied by a city pack.

### Starting point correction (2026-10-04)

`[IMPLEMENTED]` Trip setup asks for one confirmed starting location. Travel method is optional
and does not rewrite searches or invalidate coordinates. Prepared-city location suggestions
include the complete typed contract. Hotel filtering reads the canonical hotel category.
GPS and user-selected coordinates do not depend on geocoding. The point picker uses FlutterMap
with bundled landmark markers and no tile requests, and explicitly explains that roads are absent.
See [verification](OFFLINE_START_LOCATION_FIX.md).

`[IMPLEMENTED]` Android SQLite compatibility: when FTS5 is unavailable, local searches fall back
to parameterized matching over ordinary name, normalized-name and alias columns. Category/hotel
filters, limits and ordering still apply. This path was reproduced on the Android emulator; desktop
SQLite alone did not expose the missing module. The immutable pack does not need replacement.

## Offline route and search correction, 2026-10-04

`[IMPLEMENTED]` LocalItineraryPlanner produces `route_geometry` with `geometry_kind=offline_overview`.
Each populated day starts at the trip's chosen origin and connects non-skipped stops in visit order.
OfflineTripStore derives geometry for both itinerary reads and route-geometry reads, including trips
saved by older APKs. TripMapScreen avoids online tile requests for local trips and displays a labelled
coordinate overview. Its explicit Plan route offline action persists a local itinerary and informs
the parent screen; merely opening a map still does not optimize it.

`[IMPLEMENTED]` Local start search accepts `location_kind=station|airport`, applies transport filters
before pagination, and excludes the airport from station results. Hotel browsing uses raw lodging
categories. Selected-city qualifiers are removed from multi-token searches inside that city pack.
An optional method changes unconfirmed suggestions without invalidating a confirmed starting point.

`[IMPLEMENTED]` Jaipur pack `v5-offline-startpoints-01` adds one source-reviewed station through the
existing immutable City Lab import and app export pipeline. The previous release is preserved.
`[PARTIAL]` These lines are approximate coordinate connections. No offline street tiles, road graph,
turn-by-turn routing or solver parity is added. See [verification](OFFLINE_ROUTE_SEARCH_FIX.md).

## Phase 8 hybrid destination runtime

`[IMPLEMENTED]` Prepared Discover and search read the CityPack and retained SQLite data first.
The Flutter `HybridCityRepository` resolves the backend city separately, publishes runtime
changes to the current screen, and keeps failed or slow requests off the foreground path.
Android validated network events trigger eligible retries. The backend still reports actual
request outcomes separately. The same gateway keeps prepared trips on device.

`[IMPLEMENTED]` Flutter Map renders either live viewport tiles or bounded OpenStreetMap street
linework. Markers, the device location, and itinerary lines are separate layers. A map without
street data still shows its saved places and schematic route. Prepared trips can request a
provider road route for a planned day and reopen validated cached geometry for the same points.
The hosted deployment of the new geometry and map catalog contracts is `[UNKNOWN]`.

`[IMPLEMENTED]` The Assistant uses the Phase 7 deterministic engine with account and context
scoped history on device. Supported place fields can use runtime evidence. Itinerary proposals
go through the existing local preview and confirmation transaction. See the
[Phase 8 audit and acceptance](OFFLINE_INTELLIGENCE_PHASE_EIGHT.md).

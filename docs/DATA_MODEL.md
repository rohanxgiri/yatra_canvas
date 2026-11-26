# Data model

## Copilot trip context and preview receipts, 2026-11-24

[IMPLEMENTED] The assistant reads existing `TripDay`, `SavedPlace` and
`OptimizedRoute` records from the active Discover screen. Its questions and
suggestions are in memory. Local replan previews carry a transient digest
over the current pack revision, route and proposed route. The digest is
checked within the local trip storage transaction. No storage schema changed.

## Signed candidate release receipts, 2026-11-22

[IMPLEMENTED] A local signed statement binds the exact decisions and timestamps
to draft IDs, review plan and canonical release fingerprint. Candidate receipts
record the authenticated curator principal and signature and allowlist digests.
The candidate retains the earlier canonical base and projects through the
existing versioned repair and checksummed app-pack contracts.
[Phase 5 candidate workflow](OFFLINE_INTELLIGENCE_PHASE_FIVE.md)

## Evidence collection and saved review decisions, 2026-11-22

[IMPLEMENTED] Collection manifests bind ordered Wikidata item IDs and job scope
to the canonical release fingerprint. Local evidence receipts retain source
identity, revision, capture time and SHA-256. An optional structured property
scopes a referenced claim to an allowed field. Batch decisions may retain the
curator's decision time and a reason code. The existing repair and CityPack
schemas read earlier artifacts. [Phase 4 review contract](OFFLINE_INTELLIGENCE_PHASE_FOUR.md)

## Field eligibility and source receipts, 2026-11-22

[IMPLEMENTED] The local eligibility artifact lists canonical release
fingerprints, field coverage, overlapping rejection reasons, and current
projection and training decisions. Schema 3 reviews can record an optional
Wikidata revision, snapshot SHA-256 and statement ID. A provenance-only
description approval binds the corroborating source to the exact existing
text, canonical identity and release. On explicit apply, the existing
`field_provenance.json` retains the receipt and reviewer. The additional
review fields share the optional schema 1 assistant sidecar.
[Phase 3 commands and field policy](OFFLINE_INTELLIGENCE_PHASE_THREE.md)

## Reviewed supplemental excerpts, 2026-11-22

[IMPLEMENTED] DataFactory repair ZIP schema 3 binds each field decision to a stable place
ID, a draft digest, and the canonical release fingerprint. Schema 1 and 2 repairs retain
their existing readers. Supplemental fields are stored in canonical
`field_provenance.json` and projected into the optional `details` map of
`assistant_sources.json`. The existing CityPack schema and SQLite tables support
both legacy and supplemental releases. [Phase 2 field contract](OFFLINE_INTELLIGENCE_PHASE_TWO.md)

## Reviewed description provenance, 2026-11-22

[IMPLEMENTED] DataFactory enrichment repair ZIP schema 2 extends the existing base-bound
repair transport for explicitly approved description updates. Ordinary manual repairs remain
schema 1. The canonical release retains a review record in existing `field_provenance.json`
with the evidence, prior and approved values, generation metadata, author and timestamp.

[IMPLEMENTED] The optional version 1 `assistant_sources.json` has `city_id`,
`pack_version` and a `descriptions` map keyed by stable place ID. Each value carries
`description_sha256`, `source_url`, `license`, `attribution`, and `reviewed_at`.
It shares the regular app-pack manifest inventory and checksums. No SQLite or PostgreSQL
migration is required. See [the workflow](OFFLINE_TRAVEL_INTELLIGENCE.md).

Last reviewed: 2026-09-27

The source of truth for the current schema is `backend/app/models/entities.py` and
`backend/app/models/admin_operations.py` and `backend/app/models/account_library.py`. This document
describes those SQLModel tables and the tracked SQL scripts; it does not assert what exists in
an uninspected production database.

## Account library additions, 2026-11-15

`[IMPLEMENTED]` These private tables enable PostgreSQL RLS and revoke `PUBLIC`, `anon`
and `authenticated` privileges; there are no direct client policies. This applies to
both the forward script and fresh metadata creation. The explicitly authorized release
applied the additive migration after a private application-schema backup and isolated
PostgreSQL checks. Existing application row counts were preserved. See
[release verification](RELEASE_2026-11-15.md), which supersedes the earlier unapplied notes.

`[IMPLEMENTED]` `account_preferences` is keyed by registered `users.id` and contains
JSON `favorites` (destination names), JSON `interests`, `pace` and integer `revision`.
Native secure caches use separate keys for each account and for guests.

`[IMPLEMENTED]` `account_trip_entries` has a composite `(user_id, trip_id)` primary key.
Columns are `state` (active, archived, deleted), optional `title`, optional JSON `payload`,
integer `revision`, optional `copied_from` and timezone aware `updated_at`. Canonical
trip UUID strings refer to the owner's existing Trip. Prepared city snapshots use
`offline_UUID` and require no canonical City/Place rows. Private payloads retain request,
trip, days, saved, route, stale and pack_version. Snapshots allow 1 to 30 days, at most
50 saved places and 2,000,000 UTF-8 JSON bytes. Trip/day references are checked before
storage and import. Local `_library` metadata is excluded from uploaded snapshots.

`[IMPLEMENTED]` Trash preserves underlying rows and IDs. Copies receive new identities,
preserve selections/locks/preferences and clear itinerary execution. Existing guests and
legacy nullable fields are preserved. This supersedes earlier open account lifecycle
statements below. `[IMPLEMENTED]` The authorized release applied `add_account_library.sql`
as recorded above. Other deployments require separate review/application. Its rollback
renames tables to archives; restore archived names before re-enabling the feature.
See [implementation evidence](ACCOUNT_LIBRARY_IMPLEMENTATION.md) for the preceding repository stage.

## Current relationship map

```mermaid
erDiagram
    CITY ||--o{ PLACE : contains
    CITY ||--o{ CITY_SOURCE : identified_by
    CITY ||--o{ CITY_CATEGORY_CACHE : caches
    CITY ||--o{ PLACE_REFRESH_JOB : coordinates
    CITY ||--o{ TRIP : destination
    CITY ||--o{ PLACE_IMPORT_REVIEW : scopes
    PLACE ||--o{ PLACE_SOURCE : has
    PLACE ||--o{ PLACE_OPENING_HOURS : has
    PLACE ||--o{ PLACE_CATEGORY : classified_by
    PLACE ||--o{ PLACE_TAG : tagged
    PLACE ||--o| PLACE_IMAGE_CACHE : image_state
    TRIP ||--o{ TRIP_PREFERENCE : has
    TRIP ||--o{ TRIP_DAY : configures
    TRIP ||--o{ USER_SAVED_PLACE : selects
    PLACE ||--o{ USER_SAVED_PLACE : selected
    TRIP_DAY ||--o{ USER_SAVED_PLACE : locks
    TRIP ||--o{ ROUTE_MATRIX_CACHE : caches
    TRIP ||--o{ TRIP_ITINERARY : plans
    PLACE ||--o{ TRIP_ITINERARY : visits
```

SQLModel relationship properties are not declared; the diagram reflects explicit foreign keys.
Deletion behavior must not be assumed except where an `ondelete` action is explicitly declared.

## Canonical and supporting entities

| Table/model | Status | Purpose and important constraints |
| --- | --- | --- |
| `cities` / `City` | `[IMPLEMENTED]` in model/tests and configured development database | Canonical destination name/state/country and coordinates. Destination flags `is_enabled`, `is_featured`, `is_popular`, `display_order`, nullable `image_url`, and `description` govern destination promotion and availability. Nullable indexed `google_place_id` remains a legacy compatibility field. Unique expression index `uq_cities_normalized_identity` enforces one canonical row per trimmed, case-insensitive `(name, state, country)` identity; coordinate checks apply. |
| `city_sources` / `CitySource` | `[IMPLEMENTED]` in model/API/tests and configured development database | Provider city identity separated from the canonical city. Unique `(source, external_city_id)` prevents provider identity duplication, while `city_id` cascades on canonical city deletion. `last_seen_at` records the most recent observed identity. |
| `places` / `Place` | `[IMPLEMENTED]` | Canonical curated POI tied to a city, with category, coordinates, optional rating, review count, feature flags, `wikidata_id`, `importance_score`, `moderation_status` (`ACTIVE`, `HIDDEN`, `RESTRICTED`, `DUPLICATE`, `INVALID` with check constraint `ck_places_moderation_status`), `opening_hours_status` (`KNOWN`, `CLOSED`, `UNKNOWN` with check constraint `ck_places_opening_hours_status`), preserved `raw_opening_hours`, `last_fetched_at`, and `created_at`. Rating/review and coordinate checks apply. Moderation status filters out ineligible places from candidate discovery, recommendation scoring, and manual search. |
| `users` / `User` | `[IMPLEMENTED]` | Registered user account storing unique lowercase `email`, `name`, salted `password_hash` (bcrypt), `role` (`USER`, `ADMIN` with check constraint `ck_users_role`), `is_active` boolean, `created_at`, and `updated_at`. Governs JWT bearer authentication and role-based endpoint authorization. |
| `place_reports` / `PlaceReport` | `[IMPLEMENTED]` | User/traveler place issue reports tied to `places.id` and optional `users.id`. Stores issue `reason` (`permanently_closed`, `restricted_facility`, `duplicate`, `wrong_category`, etc.), optional `details`, workflow `status` (`OPEN`, `REVIEWING`, `RESOLVED`, `REJECTED` with check constraint `ck_place_reports_status`), optional `admin_notes`, `created_at`, and `updated_at`. |
| `place_opening_hours` / `PlaceOpeningHours` | `[IMPLEMENTED]` in model/tests and configured development database | Normalized daily opening hours tied to `places.id` with `ondelete="CASCADE"`. Stores `day_of_week` (0=Monday .. 6=Sunday), `status` (`KNOWN`, `CLOSED`, `UNKNOWN`), `intervals` JSON, `created_at`, and `updated_at`. Check constraints enforce the day range and valid status. Unique constraint `uq_place_opening_hours_place_day` guarantees one schedule row per day per canonical place. The update timestamp is written on insert and refresh and feeds exact weekday interval domains in the day-aware optimizer. |
| `city_category_cache` / `CityCategoryCache` | `[IMPLEMENTED]` | One row per city/category with `last_fetched_at` and required `expires_at`; prevents unnecessary nearby refresh. |
| `place_refresh_jobs` / `PlaceRefreshJob` | `[IMPLEMENTED]` in model/tests and configured development database | One durable row per `(city_id, versioned_category)`. `queued`/`running`/`completed`/`failed` state, an expiring owner lease, attempts, completion/error timestamps, and a unique constraint provide atomic multi-worker refresh ownership and crash recovery without changing POI display eligibility. |
| `place_tags` / `PlaceTag` | `[IMPLEMENTED]` | Application tags unique per place/tag pair. |
| `place_sources` / `PlaceSource` | `[IMPLEMENTED]` | Provider provenance and external identity. Unique per place/source and globally per source/external ID. Stores `wikidata_id`, source URL, licence identifier, address/contact/social fields, preserved `raw_opening_hours`, provider lifecycle dates, unresolved flags, fetch/import timestamps. |
| `place_image_cache` / `PlaceImageCache` | `[IMPLEMENTED]` schema and service; migration not applied by repository work | One durable normalized image-resolution row per canonical place, keyed by unique `place_id`. Stores provider/place ID, normalized category, URL/thumbnail, source/attribution/author/license metadata, `resolved`/`not_found`/`failed` status, fetch/expiry timestamps, and bounded failure reason. Provider/status checks and unique `place_id` prevent ambiguous active cache rows. New provider/media identity on `PlaceSource` invalidates the row so an earlier negative result can be retried. UI fallback graphics are never stored as authentic URLs. |
| `provider_cooldowns` / `ProviderCooldown` | `[IMPLEMENTED]` in model/tests; deployment application `[PARTIAL]` | One provider-wide durable cooldown row. Stores the triggering host, cooldown deadline, bounded reason, observed `Retry-After`, and timestamps so separate backend workers suppress Wikimedia requests after a 429. It contains no POI or image metadata. |
| `place_categories` / `PlaceCategory` | `[IMPLEMENTED]` | Provider-specific category ID/label and creation timestamp, unique for place/source/external category. |
| `place_import_reviews` / `PlaceImportReview` | `[IMPLEMENTED]` schema, `[PARTIAL]` workflow | One review per provider/external place ID. Status is `pending`, `resolved`, or `ignored`; stores candidates, match evidence, and a source snapshot. No connected admin endpoint/UI action exists. |
| `trips` / `Trip` | `[IMPLEMENTED]` guest and authenticated create/get/patch; `[PARTIAL]` lifecycle | `POST /trips` uses the original server-owned shared guest UUID when no token is supplied, or the verified JWT traveller account. No guest flag is required. `request_id` supports owner checked idempotent retries. Guest requests cannot access account-owned trips. Legacy UUIDs are preserved without reassignment. Traveller list/delete and history UI remain open. |
| `trip_days` / `TripDay` | `[IMPLEMENTED]` schema, create, get, and patch APIs | Individual configurable trip days tied to `trips.id` with `ondelete="CASCADE"`. Stores `day_number`, `date`, `day_type` (`FULL_DAY`, `HALF_DAY`, `REST`, `TRAVEL`), optional touring window (`start_time`, `end_time`), and `created_at`. Unique constraint `uq_trip_days_trip_day_number` enforces unique `day_number` per trip. Check constraints enforce `day_number > 0` and valid `day_type`. Automatically generated on trip creation and date updates. Protected against changing to `REST` or removing the sightseeing window when places are locked to the day. Protected against destructive duration reduction when scheduled `TripItinerary` visits exist or when places are locked to eliminated days. Active records supply optimizer route windows and original output day numbers. |
| `trip_preferences` / `TripPreference` | `[IMPLEMENTED]` schema/create/edit path | The trip-create and trip-edit transactions store unique purposes with weight 2.0 and secondary preferences (pace, budget, transport, extra interests) with weight 1.0 as generic weighted preference rows, unique per trip/preference. These weights inform recommendation relevance scoring and ranking. Also stores `ignore_weather_advisories` to suppress future weather advisories for the trip. |
| `user_saved_places` / `UserSavedPlace` | `[IMPLEMENTED]` API | Unique trip/place selection with `custom_order`, `priority`, `is_locked` (ordering/solver lock), `must_visit`, `notes`, `assignment_mode` (`AUTO` \| `LOCKED`), and nullable `assigned_day_id` (foreign key to `trip_days.id`). Database check constraints enforce `assignment_mode IN ('AUTO', 'LOCKED')` (`ck_user_saved_places_assignment_mode`) and consistency (`ck_user_saved_places_assignment_consistency`): `AUTO` requires null `assigned_day_id`, while `LOCKED` requires non-null `assigned_day_id`. In `AUTO` mode, itinerary optimization chooses an active sightseeing day. In `LOCKED` mode, the place is pinned to a specific active non-`REST` day with a usable sightseeing window belonging to the same trip. Native vehicle-domain constraints enforce assignments; infeasible locks become explicit unscheduled results. |
| `route_matrix_cache` / `RouteMatrixCache` | `[IMPLEMENTED]` | Per-trip directed pair/mode cache with place IDs or coordinate snapshots. The normal path stores approximate offline costs under `local_estimate`; legacy Google rows remain distinguishable by mode. Selectively purged: start-location edits purge only start-related pairs (`start_only`), preserving valid place-to-place legs; destination edits purge all rows (`all`). |
| `trip_itinerary` / `TripItinerary` | `[IMPLEMENTED]` | Unique visit order per trip/day, calculated planned arrival/departure times, prior-leg metrics, and execution lifecycle status (`status`: `PLANNED`, `COMPLETED`, `MISSED`, `SKIPPED`, default `'PLANNED'`, governed by check constraint `ck_trip_itinerary_status`). Populated by `RouteOptimizationService` with default `'PLANNED'`. Visit duration is derived by the shared category estimator; known-hours state and unscheduled reasons are response metadata, not persisted columns. Status updates (`PATCH /trips/{trip_id}/itinerary/stops/{stop_id}` or `places/{place_id}`) persist immediately. Moving a place (`POST /trips/{trip_id}/itinerary/move-place`) validates target feasibility, re-optimizes affected suffixes while keeping completed prefixes strictly immutable, and leaves unrelated days untouched. |

`place_image_cache` is the media-resolution cache; there is no separate provider-job or map table.
Currency has been removed from the roadmap. Weather forecasts use in-memory TTL caching and do
not require persistent database tables.

Authentication and role authorization `[IMPLEMENTED]` use JWT and bcrypt `User` accounts (`USER`, `ADMIN`) for optional accounts and protected administration. Online guest trips require neither a token nor `ALLOW_DEV_GUEST`. Guest online trips share the original guest namespace; this is not private account storage. Offline native guests keep the original device SQLite file.

The FSQ importer currently auto-attaches only when normalized name and broad category agree and
there is exactly one nearby candidate inside the configured distance. Ambiguous, conflicting, or
multiple candidates produce a `PlaceImportReview`; importing does not overwrite curated canonical
fields. Repeat FSQ IDs update source metadata. This is a conservative first-pass deduplication
strategy, not a general entity-resolution system.

`PlaceSource.licence_identifier`, `source_url`, provider lifecycle dates, `unresolved_flags`,
`last_fetched_at`, and `imported_at` must be preserved when extending ingestion. New providers
must not reuse another provider's identifier namespace.

## Verification state

`[IMPLEMENTED]` Account profile editing (2026-11-14) reuses `users.name` and
`users.updated_at`. `PATCH /api/auth/me` derives the account from the verified bearer
token and accepts only a nonblank name of at most 120 characters. Email, ID, role,
activity and password fields are rejected. No table or migration is added. Guest
display names and travel pace remain presentation state rather than synced profile fields.

`[PARTIAL]` Import ambiguity has explicit review status in `PlaceImportReview`, but `Place` has
no overall verification state, reviewer, review timestamp, correction history, or field-level
provenance. `[IMPLEMENTED]` Admin reviews and actor/before/after audit now live in separate tables.
An overlay is a human review of a release, not canonical publication or automatic verification.
Do not describe canonical places as human verified merely because an import record matched.

Planned verification additions must define whether verification applies to an entire place or
individual fields, keep an audit history, and reference the supporting sources. They require a
forward migration, rollback/data-preservation plan, admin authorization, and tests.

## Legacy Google identifiers

- `City.google_place_id` is nullable. The normal destination flow can resolve a city without it
  by exact normalized name/state/country matching, while legacy Google endpoints still use it.
  Preserve both the column and `uq_cities_google_place_id` until Geoapify/canonical city
  identifiers are backfilled, duplicate handling is reviewed, and rollback is tested.
- Google POI IDs belong in `PlaceSource(source="google", external_place_id=...)`, not a new
  canonical `Place` column.
- OpenStreetMap POIs use `PlaceSource(source="openstreetmap", external_place_id="type/id")`
  with their element URL and `ODbL-1.0` licence identifier.
- Audiala POIs use `PlaceSource(source="audiala", external_place_id="Q...")` with their Wikipedia
  URL and `CC BY 4.0` licence identifier.
- Both `Place` and `PlaceSource` support an optional indexed `wikidata_id` for deterministic
  cross-provider canonical place identity resolution.
- Start-location provider IDs are stored on `Trip` with their provider name. They are not a
  canonical place foreign key.

Removing a Google integration does not authorize dropping historical IDs. Retain them as legacy
provenance unless policy requires deletion and a reviewed migration defines it.

## Timestamp and expiry semantics

| Field | Current meaning |
| --- | --- |
| `Place.last_fetched_at` | Last provider-backed refresh applied to that canonical place when the service sets it; nullable and not a universal verification timestamp. |
| `PlaceSource.last_fetched_at` | When YatraCanvas last fetched/imported that source representation. |
| `PlaceSource.imported_at` | When the source link was first represented in this schema; importer updates do not redefine provider creation time. |
| `PlaceSource.source_date_*` | Provider-declared creation/refresh/closure dates, not YatraCanvas timestamps. |
| `CityCategoryCache.last_fetched_at` | Last successful refresh attempt recorded for that city/category. |
| `CityCategoryCache.expires_at` | When the discovery cache should be refreshed. Stored canonical rows are not automatically deleted at expiry. |
| `RouteMatrixCache.calculated_at` | When the matrix leg was written from a route calculation. |
| `RouteMatrixCache.expires_at` | Current traffic-duration freshness boundary. Static distance/duration may still be used during an outage when every required leg exists. |
| `PlaceImportReview.updated_at` | Last importer update to the review row; it is not a human-review audit trail. |
| `PlaceImageCache.fetched_at` | Last completed provider-chain resolution attempt for the place. |
| `PlaceImageCache.expires_at` | Refresh boundary: successful rows use the long TTL; not-found and failed rows use shorter configured TTLs. A stale resolved image may still be served while refresh is scheduled. |

Geoapify's autocomplete cache is in memory and therefore has no table timestamp.

## Flutter recommendation snapshot cache

`[IMPLEMENTED]` As of 2026-10-14, the existing native `trips(id,payload)` store also supplies
up to 100 recent local history drafts ordered by SQLite row ID. It reuses `payload.trip`,
including original `request_id`, destination and dates. History reads the existing account
file and never assigns guest records to another identity. No SQLite format, backend table,
city identity or migration is changed. `[PARTIAL]` Remote trip listing/sync remains absent.

### Native offline admin mode marker, 2026-10-13

`[IMPLEMENTED]` The existing native secure session key may contain the distinct object
`{"mode":"offline_admin","schema_version":1}` after explicit local credential login.
It contains no password, token, user UUID or server role. Unknown marker versions fail
closed. Ordinary account records retain the existing `AuthSession` JSON contract.
Logout removes the marker. Installed pack SQLite remains read only and has no schema
change. No backend table, migration or canonical record is changed by this mode.

`[IMPLEMENTED]` This is device-local cache data, not canonical PostgreSQL schema. Flutter uses a
SQLite `recommendation_snapshots` table keyed by a stable city/trip-profile hash. Each row stores a
renderable recommendation JSON payload, `saved_at`, `last_validated_at`, and `schema_version`.
Entries are fresh for 24 hours, stale-usable for seven days, and removed after 30 days; incompatible
schema versions are discarded. Selected trip places remain authoritative backend records and are
not owned by this snapshot.

## Current migration state

### Admin review and audit additions, 2026-10-07

`[IMPLEMENTED]` `admin_audit_events` stores UUID identity, timestamp, actor UUID, action,
entity type/ID, optional city identity, before/after JSON and bounded reason. API mutations
append audit in the same database transaction. There is no audit update/delete API.
`[PARTIAL]` Database role grants/retention/append-only enforcement need deployment review.
The actor has no foreign key so historical audit survives account lifecycle changes and the
explicit local showcase principal remains ephemeral. Its audit identity is distinct from real
accounts. No table or migration changed in the 2026-10-12 refinement.

`[IMPLEMENTED]` Report updates may include `expected_updated_at`; place moderation may
include `expected_moderation_status`. PostgreSQL locks the row before comparison and audit.
Stale decisions return 409 without a mutation or audit event. Legacy API clients retain their
existing contract; the new Flutter forms always supply the loaded revision/state.

`[IMPLEMENTED]` `admin_reviews` stores release key, entity type/ID, canonical city identity,
base fingerprint, QA/research status, changes/base values JSON, notes/evidence URL, actor and
updated timestamp. A unique `(release_key, entity_type, entity_id)` owns one current overlay.
Provider provenance and canonical release files remain immutable. Approved research/place
corrections can be exported together; conflicting values or excluded targets block export.
QA exclusions are review decisions; the existing DataFactory UPDATE patch has no exclusion
operation, so exclusions are not silently applied to a canonical release.

| Script | Purpose |
| --- | --- |
| `backend/sql/add_admin_operations.sql` | Additive audit/review tables and indexes; no legacy user/trip/place changes |
| `backend/sql/rollback_admin_operations.sql` | Rename to archive tables after removing only their secondary indexes; preserve every review/audit row |

Apply after the existing account foundation in a controlled deployment. Stop writes, review a
backup and existing archives before rollback. Restore by renaming archives back and running
the forward script to restore indexes. An existing archive causes rollback to fail rather
than overwrite it. Scripts were checked on disposable SQLite for data preservation and with
the PostgreSQL parser for syntax. `[PARTIAL]` Live PostgreSQL deployment verification remains
open. Repository work did not apply these scripts to any remote database.

`[PARTIAL]` Explicit development/test databases receive SQLModel metadata through `create_all`. Existing and deployed databases need
reviewed SQL changes because `create_all` does not alter columns or constraints. Tracked scripts:

The authoritative dependency order and the latest configured-database audit are recorded in
[`backend/sql/README.md`](../backend/sql/README.md). Do not execute this directory alphabetically.

| Script | Direction / rollback state |
| --- | --- |
| `backend/sql/add_cities_google_place_id_unique.sql` | Forward; no dedicated rollback script |
| `backend/sql/add_place_sources_external_id_unique.sql` | Forward; no dedicated rollback script |
| `backend/sql/add_fsq_geoapify_foundation.sql` | Forward |
| `backend/sql/rollback_fsq_geoapify_foundation.sql` | Reviewed rollback paired with the FSQ/Geoapify foundation |
| `backend/sql/add_route_matrix_priorities_start_location.sql` | Forward; no dedicated rollback script |
| `backend/sql/repair_current_schema_parity.sql` | Transactional forward parity repair; recovery is roll-forward or verified backup restore after new-column writes |
| `backend/sql/add_places_canonical_wikidata.sql` | Forward; adds `wikidata_id` columns, indices, and non-destructive backfill for Audiala places/sources |
| `backend/sql/add_places_importance_score.sql` | Forward; adds `importance_score` column, range check constraint (0..1), and index on places |
| `backend/sql/add_trip_days_foundation.sql` | Forward; adds `trip_days` table, foreign key cascade, unique constraint, check constraints, and safe backfill for existing trips |
| `backend/sql/rollback_trip_days_foundation.sql` | Reviewed rollback paired with the trip_days foundation |
| `backend/sql/add_places_opening_hours.sql` | Forward; adds `place_opening_hours` table, `opening_hours_status` & `raw_opening_hours` columns to `places` and `place_sources`, check constraints, indexes, and unique constraint |
| `backend/sql/rollback_places_opening_hours.sql` | Reviewed rollback paired with the opening hours foundation |
| `backend/sql/add_trip_itinerary_status.sql` | Forward; adds `status` VARCHAR(20) NOT NULL DEFAULT 'PLANNED' to `trip_itinerary`, backfill, and check constraint `ck_trip_itinerary_status` |
| `backend/sql/rollback_trip_itinerary_status.sql` | Reviewed rollback paired with the itinerary status migration |
| `backend/sql/add_admin_auth_and_moderation.sql` | Forward; adds `users`, `place_reports` tables, destination promotion columns to `cities`, `moderation_status` column and check constraint to `places` |
| `backend/sql/rollback_admin_auth_and_moderation.sql` | Reviewed rollback paired with admin auth, moderation, and destination management |
| `backend/sql/add_place_image_cache.sql` | Forward; adds the durable normalized positive/negative/failure image cache and indexes |
| `backend/sql/rollback_place_image_cache.sql` | Destructive reviewed rollback paired with the image cache; drops cached metadata only, not canonical places |
| `backend/sql/add_place_refresh_jobs.sql` | Additive forward change; creates only durable city/category refresh job and lease state |
| `backend/sql/rollback_place_refresh_jobs.sql` | Destructive reviewed rollback paired with refresh coordination; drops job history only, not POIs or cache rows |
| `backend/sql/add_provider_cooldowns.sql` | Additive forward change; creates shared provider backoff state used before Wikimedia requests |
| `backend/sql/rollback_provider_cooldowns.sql` | Destructive reviewed rollback paired with provider backoff; drops cooldown history only |
| `backend/sql/add_place_opening_hours_updated_at.sql` | Additive forward change; adds the missing non-null update timestamp with a safe `NOW()` default for existing rows |
| `backend/sql/rollback_place_opening_hours_updated_at.sql` | Metadata rollback; drops only the added update timestamp |
| `backend/sql/add_city_identity_and_sources.sql` | Data-preserving forward repair; creates provider city identities, reassigns dependent rows, consolidates duplicate normalized cities, and adds the canonical identity index |
| `backend/sql/rollback_city_identity_and_sources.sql` | Structural rollback only; merged duplicate cities require a reviewed backup to restore |

No ordered/versioned runner records which scripts ran. A read-only 2026-09-01 audit found the
configured remote catalog compatible with current model metadata, but its environment
classification, migration actor, backup status, write behavior, and RLS parity remain `[UNKNOWN]`.
See `docs/CURRENT_SYSTEM_VERIFICATION.md` for the before/after mismatch inventory.

### Configured database re-audit — 2026-09-07

`[PARTIAL]` A read-only transaction confirmed that the historical route, provider, canonical-place,
importance, TripDay, saved-place assignment, opening-hours, and itinerary-status changes are present.
All 22 trips have their expected 80 TripDay rows, and all 100 saved-place rows satisfy assignment
consistency. The three opening-hours source/canonical columns, their checks, the opening-hours foreign-key
cascade, and the `trip_itinerary.status` column/check match the current models. All 1,265 existing places
have the safe `UNKNOWN` opening-hours default, and all 92 existing itinerary rows have the `PLANNED`
status backfill.

The target is a remote Supabase database containing application data. Its development/staging/production
classification and recovery point remain `[UNKNOWN]`; the execution actor for the now-applied final two
migrations cannot be attributed from repository evidence. RLS is
enabled on every public application table, no public policies exist, and the configured `postgres` role
bypasses that boundary. The repository model maps both the established `PlaceCategory.label` contract
and the historical `place_categories.created_at` timestamp, matching the live catalog, original
migration, and importer.

### Configured database cache/persistence audit — 2026-09-27

`[IMPLEMENTED]` Before deployment, a transactionally consistent database-side recovery snapshot
was recorded in schema `migration_backup_20260927t121718z` for the eight affected canonical and
dependent tables. Its verified manifest contained 28 cities, 2,625 places, 94 trips, 0 import
reviews, 1 city source, 133 category-cache rows, 57 refresh jobs, and 651 opening-hour rows.

The city identity and opening-hour parity migrations were then applied together in one guarded
transaction. A fresh connection confirmed 27 canonical cities, 24 city sources (23 legacy IDs
backfilled and one existing provider source), zero duplicate normalized identities, the unique
`uq_cities_normalized_identity` index, and a non-null `place_opening_hours.updated_at` column for
all existing rows. Subsequent real refreshes increased opening-hour rows from 651 to 735, with no
null timestamps and no `UndefinedColumn` failure. The database-side snapshot is a migration
rollback point, not a substitute for a platform-level disaster-recovery backup.

## Migration and rollback expectations

1. Introduce an ordered migration tool before the next schema feature; include an immutable
   version identifier and local/test execution path.
2. Every database change must document preconditions, data backfill, indexes/constraints,
   forward verification, rollback or roll-forward recovery, and data-loss risk.
3. Additive nullable changes are preferred during provider migration. Backfill and verify before
   making fields required or removing legacy data.
4. A destructive rollback must never be automatic. Take a reviewed backup and prove restore in
   a non-production environment.
5. RLS/grants are schema code and must be versioned and tested if Supabase clients are introduced.
6. Keep SQLModel metadata and migration DDL synchronized in the same change.

`[PLANNED]` Likely future entities include an application profile linked to Supabase Auth,
full canonical field/source verification history, ingestion runs, and provider-aware weather/rate
caches. Their exact schemas are deliberately not invented here.
# Core-flow integrity verification (2026-09-07)

`[IMPLEMENTED]` End-to-end tests verify Trip, TripDay, UserSavedPlace, TripItinerary, Place,
PlaceOpeningHours, and RouteMatrixCache together. COMPLETED and SKIPPED are terminal itinerary states;
MISSED may become SKIPPED or be moved. A successful move atomically updates the affected source and target
days, preserves completed prefixes and unrelated days, and updates the saved-place day lock. A rejected
move leaves all persisted rows unchanged. Full evidence and remote-schema caveats are recorded in
[`CORE_TRIP_FLOW_RELIABILITY.md`](CORE_TRIP_FLOW_RELIABILITY.md).

## Bundled city-data loop — 2026-10-04

`[IMPLEMENTED]` The app runtime projection adds name/aliases/normalized-name FTS5 and indexed
category/media/hours state to the existing DataFactory SQLite schema. `manifest.json` records source
fingerprint/version, schema, city, counts, exact inventory and SHA-256 hashes. Canonical provenance
is not duplicated into ordinary app rows. Runtime enrichment is `enrichment(place_id,payload,expires_at)`;
local trip persistence is `trips(id,payload)` in a separate DB. This is an app-local schema change,
not a backend/production migration. Hours expose VERIFIED, UNVERIFIED and UNKNOWN independently of
the legacy UI KNOWN/UNKNOWN flag. See [offline schema](OFFLINE_CITY_PACK_ARCHITECTURE.md).

### Starting point compatibility (2026-10-04)

`[IMPLEMENTED]` Existing `start_location_type`, name, coordinates and provider identity hold
the selected origin. A user-selected map point uses `custom` without invented provider identity.
When a user selects GPS, a hotel or a custom point, the required legacy `arrival_place` and arrival
coordinates receive that same confirmed origin. No backend schema or migration changed. Arrival
method remains optional draft UI state, as before it is not persisted by the trip API.

## Offline route overview and station addition, 2026-10-04

`[IMPLEMENTED]` The client TripRouteGeometry model has `geometryKind`, defaulting to `road` for
existing online payloads. Local payloads use `offline_overview`; coordinates describe visit-order
connections, without road-distance or road-duration metadata. Geometry is derived from persisted
saved-place coordinates and itinerary ordering. No backend or runtime SQLite migration is needed.

`[IMPLEMENTED]` New immutable Jaipur release `v5-offline-startpoints-01` contains 685 records.
`yc_in_rj_jaipur_jaipur_junction_railway_station` is a transport/railway_station record with aliases
including Jaipur railway station and Jaipur train station. Its name/coordinates are source-backed;
hours and photos remain unknown. Existing IDs and 18 bundled photos are retained. The previous
release fingerprint is verified unchanged in [the audit](verification/jaipur-start-station-source.json).

## Phase 8 device data

`[IMPLEMENTED]` Version 3 of `yatracanvas_enrichment.sqlite` adds `runtime_places`,
`runtime_identities`, `assistant_history`, `road_geometry`, and `runtime_sync`. The additive upgrade preserves
version 1 enrichment rows. Provider aliases are city scoped, and bundled canonical IDs remain
the primary IDs for matched rows. Runtime values retain source and retrieval time. Retained
values can be read offline after their refresh deadline. Immutable packs and saved trip
databases use their existing schemas.

`[IMPLEMENTED]` Verified map packages use a catalog with a region, version, size, bounds,
SHA-256 and license. The app validates downloaded bytes before switching the installed version.
Recognized licensed Commons images are stored in a separate bounded device cache. Map and
image files live outside SQLite. No server database migration is involved.

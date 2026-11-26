# APIs and data sources

## Local replan preview, 2026-11-24

[IMPLEMENTED] The Flutter client handles the existing replan preview and apply
paths locally for offline trip IDs. The preview returns the planner's
`added_places`, `removed_places` and `moved_places` and an optional
`local_preview_token`. The Discover confirmation passes that token back to
local apply. A changed pack or itinerary that alters the reviewed proposal
returns HTTP 409 before persistence. The hosted FastAPI contract is unchanged.
[Phase 7 verification](OFFLINE_INTELLIGENCE_PHASE_SEVEN.md)

## Canonical source identity corroboration, 2026-11-22

[IMPLEMENTED] DataFactory replay accepts a linked OpenStreetMap node, way or
relation ID as corroboration when names differ. It requires the existing
canonical source record, an unambiguous corresponding Wikidata property,
and coordinates within 100 m. It retains the identity basis in diagnostics.
[Node ID](https://www.wikidata.org/wiki/Property:P11693) ·
[Way ID](https://www.wikidata.org/wiki/Property:P10689) ·
[Relation ID](https://www.wikidata.org/wiki/Property:P402)

## Archived listing evidence, 2026-11-22

[IMPLEMENTED] DataFactory can explicitly request a Wikivoyage revision at or
before a stored legacy retrieval timestamp. A linked listing ID, identity
check, source revision, and text match are required for source support. These
receipts remain local evidence for rights and curator review.
[MediaWiki Revisions API](https://www.mediawiki.org/wiki/API:Revisions) ·
[Wikimedia Terms of Use](https://foundation.wikimedia.org/wiki/Policy:Terms_of_Use) ·
[Phase 4 source handling](OFFLINE_INTELLIGENCE_PHASE_FOUR.md)

## Wikidata evidence capture, 2026-11-22

[IMPLEMENTED] DataFactory can explicitly fetch public Wikidata entity JSON with
the configured project User-Agent. It caches HTTPS responses with a revision,
retrieval timestamp, and digest. Replay checks the canonical QID, name or alias,
and coordinates before creating local proposals. The app and Lab read local
artifacts. [Wikidata data access](https://www.wikidata.org/wiki/Wikidata:Data_access),
[Wikidata licensing](https://www.wikidata.org/wiki/Wikidata:Licensing),
[source rights and workflow](OFFLINE_INTELLIGENCE_PHASE_THREE.md)

## Offline enrichment batches, 2026-11-22

[IMPLEMENTED] The local DataFactory batch CLI reads operator-supplied evidence and
checkpoints deterministic proposals. The Lab imports and exports local review
artifacts. Flutter reads approved supplemental excerpts from bundled packs. No
backend endpoints are required. [Source policy and commands](OFFLINE_INTELLIGENCE_PHASE_TWO.md)

## Offline travel intelligence, 2026-11-22

[IMPLEMENTED] The offline assistant makes no HTTP requests. DataFactory offers a separate,
explicitly selected teacher for per-place description drafting. By default the CLI uses
local evidence text and makes no provider calls. The free-only adapter remains controlled
by DataFactory's existing account confirmation and limits. The loopback adapter uses a
configured OpenAI-compatible chat-completions URL with no redirects or system proxy.
Its protocol was checked against the [llama.cpp server documentation](https://github.com/ggml-org/llama.cpp/tree/master/tools/server)
on 2026-11-22 and tested with an in-memory transport. Live interoperability and provider
cost/throughput remain [UNKNOWN]. See [source policy](OFFLINE_TRAVEL_INTELLIGENCE.md).

Last reviewed: 2026-09-27

Last verified: 2026-09-20 for Wikimedia Action API rate limits/etiquette; 2026-09-18 for
Geoapify Place Details, Wikimedia image metadata, and Foursquare
Place Search/Photos; 2026-09-06 for Geoapify autocomplete/places, Audiala, and
OpenStreetMap/Overpass; 2026-08-31 for other provider rows

Provider behavior, pricing, quotas, schemas, and policies are volatile. The facts below were
checked against the linked official pages on the stated date; re-check them before launch or a
provider change. `[PLANNED]` entries are not configured or callable in this repository.

`[IMPLEMENTED]` Discover browser response contract, 2026-10-12: existing allowed browser
origins can read `X-Request-ID`, `X-Refresh-State`, `X-Stale-Categories` and `X-Next-Cursor`
through CORS. `scheduled` means the existing background enqueue has been dispatched; Flutter
treats it as active preparation and uses its existing bounded retries. This does not expose
authentication headers or change place acquisition, provider configuration or authorization.

## Operational matrix

### Account library API, 2026-11-15

`[IMPLEMENTED]` Private account tables also deny direct Supabase client-role access;
FastAPI remains the account boundary. Reviewed against
[Supabase RLS documentation](https://supabase.com/docs/guides/database/postgres/row-level-security)
on 2026-11-15. Local JWT accounts are not Supabase `auth.uid()` principals.

`[IMPLEMENTED]` These application routes require a bearer token for a live registered
USER. Guests receive 401, other roles 403, and other owners' trip IDs 404. Identity and
role never come from request bodies. No external provider is involved.

| Endpoint | Contract |
| --- | --- |
| `GET /api/account/preferences` | favorites, interests, pace and revision; defaults at revision 0 |
| `PATCH /api/account/preferences` | expected_revision and optional favorites (up to 200), interests (up to 30), pace (Relaxed, Balanced, Packed). Names are trimmed, deduplicated, 1 to 120 characters. Returns saved preferences. |
| `GET /api/account/trips?offset=0&limit=25` | Owned headers across lifecycle states; items contain id, kind, trip, title, state, revision. has_more and next_offset. Limit 1 to 100. Excludes full itineraries. |
| `PATCH /api/account/trips/{id}` | expected_revision and optional title (1 to 160 characters), state (active, archived, deleted). Returns revision/state/title. Deleted means recoverable Trash. |
| `POST /api/account/trips/{id}/duplicate` | UUID request_id, returns trip_id (201). Replay returns the same copy; another source collision returns 409. Remaps day locks and clears route/execution history. |
| `PUT /api/account/trips/{offline_UUID}/backup` | expected_revision and payload. 1 to 30 days, at most 50 saved places and 2,000,000 UTF-8 JSON bytes. Request/trip/day identities must agree. Returns revision/state/title. |
| `GET /api/account/trips/{offline_UUID}/backup` | Private payload, revision/state/title. Deleted snapshots return 404 until restored. |

`[IMPLEMENTED]` Stale revisions return 409 without overwriting values. Unknown body
fields and invalid inputs return 422. Online Trash resources are hidden through existing
traveller detail/day/selection/itinerary/route APIs; admin inspection stays read only.
Favourites use existing destination names. Account preference writes require connection;
guest native preferences and dirty prepared city records remain durable locally.
`[IMPLEMENTED]` The authorized release applied the account tables and passed hosted
account API checks on 2026-11-15. See [release verification](RELEASE_2026-11-15.md).
`[PLANNED]` Sharing, permanent deletion, guest adoption and managed identity are separate work.

### Hosted Android API verification, 2026-10-14

`[IMPLEMENTED]` GET-only checks against `https://yatra-canvas.onrender.com` returned populated
city/place data and successful Geoapify suggestions deserializable by Flutter. `[PARTIAL]`
Deployment parity: live OpenAPI omits repository signup/reset and newer admin operations.
Successful public reads do not establish full schema parity, ownership or privileged operation
correctness. No production mutation or migration was used for connectivity checks.
See [endpoint evidence and limits](ANDROID_PRODUCTION_DEPLOYMENT.md).

Render's [Free service documentation](https://render.com/docs/free), verified 2026-10-14,
describes idle spin-down after 15 minutes, startup taking about one minute, ephemeral local
files and usage-related suspension. The actual subscribed tier/dashboard settings remain
`[UNKNOWN]` from public API evidence. Phone packs/trips remain in device SQLite; PostgreSQL
remains external. GET retries do not retry trip creation, resolution or optimization writes.

### Integrated admin adapter, verified from source 2026-10-07

`[IMPLEMENTED]` Existing account login/me now have signup and an honest unavailable reset
endpoint. Signup always creates USER accounts and ignores no extra role/identity fields.
Privileged APIs require a verified token and live ADMIN role. Online trip resources accept
token-free guests using the original shared guest UUID, with no guest flag. Authenticated requests
retain traveller ownership checks; admin trip inspection uses read only admin endpoints.

| Method | Path | Contract |
| --- | --- | --- |
| POST | `/api/auth/signup` | Name/email/password, USER-only bcrypt registration, token/profile, 201; duplicate 409 |
| POST | `/api/auth/forgot-password` | Valid email, `available=false`, explicit no email sent |
| GET | `/api/admin/dashboard` | Real backend counts, enabled destinations, recent trips/reports, provider configuration and UTC `refreshed_at`; excludes device-only trips |
| GET | `/api/admin/reports` | Paginated status/reason, city/place and text search over recorded report/place/city evidence |
| GET/PATCH | `/api/admin/reports/{id}` | Current evidence and notes; optional loaded `expected_updated_at` prevents stale writes with 409; mutation and actor audit are atomic |
| PATCH | `/api/admin/places/{id}` | Existing catalog moderation/fields; optional loaded `expected_moderation_status` prevents overwriting a changed moderation decision |
| GET | `/api/admin/city-lab/cities` | Selected immutable releases, city search/gate filter, offset/limit, configured flag and release selection evidence |
| GET | `/api/admin/city-lab/summary` | Actual counts across selected connected releases, quality inventory and existing DataFactory task totals |
| GET | `/api/admin/city-lab/cities/{key}` | Real metadata/quality/coverage, optional matching Lab evidence, actual validation/build audit |
| GET | `/api/admin/city-lab/cities/{key}/places` | Name/category/provider ID search; QA/issue filters; name/priority/confidence/recent/missing sorting |
| GET/PATCH | `/api/admin/city-lab/cities/{key}/places/{id}` | Immutable source plus backend review overlay; fingerprint/evidence, `expected_updated_at` revision and existing field validation |
| GET | `/api/admin/city-lab/cities/{key}/media` | Only canonical referenced, contained image files; bearer header, never token URL |
| GET | `/api/admin/city-lab/cities/{key}/duplicates` | Existing DataFactory identity conflict groups; paginated |
| GET | `/api/admin/research/tasks` | Required release key `city`, actual DataFactory types/priorities/evidence, persisted review state |
| POST | `/api/admin/research/{task}/review` | Human accepted/rejected/manual review, task-specific fields and evidence |
| GET | `/api/admin/city-packs` | All immutable release versions, paginated |
| POST | `/api/admin/city-lab/cities/{key}/validate` | Existing release validator, audited result/failure |
| POST | `/api/admin/city-packs/{key}/build` | Existing app pack exporter, isolated backend output, never remote publish |
| POST | `/api/admin/city-lab/cities/{key}/export-patch` | Approved place/research corrections, base fingerprints, checksummed schema 1 ZIP |
| GET | `/api/admin/artifacts/{uuid}` | Authorized reviewed patch download |
| GET | `/api/admin/system-health` | Actual SQL job/image/cache/cooldown state, no provider connectivity claims |
| GET | `/api/admin/jobs` | Paginated state filter; excludes lease owner and raw provider error text |
| GET | `/api/admin/audit-log` | Action/city/entity/actor/date filters; safe before/after evidence |

`[IMPLEMENTED]` The default city view prefers the canonical version referenced by the bundled
app projection for the matching city/state/country. Otherwise it selects by manifest generation
time. Derivatives can retain identical timestamps; ties are flagged as ambiguous and ordered
deterministically, without claiming that one is newer or certified. City Packs exposes all versions.
Concurrent overlay updates must supply the loaded review's `updated_at` as `expected_updated_at`;
absent revisions are accepted only for the first review. Stale or competing writes return 409.

`[IMPLEMENTED]` As of 2026-10-12, unreadable/invalid release metadata is reported through
`inventory_problems` and `inventory_complete=false` on city list/summary responses. Returned
counts cover readable selected releases only. No absolute filesystem path or guessed health is
returned. City Lab schema 1 evaluations require city/version and score/review/check consistency.
`reported_gate_status` preserves the Lab result; canonical `status` remains NOT_CERTIFIED when
that result is READY because the real export lacks a canonical content fingerprint. The adapter
does not invent a binding field or recompute Lab scores. Missing/invalid evidence has null readiness
and `readiness_problem`; `readiness_scope` explains the evaluation boundary.

`[IMPLEMENTED]` Existing user, destination, place and report admin updates now append audit in
the mutation transaction. Trip search accepts name/destination/user name/email/IDs, `user_id`
and date-state filters. Date states describe schedule dates, not observed trip completion or
planner failure. Read only details expose actual saved selections, day windows, itinerary
status and travel legs. `[UNKNOWN]` Historical unscheduled reasons and solver score breakdowns
are not persisted and are not reconstructed by rerunning a planner on an admin read.

`[PARTIAL]` The adapter requires a trusted `DATAFACTORY_CHECKOUT`, `ADMIN_RELEASE_ROOT` and
its declared Python dependencies (`backend/requirements-admin.txt`). Source functions reused:
`research.export.make_tasks`, `pipeline.identity_assurance.conflict_groups`,
`citylab_patch.validate_value/get_value`, `pipeline.validate.validate_release_package`, and
`app_pack.export_app_pack`. No provider request is introduced by these operations. City Lab
is a separate Flutter desktop tool without an HTTP API; version matched exports are consumed
under `ADMIN_ARTIFACT_ROOT/lab_reports/<release-key>/release.json`. It owns READY,
REVIEW_REQUIRED and BLOCKED gates; GO/CONDITIONAL/NO-GO are not fabricated equivalents.

`[IMPLEMENTED]` Native session dependency documentation was verified 2026-10-07 at the
[official flutter_secure_storage package page](https://pub.dev/packages/flutter_secure_storage).
Web persistence is deliberately memory only. Physical device storage behavior remains `[PARTIAL]`.

| Provider | Purpose | Current status | Runtime/batch | Owner | Key required | Classification |
| --- | --- | --- | --- | --- | --- | --- |
| PostgreSQL / Supabase | Canonical app data; target auth | `[IMPLEMENTED]` PostgreSQL connection; `[PLANNED]` Supabase Auth/client | Runtime | Backend/database | `DATABASE_URL`; no Supabase API key is used | PostgreSQL open source; hosted Supabase is freemium/paid |
| FSQ Open Source Places | Open POI candidate ingestion | `[IMPLEMENTED]` local CSV/JSONL importer | Operator export + batch import | Backend CLI | No importer key; current Places Portal access uses an operator token outside app config | Free/open dataset |
| Geoapify | Destination city & arrival autocomplete; Places fallback provider; destination-scoped manual search; image metadata/details adapter | `[IMPLEMENTED]` | Runtime/background | Backend | `GEOAPIFY_API_KEY` | Freemium |
| Audiala | Curated seed dataset & secondary POI candidate discovery (`AudialaPlacesProvider`) | `[IMPLEMENTED]` | Runtime / local seed | Backend | None (`AUDIALA_DATASET_PATH`) | Open data (CC BY 4.0) |
| OpenStreetMap / Overpass | Bounded POI discovery for recommendations with circuit breaker | `[IMPLEMENTED]` with a public-instance availability caveat | Runtime cache refresh | Backend | No key for the configured public endpoint | Open data/public service; commercial/self-hosted options vary |
| Wikimedia / Wikipedia / Wikidata | Notable-place images with item attribution/license; Wikidata prominence scoring | `[IMPLEMENTED]` image resolution and prominence scoring; descriptions remain `[PLANNED]` | Background enrichment / calculation | Backend | No key; meaningful User-Agent | Open-access API; content license varies by item |
| openrouteservice | Real road-route geometry (directions v2) and target route matrices | `[IMPLEMENTED]` directions geometry; `[PLANNED]` matrix | Runtime | Backend | `OPENROUTESERVICE_API_KEY` for hosted API; self-host URL differs | Freemium hosted / open-source self-host option |
| OSRM | Keyless open-data road-route geometry | `[IMPLEMENTED]` | Runtime | Backend | None (`OSRM_ROUTER_URL`) | Open source / open data (OSM) |
| Open-Meteo | Hourly/daily forecasts for weather-aware advisories | `[IMPLEMENTED]` | Runtime via backend | Backend | Free non-commercial endpoint: no key; commercial customer endpoint: key | Freemium; commercial plan decision required |
| Frankfurter | Exchange rates | `[PLANNED]` | Runtime via backend | Backend | Public API: no key | Free/open-source public API |
| Google Places API (New) | Legacy city autocomplete/details adapter (discovery service deleted) | `[DEPRECATED]` for normal flows; adapter retained | Runtime | Backend | `GOOGLE_PLACES_API_KEY` only for legacy endpoints | Commercial, billed/quota-controlled |
| Local coordinate estimator | Approximate route-order distance and time matrices | `[IMPLEMENTED]` for the normal optimizer | Runtime | Backend | None | Application-owned calculation |
| Google Routes API | Legacy route-matrix adapter | `[DEPRECATED]` for normal flows; adapter retained | Not used by the normal endpoint | Backend | `GOOGLE_ROUTES_API_KEY` only for legacy adapter use | Commercial, billed/quota-controlled |
| FlutterMap / OSM Tiles | Interactive map rendering with progressive Frame 1 render and road polyline display | `[IMPLEMENTED]` | Runtime | Flutter | None (`com.yatracanvas.app` user agent) | Open source / OpenStreetMap tile usage policy |
| Google Maps SDK | Interactive map rendering | `[DEPRECATED]` decision; **not installed** | None | None | None in current repo | Not applicable currently |
| Foursquare Places API | Optional business/venue image lookup after conservative name, distance, category, and locality matching | `[IMPLEMENTED]` optional enrichment | Background only | Backend | `FOURSQUARE_API_KEY` optional | Commercial/quota-controlled |

## Data, policy, and fallback matrix

| Provider | Data stored or cached | Cache/expiry | License/attribution | Official documentation | Last verified | Fallback | Known limitations |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| PostgreSQL / Supabase | Canonical entities and caches | Application-defined; no general retention job | Application data policy is `[UNKNOWN]`; RLS must be tracked before direct client access | [Supabase docs](https://supabase.com/docs), [database](https://supabase.com/docs/guides/database/overview), [RLS](https://supabase.com/docs/guides/database/postgres/row-level-security) | 2026-08-31 | Backend cannot start without a valid PostgreSQL URL | Supabase Auth, SDK, migrations, RLS, and production topology are absent |
| FSQ OS Places | Selected fields in `PlaceSource`/`PlaceCategory`; ambiguity in `PlaceImportReview` | `date_refreshed` retained; no automated delta/deletion process | Dataset docs state Apache 2.0; preserve source/license metadata | [Access](https://docs.foursquare.com/data-products/docs/access-fsq-os-places), [schema](https://docs.foursquare.com/data-products/docs/places-os-data-schema) | 2026-08-31 | Skip import; existing canonical places remain | Portal now uses an Iceberg catalog/token; importer only reads operator-exported CSV/JSONL. Open schema does not list proprietary rating/popularity fields |
| Geoapify | Normalized city/place suggestions, provider city identities in `city_sources`, imported `wiki_and_media` identifiers, and resolved image cache entries | Autocomplete uses in-memory TTL; canonical city/provider identities and places persist; place images use persistent success/negative/failure TTLs | OSM/Geoapify attribution requirements continue to apply; direct image metadata may not expose a reusable item license | [Autocomplete](https://apidocs.geoapify.com/docs/geocoding/address-autocomplete/), [Place Details](https://apidocs.geoapify.com/docs/place-details/), [terms](https://www.geoapify.com/terms-and-conditions/) | 2026-09-27 | Local canonical city search, then provider resolution for a miss; Wikimedia/optional Foursquare/neutral placeholder for images | Place Details is called only when a selected provider result needs normalization or imported image metadata is absent; pricing/quotas are volatile |
| OSM / Overpass | Canonical `Place` rows plus `PlaceSource` element ID/type, URL, and `ODbL-1.0` provenance | City/category TTL cache; uncached categories retain independent radius/quota queries, limited to three concurrent calls and one 12-second default discovery budget | OSM data is ODbL and requires attribution; the recommendation UI links the OSM copyright page | [Overpass API](https://wiki.openstreetmap.org/wiki/Overpass_API), [OSM copyright](https://www.openstreetmap.org/copyright) | 2026-09-01 | Serve the last successfully persisted category data when a refresh fails; return a retryable error only when no selected category has stored results | Development defaults to the documented public FOSSGIS `lz4` endpoint. Public instances are best-effort; raw OSM records can contain internal institutional facilities and node/way duplicates, resolved by YatraCanvas's canonical deduplication and traveller-suitability pipeline |
| Wikimedia | Normalized image URL/thumbnail, Commons source, author, item license, license URL, and attribution in `place_image_cache`; provider cooldown deadline in `provider_cooldowns`; selected licensed Jaipur city pack photos and attribution are bundled in Flutter | Persistent positive/negative/failure TTLs; direct Wikidata/Commons/Wikipedia identifiers precede conservative contextual search; 429 `Retry-After` is shared durably | Preserve author, source URL, item license and attribution; license varies by item | [Action API](https://www.mediawiki.org/wiki/API:Main_page), [rate limits](https://www.mediawiki.org/wiki/Wikimedia_APIs/Rate_limits), [etiquette](https://www.mediawiki.org/wiki/API:Etiquette), [imageinfo](https://www.mediawiki.org/wiki/API:Imageinfo), [pageimages](https://www.mediawiki.org/wiki/Extension:PageImages#API) | 2026-09-20 | Optional Foursquare, an exact licensed city pack match, a semantically correct bundled category asset, or neutral gradient/icon | Action API work is serialized across concurrent batches in one process. A 429 suppresses the rest of the batch/provider and is observed across workers after persistence; transient network/5xx requests retry once. Exact city pack matching requires both the city and normalized place name. Fuzzy provider match constraints and item-metadata completeness still apply. |
| openrouteservice | Real road-route geometry coordinates and leg summaries | In-memory TTL cache (`ROUTE_GEOMETRY_CACHE_TTL_MINUTES`, default 60 min) | Routing based on OSM; OSM copyright attribution required | [API docs](https://openrouteservice.org/dev/#/api-docs), [directions v2](https://giscience.github.io/openrouteservice/api-reference/endpoints/) | 2026-09-02 | Keyless OSRM provider or safe map degradation without road polyline | Hosted rate limits (2000 req/day free tier) |
| OSRM | Real road-route geometry coordinates and leg summaries | In-memory TTL cache (`ROUTE_GEOMETRY_CACHE_TTL_MINUTES`, default 60 min) | Routing based on OSM; OSM attribution required | [OSRM project](https://project-osrm.org/) | 2026-09-02 | Safe map degradation without road polyline | Public demo router has no production SLA; self-host for production |
| Open-Meteo | In-memory cached forecasts (`WEATHER_CACHE_TTL_MINUTES`, default 60 min) | TTL in memory | Weather data is CC BY 4.0 and requires attribution; free endpoint is non-commercial | [Forecast docs](https://open-meteo.com/en/docs), [pricing](https://open-meteo.com/en/pricing), [terms](https://open-meteo.com/en/terms) | 2026-09-02 | Hide advisory or show status `weather_unavailable`; trips/maps continue unaffected | Free hosted API restricted to non-commercial use; horizon limited to 16 days; self-host or commercial key needed for production |
| Frankfurter | None | `[PLANNED]`; rates should be date/provider keyed with a daily refresh policy | Public API is open source; underlying provider terms still apply and provider attribution can be requested | [Frankfurter v2](https://frankfurter.dev/) | 2026-08-31 | Hide conversion or show last dated rate with timestamp | Daily reference rates are not payment/settlement quotes; v2 has no amount-conversion endpoint, so the app multiplies a fetched rate |
| Google Places API (New) | Legacy city IDs and legacy Google-sourced POIs/source IDs | Legacy city/category cache remains | Google Maps Platform terms/policies and required attribution apply to retained legacy data | [Overview](https://developers.google.com/maps/documentation/places/web-service/overview), [Autocomplete](https://developers.google.com/maps/documentation/places/web-service/place-autocomplete), [Nearby Search](https://developers.google.com/maps/documentation/places/web-service/nearby-search) | 2026-08-31 | Normal destination uses Geoapify; normal recommendations read persisted POIs populated by background refresh | Retained legacy endpoints can still fail without a Google key; Flutter does not call them in the normal journey |
| Local coordinate estimator | `RouteMatrixCache` approximate distances/durations under travel mode `local_estimate` | Complete static matrices are reused until targeted trip/place invalidation; traffic TTL applies only to volatile traffic values | No external-provider terms; calculation is labelled approximate in the UI | Repository implementation and tests | 2026-09-01 | Recompute from stored coordinates | Straight-line distance with a road factor and average speed is not turn-by-turn routing or live traffic |
| Google Routes API | Legacy Google route-matrix cache rows, where present | Legacy traffic/static expiry behavior remains | Google Maps Platform terms/attribution apply to retained legacy data | [Compute Route Matrix](https://developers.google.com/maps/documentation/routes/compute_route_matrix) | 2026-08-31 | Normal optimizer uses local estimates | Adapter is retained but is not injected into the normal route-optimization endpoint |
| Google Maps SDK | Nothing | None | Would require separate Maps SDK terms, key restrictions, and attribution if adopted | [Google Maps Platform documentation](https://developers.google.com/maps/documentation) | 2026-08-31 | No current map exists | Places/Routes keys do not prove an SDK is configured; map renderer/tiles decision remains open |
| Foursquare Places API | Matched provider place ID plus normalized selected photo URL/source and attribution in `place_image_cache` | Persistent positive/negative/failure TTLs; no foreground call | Foursquare attribution/terms apply; this adapter does not assert an image license the API did not return | [authentication](https://docs.foursquare.com/fsq-developers-places/reference/authentication), [Place Search](https://docs.foursquare.com/fsq-developers-places/reference/place-search), [Place Photos](https://docs.foursquare.com/fsq-developers-places/reference/place-photos) | 2026-09-18 | Geoapify/Wikimedia or neutral app placeholder | Optional only; searches with full place/city/state/country context plus coordinates/radius, rejects far/wrong-category/wrong-locality branches, and excludes logo/menu/product classifications when supplied |

## Account profile contract, 2026-11-14

`[IMPLEMENTED]` Admin review shortcut contract, 2026-11-15: existing
`GET /api/admin/reports?status=UNRESOLVED` selects both OPEN and REVIEWING records,
matching `open_reports_count`. Existing single status filters retain their behavior.
Failed job shortcuts reuse `GET /api/admin/jobs?state=failed`; destination pickers reuse
the protected destination search API. No provider or schema changes are involved.

`[IMPLEMENTED]` `PATCH /api/auth/me` accepts `{"name":"Asha Rao"}` and returns
the existing safe `UserRead` contract. It requires a live, active registered account,
trims the name, rejects blank or over 120 character values, and rejects extra fields.
The caller cannot select another account or change its role/email. The ephemeral
showcase principal is read only. `GET /api/auth/me` returns the saved name after login.
This extends the existing local JWT account API without adding a provider or setting.
`[IMPLEMENTED]` Hosted profile editing passed the checks recorded in
[release verification](RELEASE_2026-11-15.md) on 2026-11-15.

## Progressive prefetch contract

`[IMPLEMENTED]` `POST /places/prefetch` accepts canonical `city_id` plus one of
`destination_confirmed`, `dates_confirmed`, `interests_confirmed`, or
`start_location_confirmed`, and returns HTTP 202 after durable per-category enqueue. Destination
and interest prefetch use Audiala and Geoapify through the background discovery service; actual
per-category coverage, rather than provider-object presence, decides whether bounded Overpass
fallback is needed. Overpass is never a foreground recommendation fallback. Dates and
start stages make no provider call. `GET
/places/prefetch/{city_id}` returns coarse state and never exposes credentials. POI freshness uses
`PLACE_DISCOVERY_CACHE_TTL_HOURS` (24 hours by default); stale stored data remains usable for an
interactive recommendation, while speculative prefetch attempts refresh. Cache keys include the
canonical city ID, category, and `PLACE_DISCOVERY_CACHE_VERSION`. Weather retains its
separate 60-minute default in-memory TTL, Geoapify autocomplete its 300-second default TTL, route
geometry its 60-minute default TTL, and traffic-backed matrices their 30-minute default TTL.

`[IMPLEMENTED]` `POST /cities/{city_id}/recommendations` performs a persisted DB-only candidate
read and never awaits provider or refresh completion. It accepts optional opaque `cursor` plus
`limit`; a full page returns `X-Next-Cursor`, and additive `X-Refresh-State` /
`X-Stale-Categories` headers describe background work. All eligible stored rows remain usable
regardless of refresh age; partial and empty results return HTTP 200.

## Request correlation contract

`[IMPLEMENTED]` FastAPI accepts an optional `X-Request-ID` on every HTTP request and returns the
resolved value in the response. A supplied value is retained only when it is 1–128 characters,
starts with an ASCII letter or digit, and otherwise contains only ASCII letters, digits, `.`, `_`,
`:`, or `-`; absent/unsafe values are replaced with a generated UUID. The value is diagnostic, not
an authentication or idempotency credential.

Flutter reuses the trip draft's random creation request UUID across trip creation, Discover
prefetch, recommendation synchronization, and image warming so related foreground and background
events can be correlated. The backend copies this value into durable refresh/image task context.
Logs may contain the correlation value and bounded operational fields, but not request headers,
authorization values, provider keys, or full personal payloads.

## Place image response contract

`[IMPLEMENTED]` Place, recommendation, saved-place, search, optimized-route, and persisted
itinerary reads may include `normalized_category` and an optional provider-neutral `image` object:

```json
{
  "url": "https://…",
  "thumbnail_url": "https://…",
  "provider": "wikimedia",
  "source_url": "https://…",
  "attribution": "…",
  "author": "…",
  "license": "CC BY-SA 4.0",
  "license_url": "https://…",
  "status": "resolved"
}
```

Fields are nullable and old rows/clients may omit the object. Status is `resolved`, `not_found`,
or `failed`; the latter two intentionally carry no image URL. Flutter first checks for a licensed
exact place match in the bundled city pack, then uses category art or a neutral non-photographic
YatraCanvas placeholder. Flutter maps response/runtime behavior to explicit
`unknown`, `loading`, `success`, `notFound`, and `error` presentation states. Foreground endpoints
perform database cache reads only. Provider resolution is best-effort background work, so image
failure cannot fail trip creation, recommendations, saved places, optimization, persisted itinerary
reads, or the map sheet. A URL is cached as resolved only after the backend validates that an
HTTP(S) request succeeds with an image media type; client precache failures remain failures and are
not marked successful.

## Current Google dependency assessment

- **Places API (New): `[DEPRECATED]` for normal flows.** The backend retains legacy Autocomplete,
  Place Details, and discovery routes. Normal Flutter destinations use Geoapify; normal
  recommendations read persisted POIs that background Audiala/Geoapify/Overpass refresh may
  populate.
- **Routes API: `[DEPRECATED]` for normal flows.** Its adapter is retained, but the normal
  optimizer uses application-owned coordinate estimates and makes no Google request.
- **Places SDK, Maps SDK for Android/iOS/JavaScript, Geocoding API, Directions API, and legacy
  Distance Matrix API: not found.** They can remain disabled for this repository unless another
  deployment outside version control uses them; that external state is `[UNKNOWN]`.

Google Places and Routes keys may be left empty for the normal Flutter journey. Calling the
explicit legacy endpoints still requires their corresponding keys. Removing the retained adapters,
legacy data, or configuration is a separate reversible cleanup. A map SDK decision is independent.

## Introducing a provider

A provider is not adopted by adding a key. The same change must include an application-owned
adapter contract, tests, error/fallback behavior, data provenance, cache/expiry policy,
license/attribution treatment, environment documentation, and an architectural decision. If an
official fact cannot be verified, record `[UNKNOWN]` rather than copying an old example.

## Day-aware planner response (2026-09-07)

`[IMPLEMENTED]` Verified by planner and API regressions. `POST /trips/{trip_id}/optimize-route`
and the existing full-trip replan-preview response add optional `unscheduled_places`:
`[{place_id, name, reason, assigned_day_id}]`. Reasons are `NO_TIME_AVAILABLE`,
`CLOSED_ON_AVAILABLE_DAYS`, `LOCKED_DAY_INFEASIBLE`, `DAILY_CAPACITY_EXCEEDED`, or
`NO_FEASIBLE_DAY`. Scheduled stops continue to expose `is_opening_hours_known`; false
means hours unavailable/unverified, not known-open. Overpacked trips return HTTP 200 with
partial schedules, including when must-visit stops cannot fit. Empty/underfilled trips are
accepted; more than 50 selections return validation error. No provider or environment
contract changes. Existing normalized hours are read from the database without enrichment.

Native vehicle/time-domain APIs checked against the [official OR-Tools Python reference](https://or-tools.github.io/docs/python/classortools_1_1constraint__solver_1_1pywrapcp_1_1RoutingModel.html)
on 2026-09-07 and exercised with locally installed OR-Tools 9.15.6755.
# Core trip provider-call audit (2026-09-07)

`[IMPLEMENTED]` TripDay updates, saved-place assignment changes, itinerary status writes, POI-sheet
opening, and Google Maps URL construction make no Geoapify, OSM, or route-provider request. Missed-place
moves reuse `RouteMatrixCache` and call routing only for missing or expired traffic-backed legs. Deep map
loading uses `GET /trips/{trip_id}/itinerary`; it does not call `optimize-route`. See
[`CORE_TRIP_FLOW_RELIABILITY.md`](CORE_TRIP_FLOW_RELIABILITY.md) for measured call counts and limitations.

## Bundled city-data loop — 2026-10-04

`[IMPLEMENTED]` Offline admin credential entry added on 2026-10-13 performs zero auth or
admin HTTP calls. Its inspection data comes from the existing installed pack repository
and bundled assets. It adds no provider, API endpoint, key or network fallback. Protected
server admin requests still require a real backend session and live role checks.

`[IMPLEMENTED]` Bundled city packs precede provider calls for prepared-city discovery,
search, details and trip planning. Missing fields may be enriched through the existing backend with
four-second background request timeouts and a separate cache (24-hour success, 15-minute failure).
No provider, key, paid API,
quota or external capability was added. Existing unsupported-city routes retain their behavior.
`[IMPLEMENTED]` Test-only local media requires explicit opt-in, remains outside strict licensed-source
readiness and carries provenance. See [offline architecture](OFFLINE_CITY_PACK_ARCHITECTURE.md).

`[IMPLEMENTED]` The 2026-11-18 Discover packs reuse DataFactory's OpenStreetMap, Overture and
Wikidata backed snapshots. Government tourism, venue operators and transport authorities
supplied reviewed field updates, and Wikimedia Commons supplied item-level photo licenses.
The [field review](../tools/discover_city_pack_review.json) records the source links and review date.
These sources are used at build time through the existing app pack exporter.

### Starting location lookup correction (2026-10-04)

`[IMPLEMENTED]` The local `/locations/autocomplete` adapter includes `country_code`,
`result_type`, city/state, stable provider ID, name and coordinates. Its formatted address keeps
the place name even when the pack address contains only a street. Prepared-city requests carry
local `city_id` and can browse without a query; this parameter is not added to unsupported-city
provider calls. Empty local results remain empty and offer direct point selection. Hotel-only
requests filter canonical hotel/accommodation rows before limiting. No provider or key was added.

`[IMPLEMENTED]` Android SQLite compatibility: when FTS5 is unavailable, local searches fall back
to parameterized matching over ordinary name, normalized-name and alias columns. Category/hotel
filters, limits and ordering still apply. This path was reproduced on the Android emulator; desktop
SQLite alone did not expose the missing module. The immutable pack does not need replacement.

## Prepared-city location and route adapter, 2026-10-04

`[IMPLEMENTED]` Local-only `/locations/autocomplete` requests may carry `location_kind=station` or
`airport` alongside the prepared `city_id`. An empty query browses that kind; lodging uses the existing
hotel-only amenity request. These extra adapter parameters are not forwarded to provider-backed
HTTP searches for unsupported cities. A selected city's name is optional in local name/alias queries.

`[IMPLEMENTED]` Local itinerary/route-geometry responses now carry `geometry_kind=offline_overview`
and day `coordinates` in the existing [latitude, longitude] order. This is a client-local response
extension; the backend road-route contract is unchanged. Road distances/durations are not invented.

`[IMPLEMENTED]` Jaipur Junction's name, aliases and coordinate 26.920203, 75.786923 were reviewed
against [Wikidata Q6124154](https://www.wikidata.org/wiki/Q6124154), revision 2529252551, on 2026-10-04.
Structured data licensing was checked against [Wikidata licensing](https://www.wikidata.org/wiki/Wikidata:Licensing)
on that date (CC0). The addition has no asserted opening hours or photo. Source evidence and immutable
release fingerprints are in [the station audit](verification/jaipur-start-station-source.json).

## Phase 8 runtime contracts

`[IMPLEMENTED]` Prepared destinations use existing backend city resolution, recommendations and
place search. The app excludes device trip IDs from backend recommendations. Local enrichment
preserves curated values and records provenance on supported received fields. Provider results
and media remain subject to their existing source terms. The app checks positive Commons media
for reusable item licenses before persisting downloaded bytes on device.

`[IMPLEMENTED]` `GET /cities/{city_id}/places/{place_id}` returns one active published place.
It adds available ODbL address and website values and their source URLs. It reuses the existing
opening hours and photo cache, and schedules eligible image work in the background.

`[IMPLEMENTED]` `GET /offline-maps` returns version and integrity metadata. `GET
/offline-maps/{city_id}/{version}` serves the matching map data file. `POST /routes/geometry`
accepts from 2 to 30 ordered points for one day and returns the road geometry and provider
summaries where supplied. It uses the configured existing routing adapter. The hosted rollout
of these new paths is `[UNKNOWN]`.

`[IMPLEMENTED]` Offline street linework was projected from bounded raw OpenStreetMap extracts.
Attribution applies to live maps and offline packages. The public tile endpoint is used for
interactive viewport rendering. Official policies verified on 2026-11-24.
[OSM data license](https://www.openstreetmap.org/copyright)
[OSM tile usage policy](https://operations.osmfoundation.org/policies/tiles/)
[Commons reuse](https://commons.wikimedia.org/wiki/Commons:Reusing_content_outside_Wikimedia)
[Geoapify terms](https://www.geoapify.com/terms-and-conditions/)

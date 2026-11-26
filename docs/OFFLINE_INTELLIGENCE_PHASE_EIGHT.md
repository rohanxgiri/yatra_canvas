# Phase 8 audit and acceptance

## Root causes before implementation

| Area | Confirmed finding |
| --- | --- |
| City resolution | `[IMPLEMENTED]` `LocalFirstClient.send` returns a pack city for an exact local resolution and returns only local results when city search hits a pack. Pack slugs cannot be passed as backend UUIDs. |
| Discover and place search | `[IMPLEMENTED]` The same gateway returns directly from `getCityPlaces` for prepared recommendations and search. Pack prefetch reports `completed` after a local read. `PlaceDiscoveryScreen._scheduleRefreshPoll` only polls when the visible list is empty. Together these paths prevent an already populated pack from discovering backend results. |
| Field details | `[PARTIAL]` `LocalFirstClient.enrich` checks only the initial two records, skips records with images and non-unknown hours, resolves the city repeatedly and calls a backend endpoint that can create manual place records. Successful or empty enrichment has no general notification to refresh the visible list. |
| SQLite | `[IMPLEMENTED]` `CityPackRepository` keeps immutable bundles separate from `yatracanvas_enrichment.sqlite`, and `OfflineTripStore` stores place snapshots. The runtime cache expires data out of offline reads and has no table for additional remote places. |
| Images | `[PARTIAL]` `PlaceImage` can render asset and cached network images. Pack category artwork can count as a filled image, and image-only change notifications do not refresh the details data. |
| Connectivity and providers | `[PARTIAL]` `BackendClient` retries certain safe reads. Prepared Discover has no active recovery loop once local data is displayed. `backend/app/routers/places.py` separates stored recommendations, background discovery, interactive Geoapify search and image jobs. A successful recommendations response by itself does not prove each upstream provider worked. |
| Maps | `[PARTIAL]` `TripMapScreen._offlineMap` disables the tile layer for every local trip even when the device is connected. The APK bundles POIs and images but no street maps. Markers and the coordinate overview use Flutter Map independently of the tile layer. |
| Routing | `[PARTIAL]` Local trips return local schedule estimates and schematic geometry from `OfflineTripStore.handle`. The online geometry route requires a server trip UUID. Backend route geometry and matrix caches alone cannot supply roads to a local trip. |
| Assistant | `[PARTIAL]` The deterministic engine and Discover sheet exist. `ENABLE_OFFLINE_ASSISTANT` defaults off, and the visible action depends on entering prepared Discover. The sheet retains only one answer in memory, and the existing replan dialog is the confirmed mutation boundary. |
| Android | `[IMPLEMENTED]` `tools/build_android_release.ps1` builds the `regular` release for the configured HTTPS backend. `android/app/build.gradle.kts` uses the development signing configuration. The previous release report records bundled assets and signature verification. |

The checkout has no `design_reference/wanderlog/` directory. The existing Flutter screens and design tokens are the visual reference for the Phase 8 controls.

## Implementation

- `[IMPLEMENTED]` `lib/services/hybrid_city_repository.dart` returns a local snapshot first and merges backend records in the background. Provider aliases and conservative geographic matching preserve local place IDs. Records and license metadata remain available after restart. The foreground Discover screen displays updates and retries eligible operations on a validated Android reconnect.
- `[IMPLEMENTED]` `backend/app/routers/places.py` adds an exact published detail read for a place already matched to a backend ID. Existing canonical opening hours and Wikimedia metadata are returned. The address and website use existing ODbL-tagged source records where available. Runtime enrichment has no curator approval or training side effects.
- `[IMPLEMENTED]` `lib/services/persistent_place_images.dart` uses an app-owned cache for attributable Commons photos. The store limits files to 2 MB and the cache to about 24 MB. The renderer preserves fallback visuals if the remote image fails.
- `[IMPLEMENTED]` `lib/screens/trip_map/trip_map_screen.dart` separates viewport tiles, offline linework, markers, provider road geometry, and schematic trip geometry. The offline package is a small vector projection read by the existing Flutter Map polyline renderer. The same mechanism supports every installed pack.
- `[IMPLEMENTED]` Home opens the Assistant through a separate accessible header action. Discover, place details and the itinerary context use the existing deterministic assistant. Local confirmations rerun the planner against the current state and verify a token before persisting. The device stores the last twelve exchanges per account and context.
- `[PARTIAL]` User-facing offline data lists package availability, size, cached photos, and synchronization time. Test builds expose a separate diagnostics screen. The new server detail, map download and local-trip geometry routes require a backend rollout before the hosted APK can use them.

## Map packaging and coverage

The app-side projection consumes bounded raw OSM XML extracts. It preserves existing DataFactory CityPack releases and place evidence. Each map has its own version and SHA-256 in [`backend/map_regions/index.json`](../backend/map_regions/index.json). `tools/package_offline_map.py` accepts an XML extract and its explicit bounds. It emits the region asset and catalog entry. The raw extract used to publish each city is recorded in the catalog. The exact geometric coverage ends at the box recorded there. Goa covers Panjim.

| City | Package bytes | Line features | First-use availability |
| --- | ---: | ---: | --- |
| Jaipur | 238,196 | 1,884 | Included and enabled |
| Udaipur | 123,328 | 923 | Included and enabled |
| Varanasi | 244,280 | 1,562 | Included and enabled |
| Goa | 83,126 | 678 | Included, install from Offline data |
| Manali | 52,331 | 210 | Included, install from Offline data |
| Rishikesh | 147,287 | 769 | Included, install from Offline data |

The six city maps and catalog total 891,058 uncompressed bytes. The package stores road and water linework without a navigation graph. MBTiles and PMTiles offer broader tiled cartography and require a compatible tile parser or renderer. Those formats were evaluated at the integration level and have no comparative Android benchmark in this phase. This release uses the existing renderer and includes the compact catalog as an offline recovery source. [OpenStreetMap data license](https://www.openstreetmap.org/copyright) · [OpenStreetMap API](https://wiki.openstreetmap.org/wiki/API_v0.6) · [Flutter Map polyline layer](https://docs.fleaflet.dev/layers/polyline-layer)

## Known limits

- `[PARTIAL]` Road geometry returned by the configured provider can improve the map. Time and distance in the local itinerary planner still use its labeled approximate estimates. Independent offline road routing and turn-by-turn navigation require a routable graph with access and turn restrictions.
- `[PARTIAL]` Source coverage varies. The app can surface available descriptions, addresses, sites, photos and hours. Admission prices, accessibility information, and reliable visit lengths depend on the existing source evidence.
- `[PARTIAL]` The assistant supports bounded destination, place, and itinerary questions. It uses deterministic retrieval and can abstain when budget, current conditions, or price evidence is missing. A hosted language model is unconfigured. No model training ran.
- `[PARTIAL]` Map installs use a safe full retry after interruption. Installed regions show coverage status but do not provide live traffic or street names offline.

## Release evidence

The signed regular APK is `build/releases/phone/phase8-20261124/YatraCanvas-Phase8-Android-test.apk`.
Its SHA-256 is `7a1bef8fc01866b3d49bc506979032aa1f468edd5a65bc67bf3e667169f770a6`.
Android SDK tools verified application ID `com.yatracanvas.yatra_canvas`, package version
`0.1.0+1`, target API 36, three supported ABIs, and APK Signature Scheme v2. Its development
certificate matches Phase 7. The archive contains the checksum, signer output, manifest badging,
and verified map and CityPack inventory.

| Measure | Observed result |
| --- | ---: |
| Signed release APK | 114,491,885 bytes, 109.19 MiB |
| APK increase over Phase 7 | 1,154,745 bytes |
| Six maps and catalog inside the compressed APK | 202,797 bytes |
| Phase 7 CityPack archive members identical byte for byte | 83 |
| Gradle release build | 89.3 seconds |
| Final APK cold launch, offline Android x86_64 emulator | 3,621 ms from `am start -W` |

`[IMPLEMENTED]` The existing hosted Jaipur search returned a Wikimedia Commons photo record
for Hawa Mahal with a CC BY-SA 4.0 item license and a distinct Geoapify match. The existing
Geoapify city autocomplete returned Agra without a local CityPack. The new routing service
also ran against the configured OSRM test router using two public Jaipur coordinates. It
returned 51 geometry points, 2,007.3 m and 155.8 s. This provider exercise ran on the host.

`[IMPLEMENTED]` The Flutter hybrid repository exercised the actual hosted Jaipur endpoint.
The device snapshot initially returned one Hawa Mahal search result. Two real backend records
increased the visible count to three and were retained after reopening SQLite with the HTTP
client closed. The hosted Hawa Mahal coordinates and the packed `Hawa Mahal Jaipur` record
are about 755 m apart. The repository preserved their separate IDs and attached the Commons
photo metadata to the hosted record. Resolving that coordinate conflict requires source review.
The photo cache then downloaded 310,740 bytes from the real Commons image URL. A new cache
instance reopened the file with its HTTP client closed. A separate hosted city resolution
attempt reached the client timeout, which the repository recorded as a slow backend response.

`[IMPLEMENTED]` The Flutter regression suite passed 436 tests with one opt-in skip. That
includes the real-pack assistant evaluations, canonical IDs across restart, all six street
packages and package recovery, the persistent licensed-photo cache, and explicit itinerary
confirmation. Flutter analysis reported zero issues. The four Python host tooling tests passed.
The final FastAPI suite passed 518 tests with four skips. It includes the new map-package and
route-geometry contracts.

`[PARTIAL]` The Android emulator reported airplane mode enabled with Wi-Fi and mobile data off.
The verified final APK installed and cold launched under those settings. Its Assistant answered
destination questions from Jaipur, Udaipur, Varanasi, Goa, Manali, and Rishikesh. The six-city
run stopped at the Home entry after force-stop. The targeted restart retry lost the emulator
connection. History persistence passed the SQLite regression. The Android restart and map UI
checks, and physical-device acceptance, remain open.
[Six-city Android UI evidence](evidence/phase8/android-ui-supervised.json)
[Targeted restart result](evidence/phase8/android-restart.json)

## Physical-device acceptance checklist

1. Install or update the signed regular APK on a physical Android phone. Record model, Android version, build hash, certificate check, and first usable screen time. Repeat on a lower memory phone when available.
2. Disable Wi-Fi and mobile data before first launch. Visit all six prepared destinations. Check local discovery, photo display, place details, saved-trip creation, and the Assistant. Open Jaipur, Udaipur, and Varanasi on a street map. Install the other regions from Offline data and pan and zoom inside their coverage.
3. Restore connectivity on the Discover screen. Record the merge diagnostic, real additional results, and an attributed new photo where available. Repeat for a food or cafe search. Check Agra or another city without a pack.
4. Disconnect and restart. Verify the saved itinerary, Assistant history, retained place fields, map installation, and any previously fetched licensed photo and road route. Remove one map, confirm the schematic view, and reinstall it.
5. Exercise a slow or unreachable backend. Check that local areas remain usable. Recover while the app stays open. Exercise map install recovery after an interrupted or invalid package and verify the remaining installed version.
6. Use the Home Assistant and contextual place and itinerary actions. Ask an unsupported question and check the limit is clear. Review an add or move, dismiss it, then confirm a valid preview. Make a trip edit before confirming another preview and verify the stale confirmation is rejected.

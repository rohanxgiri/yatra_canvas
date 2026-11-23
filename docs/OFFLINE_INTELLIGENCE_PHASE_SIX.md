# Offline intelligence phase six

Verified on 2026-11-22. The Phase 5 local checkpoints are `a373069` in
YatraCanvas, `d9af2d3` in DataFactory and `0a7aee1` in CityPack Lab. The
account-library draft was outside the Phase 6 changes. The canonical release
fingerprints match the Phase 5 audit for Jaipur, Udaipur and Varanasi.

## Android test release

[IMPLEMENTED] [Phase 6 Android test APK](../build/releases/phone/20261122-214945/YatraCanvas-Phase6-Android-test.apk). The
regular release is version `0.1.0+1`, package
`com.yatracanvas.yatra_canvas`, minimum Android 7.0 (API 24) and target API 36.
The included ABIs are arm64-v8a, armeabi-v7a and x86_64. Android's manifest
tool verified the regular non-debuggable release and Internet permission.
Android's signature verifier passed APK Signature Scheme v2. The development
certificate matches Phase 5. Its SHA-256 is
`73245d85ea3981cfcdde75bea012025d93cfb6647cd237f0b138989f693c89bd`.
This signature is for internal testing.

- Build time 75.9 seconds for Gradle.
- APK size 113,206,068 bytes. SHA-256
  `3c97f41063344889b234393f486c9e7a596acdf682cdc9a0c5938dae9d3cb40c`.
- Backend configured to `https://yatra-canvas.onrender.com`. A read-only
  workstation GET returned `{"status":"ok","service":"YatraCanvas API"}`.
  The configured origin appeared in the three compiled ABI binaries.
- Offline assistant and Android diagnostics enabled explicitly. The APK inventory
  contains zero experimental model weights.
- A local APK scan found no credential file names or matches for the tested
  private key, JWT and provider key patterns. It recorded counts only.

```powershell
.\tools\build_android_release.ps1 -SkipPubGet -SkipValidation -EnableOfflineAssistant -EnableTestDiagnostics
$apk = 'build/releases/phone/20261122-214945/YatraCanvas-Phase6-Android-test.apk'
.\tools\install_android_release.ps1 -VerifyOnly -ApkPath $apk
.\tools\install_android_release.ps1 -ApkPath $apk
python tools/android_acceptance.py --apk $apk --launch --out tmp/phase6/phone-launch.json
```

The two skip switches assume resolved dependencies and completed validation.
For phone-only installation, transfer the APK, open it from Files and allow
installation from that source if Android asks. Choose Update to keep the existing
app data when the installed package uses the matching certificate.

[PARTIAL] The owner reported installing Phase 5. Phase 6 ADB checks found zero
authorized physical devices. Startup, crash history, responsiveness, image
behavior, Wi-Fi and mobile data, and offline restart on this APK need phone
evidence. The October deployment record describes an older release tested on a
Galaxy S23 with Android 16. It provides historical coverage only.

## Acceptance matrix

| Case | Expectation | Actual evidence | Automated | Phase 6 phone | Failure or fix status |
| --- | --- | --- | --- | --- | --- |
| Install and launch | Package accepts an update and opens | SDK verifies signature, package, ABI and permissions | PASS for artifact | BLOCKED | Launch time and install result pending |
| First-run navigation | Usable Home, Explore, Discover and trip setup | Widget tests exercise navigation, empty and error states | PASS | BLOCKED | Phone layout, scrolling and touch pending |
| Prepared-city discovery | Six packs load and expose local categories and places | Six local planning fixtures and six SQLite integrity checks | PASS | BLOCKED | Batch integrity verified |
| Place details and images | Correct place, description, image or fallback | Canonical IDs, media hashes, and widget coverage for search, selection, details and fallback | PASS | BLOCKED | Physical image memory and rendering pending |
| Backend available | Remote discovery still works | Configured status endpoint responds from workstation. Mocked discovery and retry pass | PASS for recorded scope | BLOCKED | Direct phone Wi-Fi and cellular evidence pending |
| Backend unavailable and recovery | Pack stays usable and remote search resumes | Two attempts on simulated outage, zero transport requests for Jaipur, successful next remote search | PASS | BLOCKED | Physical airplane-mode recovery pending |
| Interrupted pack copy or upgrade | Recover partial copy and reuse a valid install | Offset-buffer, partial file, corruption, previous-version and cache-reuse fixtures | PASS | BLOCKED | Filesystem recovery fixes exercised on host |
| New and saved trips | Inputs, schedule and selected stops persist | Local trip service, map and SQLite restart fixtures | PASS | BLOCKED | Live device creation and restore pending |
| Assistant | Grounded answers, explicit limits, current context | 75 real-pack prompts, explicit unavailable responses, widget race regression | PASS | BLOCKED | Stale replies discarded |
| Replan and route | Honor time windows and preserve other days | Planner and API suites check travel, hours, locked stops and constraints | PASS | BLOCKED | No overlapping offline midday travel in fixture |
| Android low-memory, crash and battery | Record actual device behavior | Signed diagnostics export reports missing device | NOT RUN | BLOCKED | No Phase 6 phone crash or battery data |

The aggregate evidence is in `tmp/phase6/phase6-android-final.json`,
`tmp/phase6/apk-pack-validation-final.json`,
`tmp/phase6/apk-credential-audit.json` and the suite logs listed below.
Diagnostic collection uses application-scoped Android exit reason counters
where available, plus a bounded log sample for the live app PID. It exports
only typed build/device information, counts, package versions and pack timings.
Exit history can predate the current APK. A successful HTTP status captures
backend transport activity when the app uses it. There is no extra probe from
the app. Diagnostic export stays on the host.

### Physical-phone checklist

1. Record phone model, Android version and whether this is an upgrade.
2. Install through Files or ADB. Launch and time the first usable screen.
3. Open Home, Explore and Discover. Back out and reopen. Check loading and
   empty states, keyboard, large text and small-screen layout.
4. Browse Jaipur, Udaipur, Varanasi, Goa, Manali and Rishikesh. Try search
   and the categories in Discover.
5. Open known landmarks, check name, category and description, and inspect a
   packaged photo and a fallback card.
6. On Wi-Fi, try city discovery for a city outside the six packs. Repeat on
   mobile data with Wi-Fi disabled.
7. Pick a bundled city and prepare it. Record whether the device copies an
   asset or reopens a cached pack with diagnostic timings.
8. Create a test trip with days, interests, arrival, budget and selected places.
   Generate a schedule and inspect day boundaries, breaks and route labels.
9. Ask the assistant for a place explanation, comparison, a half-day plan,
   packing guidance, an itinerary summary and current fares. Fares should
   produce an explicit availability limit.
10. Switch cities while an answer is pending. Check that the new context owns
    the next answer.
11. Turn on airplane mode and confirm both Wi-Fi and mobile data are off.
    Force-stop the app in Android Settings and launch it again.
12. Open all previously prepared cities and check local descriptions, assistant,
    saved itinerary and map overview. Record what happens for uncached map tiles.
13. Make a local trip edit, replan and reopen the saved trip.
14. Reconnect. Retry a city outside the six packs and check the existing trip.
15. Capture sanitized JSON by running the diagnostic command with a new `--out`
    path. Compare cold and warm launch after a force-stop and normal reopen.
    Record PASS, FAIL or BLOCKED for each flow and capture any visible error.

## CityPack reliability and performance

[IMPLEMENTED] The app validates the SQLite digest before reusing a cached copy,
streams hashing, and honors the offset of binary assets. A partial write is
recoverable on the next open. Stale revision cleanup tolerates locked files.
Search and planner fixtures include FTS fallback, offline restart, verified split
hours, media and stable canonical-place selection. The next successful remote
search after a simulated outage needs no app restart.

All 83 CityPack asset files in the verification inventory were byte-identical
to Phase 5. Every manifest-listed checksum matched, `PRAGMA integrity_check`
passed for six extracted databases, and row counts matched their manifests.
The canonical DataFactory snapshots used for curation can have different place
counts from the app bundles. Table counts below refer to delivered APK assets.

| Bundled city | Pack version | Places | SQLite bytes | Host median SQLite query, ms |
| --- | --- | ---: | ---: | ---: |
| Goa | v3-discover-20261118 | 910 | 1,757,184 | 0.087 |
| Jaipur | v5-offline-startpoints-01 | 685 | 1,425,408 | 0.088 |
| Manali | v3-discover-20261118 | 181 | 417,792 | 0.095 |
| Rishikesh | v3-discover-20261118 | 65 | 253,952 | 0.087 |
| Udaipur | v3-discover-20261118 | 287 | 671,744 | 0.089 |
| Varanasi | v3-discover-20261118 | 319 | 798,720 | 0.088 |

The pack payload is 10,102,580 ZIP-compressed bytes and 14,035,040 uncompressed
bytes. SQLite files total 5,324,800 bytes when all six are copied. That excludes
cache, temporary files, itinerary state and platform storage overhead. The
cached-reopen fixture confirms a valid database is reused without copying the
bundled asset again. The query numbers are medians from 100 host queries per
pack using one read-only SQLite connection and `ORDER BY id LIMIT 30`.

## Offline assistant

[IMPLEMENTED] The existing Discover sheet supports destination overviews,
categories, interest-based suggestions, named and current place explanations,
comparisons, selection reasons, trip highlights, stop lists, basic packing
suggestions, and answers about unavailable fields. Polite variants resolve to
the same intent. A half-day suggestion uses available duration metadata,
respects selected interests, excludes currently scheduled stops and caps
total on-site time at 180 estimated minutes. The planner checks travel and
opening hours when a user generates a schedule. Context changes invalidate
in-flight replies and clear the old answer.

The real-pack evaluation passed 75/75 expected-response checks, 25 each in
Jaipur, Udaipur and Varanasi. The suite checks specific text, source absence on
unreviewed answers and abstention across 18 prompts for ambiguous/unknown
places, unavailable live information and an unsupported instruction.
This is fixture accuracy. The assistant declines unverified live weather,
traffic, fare, closure, schedule and opening-time requests. A separate fixture
verifies that supported reviewed statements carry attribution. The current
assistant can suggest stops, and the deterministic itinerary planner schedules
them.

| City | First answer, ms | Install or validation, ms | SQLite open, ms | Mean warm answer, ms | Host RSS change, bytes |
| --- | ---: | ---: | ---: | ---: | ---: |
| Jaipur | 119.140 | 101.490 | 9.286 | 2.215 | 6,209,536 |
| Udaipur | 55.896 | 40.573 | 8.948 | 1.637 | 2,379,776 |
| Varanasi | 74.438 | 50.628 | 16.905 | 1.691 | 1,863,680 |

Measurements use the APK build flags in the focused Flutter suite on Windows 11 build 26200,
AMD Ryzen 7 5800H, SQLite FFI, temporary pack storage and no network. Each first
answer includes pack work. The warm average uses 30 repeated place queries
per city. RSS is process change over each fixture, with allocator reuse across
cases. Device startup, smoothness, image memory, peak memory and battery
measurements are blocked by absent physical hardware.

## Itinerary and routes

[IMPLEMENTED] Regressions cover transit across the midday break, duplicate
places, using only verified opening windows, preserving breaks on untouched
days and keeping missed pins out of a future schedule. Existing suites check
arrival placement, day windows, capacity, partial routes, route availability,
rest days, locks and replanning. The offline map marks its line as an overview.
Offline leg timing uses approximate distance and mode-based estimates with
travel buffers. It is unsuitable for promising a connection or actual driving
time. The backend planning fallback likewise uses a local distance estimate,
while a separate route service supplies road geometry when available.
[PARTIAL] Road-verified timing and the behavior of overconstrained days on a
phone remain open.

## Curator activation and rights

| Canonical data and approvals | Jaipur | Udaipur | Varanasi |
| --- | ---: | ---: | ---: |
| Existing descriptions | 108 | 74 | 100 |
| Source-supported descriptions | 45 | 10 | 6 |
| Pending proposals | 18 | 16 | 9 |
| Ready for curator | 12 | 11 | 9 |
| Evidence incomplete | 6 | 5 | 0 |
| Official catalog cross-check attached | 6 | 5 | 0 |
| Curator-approved descriptions | 0 | 0 | 0 |
| Rejected proposals | 0 | 0 | 0 |
| Published enriched fields | 0 | 0 | 0 |
| Archived distribution clearance pending | 34 | 0 | 3 |
| Training-eligible places | 0 | 0 | 0 |

[IMPLEMENTED] DataFactory can attach official listing rows, source URL,
retrieved HTML digest and remaining identity check to a blocked history proposal.
CityPack Lab displays the attachment beside the activation reason. The
approval gate still requires replayed evidence and an authorized exact-value
decision. The source supplied relevant entries for 11 places or possible
matches. The Jaipur pillars have two identically titled records. The Udaipur
Meera Temple has separate Ahar and Kailashpuri records. Other checks concern
aliases, coordinates or whether a listing covers the same mapped feature.
The catalog does not establish the canonical identity by itself. Snapshot
captured 2026-11-22, SHA-256
`d1ed0549dac5bfbdd7fae5dade189242c253adf9b42b80400f711722808108f9`.
[Rajasthan Archaeology and Museums protected monuments inventory](https://jkk.artandculture.rajasthan.gov.in/content/ArtandCulture/en/ArchaeologyandMuseum/Monuments.html)

The 37 exact Wikivoyage matches remain conditional distribution candidates.
Matching an archived listing establishes provenance confidence. Each record
still needs applicable licensing, imported-material and attribution checks
before offline redistribution clearance. Requirements include source
credit, license notices, indication of changes, and share-alike where
applicable. Training use remains excluded under current dataset policy. Three
new rights audits reproduced the Phase 5 counts. [Jaipur archived revision](https://en.wikivoyage.org/wiki/Special:PermanentLink/5352111) [Varanasi archived revision](https://en.wikivoyage.org/wiki/Special:PermanentLink/5367402) [Wikivoyage copyleft](https://en.wikivoyage.org/wiki/Wikivoyage:Copyleft) [Wikimedia terms](https://foundation.wikimedia.org/wiki/Policy:Terms_of_Use)

### Review and candidate workflow

1. In CityPack Lab select the exact canonical city release. Load
   `tmp/phase6/jaipur-curator-queue.json`, `udaipur-curator-queue.json` or
   `varanasi-curator-queue.json` from the YatraCanvas workspace.
2. Use the ready filter and verify the place, field, value and evidence.
   Record the decision and export it. Review the blocked records separately
   with the new inventory notes and local rights audit.
3. Once an authorized curator provides decisions, repeat preflight and stage
   them in a separate directory with the registered signing key and independent
   OpenSSH allowlist.
4. Inspect the candidate receipt, schema, checksums and Lab certification.
   Publication needs its own approval.

Run these commands from DataFactory for the Jaipur queue and signed candidate.

```powershell
$out = '../YatraCanvas/tmp/phase6'
$phase5 = '../YatraCanvas/tmp/phase5'
$jaipur = 'releases/india/rajasthan/jaipur/v5-offline-startpoints-01'
$udaipur = 'releases/india/rajasthan/udaipur/v3-app-fallbacks'
$varanasi = 'releases/india/uttar_pradesh/varanasi/v3-app-fallbacks'
$batch = "$phase5/final/jaipur-37/review/review-batch.json"
$snapshots = "$phase5/wikidata"
python -m datafactory.curator_activation inspect --pack $jaipur --batch $batch --snapshots $snapshots --monuments-html "$out/rajasthan-monuments.html" --monuments-crosswalk "$out/jaipur-crosswalk.json" --review-queue "$out/jaipur-curator-queue.json" --out "$out/jaipur-preflight.json"
python -m datafactory.archive_rights --pack $jaipur --snapshots $snapshots --wiki ../YatraCanvas/tmp/phase4/wiki --out "$out/jaipur-rights.json"
python -m datafactory.curator_activation statement --pack $jaipur --batch $batch --snapshots $snapshots --decisions decisions.json --principal $principal --out "$out/statement.json"
ssh-keygen -Y sign -f $curatorPrivateKey -n yatracanvas-enrichment-v1 "$out/statement.json"
python -m datafactory.curator_activation candidate --pack $jaipur --batch $batch --snapshots $snapshots --statement "$out/statement.json" --signature "$out/statement.json.sig" --allowed-signers $allowedSigners --out "$out/candidate-jaipur" --version reviewed-v1
```

The signed candidate fixture passed signature, wrong-principal, tamper,
source replay and isolated pack/app export tests. An authenticated signer
is required on the real lane. [PARTIAL] No real signed decisions were supplied.

## Training readiness

[PARTIAL] The real audit found zero eligible places, zero examples and zero
train, validation and test rows across all six split rotations. Fingerprints
match Phase 5. The actual prepare command failed at its approved-CC0
eligibility gate and produced no dataset. Existing controls check approved
exact values, source licensing and attribution, identity and leakage.

```powershell
python -m datafactory.travel_training audit --pack $jaipur --pack $udaipur --pack $varanasi --validation-city udaipur --evaluation-city varanasi --rotate --out "$out/corpus.json"
python -m datafactory.travel_training prepare --pack $jaipur --pack $udaipur --pack $varanasi --validation-city udaipur --evaluation-city varanasi --out "$out/real-corpus"
```

| Existing synthetic CPU fixture | Schema-valid | Exact | Correct abstentions | Median, ms |
| --- | ---: | ---: | ---: | ---: |
| Deterministic retrieval | 8/8 | 8/8 | 6/6 | 0.003 |
| Random base, raw | 0/8 | 0/8 | 0/6 | 193.184 |
| Adapter, raw | 0/8 | 0/8 | 0/6 | 217.823 |
| Adapter, constrained | 8/8 | 6/8 | 6/6 | 67.920 |

Rerun on one Windows CPU thread with model downloads disabled. The constrained
adapter abstained on both answerable prompts. These synthetic results and
the empty approved corpus support continued deterministic retrieval.

## Automated verification

| Repository or suite | Result | Log under `tmp/phase6/` |
| --- | --- | --- |
| YatraCanvas Flutter | 419 passed, 1 opt-in production smoke skipped | `flutter-full-final.log` |
| YatraCanvas Flutter assistant with APK defines | 11 passed | `flutter-release-flags-final.log` |
| YatraCanvas host tooling | 4 passed | `host-tools.log` |
| FastAPI | 516 passed, 4 skipped | `backend.log` |
| DataFactory | 441 passed | `factory-final.log` |
| DataFactory evidence and signed activation | 4 passed with the final history field mapping | `heritage-test.log` |
| CityPack Lab Flutter | 105 passed | `lab-flutter.log` |
| CityPack Lab Python | 21 passed | `lab-python.log` |

Full YatraCanvas analysis and scoped CityPack Lab analysis returned no issues.

## Repository changes and rollback

- YatraCanvas changes pack file verification, planner and assistant logic,
  assistant widget lifecycle, backend transport and test startup events.
  It adds an Android JSON diagnostic exporter, planner and tooling regressions,
  and build/install switches with a receipt. No schema changes or dependencies
  were needed.
- DataFactory changes `datafactory/curator_activation.py` and adds
  `datafactory/heritage_research.py` and its test.
- CityPack Lab changes `lib/review/models/activation_readiness.dart`,
  `lib/screens/ai_enrichment_screen.dart` and the readiness test.

Use the verified local Phase 5 build for an APK rollback.

```powershell
$phase5Apk = 'build/releases/phone/20261122-161327/YatraCanvas-Phase5-Android-test.apk'
Get-FileHash -LiteralPath $phase5Apk -Algorithm SHA256
.\tools\install_android_release.ps1 -VerifyOnly -ApkPath $phase5Apk
.\tools\install_android_release.ps1 -ApkPath $phase5Apk
```

Phase 5 SHA-256 is
`af20f387ab36fa87f2fabaddbbaefd21a1f22fe25fb54dfa39536c0e7f5bdac1`.
Both packages have version code 1 and the same signer. ADB install uses
`-r` to retain app data. An install refused by Android leaves state intact.
Keep an isolated candidate out of the release path until certified. The
canonical head is the data rollback point and remains the source for pack
export. The Kotlin Gradle Plugin migration warning is still present in
Flutter's build log.

## Phase seven

[PLANNED] Run physical acceptance on the user's phone and one lower-memory
Android device, starting with cold offline restart, image fallback and
reconnection. Have an authorized curator decide the 32 ready proposals.
Pair ambiguous inventory entries with a location-bearing primary source and
resolve the archived rights records before candidate certification and a new
corpus audit. Reassess model experiments once representative real held-out
examples are available.

# Offline intelligence phase seven

Verified on 2026-11-24. This report covers the copilot, the local Android test
release and the curator handoff for the existing canonical packs.

## Phase 6 baseline

[IMPLEMENTED] Phase 6 streamed installed SQLite verification, handled interrupted
CityPack installation, dropped stale assistant responses, and fixed midday transit
and partial replan behavior. It added Android diagnostics and government inventory
cross-checks for 11 blocked proposals. The Phase 6 APK was present and matched
SHA-256 `3c97f41063344889b234393f486c9e7a596acdf682cdc9a0c5938dae9d3cb40c`.
Its report recorded 75 grounded assistant cases and zero authorized physical
devices. The owner reported installing Phase 5. The October phone evidence
covers an older build.

Phase 6 local checkpoints created before Phase 7 code changes:

| Repository | Commit |
| --- | --- |
| YatraCanvas | `3acf2ef` |
| DataFactory | `b035e63` |
| CityPack Lab | `b664ffb` |

The unrelated account-library draft was excluded. The initial Phase 6 review
artifacts established 43 pending proposals, zero approvals and zero eligible
training records. The Phase 7 replay checked the same canonical fingerprints.
[Phase 6 report](OFFLINE_INTELLIGENCE_PHASE_SIX.md)

## Smart trip copilot

[IMPLEMENTED] The existing Discover sheet passes its city, focused place,
category preferences, selected places, planned days and current itinerary
to deterministic retrieval. The sheet discards incomplete responses when its
inputs change. The app keeps the questions in memory.

| Question | Source and behavior |
| --- | --- |
| What can I explore in Jaipur? | Pack categories and ranked places |
| Which historical attractions should I visit? | The pack Heritage category |
| Which attractions are suitable for photography? | The app's Photography interest mapping to Tourism and Heritage |
| What is special about this place? | Focused canonical record and approved field provenance where present |
| Which attractions are similar to this one? | Current place category and coordinate proximity |
| Which places have I already selected? | Existing saved selections and protected status |
| Which places in my itinerary match my interests? | Recorded stop categories and current preferences |
| What is planned for day two? | Stored day and stop order |
| Why was this attraction selected? | Recorded category, lock and must-visit status when present |
| Why was a place left unscheduled? | The planner's stored reason where available |
| What else can fit into my trip? | Recorded time after the last stop or break, candidate visit durations and opening windows |

Named lookup tries existing indexed SQLite search and exact names and aliases
first. Minor typo fallback reads name columns for at most 1,500 pack records.
It accepts a unique candidate with one insertion, deletion, substitution, or
adjacent transposition in one word of at least five letters. Another word
must match exactly. Stored aliases and language names remain available in the
exact path. Ambiguous and unsupported matches abstain. A real Jaipur test
resolves “Hawa Mahla” and rejects “Saturn Palace.” The assistant continues to
decline current weather, fares, opening times and traffic when unavailable.

## Recommendations and itinerary previews

[IMPLEMENTED] The ranker reads at most 12 records per requested category,
or 20 for a time-constrained question. Stops are excluded by canonical ID and
normalized names or aliases. The score uses configurable defaults:

```text
30 for a matching interest
+ 8 × clamped pack travel relevance / 100, when available
+ 5 / (1 + coordinate distance in meters / 1500), when an anchor is available
+ 18 / (1 + recommendations already selected in the category)
```

Ties retain the input order. The ranker returns up to five entries and attaches
the actual category, duration, operating window or reference-place rationale.
The app uses coordinate proximity for sorting. A time window requires a known
positive visit duration. Verified hours must permit an uninterrupted visit.
Unknown hours are called out. Rest and travel days are excluded from extra
visit suggestions. A visit-duration cap covers on-site minutes and leaves
the trip planner to assess travel and practical scheduling.

[IMPLEMENTED] The question path distinguishes read-only answers from add,
remove, replace, lighten-day and replan proposals. Stop proposals explain
what to review through existing selection controls. The lighter-day preview
selects an optional, editable planned stop and preserves locked, must-visit,
and historical stops. For “today,” the assistant checks the supported pack
timezone and looks for a scheduled stop that has yet to start.

The replan action opens the existing confirmation dialog when the user
selects **Review proposed replan**. The local preview lists additions,
removals, changed days and arrival times, constraints, and unscheduled stops
from the existing planner. **Keep current plan** dismisses it. **Apply new plan**
recomputes inside the local trip transaction and verifies the preview token
before saving. A stale token returns 409. A real-pack regression exercised
preview without mutation, a changed saved selection and a successful fresh
confirmation.

[PARTIAL] The assistant can report recorded statuses and unscheduled reasons.
Detailed grouping rationale, arrival location and budget are outside the
copilot context in this release. The app's existing
offline planner still labels its approximate travel estimates. Validated
road costs, on-the-day replanning with traffic, and automatic add or replace
from a proposal remain outside tested coverage.

## Offline reliability

[IMPLEMENTED] The app still prefers local SQLite for prepared cities. The
regressions cover six cities, extracted assets and media, corrupt and
interrupted install recovery, restart and reuse, FTS fallback, state
restoration with networking disabled, and reconnect after a simulated
outage. There is no pack conversion or database migration in Phase 7.

APK validation compared all 83 CityPack archive members byte for byte against
Phase 6 and checked manifest hashes, each SQLite database's integrity and
its row count. The file totals are 10,102,580 ZIP-compressed bytes and
14,035,040 uncompressed bytes. The six SQLite files total 5,324,800 bytes.

| City | Bundled pack version | Places |
| --- | --- | ---: |
| Goa | `v3-discover-20261118` | 910 |
| Jaipur | `v5-offline-startpoints-01` | 685 |
| Manali | `v3-discover-20261118` | 181 |
| Rishikesh | `v3-discover-20261118` | 65 |
| Udaipur | `v3-discover-20261118` | 287 |
| Varanasi | `v3-discover-20261118` | 319 |

## Curator handoff and data coverage

| Canonical records and decisions | Jaipur | Udaipur | Varanasi |
| --- | ---: | ---: | ---: |
| Existing descriptions | 108 | 74 | 100 |
| Source-supported descriptions | 45 | 10 | 6 |
| Curator-approved descriptions | 0 | 0 | 0 |
| Pending proposals | 18 | 16 | 9 |
| Ready for curator review | 12 | 11 | 9 |
| Still missing exact evidence or identity | 6 | 5 | 0 |
| New corroboration or conflict notes | 4 | 1 | 0 |
| Published enriched fields | 0 | 0 | 0 |
| Training-eligible places | 0 | 0 | 0 |

[IMPLEMENTED] DataFactory attaches place-specific government references to
blocked research rows. Lab displays the references alongside the original
inventory evidence. The follow-up clarified the Panna Meena stepwell location,
Royal Gaitor complex and Albert Hall building identity. The Amber inventory
and Sanganer Sanghiji sources describe different places, so the exact
designation for the Sanganer temple remains unresolved. The Ahar museum
source identifies the wider site. The specific cenotaph still needs its own
evidence. All 11 remain blocked. No canonical ID was changed.
[Amber Heritage Walk](https://www.tourism.rajasthan.gov.in/content/dam/rajasthan-tourism/english/pdf/Heritage_Walk_Mail.pdf)
[Nahargarh travel plan](https://www.tourism.rajasthan.gov.in/content/dam/environment/Env/PDF_Files_II/Final%20Report%20Tourism%20Matserplan%20Nahargarh%20ESZ%2003-07-2023.pdf)
[Central Museum monument record](https://ignca.gov.in/asi_reports/RJJPR_033.pdf)
[Sanganer religious sites](https://www.tourism.rajasthan.gov.in/content/rajasthan-tourism/en/religious-places.html)
[Ahar museum](https://www.tourism.rajasthan.gov.in/content/rajasthan-tourism/en/museums-to-visit.html)

The archive replay found 34 Jaipur and 3 Varanasi exact Wikivoyage matches,
all conditional pending distribution review. None cleared the current
training policy. Exact matches support provenance. Licensing and attribution
still require checks for reuse, imported material and share-alike obligations.
[Wikivoyage copyleft](https://en.wikivoyage.org/wiki/Wikivoyage:Copyleft)
[Wikimedia reuse terms](https://foundation.wikimedia.org/wiki/Policy:Terms_of_Use)

The local handoff is `tmp/phase7/curator-handoff.json`. It binds the three
annotated queues to exact batch IDs and hashes. In Lab, select the matching
canonical city and version, import its queue and use **Ready for curator**.
Export each city's decisions under a distinct filename. DataFactory
independently validates the approved exact values and checks the signature
against the authorized curator's allowlist before staging a candidate.
The existing regression suite verifies signer mismatch, tampering and an
isolated fixture candidate. The real candidate requires signed approvals.
[Command sequence and trust boundary](OFFLINE_INTELLIGENCE_PHASE_SIX.md#review-and-candidate-workflow)

From the DataFactory checkout:

```powershell
$env:PYTHONPATH = (Get-Location).Path
& .venv/Scripts/python.exe ../YatraCanvas/tmp/phase7/replay_curator.py
& ../YatraCanvas/tmp/phase7/verify_data.ps1
```

## Training and model readiness

[PARTIAL] The fresh canonical audit found no approved fields or eligible
places, and zero examples in all six city holdout rotations. The 282
existing descriptions lack curator approval. There are zero unique training
places, cities, source URLs and tasks. The corpus-level duplicate,
cross-city alias and policy rejection counters are zero because no examples
entered splitting. The 37 conditional archive matches remain excluded.
No real training ran.

| Synthetic CPU comparison | Exact | Schema-valid | Correct abstentions | Median, ms |
| --- | ---: | ---: | ---: | ---: |
| Deterministic retrieval | 8/8 | 8/8 | 6/6 | 0.003 |
| Base student, raw | 0/8 | 0/8 | 0/6 | 208.772 |
| Existing LoRA adapter, raw | 0/8 | 0/8 | 0/6 | 222.663 |
| Existing LoRA adapter with retrieval and constrained decoding | 6/8 | 8/8 | 6/6 | 67.973 |

The evaluation uses eight existing synthetic held-out examples, one CPU
thread and local artifacts. The constrained adapter abstained on both
answerable examples. The raw variants yielded zero schema-valid answers,
so those outputs do not establish factual correctness. Deterministic retrieval
remains the production path. Real performance comparisons require a representative,
approved corpus and device profiling.

The Windows Python runtime measured a peak working set of 431,652,864 bytes
for the raw adapter and 430,329,856 bytes for constrained decoding. Both
measurements include the interpreter and model load.

## Benchmarks

The host used Windows 11 build 26200, AMD Ryzen 7 5800H and SQLite FFI.
Warm means use 30 repetitions. First answers include pack initialization
and recommendation retrieval. The ranking benchmark uses 300 iterations
over 70 candidates and includes constraint assertions.

All 84 real-pack fixture prompts passed across Jaipur, Udaipur and Varanasi.
That includes 18 ambiguity, unknown-place, live-information and unsupported
instruction cases. The separate typo check identified the expected place.
The ranking fixtures measured zero duplicate IDs and zero visit-budget
violations in 300 runs. These rates describe the exercised fixtures.

| Windows host and flags enabled | First answer, ms | Install, ms | SQLite open, ms | Warm answer, ms | City lookup, ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Jaipur | 124.017 | 101.542 | 7.721 | 0.764 | 0.040 |
| Udaipur | 39.736 | 27.154 | 4.900 | 0.770 | 0.028 |
| Varanasi | 43.364 | 30.616 | 5.047 | 0.797 | 0.025 |

Mean ranking fixture time was 0.853 ms. A Jaipur suggestion for a recorded
50-minute window took 5.355 ms, including local retrieval and ranking. The
APK's extracted SQLite databases answered the host integrity check and
the timed 30-row query. Device memory and scrolling performance still need
measurement on physical hardware.

| Data pipeline measurement | Result |
| --- | --- |
| Cached review preflight | 18 Jaipur in 5.670 s, 16 Udaipur in 2.962 s, 9 Varanasi in 4.547 s |
| Duplicate proposal IDs | 0 across 43 proposals |
| Evidence research | New references for 5 of 11 blocked places |
| Isolated Jaipur app projection | 685 matching canonical IDs, 1.390 s |
| Three-city corpus audit with rotations | 15.505 s |

The projection benchmark is a local export of an existing release with test
media enabled. It is outside the app, and no production candidate was
created. The report makes no cross-phase speed claim when run conditions
differ.

## Android test APK and acceptance

[IMPLEMENTED] The Phase 7 test APK was archived locally as
`build/releases/phone/20261124-003007/YatraCanvas-Phase7-Android-test.apk`. The regular
application ID is `com.yatracanvas.yatra_canvas`, version `0.1.0+1`,
minimum API 24 and target API 36. Android tools verified the manifest,
Internet permission, release debuggable flag and APK Signature Scheme v2.
The development certificate matches Phase 6. The three ABIs are
arm64-v8a, armeabi-v7a and x86_64.

- Gradle release build took 76.7 seconds. Size 113,337,140 bytes. SHA-256
  `d942ba5047deccd442b2eaed912fe5ca4b6926326ac232fd8d37a203815d3421`.
- Configured backend `https://yatra-canvas.onrender.com`. All three compiled
  ABI binaries contain the configured origin.
- Offline assistant and diagnostics flags enabled. The ZIP inventory found
  zero experimental model weights. The credential scan found zero matching
  credential files or tested key patterns.
- Physical result **BLOCKED**. No authorized phone was available.
- Emulator result **PASS for installation, launch and navigation**. On an
  x86_64 API 37 emulator, one cold launch took 2,228 ms with Wi-Fi and
  mobile data both reported off. A separate run reached Home and Explore
  and resumed successfully. The cold launch in that run took 3,176 ms.
  Android returned no duration for the resume. The two runs establish
  offline launch and navigation separately. The copilot and replan flow
  were verified by Flutter tests and still need end-to-end device review.

```powershell
.\tools\build_android_release.ps1 -SkipPubGet -SkipValidation -EnableOfflineAssistant -EnableTestDiagnostics
$apk = 'build/releases/phone/20261124-003007/YatraCanvas-Phase7-Android-test.apk'
.\tools\install_android_release.ps1 -VerifyOnly -ApkPath $apk
python tools/android_acceptance.py --apk $apk --launch --out tmp/phase7/phone-launch.json
```

For a phone, copy the APK and open it through Files. The matching development
certificate supports an update over the previous test release.

1. Record the phone model, Android version and time to the first usable screen.
2. Open Explore, Discover, Jaipur and a place with a bundled image.
3. Ask for historical places, a comparison and current ticket prices.
4. Save two local places, lock one, and generate a trip. Ask for the recorded
   itinerary and a lighter day.
5. Ask to replan. Open the preview and choose Keep current plan. Reopen and
   confirm a preview. Check that locks and a rest day remain intact.
6. Disable Wi-Fi and mobile data. Restart and reopen the pack, itinerary,
   assistant and map overview. Reconnect and retry live city discovery.
7. Export sanitized ADB diagnostics with a new output filename.

## Test results

| Suite | Pass | Fail | Skip |
| --- | ---: | ---: | ---: |
| YatraCanvas Flutter | 426 | 0 | 1 |
| YatraCanvas copilot and ranking with APK flags | 17 | 0 | 0 |
| YatraCanvas host tooling | 4 | 0 | 0 |
| FastAPI | 516 | 0 | 4 |
| DataFactory | 441 | 0 | 0 |
| CityPack Lab Flutter | 105 | 0 | 0 |
| CityPack Lab Python | 21 | 0 | 0 |

The Flutter skip is the opt-in hosted smoke. FastAPI reported four skips and
four dependency warnings. Full app analysis and scoped Lab analysis had
zero issues. The Flutter build warned of upcoming Kotlin Gradle Plugin
compatibility changes. Full logs are in `tmp/phase7`.

## Changes and rollback

- YatraCanvas adds `offline_attraction_ranking.dart` and
  `offline_trip_context.dart`, extends `offline_travel_assistant.dart`
  and `city_pack_repository.dart`, and wires the existing Discover sheet
  and replan dialog. The local trip service, replan response model and
  automated regressions cover preview safety.
- DataFactory adds validated government follow-ups in `heritage_research.py`
  and covers their effect on blocked proposals in its test.
- CityPack Lab parses and displays the optional follow-ups in the existing
  review screen. It keeps compatibility with earlier review batches.

The earlier APK and the three Phase 6 Git checkpoints provide rollback.
Use `-VerifyOnly` to check the earlier package and ADB install with
`-ApkPath` to reinstall it while keeping app data. The preserved Phase 6 path
is `build/releases/phone/20261122-214945/YatraCanvas-Phase6-Android-test.apk`.
The real canonical release remains the data rollback point.

## Phase eight

[PLANNED] Verify the copilot, itinerary preview and network recovery on the
owner's phone and a lower-memory phone. Use the actual results to prioritize
startup and interaction tuning. Obtain exact entity evidence and signed
decisions for the ready records, then certify an isolated pack. Reassess road
time validation and the student model once suitable evidence and held-out
data are available.

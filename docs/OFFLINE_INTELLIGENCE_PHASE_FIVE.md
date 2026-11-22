# Offline intelligence phase five

Verified on 2026-11-22. Phase 4 was checkpointed locally at `643bc39`
in YatraCanvas, `595e36b` in DataFactory, and `c528843` in CityPack Lab.
The account-library draft stayed outside the checkpoint.

## Review and coverage

[IMPLEMENTED] The Phase 5 preflight checks the canonical fingerprint, current
field value, proposal hash, evidence revision and identity. It independently
replays the evidence to reproduce the proposed text. A sole agency homepage
does not qualify as a traceable reference for a structured claim. Lab displays
the resulting readiness, previous provenance where present, references and
block reasons. Readiness filters preserve existing decisions, navigation and
saved sessions. Reviewers can flag identity and source conflicts separately.

Of the 29 original drafts, Jaipur had 9 ready and 5 needing evidence,
Udaipur had 4 ready and 5 needing evidence, and Varanasi had 6 ready.
The other original draft classifications each have zero records. Review-ready
means a human can inspect the evidence and decide. It confers no approval.

| Metric, Phase 4 → Phase 5 | Jaipur | Udaipur | Varanasi |
|---|---:|---:|---:|
| Existing descriptions | 108 → 108 | 74 → 74 | 100 → 100 |
| Source-supported descriptions | 42 → 45 | 3 → 10 | 4 → 6 |
| Unresolved descriptions | 66 → 63 | 71 → 64 | 96 → 94 |
| Pending review proposals | 14 → 18 | 9 → 16 | 6 → 9 |
| Ready for curator review | 12 | 11 | 9 |
| More evidence needed | 6 | 5 | 0 |
| Pending history fields | 6 → 7 | 6 → 6 | 3 → 4 |
| Pending architecture fields | 0 → 0 | 0 → 0 | 2 → 2 |
| Curator-approved descriptions | 0 → 0 | 0 → 0 | 0 → 0 |
| Published improvements | 0 → 0 | 0 → 0 | 0 → 0 |
| Training-eligible places | 0 → 0 | 0 → 0 | 0 → 0 |

The final 43 drafts comprise 24 exact Wikidata description links, 17 history
fields and two architecture fields. Actual curator approvals and rejections
both remain zero. There are zero approved history and architecture fields.
The canonical fingerprints match Phase 4. Pack data distribution remains
gated on curator decisions and separate release authorization.

## Archives and identity

[IMPLEMENTED] The rights audit gives each of the 37 matched Wikivoyage
descriptions a local review record with the canonical field hash, listing ID,
archived text, source revision, snapshot digest and attribution requirements.
There are 34 Jaipur matches at revision 5352111 and three Varanasi matches at
revision 5367402. All 37 are conditional distribution candidates. Zero have
confirmed distribution clearance. Individual authorship and imported-text
obligations remain unresolved. An exact normalized match establishes source
support and leaves open whether text was copied, adapted or independently
authored. The Phase 5 activation lane keeps these records in rights review.
[Jaipur revision](https://en.wikivoyage.org/wiki/Special:PermanentLink/5352111) ·
[Varanasi revision](https://en.wikivoyage.org/wiki/Special:PermanentLink/5367402)

English Wikivoyage's general CC BY-SA 4.0 framework permits reuse under its
terms. Each proposed distribution must check the exact archived revision
for special credit or imported material, retain attribution and license
notices, indicate modifications, and address share-alike for adaptations
where applicable. Whether a specific training or model distribution plan
triggers additional obligations remains unresolved. Current corpus policy
excludes all 37 matches. No rights were inferred from similarity alone.
[Wikivoyage copyleft](https://en.wikivoyage.org/wiki/Wikivoyage:Copyleft) ·
[Wikimedia terms](https://foundation.wikimedia.org/wiki/Policy:Terms_of_Use) ·
[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/legalcode.en)

Jaipur has more supported descriptions largely because it has 34 matched
archived listings. Udaipur has zero and Varanasi has three. Of the 64
unresolved Udaipur descriptions, 36 lacked a full pinned text match after
replay, 24 lacked a cached linked snapshot and four lacked a QID. Of the 94
in Varanasi, the respective counts were 44, 17 and 30. Three additional
Varanasi descriptions had an identity or receipt issue.

Udaipur and Varanasi expanded to 52 selected items each. The run captured
29 additional snapshots with 34 requests and replayed 50 Udaipur and 51
Varanasi items. Jaipur replayed 37 cached items. Two Jaipur items recovered
identity using matching canonical OSM references and close coordinates.
The fallback requires the source record and exact corresponding Wikidata
ID. The release geometry and duplicate checks still apply. Expanded replay
found no source clearance for absent visitor facts, fares or schedules.
[Wikidata structured data licensing](https://www.wikidata.org/wiki/Wikidata:Licensing)

## Signed candidate and rollback

[IMPLEMENTED] The Phase 5 activation command verifies an OpenSSH signature
under the operator-supplied allowlist. Keep that file in an independently
managed location. Only authorized release operators should register or
remove public keys. Lab contributor labels support display and local
review history. The candidate uses the authenticated signer principal as
the applied author and keeps the original statement and signature. The
statement binds the exact value and decision timestamp to a draft ID, plan
and release fingerprint. Stale plans, weak evidence, invalid signatures
and unknown principals block activation.

The command requires the signed base to remain the canonical head,
copies it to a separate candidate root, and uses the existing repair
dry-run, importer and app-pack validator. A synthetic fixture exercised
signing, tampering, a mismatched principal, candidate generation and
optional sidecar validation. A successful isolated candidate has a
`candidate.json` receipt. The original pack remains the rollback point.
The legacy review transport stays available for earlier workflows. Use the
signed lane for Phase 5 activation. Certification and publication remain
separate operator actions. There is no real candidate because the work
received no authorized decisions.

From DataFactory, with its virtual environment active:

```powershell
$out = '../YatraCanvas/tmp/phase5'
$prior = '../YatraCanvas/tmp/phase4'
$jaipur = 'releases/india/rajasthan/jaipur/v5-offline-startpoints-01'
$udaipur = 'releases/india/rajasthan/udaipur/v3-app-fallbacks'
$varanasi = 'releases/india/uttar_pradesh/varanasi/v3-app-fallbacks'
python -m datafactory.archive_rights --pack $jaipur --snapshots "$prior/wikidata" --wiki "$prior/wiki" --out "$out/rights/jaipur.json"
python -m datafactory.evidence_collection --pack $udaipur --snapshots "$out/wikidata" --out "$out/new-udaipur-job" --limit 52 --max-requests 17
python -m datafactory.evidence_collection --pack $udaipur --snapshots "$out/wikidata" --out "$out/new-udaipur-job" --limit 52 --run
$batch = "$out/final/udaipur/review/review-batch.json"
python -m datafactory.curator_activation inspect --pack $udaipur --batch $batch --snapshots "$out/wikidata" --out "$out/final/udaipur/preflight.json" --review-queue "$out/final/udaipur/curator-queue.json"
```

Select the exact city version in Lab and open `curator-queue.json`.
After the curator makes and exports real decisions, use the registered
key and the namespace below. The operator supplies `$allowedSigners`,
`$curatorPrivateKey` and `$principal` from the existing authority process.

```powershell
python -m datafactory.curator_activation statement --pack $udaipur --batch $batch --snapshots "$out/wikidata" --decisions decisions.json --principal $principal --out "$out/statement.json"
ssh-keygen -Y sign -f $curatorPrivateKey -n yatracanvas-enrichment-v1 "$out/statement.json"
python -m datafactory.curator_activation candidate --pack $udaipur --batch $batch --snapshots "$out/wikidata" --statement "$out/statement.json" --signature "$out/statement.json.sig" --allowed-signers $allowedSigners --out "$out/candidate-udaipur" --version reviewed-v1
```

## Corpus and model

[PARTIAL] All six city rotations returned zero train, validation or test
examples. Unique training cities and places, retained examples and
corpus-level rejections are each zero. The real prepare command stopped at
the eligibility gate and produced no corpus. The existing corpus retains
source, QID, alias, exact and near-duplicate checks. Synthetic tests cover
held-out examples and leakage. The signed candidate fixture proves the
approved evidence projection without changing a real dataset. Model
promotion requires representative held-out data and device results.

```powershell
python -m datafactory.travel_training audit --pack $jaipur --pack $udaipur --pack $varanasi --validation-city udaipur --evaluation-city varanasi --rotate --out "$out/corpus.json"
python -m datafactory.travel_training prepare --pack $approvedJaipur --pack $approvedUdaipur --pack $approvedVaranasi --validation-city udaipur --evaluation-city varanasi --out "$out/approved-corpus"
```

| Existing synthetic CPU fixture | Schema valid | Exact | Correct abstentions | Median |
|---|---:|---:|---:|---:|
| Retrieval | 8/8 | 8/8 | 6/6 | 0.003 ms |
| Random base, raw | 0/8 | 0/8 | 0/6 | 233.19 ms |
| Adapter, raw | 0/8 | 0/8 | 0/6 | 242.91 ms |
| Adapter, constrained | 8/8 | 6/8 | 6/6 | 68.45 ms |

The constrained adapter abstained on both answerable questions. The base
weights and adapter are 108,920 and 4,632 bytes, respectively. The local
fixture replay used existing artifacts on one CPU thread and ran with
model downloads disabled. Peak Windows working set, including Python and
model loading, was 429,305,856 bytes for raw adapter evaluation and
428,298,240 bytes for constrained evaluation. Phase 5 retained the
deterministic assistant and deferred training on a real corpus.

## User-facing app and Android

[IMPLEMENTED] The assistant can explain how a recommendation relates to
selected categories or cite a reviewed interest field. It can combine
selected interests, an estimated short visit and existing itinerary
exclusions. It uses existing CityPack and planner data and continues to
decline unverified live conditions. The expanded matrix checks 63
questions over three real bundled packs. A separate test verifies that
short interest recommendations omit an already selected place.

[IMPLEMENTED] The regular test APK built in 97.5 seconds. Android tools
verified version 0.1.0+1, package `com.yatracanvas.yatra_canvas`, Android
API levels 24 to 36 as minimum and target, and APK v2 signature with the
development key. It contains six bundled SQLite CityPacks and supports
arm64-v8a, armeabi-v7a and x86_64. It contains no experimental model weight
files. The build enabled the offline assistant and configured the HTTPS
Render origin. A read-only GET to that origin returned the YatraCanvas API
service identity. APK size is 113,189,684 bytes, the same as Phase 4.
ADB reported zero attached devices. Phone acceptance is pending.

```powershell
flutter build apk --release --flavor regular --dart-define=API_BASE_URL=https://yatra-canvas.onrender.com --dart-define=ENABLE_OFFLINE_ASSISTANT=true
```

Local phone artifact
`C:\Users\girir\Documents\YatraCanvas\build\releases\phone\20261122-161327\YatraCanvas-Phase5-Android-test.apk`.
SHA-256 `AF20F387AB36FA87F2FABADDBBAEFD21A1F22FE25FB54DFA39536C0E7F5BDAC1`.

### Physical-device checklist

1. Transfer the APK and install it through Files. Record Android version,
   model and whether the test is a fresh installation or an upgrade.
2. Launch the app and record time to a usable screen.
3. Open Discover and find a prepared city.
4. Prepare the bundled CityPack and exercise any download option exposed by the build.
5. Open place details and verify identity and description fallback.
6. Check a loaded photo and an image fallback.
7. Enable airplane mode and reopen the prepared city.
8. Ask for a place explanation, comparison and unavailable opening hours.
9. Test short-trip interest suggestions against selected places.
10. Generate an itinerary and check locked activities and stop order.
11. Save the itinerary and reopen it.
12. Terminate and restart the app while still offline and reopen the itinerary.
13. Repeat discovery on a slow network and record loading behavior.
14. Simulate an unavailable backend and verify local fallback.
15. Record app storage and peak memory where the device tooling permits.

## Performance, tests and next phase

New network acquisition and planning took 92.41 seconds for Udaipur and
96.25 seconds for Varanasi, about 0.15 new snapshots per second combined.
Each job had one fetch error. Udaipur reached the request cap. Cached
replay and batch validation performed no provider requests. The six
corpus rotations took 13.44 seconds.

| Windows desktop measurement | Jaipur | Udaipur | Varanasi |
|---|---:|---:|---:|
| Cached collection and planning, seconds | 1.23 | 1.94 | 1.80 |
| Draft generation, milliseconds | 79.12 | 163.82 | 52.83 |
| Lab annotated batch read and parse, milliseconds | 41.57 | 2.12 | 11.07 |
| Lab session serialization and restore mean, milliseconds | 0.083 | 0.028 | 0.019 |
| Fresh test directory first assistant answer, milliseconds | 124.82 | 35.32 | 41.24 |
| SQLite copy and open, milliseconds | 111.16 / 7.67 | 27.00 / 5.31 | 30.80 / 6.94 |
| Warm lookup mean, milliseconds | 1.07 | 1.08 | 1.21 |
| Assistant test process resident memory change, MiB | 5.64 | 1.96 | 2.57 |

Assistant lookup figures use 30 lookups per city on the desktop host.
The first process lookup took 497.83 ms during concurrent verification.
The measurement does not isolate app startup or phone overhead. Lab
measurements use real annotated batches and 100 synthetic-empty session
round-trips. The final scope adds no data migration, runtime model
dependency or app assets. OpenSSH is an operator-side requirement.

DataFactory adds `curator_activation.py` and `archive_rights.py` and
extends evidence replay and corpus folder promotion. CityPack Lab adds
activation readiness parsing, filters and source-conflict decisions.
YatraCanvas extends the assistant service and its tests.

| Suite | Passed | Failed in final run | Skipped |
|---|---:|---:|---:|
| DataFactory Python | 440 | 0 | 0 |
| CityPack Lab Flutter | 105 | 0 | 0 |
| CityPack Lab Python | 21 | 0 | 0 |
| YatraCanvas Flutter | 413 | 0 | 1 |
| YatraCanvas focused offline Flutter | 35 | 0 | 0 |
| FastAPI backend | 516 | 0 | 4 |

Scoped Flutter analysis passed in both apps. An intermediate DataFactory
run hit a Windows access denial at the atomic rename after dataset files
had closed. Promotion now retries only the observed access or sharing
codes with an intact staging folder and absent destination. The retry
budget is 400 ms. The full rerun passed, including the targeted
regression and the previously affected rotating corpus fixture. Lab's Python
certification tests passed with an isolated temporary directory. Planner
assertions and timeout settings stayed as tested in the baseline. FastAPI
reported four dependency warnings.

Phase 6 should start with authorized review of the 32 ready drafts,
place-specific references for the remaining 11, and rights clearance for
the 37 archived descriptions. Complete phone acceptance on the test APK.
Use verified approvals to stage certified candidates and build an
adequately varied corpus before revisiting distillation.

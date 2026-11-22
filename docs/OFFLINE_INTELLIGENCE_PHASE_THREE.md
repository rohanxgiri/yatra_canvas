# Offline intelligence phase three

Audit date 2026-11-22. Scope covers the three local checkouts and read-only
canonical inputs. The Phase 2 checkpoints are `a84f7f8` in YatraCanvas,
`869ed8c` in DataFactory, and `b527d4f` in CityPack Lab. The account-library
review draft stayed outside these commits.

## Release audit and root cause

[IMPLEMENTED] `datafactory.eligibility_audit` validates and fingerprints each
release and explains every tracked field. The corpus builder resolves the latest
field provenance and requires a current curator approval before checking the
training license or generation method. All three releases stop at that
approval stage. Legacy descriptions remain readable. A source on the place
itself does not establish the source, rights, or review history of its text.

| Metric | Jaipur | Udaipur | Varanasi |
|---|---:|---:|---:|
| Canonical version | `v5-offline-startpoints-01` | `v3-app-fallbacks` | `v3-app-fallbacks` |
| Total places | 685 | 324 | 348 |
| Places with a description | 108 | 74 | 100 |
| Places with a verified description | 0 | 0 | 0 |
| Places with a place-level source reference | 684 | 324 | 348 |
| Places with description field provenance | 39 | 0 | 3 |
| Places with a description field source URL | 36 | 0 | 3 |
| Places with a Wikidata item reference | 66 | 74 | 68 |
| Places with a missing description and a Wikidata reference | 2 | 4 | 1 |
| Places with recognized field-license metadata | 0 | 0 | 0 |
| Places with missing or unknown license among field-provenance rows | 39 | 0 | 3 |
| Places with a current curator-approved identity and field receipt | 0 | 0 | 0 |
| Places with approved evidence eligible for offline projection | 0 | 0 | 0 |
| Places eligible for training | 0 | 0 | 0 |
| Pending new enrichment fields | 4 | 5 | 1 |
| Pending provenance-only description reviews | 1 | 2 | 1 |
| Pending proposals, total | 5 | 7 | 2 |
| Approved enriched records | 0 | 0 | 0 |
| Remaining missing fields across the nine review fields | 6,057 | 2,842 | 3,032 |

The field funnel is 108 → 39 → 0 → 0 in Jaipur, 74 → 0 → 0 → 0 in Udaipur, and
100 → 3 → 0 → 0 in Varanasi for populated fields, fields with provenance,
current approvals, and training eligibility. The 39 Jaipur provenance entries
include 36 Wikivoyage entries, two manual resolutions and one CityPack Lab entry.
The three Varanasi entries are Wikivoyage. The reports count reasons by place and
by field. Reasons overlap, and the field totals include empty field positions.
The offline projection count refers to new reviewed content. CityPack Lab
certification evaluates publication readiness separately.

[IMPLEMENTED] The shared projection check now handles incomplete review objects
without throwing a missing-key error. It checks the exact current value and
identity, curator, date, source, license, and retained evidence. This defensive
fix does not change the result on these releases. The input fingerprints match
the Phase 2 corpus audit.

## Source rights and evidence recovery

Primary terms checked 2026-11-22. The choices below govern this workflow.
Provider terms, third-party content, and eventual model distribution still
require review for their specific use.

| Source | Offline redistribution and transformation | Training and model artifact decision |
|---|---|---|
| Wikidata structured item data | CC0 applies to structured items, including item descriptions and statements. Retain attribution and revision in the provenance record for traceability. Text on other namespaces and linked content have their own terms. | Exact CC0 excerpts need current verified evidence and curator approval. Renderings of structured statements remain outside the existing corpus policy. Artifact distribution would also require clearance of the selected model and dependencies. [Wikidata licensing](https://www.wikidata.org/wiki/Wikidata:Licensing), [CC0 legal code](https://creativecommons.org/publicdomain/zero/1.0/legalcode.en) |
| Wikipedia and Wikivoyage text | Check the page revision, footer, history, imported material and attribution. CC BY-SA may require downstream attribution, notices, indication of changes, and share-alike on adapted text. | The training workflow excludes share-alike material. Corpus adaptation and model distribution obligations require a separate rights decision. [Wikimedia Terms of Use](https://foundation.wikimedia.org/wiki/Policy:Terms_of_Use) |
| OpenStreetMap | ODbL governs the database, including attribution and share-alike obligations on public use of qualifying derivative databases. Individual contents may carry distinct rights. | An OSM ID or a database source record supplies no license proof for description text. ODbL sources are outside the training policy. [OpenStreetMap copyright and license](https://www.openstreetmap.org/copyright) |
| Wikimedia Commons | Check every media file's author, source, license, notices, and other rights. Adaptation and redistribution follow that file's conditions. | Commons media stays with the existing media workflow. A MediaWiki or Wikidata reference supplies no training or model distribution permission for an image. [Commons licensing](https://commons.wikimedia.org/wiki/Commons:Licensing) |
| Geoapify | Contractual terms include OpenStreetMap attribution, Geoapify attribution for the free plan, and API-specific obligations. Image URLs require separate item-level rights. | Any training or artifact use requires review of the actual plan, upstream rights and payload. [Geoapify terms](https://www.geoapify.com/terms-and-conditions/) |
| Overture Places | Check the input release and source-level license. Current source inventories show multiple licenses and distinguish derived databases using OpenStreetMap. | Legacy rows with a missing license require a traceable source and field match. The current catalog cannot establish historical field rights. [Overture Places guide](https://docs.overturemaps.org/guides/places/) |

[IMPLEMENTED] Capture uses the canonical QID, explicit HTTPS acquisition with a
project User-Agent, a per-city cap, pacing, bounded timeout retries, a shared
cache lock and response limits. Replay checks the stored bytes against their
digest, matches a normalized name or alias, and requires Earth coordinates
within 350 m plus the existing geography and duplicate checks. Its bounded
source rules use candidate English item descriptions and referenced Wikidata
heritage designations. The designation names were checked against their actual
items. [Wikimedia User-Agent policy](https://foundation.wikimedia.org/wiki/Policy:Wikimedia_Foundation_User-Agent_Policy),
[state protected monument](https://www.wikidata.org/wiki/Q17047640),
[monument of national importance](https://www.wikidata.org/wiki/Q17047513)

The run replayed 18 snapshots per city, prioritizing missing descriptions and
then prominence. The three releases contained 208 QID references, leaving 154
outside the capture sample. Jaipur had two name or alias mismatches
and one geography rejection. Udaipur and Varanasi had no identity validation
rejections in this sample. Ten new heritage field proposals retain the
attributed rendering, item revision, statement ID and digest. Royal Gaitor
(Jaipur), Gangodbhav Kund and Chunda Palace (Udaipur), and BrijRama Palace
Varanasi (Varanasi) have exact existing description matches against current
Wikidata revisions. The recovery drafts document those revisions without
asserting historical source authorship. A curator can approve each receipt
while preserving the existing text. The recovery test proves that an exact
approved CC0 receipt passes the eligibility check in a new fixture release.
Real records remain at pending review.

The current review surface tracks short and detailed descriptions, history,
cultural significance, accessibility, facilities, and editorial visit highlights,
family guidance, and visitor guidance. Name, category and alias inputs are
canonical identity or classification data. Visit durations are pack estimates.
Protected or transient facts such as times, prices and live conditions require
their own verified workflow. The Wikidata replay currently creates proposals
for descriptions and history. Broader editorial, practical, and identity
coverage needs verified evidence from additional sources.

## Local workflow

From the DataFactory checkout with its virtual environment active:

```powershell
$jaipur = 'releases/india/rajasthan/jaipur/v5-offline-startpoints-01'
$udaipur = 'releases/india/rajasthan/udaipur/v3-app-fallbacks'
$varanasi = 'releases/india/uttar_pradesh/varanasi/v3-app-fallbacks'
$out = '../YatraCanvas/tmp/phase3'
python -m datafactory.eligibility_audit --pack $jaipur --pack $udaipur --pack $varanasi --out "$out/eligibility"
python -m datafactory.wikidata_enrichment --pack $jaipur --snapshots "$out/snapshots" --out "$out/review-final/jaipur"
python -m datafactory.wikidata_enrichment --pack $jaipur --snapshots "$out/snapshots" --out "$out/review-final/jaipur" --run
# Add --capture 18 to explicitly fetch uncached public items using curl.
```

Repeat the replay with the other release paths and city output folders. Use
`--field` to restrict the batch, `--limit` to bound selected places, and
`--stop-after` to checkpoint work. Creating `job/cancel.request` requests a stop
between items. Remove the marker and rerun the identical plan to resume.
A job lock rejects concurrent workers. Cached per-item outcomes preserve draft
IDs across resume. The CLI validates cached receipts during replay. A changed
release or evidence inventory requires a new job folder.

From CityPack Lab, the following stages a local QA copy of the exact release.
Repeat for Jaipur and Varanasi with their audited versions. The default target
is the Lab's asset directory. A separate target supports inspection without
changing the bundled assets.

```powershell
python tools/sync_city_packs.py --source ../YatraCanvas-DataFactory --cities Udaipur --version v3-app-fallbacks --target ../YatraCanvas/tmp/phase3/lab-review-assets
```

In **AI Enrichment**, open the DataFactory `eligibility.json` and
`job/review-batch.json` for the active city. A report identifies its source
version even if the installed Lab pack differs. Approval requires the exact
base release and a current compatible place. Open each proposal to compare
the current value, proposed value, source evidence, revision, license and
training status. Review a proposal individually before marking it for checked
batch approval. Status and field filters support targeted rejection. Undo
reverts the last local review action, and export records the decisions and
session history. The release gate is the publication decision.

After actual curator approval, export and validate the repair. Apply and
generate a new pack only after the corresponding release authorization.

```powershell
python -m datafactory.enrichment_batch export --pack $jaipur --batch "$out/review-final/jaipur/job/review-batch.json" --decision enrichment-decisions.json --out "$out/approved-repair.zip"
python -m datafactory citylab-import --file "$out/approved-repair.zip" --dry-run
python -m datafactory citylab-import --file "$out/approved-repair.zip" --apply --output-version $newVersion
python -m datafactory app-pack --city Jaipur --version $newVersion --output "$out/approved-app-pack"
```

## Corpus and model

[PARTIAL] The audited split counts are 0 train (Jaipur), 0 validation (Udaipur),
and 0 test (Varanasi). The builder created zero examples, approved zero and
rejected zero at deduplication and later corpus gates. Every place stopped at
the earlier eligibility stage. Each split is missing at least its first
eligible non-duplicate example. The four pending exact matches could help
establish eligibility across all three cities after review. Their quantity and
variety remain insufficient for a meaningful model comparison.

The corpus retains stable place IDs, held-out cities, QID and evidence-URL
isolation, near-duplicate elimination, and the typed answer contract. It also
blocks a cross-city alias overlap with a previously selected name or alias.
Holdout rows get priority over training rows in this check. Later
corpus quality work should establish diverse real tasks before undertaking
model training. Phase 2's raw student 0/8 valid, constrained student 6/8
correct, and retrieval 8/8 correct remain historical synthetic results.
The Phase 3 run ended at corpus audit. The optional installation tests exercise
checksums, cancellation, removal and default gating. ADB reported zero attached
devices. A future Android experiment needs a license-reviewed compact
quantization, measured download and memory budgets, a runtime compatibility
test, and an offline baseline comparison before model promotion.

```powershell
python -m datafactory.travel_training audit --pack $jaipur --pack $udaipur --pack $varanasi --validation-city udaipur --evaluation-city varanasi --out "$out/corpus-phase3.json"
python -m datafactory.travel_training prepare --pack $approvedJaipur --pack $approvedUdaipur --pack $approvedVaranasi --validation-city udaipur --evaluation-city varanasi --out "$out/corpus"
python -m datafactory.travel_training evaluate --dataset "$out/corpus" --out "$out/retrieval.json"
python -m datafactory.travel_training train --dataset "$out/corpus" --model $reviewedModel --revision $modelRevision --out "$out/adapter"
```

The latter three commands require a qualifying corpus. The Phase 2 schema,
training and evaluation syntax is documented separately.
[Phase 2 training and evaluation](OFFLINE_INTELLIGENCE_PHASE_TWO.md)

## Retrieval and verification

[IMPLEMENTED] Native Discover retrieves city categories, major attractions,
history interests, estimated short visits, known place aliases, and reviewed
details such as accessibility and cultural significance. It exposes gaps in
the reviewed field inventory and declines ambiguous and live requests.
Recommendation estimates describe time at the venue. The itinerary retains the
current deterministic planner.

The assistant test evaluates 45 hand-checked questions against the
three shipped SQLite packs. These include real names, city queries, estimated
durations, ambiguous aliases, two-place comparison, ticket and schedule
questions, and an injected instruction in the question. Existing focused tests
also verify checksum-bound citations and source attribution.

| Local host measurement | Jaipur | Udaipur | Varanasi |
|---|---:|---:|---:|
| Canonical eligibility audit, seconds | 0.78 | 0.47 | 0.85 |
| Capture and replay with partial cache, seconds | 20.43 | 15.71 | 22.52 |
| Batch item processing, milliseconds | 26.7 | 27.1 | 13.5 |
| Local app pack generation, seconds | 9.38 | 4.79 | 6.26 |
| App pack SQLite size, bytes | 1,425,408 | 749,568 | 884,736 |
| Assistant test SQLite install / open, milliseconds | 99.04 / 7.59 | 28.92 / 5.17 | 29.85 / 5.63 |
| Assistant first answer with a fresh temp directory, milliseconds | 114.91 | 37.18 | 38.91 |
| Assistant warm lookup, 30-answer mean in milliseconds | 1.14 | 1.14 | 1.00 |
| Test process resident memory change, MiB | 5.63 | 2.44 | 1.73 |

Batch validation accepted all 14 planned drafts for human review. Identity
rejections occurred earlier in the snapshot selection step. Local projection
benchmarks used the existing canonical inputs and separate scratch outputs.
Additional shipped storage from Phase 3 is zero. The app sidecar gains entries
only after newly reviewed fields are included in an authorized pack.
The focused suite's first Jaipur process lookup took 275.99 ms and its warm
mean was 1.74 ms. That benchmark matches the Phase 2 lookup command. The
per-city runs use a fresh test directory after the test process has started.
Resident memory measurements include the test process and SQLite and reflect
the change from the start to the end of each city case. They provide no
isolated peak or phone measurement. Exact-version Lab sync took 15.03 seconds
across the three packs, and the Lab parsers loaded all three audit files and
all 14 proposals against matching version receipts. Reruns preserved all
original draft IDs and produced zero new drafts.

The regression and performance commands use the existing entry points:

```powershell
flutter test test/offline_travel_assistant_test.dart test/offline_city_pack_test.dart test/offline_model_store_test.dart
flutter test
python -m pytest -q
python -m unittest discover -s tools -p 'test*.py'
```

## Code and test inventory

| Checkout | Changed areas | Test results |
|---|---|---|
| DataFactory | `eligibility_audit.py`, `wikidata_enrichment.py`, field reviews, batch planner, training gate and output validator, read-only release SQLite validation | 428 Python tests passed |
| CityPack Lab | Eligibility and draft models, AI Enrichment screen, exact-version sync tool | 102 Flutter tests and 21 Python tests passed |
| YatraCanvas | Offline assistant, CityPack read service, retrieval regression tests, architectural source-of-truth docs | 412 Flutter tests passed, one skipped. The focused offline suite passed 34 tests. The sync tool test passed. |
| FastAPI backend | Regression verification | 516 Python tests passed, four skipped, four dependency warnings |

Scoped Flutter static analysis passed for both apps. Migration count and new
configuration variables are zero. Capture uses an installed curl executable.
Replay and the app require no new runtime packages.
The initial Lab Python run hit restricted temporary-directory access and
passed with workspace temporary directories. The initial backend run stalled
in the restricted environment and the local regression rerun passed.

## Rollback and next phase

The Phase 2 commit IDs above provide local code recovery points. If a later
approved release needs rollback, select the previous immutable release and
rebuild or sync that version. Disable the existing assistant build flag to
hide the optional entry point. Retain pending decisions and source snapshots
for inspection. Production databases, release heads and deployed model
artifacts were outside this run.

Phase 4 should review the four corroborated descriptions and ten heritage
proposals against their pinned receipts, resolve Jaipur's identity conflicts,
and assemble a more diverse set of approved descriptions and permitted facts
across the retained city splits. Measure corpus quality and compare retrieval
against an instruction-tuned checkpoint before prioritizing Android inference.

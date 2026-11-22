# Offline intelligence phase four

Verified on 2026-11-22. The local Phase 3 checkpoint commits are `4423068`
in YatraCanvas, `4142af3` in DataFactory and `120a6f1` in CityPack Lab.
The unrelated account-library review draft stayed outside the snapshots.

## Evidence recovery and coverage

[IMPLEMENTED] The provenance audit checks the field value, SHA-256, place
identity, source revision, receipt and canonical release. All four Phase 3
provenance drafts reproduced as exact CC0 proofs. The report records
corroboration from the pinned revisions. Current curator status is pending.

| Phase 3 draft | City | Pinned Wikidata revision |
|---|---|---:|
| Royal Gaitor | Jaipur | 2524281482 |
| Gangodbhav Kund | Udaipur | 2518663894 |
| Chunda Palace | Udaipur | 1887087963 |
| BrijRama Palace Varanasi | Varanasi | 1887092633 |

An archived Wikivoyage check also corroborated 37 legacy descriptions. It
requires a unique listing ID already tied to the place, compatible coordinates
or QID, an archive revision at or before the original retrieval, and full
description support in the listing text. It records partial matches and
identity or text conflicts as open research. Jaipur has one unresolved legacy
listing identity and three unresolved manual origins. Capture used the
existing Wikivoyage listing parser. The recovered share-alike receipts remain
in the evidence audit pending rights and curator review.
[Jaipur archive revision](https://en.wikivoyage.org/wiki/Special:PermanentLink/5352111) ·
[Varanasi archive revision](https://en.wikivoyage.org/wiki/Special:PermanentLink/5367402) ·
[MediaWiki Revisions API](https://www.mediawiki.org/wiki/API:Revisions)

Wikidata structured items retain CC0 references. The other source terms
reviewed in Phase 3 still govern their own records. Wikimedia links, OSM IDs
and Commons file records convey no rights for unrelated prose or media.
Archived prose requires review of the exact revision, attribution, imported
material and applicable share-alike conditions before a new distribution.
[Wikidata licensing](https://www.wikidata.org/wiki/Wikidata:Licensing) ·
[Wikimedia Terms of Use](https://foundation.wikimedia.org/wiki/Policy:Terms_of_Use) ·
[Phase 3 source policy](OFFLINE_INTELLIGENCE_PHASE_THREE.md)

| Metric, Phase 3 → Phase 4 | Jaipur | Udaipur | Varanasi |
|---|---:|---:|---:|
| Total places | 685 → 685 | 324 → 324 | 348 → 348 |
| Existing descriptions | 108 → 108 | 74 → 74 | 100 → 100 |
| Source-supported descriptions | 1 → 42 | 2 → 3 | 1 → 4 |
| Share of descriptions with this evidence | 0.9% → 38.9% | 2.7% → 4.1% | 1.0% → 4.0% |
| Descriptions still unresolved | 66 | 71 | 96 |
| Curator-approved descriptions | 0 → 0 | 0 → 0 | 0 → 0 |
| Approved dedicated history fields | 0 → 0 | 0 → 0 | 0 → 0 |
| Existing places with a canonical category | 685 → 685 | 324 → 324 | 348 → 348 |
| Places with existing derived interest tags | 684 → 684 | 324 → 324 | 348 → 348 |
| Pending proposals in the current batch | 5 → 14 | 7 → 9 | 2 → 6 |
| Approved proposals | 0 → 0 | 0 → 0 | 0 → 0 |
| Training-eligible places | 0 → 0 | 0 → 0 | 0 → 0 |

The audits support 49 of 282 existing descriptions, leaving 233 unresolved.
The current 29 drafts replace the earlier review inventory for this audit.
They comprise 12 exact Wikidata description links, 15 historical fields and
two architectural fields. They add zero new descriptions. The canonical
fingerprints match Phase 3, and projected and published field coverage
remains unchanged.

## Evidence collection and proposals

[IMPLEMENTED] A job starts from ordered canonical QIDs and a release
fingerprint. It prioritizes missing descriptions and then prominence. Curl
handles bounded HTTPS acquisition with the configured User-Agent, a cache
lock, pacing, per-run request caps, bounded timeout retries, throttle stops
and a cancellation marker. Replay is offline by default. Snapshots and
progress are local and separate from release folders. Once a queue is
generated its plan digest fixes the proposal inventory. An unchanged
rerun reuses the draft IDs.

[IMPLEMENTED] Replay checks the QID, exact normalized name or alias, Earth
coordinates, canonical geographic validation and duplicate identities. It
uses referenced heritage designations, selected architectural styles and
inception statements with a traceable reference. Architectural style is
retained as a property-scoped receipt. An inception candidate is withheld
when a named date already differs in the canonical description. The
selection file records source conflicts, weak references and identity
problems for follow-up. [Wikidata data access](https://www.wikidata.org/wiki/Wikidata:Data_access) ·
[User-Agent policy](https://foundation.wikimedia.org/wiki/Policy:Wikimedia_Foundation_User-Agent_Policy) ·
[Architectural style property](https://www.wikidata.org/wiki/Property:P149) ·
[Inception property](https://www.wikidata.org/wiki/Property:P571)

The run started from the Phase 3 18-item cache per city and expanded to 36
items per city. The final replay validated 102 of 108 item receipts or
identities for consideration. Jaipur had four identity issues, Udaipur
had zero and Varanasi had two. Seven additional date fields were withheld
by field checks. These included conflicting dates for Anokhi Museum and
Gyanvapi Mosque, multiple inception statements for one item and four
insufficiently traceable references. All 29 selected drafts passed the
batch validation stage and still require review.

[PARTIAL] Title, category, subcategory and estimated durations remain
available through existing canonical and planning paths. The batch
contract adds architecture and reviewed tourist interests. The public
run supplied architecture, history and provenance-only proposals. New
verified facilities, accessibility, other visitor fields and longer
descriptions require additional suitable sources. OSM and Commons
continue in the existing identity and media workflows.

## Review, validation and rollback

[IMPLEMENTED] Import eligibility and the review batch in CityPack Lab for
the matching city. The batch shows collection progress and issues. Use field
and status filters, evidence-first sorting and previous/next navigation.
An explicit export saves draft edits, decisions and history. Resume a saved
session only after opening its matching batch and exact pack version. The
session parser rejects stale plans, unknown draft IDs and unsupported values.

Approvals still require individual evidence checks, including across a
checked bulk selection. Reviewers can request evidence, flag a conflict or
mark a proposal not applicable. The local profile supplies curator
attribution. The review system relies on the organization to authorize
that reviewer. New decisions retain their actual decision timestamp.
DataFactory validates the exact value, evidence and release again when
exporting a repair. A synthetic fixture proved the architecture repair
dry-run path and rejected a timestamp older than the draft.

The existing publication gate still applies. The local repair importer
checks release fingerprints, evidence, curator locks and current values
before it can write a new version. The prior immutable pack is available
for rollback. The Phase 3 checkpoints provide code recovery points.
The actual run ended at local evidence collection and pending review.

## Commands

From DataFactory with its virtual environment active:

```powershell
$out = '../YatraCanvas/tmp/phase4'
$jaipur = 'releases/india/rajasthan/jaipur/v5-offline-startpoints-01'
$udaipur = 'releases/india/rajasthan/udaipur/v3-app-fallbacks'
$varanasi = 'releases/india/uttar_pradesh/varanasi/v3-app-fallbacks'
python -m datafactory.evidence_recovery --pack $jaipur --snapshots "$out/wikidata" --wiki "$out/wiki" --fetch-wiki --prior-batch '../YatraCanvas/tmp/phase3/review-final/jaipur/job/review-batch.json' --out "$out/recovery/jaipur.json"
python -m datafactory.evidence_collection --pack $jaipur --snapshots "$out/wikidata" --out "$out/review-final/jaipur" --limit 36 --max-requests 20
python -m datafactory.evidence_collection --pack $jaipur --snapshots "$out/wikidata" --out "$out/review-final/jaipur" --limit 36 --run
python -m datafactory.travel_training audit --pack $jaipur --pack $udaipur --pack $varanasi --validation-city udaipur --evaluation-city varanasi --rotate --out "$out/corpus-readiness.json"
```

Repeat the evidence commands with the other city paths. Place
`cancel.request` in the collection job directory to stop between requests.
Remove the marker and rerun the same job to reuse captured items.
Finish capture before freezing a review queue. The original Phase 3
Wikidata snapshots can be reused in the new cache.

From Lab, stage the exact corresponding release:

```powershell
python tools/sync_city_packs.py --source ../YatraCanvas-DataFactory --cities Jaipur --version v5-offline-startpoints-01 --target ../YatraCanvas/tmp/phase4/lab-review-assets
```

After a real curator supplies matching decisions:

```powershell
python -m datafactory.enrichment_batch export --pack $jaipur --batch "$out/review-final/jaipur/review/review-batch.json" --decision enrichment-decisions.json --out "$out/curator-repair.zip"
python -m datafactory citylab-import --file "$out/curator-repair.zip" --dry-run
# After separate release authorization and successful validation
python -m datafactory citylab-import --file "$out/curator-repair.zip" --apply --output-version $newVersion
python -m datafactory app-pack --city Jaipur --version $newVersion --output "$out/approved-app-pack"
python -m datafactory.travel_training prepare --pack $approvedJaipur --pack $approvedUdaipur --pack $approvedVaranasi --validation-city udaipur --evaluation-city varanasi --out "$out/corpus"
```

## Corpus and evaluation

[PARTIAL] All six ordered city rotations yielded zero train, validation and
test examples. Zero records passed the real approval prerequisite, so there
were zero corpus-level rejections and zero retained examples. A direct
`prepare` run rejected the empty splits and wrote no dataset. The report
separates policy-eligible places, distinct sources, places with examples,
context length, task counts and abstentions. The corpus still excludes
share-alike excerpts, rendered Wikidata statements and editorial guidance.
The generator now also rejects short place-type-and-location descriptions.
Rotating-holdout and leakage tests use labeled fixtures. The eight-case
model benchmark uses the previously trained local synthetic adapter.

| Synthetic CPU evaluation | Valid schema | Exact | Correct abstentions | Median prediction |
|---|---:|---:|---:|---:|
| Deterministic retrieval | 8/8 | 8/8 | 6/6 | 0.005 ms |
| Random base, raw | 0/8 | 0/8 | 0/6 | 207.09 ms |
| Existing synthetic adapter, raw | 0/8 | 0/8 | 0/6 | 255.50 ms |
| Existing synthetic adapter, constrained | 8/8 | 6/8 | 6/6 | 125.26 ms |

The constrained adapter abstained on both answerable questions. Raw base and
adapter outputs were invalid in all eight cases. The constrained run reported
zero unsupported parsed claims. These single-CPU-thread runs used the same
synthetic dataset and existing local random tiny base as Phase 2. Peak Windows
working set was 428,658,688 bytes for raw adapter evaluation and 428,355,584
bytes for constrained evaluation, including the Python and model runtimes.
The real approved dataset remains empty. The measured comparison supports
keeping deterministic retrieval as the default and deferring model promotion
and Android inference.

```powershell
$data = '../YatraCanvas/tmp/phase2/model-tests/test_retrieval_and_unsupported0/dataset'
$base = '../YatraCanvas/tmp/offline-intelligence/final-smoke/base'
$adapter = '../YatraCanvas/tmp/phase2/student/adapter'
python -m datafactory.travel_training evaluate --dataset $data --out "$out/synthetic-retrieval.json"
python -m datafactory.travel_training evaluate --dataset $data --model $base --cpu --max-new-tokens 192 --decoding raw --out "$out/synthetic-base.json"
python -m datafactory.travel_training evaluate --dataset $data --model $base --adapter $adapter --cpu --max-new-tokens 192 --decoding constrained --out "$out/synthetic-student-constrained.json"
```

The optional fixture evaluator used already installed PEFT packages from the
Phase 1 smoke environment. The review run used zero paid calls and kept the
existing application model store.

[IMPLEMENTED] The assistant reads approved architecture and interest fields
with source attribution, answers historical classification and comparison
questions from local data, and explains what information it can recover from
an existing itinerary. An itinerary stop can establish placement and order.
The planner provides no selection rationale to this answer path. The app
continues to abstain for ambiguous identities and current travel conditions.
It passed 60 questions across the three installed pack fixtures. Separate
fixtures check citations for the new fields and itinerary explanations.

## Measurements

The 54 new item acquisitions took 128.54 seconds including pacing and
validation, approximately 0.42 acquisitions per second. The warm replay
used 108 of 108 cached snapshots. The six-rotation corpus audit took
8.89 seconds. A separate live request-budget check captured one new record
with one request and kept the final 36-item scope unchanged. The original
canonical and bundled pack bytes stayed the same.

| Local measurement | Jaipur | Udaipur | Varanasi |
|---|---:|---:|---:|
| New item acquisition and preflight, seconds | 43.79 | 43.19 | 41.56 |
| Cached collection and planning, seconds | 0.96 | 0.53 | 0.89 |
| Proposal generation, milliseconds | 57.99 | 33.32 | 24.55 |
| Lab batch disk read, decode and parse, milliseconds | 18.72 | 1.50 | 1.29 |
| Lab filtering mean, milliseconds | 0.0030 | 0.0008 | 0.0004 |
| Empty session round-trip mean, milliseconds | 0.144 | 0.036 | 0.028 |
| Assistant fresh-directory first answer, milliseconds | 121.35 | 34.04 | 38.26 |
| SQLite copy and open, milliseconds | 107.53 / 7.43 | 25.71 / 4.74 | 29.11 / 5.94 |
| Assistant 30-answer warm mean, milliseconds | 1.18 | 1.02 | 1.00 |
| Assistant test process resident memory change, MiB | 5.83 | 2.12 | 2.25 |

Lab measurements use the Dart parsers and a 1,000-iteration in-memory
filter over each real batch. Session measurements use 100 local JSON
round-trips. They exclude picker and UI latency. The first Jaipur process
lookup was 251.23 ms and the subsequent 30-lookup mean was 1.42 ms. Per-city
measurements use fresh test directories in the same focused Flutter
process. The resident-memory change includes the Dart VM and SQLite
and provides no isolated device peak. Pack size change was zero.

## Code and next phase

DataFactory adds `evidence_recovery.py`, `evidence_collection.py` and
`structured_wikidata.py`. It extends the existing review, corpus and
release validation paths. Lab adds a review-session model and local
queue controls. YatraCanvas extends the assistant service and tests.
The change has zero migrations and zero new runtime packages.

| Suite | Verified result |
|---|---|
| DataFactory Python | 436 passed |
| CityPack Lab Flutter | 104 passed |
| CityPack Lab Python | 21 passed on an isolated temporary directory rerun |
| YatraCanvas Flutter | 412 passed, one skipped |
| YatraCanvas focused offline Flutter | 34 passed |
| FastAPI backend | 516 passed, four skipped and four dependency warnings |

Scoped Dart static analysis passed in both apps. Two initial Lab Python
attempts each hit an intermittent Windows access error during different
temporary certification-directory renames. The isolated rerun passed every
test, including both affected cases. The first local model run needed the
existing PEFT libraries on its import path. The offline rerun completed both
adapter variants.

Phase 5 should review the 12 exact Wikidata recoveries and the 17 new
field proposals, clear attribution for the 37 archived prose receipts,
and prioritize source evidence for the 233 unresolved descriptions.
Approved sources should span enough places and topics to support held-out
comparisons before a student model or Android runtime is promoted.

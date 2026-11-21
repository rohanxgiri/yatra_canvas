# Offline travel intelligence

Updated 2026-11-22.

Phase 2 builds on this workflow with resumable multi-field batches, a stronger
student evaluator, and model artifact verification. [Phase 2 guide and results](OFFLINE_INTELLIGENCE_PHASE_TWO.md)

## What runs

| Area | Status | Evidence and scope |
| --- | --- | --- |
| Draft enrichment | [IMPLEMENTED] | DataFactory accepts operator-supplied, identity-bound evidence for a missing canonical `description`. Drafting supports local excerpt selection, its existing free-only AI router, or an explicitly configured loopback teacher. All three paths produce review artifacts. |
| Review and export | [IMPLEMENTED] | CityPack Lab opens a draft for its active city, compares the curated value and source, and saves an approval, rejection, or verification decision. DataFactory binds an approved edit to its immutable base and applies it through the existing repair workflow. |
| App assistant | [IMPLEMENTED] | An optional native Discover action answers city, interest, place, comparison, packing, and generated-itinerary questions. It reads installed SQLite and reviewed description references. |
| Backend and itinerary | [IMPLEMENTED] | The assistant reads the itinerary already displayed in Discover and uses the existing local repository. The release uses the existing cache-first FastAPI and deterministic planner paths. |
| Training | [PARTIAL] | Dataset preparation, leakage checks, LoRA training, and model evaluation are exercised with a synthetic dataset and randomly initialized CPU checkpoint. Real model quality remains unevaluated. |
| Runtime and coverage | [PLANNED] | Wider enrichment fields, multi-draft queues and coverage dashboards, real approved city training corpora, model deployment and Android model benchmarks. |

### Local change inventory

| Repository | New source | Updated source |
| --- | --- | --- |
| DataFactory | `description_review.py`, `local_description_teacher.py`, `travel_training.py`, synthetic checkpoint script, optional training requirements, description and training tests | CityPack patch importer, app-pack exporter, metadata assurance, research importer, and fixture isolation tests |
| CityPack Lab | Description draft model, AI Enrichment screen, decision tests | Existing city workspace toolbar |
| YatraCanvas | Offline assistant service, assistant sheet, widget and SQLite tests, architecture assessment and this guide | Existing CityPack repository, Discover entry points, architecture, environment, data model, API, roadmap and decision documentation |

Existing Python and Flutter dependencies cover enrichment, review, and retrieval.
`requirements-travel-training.txt` is for the separate experiment environment.
There are no backend API, database migration, package asset, or deployment changes.

## Data flow

```text
DataFactory canonical release + licensed source excerpt
  -> DataFactory pending draft
  -> CityPack Lab curator compares, edits and records decision
  -> DataFactory checksummed repair ZIP, explicit dry-run and apply
  -> new immutable canonical release, then existing app-pack export
  -> checksummed SQLite and optional assistant_sources.json
  -> Discover assistant reads pack rows and renders a deterministic answer

Approved CC0 excerpt records -> deduplication -> city-level train/validation/test
  -> optional local LoRA student -> held-out evaluation
  -> optional GGUF conversion and device evaluation outside the app
```

### Evidence and release rules

- Drafts cite a public HTTPS source bound to the canonical place. The current implementation accepts matching Wikidata item data under CC0, matching Wikipedia or Wikivoyage pages under the documented text license, or a matching canonical official site with explicitly reusable text. The curator confirms that the excerpt belongs to the place and that its license allows reuse. URL checks are local and establish identity linkage. Availability and licensing still require reviewer verification. [Wikidata licensing](https://www.wikidata.org/wiki/Wikidata:Licensing) · [Wikimedia Terms of Use](https://foundation.wikimedia.org/wiki/Policy:Terms_of_Use)
- Only a contiguous, 15–500 character excerpt is eligible for this field. Source text, proposal, generation metadata, reviewer, dates, previous value, and approved value are retained in the canonical audit trail. The model confidence value can help inspect a draft and has no effect on the publish decision or place-quality score.
- The repair importer verifies the base fingerprint, current value, canonical identity, travel-region geography, duplicate record checks and curator locks. It accepts the enrichment metadata only in repair ZIP schema 2. Existing manual repair ZIPs use schema 1. A schema 1-only importer will reject schema 2.
- A release operator still applies the repair and validates the new pack. CityPack Lab retains its existing manual QA and certification gates. A runtime pack checksum verifies integrity and format. Production certification is a separate Lab result.
- The app-pack manifest includes the sidecar checksum when approved descriptions exist. The sidecar contains the stable ID, description SHA-256, public source URL, license, attribution, and review timestamp. Source excerpts remain in DataFactory. The existing app SQLite schema and pack version contract remain compatible, including packs with no sidecar.

## Local workflow

### 1. Run fixture checks

From `YatraCanvas-DataFactory` with its Python environment active:

```powershell
python -m pytest -q tests/test_description_review.py tests/test_citylab_app_pack.py tests/test_travel_training.py
```

The fixtures exercise drafting and explicit approval, missing evidence, an unsupported teacher answer, an in-memory teacher HTTP transport, immutable release export, and a holdout evaluation. They use synthetic data and require zero network calls. For a saved fixture evaluation, run the training test with a fresh `--basetemp .pytest-travel` and look under the generated test directory for `evaluation.json` and `evaluation.md`.

### 2. Draft and review a missing description

Put the stable place ID and verified source information in a local evidence JSON file. This example is synthetic. Replace all values with the exact canonical place and its reusable source.

```json
{
  "place_id": "replace-with-canonical-place-id",
  "source_url": "https://www.wikidata.org/wiki/Q1234",
  "license": "CC0-1.0",
  "attribution": "Wikidata contributors",
  "text": "Copy the licensed, identity-matched source excerpt here.",
  "retrieved_at": "2026-11-22T00:00:00Z"
}
```

From DataFactory, set `$pack` to the existing canonical **release directory** for the city. Use a new draft output path to draft with changed input. Re-running identical input reuses the existing draft.

```powershell
python -m datafactory.description_review draft --pack $pack --evidence evidence.json --out draft.json
```

The default command is offline and uses a deterministic excerpt. For the existing free-only providers, opt in with `--teacher`. Configure `AI_ENABLED`, `AI_MODE=FREE_ONLY`, and the model and credentials in DataFactory's existing `.env.example` workflow. Independently verify the provider account's free entitlement and model availability before setting its `*_FREE_TIER_CONFIRMED` variable. The existing router enforces its request budget and timeout. This workflow processes one place per invocation and does not maintain a cross-process budget.

To use an operator-managed local server, start a compatible chat-completions endpoint separately. Pass its complete URL, model identifier, and optionally a timeout. The adapter accepts a numeric loopback address and disables HTTP redirects and system proxy settings. It limits attempts to two, validates the response schema, caches successful responses, and reports provider-returned token counts when present. [llama.cpp server documentation](https://github.com/ggml-org/llama.cpp/tree/master/tools/server)

```powershell
python -m datafactory.description_review draft --pack $pack --evidence evidence.json --out draft-local.json --local-teacher-url http://127.0.0.1:8080/v1/chat/completions --local-teacher-model $localModel
```

In CityPack Lab, open the matching city and release, set your contributor name, and open **AI Enrichment** from the top bar. Choose the draft JSON. Review the current description, source excerpt, original page, license and retrieval date. Edit the description to a supported excerpt and save the decision. A pack/version mismatch or existing curator description disables approval. Rejection and verification decisions keep the evidence out of the release.

### 3. Export and validate the approved repair

From DataFactory, use the decision saved in the previous step.

```powershell
python -m datafactory.description_review export --pack $pack --draft draft.json --decision decision.json --out description-repair.zip
python -m datafactory citylab-import --file description-repair.zip --dry-run
$version = 'v-description-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
python -m datafactory citylab-import --file description-repair.zip --apply --output-version $version
python -m datafactory app-pack --city Jaipur --version $version --dry-run
python -m datafactory app-pack --city Jaipur --version $version
```

Use a disposable release for end-to-end experimentation. Apply only after reviewing an `APPLY` decision. Resume from a fresh draft if the base or place identity changed. If applicable, follow the separate test-media flow and normal certification requirements. [City data developer loop](CITY_DATA_DEV_LOOP.md)

From YatraCanvas after the local pack passes review:

```powershell
..\YatraCanvas-DataFactory\.venv\Scripts\python.exe tools\sync_city_pack.py --city Jaipur --version $version --dry-run
..\YatraCanvas-DataFactory\.venv\Scripts\python.exe tools\sync_city_pack.py --city Jaipur --version $version
```

An earlier immutable release remains available. To roll back app content, re-sync the previously approved version and rebuild. To roll back the experimental UI, omit the Dart define. Canonical head changes follow DataFactory's existing release workflow. No database migration is needed.

### 4. Verify the assistant without a model

```powershell
flutter test --no-pub --dart-define=ENABLE_OFFLINE_ASSISTANT=true test/offline_travel_assistant_test.dart test/offline_city_pack_test.dart test/place_discovery_test.dart
flutter devices
flutter run --flavor regular --dart-define=ENABLE_OFFLINE_ASSISTANT=true -d $androidDeviceId
```

On a physical phone, open a prepared city, enter Discover, and switch on airplane mode. Open **Ask about Jaipur** from the toolbar, ask for history attractions, and check that a ticket or current-weather question explains the limits of the pack. Open a prepared recommendation's details and use **Ask about this place**. A legacy place can answer with its category and an unavailable description. A successfully synced reviewed pack should display the approved excerpt, its source and review date. Check the existing photo and itinerary controls, and open a generated itinerary before asking about a specific day.

Each sheet keeps one question and one answer in memory. Closing it discards both. Cancel discards the pending answer and allows another question while short SQLite work finishes. A question cannot invoke provider, shell or planner actions. Unsupported questions show an unavailable response.

## Student experiments

**Candidate**. Qwen3-0.6B is the initial experiment because its upstream model card provides an Apache 2.0 checkpoint, a Qwen chat template with thinking disabled as an option, and an official GGUF variant. Gemma 3 1B IT uses the Gemma terms and is gated, and SmolLM2 1.7B Instruct is Apache 2.0 with a larger parameter count and an English model-card tag. The choice advances a small experiment. Memory, accuracy, and device latency remain evaluation criteria. Model documentation verified 2026-11-22. [Qwen3-0.6B](https://huggingface.co/Qwen/Qwen3-0.6B) · [Qwen GGUF](https://huggingface.co/Qwen/Qwen3-0.6B-GGUF) · [Gemma 3 1B IT](https://huggingface.co/google/gemma-3-1b-it) · [SmolLM2 1.7B](https://huggingface.co/HuggingFaceTB/SmolLM2-1.7B-Instruct)

Prepare at least three canonical releases with approved CC0 description records. Use their canonical city IDs for holdouts. Preparation drops duplicate and near-duplicate descriptions across splits, prioritizes the holdouts, and rejects a missing split. It writes checksummed JSONL and a generation manifest. Questions and targets are derived from approved records. No private trips or conversations enter the dataset.

```powershell
python -m datafactory.travel_training prepare --pack $jaipurPack --pack $udaipurPack --pack $varanasiPack --validation-city udaipur --evaluation-city varanasi --out artifacts\travel-dataset
python -m datafactory.travel_training evaluate --dataset artifacts\travel-dataset --out artifacts\retrieval.json
```

The default corpus uses approved deterministic excerpts. To include approved excerpts selected by a locally hosted teacher, record its exact model identifier, a public URL to the reviewed terms, and the permission basis in a JSON file with `model`, `terms_url`, and `permission_basis` keys. Pass it with `prepare --local-teacher-terms teacher-terms.json`. Hosted provider output is excluded. Eligible teacher-selected excerpts support response-based supervision. The workflow uses labels and extracts, with no teacher logits.

For optional training, use a separate Python 3.12 environment, install DataFactory and its training requirements, and explicitly download an upstream snapshot at a pinned revision. The training and evaluation commands load local safetensors and use the checkpoint's tokenizer. [PEFT LoRA reference](https://huggingface.co/docs/peft/main/en/package_reference/lora)

```powershell
python -m venv .venv-travel
.\.venv-travel\Scripts\Activate.ps1
python -m pip install -e . -r requirements-travel-training.txt
hf download Qwen/Qwen3-0.6B --revision $modelRevision --local-dir artifacts\qwen3-0.6b
python -m datafactory.travel_training train --dataset artifacts\travel-dataset --model artifacts\qwen3-0.6b --out artifacts\smoke --cpu --max-steps 1 --eval-steps 1 --gradient-accumulation 1
python -m datafactory.travel_training evaluate --dataset artifacts\travel-dataset --model artifacts\qwen3-0.6b --out artifacts\base.json
python -m datafactory.travel_training evaluate --dataset artifacts\travel-dataset --model artifacts\qwen3-0.6b --adapter artifacts\smoke\adapter --out artifacts\student.json
```

To exercise the training path without downloading a model, create the synthetic test dataset and tiny checkpoint. These weights are randomly initialized and intended for an infrastructure check.

```powershell
python -m pytest -q tests/test_travel_training.py -k retrieval --basetemp artifacts\travel-fixtures
python scripts\create_travel_smoke_model.py --out artifacts\tiny-qwen
$fixtureData = 'artifacts\travel-fixtures\test_retrieval_and_unsupported0\dataset'
python -m datafactory.travel_training train --dataset $fixtureData --model artifacts\tiny-qwen --out artifacts\tiny-adapter --cpu --max-steps 1 --eval-steps 1 --gradient-accumulation 1
python -m datafactory.travel_training evaluate --dataset $fixtureData --model artifacts\tiny-qwen --adapter artifacts\tiny-adapter\adapter --out artifacts\tiny-eval.json --cpu --max-new-tokens 64
```

Use `--without-context` for the same student without retrieval. Use `--predictions path.jsonl` for externally generated teacher or quantized model output. Supply one JSON object per line with the held-out example's `id` and a `response` string containing the model's JSON. Compare exact supported answers, abstention, identity, category, output format, and unsupported grounded responses. Evaluate ranking relevance and human answer quality separately when a larger, labeled corpus is available.

For an external quantization experiment, use matching pinned revisions of the base checkpoint and the llama.cpp converter and tools. The merge command saves safetensors, the tokenizer, and a manifest.

```powershell
python -m datafactory.travel_training merge --model artifacts\qwen3-0.6b --adapter artifacts\smoke\adapter --out artifacts\merged
python "$llamaCpp\convert_hf_to_gguf.py" artifacts\merged --outfile artifacts\travel-f16.gguf --outtype f16
& $llamaQuantize artifacts\travel-f16.gguf artifacts\travel-q4.gguf Q4_K_M
Get-FileHash -Algorithm SHA256 artifacts\travel-f16.gguf,artifacts\travel-q4.gguf
```

Record the base revision, adapter, converter revision, quantization, file size, and SHA-256. Evaluate full-precision and quantized predictions on the same holdout before device packaging. Flutter model download, integrity verification, memory limits, inference cancellation, and unloading remain [PLANNED]. [llama.cpp conversion and quantization](https://github.com/ggml-org/llama.cpp#quantization) · [Android build guide](https://github.com/ggml-org/llama.cpp/blob/master/docs/android.md)

## Measurements and limits

- Windows Flutter runs using the bundled Jaipur pack measured **315–580 ms** for a cold assistant query including installation and **2.24–3.61 ms mean** for 30 warm name lookups. In the final full regression run, the existing pack test measured **175.2 ms** for installation, **12.0 ms** to open and check SQLite, and **2.20 ms** for an indexed search. Jaipur has a **1,425,408 byte** SQLite file and **4,770,556 bytes** of media. These timings describe desktop tests. App startup, phone latency, and improvement over an existing assistant were outside the measurement.
- Retrieval on the synthetic held-out fixture returned **5/5 exact**, **3/3 correct abstentions**, and **0 unsupported grounded outputs**. These cases were constructed from the deterministic contract and do not establish generalization.
- One CPU LoRA step completed with a tiny random Qwen fixture. The adapter reloaded for evaluation and merged back into the synthetic base. All five predictions failed the output schema, which is consistent with a one-step infrastructure check on random weights.
- No real destination was enriched or republished for testing. No paid API, hosted model invocation, production student, quantization run or connected Android device was used. Model memory, cost and throughput, app startup impact, and external-call reductions remain unmeasured.

### Regression checks

- YatraCanvas Flutter suite passed **406** tests and skipped the opt-in hosted production check. Five assistant tests also passed with the feature define enabled. The sync tool's existing regression test passed.
- DataFactory passed **417** tests with report and temporary outputs isolated from the working exports.
- CityPack Lab passed **98** Flutter tests and **20** Python pack-tool tests.
- FastAPI passed **516** tests with **4** skips. Sandboxed focused runs failed the existing 10- and 15-stop day-balancing assertions. The full backend run and a focused rerun under its execution permissions passed all three balancing cases.
- The Flutter analyzer found no issues in the changed app and Lab files.

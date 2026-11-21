# Offline intelligence phase two

Verified on 2026-11-22 using the three local checkouts.

## Milestones

| Work | Status | Evidence |
| --- | --- | --- |
| Student output | [IMPLEMENTED] | Reproduced the original failures. Added a shared prompt and label path, strict parsing, token-budget checks, a context-constrained decoder, and independent grounding and fallback metrics. |
| Enrichment and review | [IMPLEMENTED] | Resumable deterministic batches support five fields. The Lab filters and reviews multiple fields, exports decisions, and can reject remaining filtered drafts. Approval is per field. Schema 3 repair archives require the existing explicit dry-run and apply workflow. |
| Corpus generation | [PARTIAL] | Audit and dataset commands report eligibility, per-city and per-task coverage, license distribution, and deduplication. The three real release heads have zero eligible records. |
| Model evaluation | [PARTIAL] | Base, student, constrained student, and retrieval benchmarks ran with a random tiny checkpoint and synthetic examples. A production student and meaningful real-city holdouts remain open. |
| Flutter | [IMPLEMENTED] | The existing assistant can answer from reviewed excerpts, resolve aliases, suggest similarly categorized places, and read itinerary highlights. It can still answer from legacy CityPacks. |
| Android | [PARTIAL] | Download opt-in, storage budget, cancellation, checksum, and removal are covered with a Dart artifact store. Device inference and quantization remain open. |
| Planner | [IMPLEMENTED] | Reproduced imbalanced loads with bounded search. Backend planner behavior and assertions retain their existing contracts. |

The local Phase 1 checkpoints are `a2bc66b` in YatraCanvas, `5a05f05` in
DataFactory, and `d6065fc` in CityPack Lab. The implementation contract and
migration decision are recorded separately. [Phase 2 assessment](specs/0005-offline-intelligence-phase-two.md)

## Student failure investigation

The Phase 1 adapter was a single LoRA step on a randomly initialized, one-layer
Qwen architecture fixture. It was never an instruction-tuned checkpoint. Reloading
it with the original tokenizer, prompt and 64-token limit reproduced **0/5** valid
answers. Each continuation began `Z\u000b\ufffd` or `Zc\u0510`. All five parsed
as `json_invalid` at line 1 column 1, reached the token limit, and emitted no EOS.
The prompt already ended in `assistant: `. The reference lengths with EOS were
103 tokens for the description, 57 for classification, and 55 for each abstention.

The original limit could cut off the desired description. The other four reference
answers fit and all five outputs were invalid before any truncation. Greater
generation length alone cannot explain or correct the first-token failures.
Target-only masking and EOS are now covered by a regression test. The revised
prompt encodes the record and question as data and escapes template delimiters.
The prediction path checks that a complete response can fit before generating.
Replaying the old checkpoint through this guard at 64 tokens flagged the
description as insufficient budget and recorded token-limit stops on the other four.
No evidence identified a missing assistant prefix or an incorrect runtime
tokenizer as the cause of the original five failures.

The existing three-field answer shape remains supported. Grounded answers require
both a place ID and an exact context value. Unavailable answers require both values
to be null. Parsing accepts a single JSON object or an entire JSON fence and
rejects duplicates and surrounding prose. Evaluation counts syntax, grounding,
fabricated IDs, and fallback separately. Raw diagnostics contain error and stop
codes. The decoder's constrained mode restricts token continuations to abstention
or a quote for the externally selected task and place. This experiment measures
selection among those choices. It does not measure free-form generation or intent
classification.

## Batch data and review

DataFactory supports `description`, `historical_significance`, `facilities`,
`accessibility`, and the editorial field `why_visit`. Every proposal is a
contiguous licensed excerpt tied to an existing canonical identity. The reviewer
checks that the source supports the selected field. Protected live information,
ticket prices, route metrics, and opening times can’t enter these fields through
the batch export. Existing curator values, identity changes, conflicts and
release fingerprints are checked. Schema 1 and 2 archives keep their existing paths.

Put an array of `{"field": "<field>", "evidence": {...}}` objects in
`evidence-batch.json`. Each evidence object uses the existing single-draft fields
`place_id`, `source_url`, `license`, `attribution`, `text`, and `retrieved_at`.
Supply evidence for the actual selected place. The plan lists missing fields,
conflicts and selected work. It prioritizes core and recommended places, then
prominence. Run operates serially with zero provider requests. Completed items
are written as checkpoints, so rerunning the same plan skips them. Ctrl+C
interrupts processing. `--stop-after` gives a reproducible checkpoint.

```powershell
# From DataFactory with its virtual environment active
python -m datafactory.enrichment_batch plan --pack $pack --inputs evidence-batch.json --field description --field historical_significance --field facilities --limit 50 --out draft-plan.json
python -m datafactory.enrichment_batch run --pack $pack --plan draft-plan.json --out artifacts\batch --stop-after 1
python -m datafactory.enrichment_batch run --pack $pack --plan draft-plan.json --out artifacts\batch
```

Open the corresponding release in CityPack Lab and choose **AI Enrichment**.
Open `artifacts/batch/review-batch.json`. Select a proposal by field and status,
inspect its current value and evidence, and record a decision. Bulk rejection is
available for remaining filtered proposals. Export decisions before leaving the
screen to save the review. The existing single-draft workflow can still save one
decision directly.

```powershell
python -m datafactory.enrichment_batch export --pack $pack --batch artifacts\batch\review-batch.json --decision enrichment-decisions.json --out batch-repair.zip
python -m datafactory citylab-import --file batch-repair.zip --dry-run
# Once the review decisions and release gate are confirmed
python -m datafactory citylab-import --file batch-repair.zip --apply --output-version $newVersion
python -m datafactory app-pack --city Jaipur --version $newVersion
```

Schema 3 supplemental values live in canonical `field_provenance.json`. The app
export includes them in the optional checksummed `assistant_sources.json`
`details` map, keyed by canonical place ID and field. Description digests remain
bound to SQLite text. Approved editorial excerpts are labeled in the assistant.
Use the previous approved release and sync it again to roll back an app pack.
Disable the existing assistant flag to remove its entry point. [Phase 1 sync and rollback](OFFLINE_TRAVEL_INTELLIGENCE.md)

## Real corpus coverage

The audit uses canonical DataFactory heads. The bundled Udaipur and Varanasi
runtime projections have different row counts.

| City | Canonical release | Places | Description count before / after | Approved supplemental fields | Training eligible |
| --- | --- | ---: | ---: | ---: | ---: |
| Jaipur | `v5-offline-startpoints-01` | 685 | 108 / 108 | 0 | 0 |
| Udaipur | `v3-app-fallbacks` | 324 | 74 / 74 | 0 | 0 |
| Varanasi | `v3-app-fallbacks` | 348 | 100 / 100 | 0 | 0 |

The checked-out releases remained read only. Synthetic testing published two
approved fields to a disposable fixture and excluded a rejected facilities
proposal. Current real coverage requires evidence review before publication.
The corpus accepts approved CC0 extracts, with the existing explicit local
teacher license condition. Editorial visit highlights are outside factual
training. Place IDs, Wikidata identities, source URLs and similar excerpts are
used to check leakage. The dataset reports approval and licensing counts, splits,
tasks, rejection rates and context lengths.

```powershell
python -m datafactory.travel_training audit --pack releases/india/rajasthan/jaipur/v5-offline-startpoints-01 --pack releases/india/rajasthan/udaipur/v3-app-fallbacks --pack releases/india/uttar_pradesh/varanasi/v3-app-fallbacks --validation-city udaipur --evaluation-city varanasi --out artifacts\corpus-audit.json
```

Use `prepare` with the same inputs and a new directory after the audit reports
eligible records in all three splits. Training refuses an empty split.

## Model experiment

The local CPU run used a 24-example synthetic corpus with eight examples per
split and one synthetic place per split. The 25 optimization steps used LoRA rank
8, seed 42, learning rate 0.0002, batch size 1, accumulation 2, and evaluation every
five steps. Early-stopping patience was 2. Trainer runtime was **0.872 s** and the
final validation loss was **5.5551**. The random base safetensors measured **108,920
bytes** and the adapter **4,632 bytes**. These measurements exclude model load and
cannot predict mobile latency or quality.

| Variant | Schema valid | Exact and grounded | Correct abstentions | Fallback used | Median |
| --- | ---: | ---: | ---: | ---: | ---: |
| Retrieval | 8/8 | 8/8 | 6/6 | 0 | 0.003 ms |
| Random base, raw | 0/8 | 0/8 | 0/6 | 8 | 204 ms |
| Student, raw with context | 0/8 | 0/8 | 0/6 | 8 | 245 ms |
| Student, raw without context | 0/8 | 0/8 | 0/6 | 8 | 243 ms |
| Student, constrained with context | 8/8 | 6/8 | 6/6 | 0 | 74 ms |

The constrained student abstained on both answerable cases. It emitted zero
fabricated place IDs and zero unsupported factual claims. Invalid raw responses
were counted as invalid, so their zero parsed unsupported claims do not imply
factual reliability. The nominal Wilson interval for the constrained 8/8 schema
result is **67.6–100%**. The test cases share a synthetic place. This does not
establish the 95% release target or an improvement over retrieval.

A separate constrained run recorded a Windows process peak working set of
**428,867,584 bytes**, including Python and PyTorch. Median generation time in
that run was **176 ms**. The result is 6/8 exact with 8/8 schema-valid responses.

```powershell
python -m pytest -q tests/test_travel_training.py -k retrieval --basetemp artifacts\phase-two-fixtures
$data = 'artifacts\phase-two-fixtures\test_retrieval_and_unsupported0\dataset'
python scripts\create_travel_smoke_model.py --out artifacts\tiny-base
python -m datafactory.travel_training train --dataset $data --model artifacts\tiny-base --out artifacts\tiny-student --cpu --max-steps 25 --eval-steps 5 --gradient-accumulation 2 --early-stopping-patience 2
python -m datafactory.travel_training evaluate --dataset $data --out artifacts\retrieval.json
python -m datafactory.travel_training evaluate --dataset $data --model artifacts\tiny-base --adapter artifacts\tiny-student\adapter --cpu --max-new-tokens 192 --decoding raw --out artifacts\raw.json
python -m datafactory.travel_training evaluate --dataset $data --model artifacts\tiny-base --adapter artifacts\tiny-student\adapter --cpu --max-new-tokens 192 --decoding constrained --out artifacts\constrained.json
```

The initial real candidate remains Qwen3-0.6B because upstream documents its chat
template, Apache 2.0 license and GGUF distribution. Gemma 3 1B IT has Gemma terms
and gated access. SmolLM2 1.7B Instruct is Apache 2.0. The current results do not
compare real instruction-tuned checkpoints. Model and tokenizer documentation
checked on 2026-11-22. [Qwen model card](https://huggingface.co/Qwen/Qwen3-0.6B) · [Gemma model card](https://huggingface.co/google/gemma-3-1b-it) · [SmolLM2 model card](https://huggingface.co/HuggingFaceTB/SmolLM2-1.7B-Instruct) · [Transformers chat templates](https://huggingface.co/docs/transformers/main/en/chat_templating)

## Planner and Android checks

The deterministic benchmark observed first-solution loads of `[1,1,1,1,6]` and
`[2,2,2,2,7]` for 10 and 15 stops. The existing minimum fill target was one below
the equal-share count, so both solutions can pass that repair threshold. Guided
search returned `[4,2,2,3,4]` for 15 stops at 100 ms and `[3,3,3,3,3]` at 1 s.
This demonstrates search-budget sensitivity with the same fixture. It does not
attribute the behavior to sandbox permissions. The planner and assertions were
left intact. Reproduce from `backend`:

```powershell
python scripts\benchmark_planner_balance.py --out ../tmp/planner-balance.json
```

The native Flutter model artifact store checks opt-in, size, caller-provided free
space, GGUF signature, and SHA-256, and removes partial staging after failure or
cancellation. The inference session contract exposes support, load, generation
cancellation, and close. No Android runtime is bound to it, and ADB found no
attached device. To evaluate Android after a real student meets the gate, use
the merge and GGUF conversion commands in the Phase 1 guide, produce separate
`Q4_K_M` and `Q8_0` files, record hashes and sizes, then use the corresponding
pinned llama.cpp Android build and run the same held-out cases on the device.
Measure full precision and both quantizations under the same prompt and budget.
Test low storage, cancellation, corruption, and deterministic fallback before
binding a runtime to Flutter. [Android build and run guide](https://github.com/ggml-org/llama.cpp/blob/master/docs/android.md)

## Changed files

| Repository | Files |
| --- | --- |
| DataFactory | `datafactory/travel_training.py`, `travel_output.py`, `enrichment_batch.py`, `citylab_patch.py`, `app_pack.py`, and model, corpus, and batch tests |
| CityPack Lab | `lib/review/models/description_draft.dart`, `lib/screens/ai_enrichment_screen.dart`, and draft tests |
| YatraCanvas | CityPack repository and offline assistant services, model artifact store and offline tests, planner benchmark script, and source-of-truth docs |

## Verification and performance

| Suite | Result |
| --- | --- |
| DataFactory | 424 passed |
| CityPack Lab Flutter | 99 passed |
| CityPack Lab Python tools | 20 passed |
| YatraCanvas Flutter | 409 passed, 1 hosted check skipped |
| FastAPI | 516 passed, 4 skipped |

The real-pack regression checks exercised three known attraction names or aliases
and three live-status refusals across Jaipur, Udaipur, and Varanasi. The Windows
Jaipur assistant measurements were **222–464 ms cold** including installation and
**1.32–3.38 ms mean warm** over 30 lookups. Eight additional focused tests passed
with the assistant flag enabled. The final full app run recorded
**227.7 ms** installation, **18.0 ms** SQLite open and integrity check, and
**2.81 ms** indexed search. Phase 1 observed **315–580 ms** cold and **2.24–3.61 ms**
mean warm using the same fixture method. These are host observations under
different concurrent load, so they do not establish a speedup.

A three-proposal synthetic batch took **36.6 ms** for processing and **71.9 ms**
end to end with release validation. It made zero teacher requests. App startup,
Android CPU utilization, and quantized model performance were outside the
measurements.

No pack assets were rebuilt, and no production data, API, or database migrations
were involved. The next model milestone needs independently reviewed, licensed
records in all three cities before training and evaluating a real checkpoint.

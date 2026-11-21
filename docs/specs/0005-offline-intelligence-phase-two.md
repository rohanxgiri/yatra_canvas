# Offline intelligence phase two

Status: In Progress

## Assessment

[IMPLEMENTED] Phase one is checkpointed locally in YatraCanvas `a2bc66b`,
DataFactory `5a05f05`, and CityPack Lab `d6065fc`. The release path is immutable
and schema 2 binds description approvals to a canonical release and stable identity.
The native assistant reads prepared SQLite and the optional checksummed provenance.

[IMPLEMENTED] The saved one-step adapter reproduced all five JSON failures. Every
response was invalid from its first character, reached the 64-token limit and lacked
EOS. The assistant prefix was present. The reference description needed 103 tokens
with EOS, whereas the other references needed 55 to 57. The under-sized budget and
the model's failure to generate JSON from the first character are distinct problems.

[PARTIAL] The checked-out canonical Jaipur, Udaipur, and Varanasi heads contained
685/324/348 places respectively. They contained 108/74/100 descriptions and zero
eligible reviewed CC0 descriptions per city under the training source policy.

## Acceptance criteria

1. Evaluate raw model continuations, classify invalid responses, and validate both
   syntax and context grounding. Use one tokenization path for training and evaluation.
2. Benchmark an optional context-derived constrained decoder against raw decoding
   and retrieval. Record raw gates separately from fallback.
3. Add resumable evidence batches and individual multi-field review. Reuse the
   release checks and expose only approved facts in the compatible app projection.
4. Report real corpus eligibility and split quality without weakening licensing or
   approval rules. Use synthetic experiments for infrastructure checks.
5. Improve deterministic assistant responses and characterize planner stability
   with measured tests. Keep the model out of the production answer path.

## Decisions

Keep the three-field answer shape and the database as the source of truth. The constrained
decoder can choose a quoted contextual answer or abstain. It cannot generate a new fact.
Store additional reviewed excerpts in release provenance keyed by stable identity,
and project them into the already checksummed assistant sidecar. Preserve phase one
patches and legacy application packs. Use operator supplied evidence and explicit approval.

Start with historical significance, visit highlights, facilities and accessibility.
Treat visit highlights as editorial extracts. Defer protected fields and changes
to identity or itinerary constraints. Expose model download and inference work
separately from production enablement and measure it only with an actual runtime.

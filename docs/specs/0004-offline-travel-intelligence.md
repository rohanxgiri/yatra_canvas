# Offline travel intelligence

Date: 2026-11-22
Status: Accepted for the first slice

## Repository audit

| Repository | Reusable path | Gap and expected change |
| --- | --- | --- |
| DataFactory | [IMPLEMENTED] CLI source collection, identity reconciliation, Wikipedia and Wikidata enrichment, a free-only AI router, typed research handoffs, release validation, immutable canonical releases, and an indexed app projection | [PARTIAL] The AI router covers assurance. Add an explicit description drafting command and pass reviewed proposals through existing release checks. |
| CityPack Lab | [IMPLEMENTED] Offline review inbox, manual description overlay, quality and readiness gates, and base-bound repair ZIP export | [PARTIAL] The current inbox has no AI-specific candidate exchange. Extend the existing curator path while preserving the Lab's local-only operation. |
| YatraCanvas | [IMPLEMENTED] Read-only app pack installer, FTS5 with native SQLite fallback, separate recommendation and trip caches, and six bundled destinations. FastAPI has durable place refresh jobs, canonical provenance, image caching, and deterministic OR-Tools planning. | [PARTIAL] No assistant entry point or assistant-grade field provenance in existing packs. Add a guarded assistant read path. Keep the existing schema version, assets, trip identity, and endpoints compatible. |

[IMPLEMENTED] The Flutter Discover screen already shows an About section, image attribution, and opening hours status. DataFactory also stores planning defaults. Those defaults differ from verified field evidence. Existing release validation and checksums establish integrity, with some packs explicitly marked as test releases. A valid checksum alone cannot establish factual accuracy.

[IMPLEMENTED] The PostgreSQL source and migrations already represent city identity, place sources, opening-hours timestamps, durable refresh, images, accounts, trips and route cache. This slice needs no PostgreSQL migration and no production data access. Existing test entry points are pytest, Flutter test, and the Lab pack tools tests. Companion checkouts are readable and outside the default writable roots.

## Requirements and design

- AC-1. Use a stable place ID and a source record supplied by the operator. Teacher output is pending. Show the cited span, source URL, retrieval date, license, and original and suggested values to the reviewer. Use explicit approval and the existing field change and release gates.
- AC-2. Keep canonical records immutable during drafting. Retain previously verified and manually curated values. Export only approved descriptions with source evidence through a versioned, checksummed app projection. Legacy app packs still open.
- AC-3. The native Discover destination and canonical place detail can open a small assistant when explicitly enabled. Use existing SQLite name search and category filters. Answer from installed pack records and reviewed field provenance, with a clear unavailable reply for missing facts. Keep questions in memory. Support cancellation of a pending response and never change a trip.
- AC-4. Experiments consume approved, licensed data, use city holdouts, retain reproducible manifests, and keep model dependencies out of the application. Report results only when a baseline or model actually ran.

## Build order

1. Use the DataFactory evidence, review, and release boundaries for one field with an existing canonical representation. Expand higher-risk fields only after their own deterministic validation is established.
2. Implement the local assistant with a deterministic fallback and test it with an existing pack and a reviewed fixture.
3. Build a licensed evaluation dataset and optional student experiment. Verify runtime compatibility separately before adding any mobile model loader.

## Compatibility and rollout

[IMPLEMENTED] The assistant is disabled by default. New evidence is carried by an optional
checksummed artifact so version 1 SQLite readers and IDs remain compatible. CityPack
Lab reviews description patches and DataFactory owns canonical release application.
The assistant answers with deterministic retrieval and reads the active itinerary when
available. [PARTIAL] The student workflow has CPU fixture evidence. Wider field
coverage, trained model quality and Android inference remain open. See the
[developer guide and measurements](../OFFLINE_TRAVEL_INTELLIGENCE.md).

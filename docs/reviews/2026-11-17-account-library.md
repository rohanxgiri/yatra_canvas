# Review, account library, 2026-11-17

**Reviewed by**: Codex agents in the existing review context. The author model is unknown. Cross model independence was not established.
**Scope**: Account library, authentication and profile paths from application commit `d2db9aa`, inspected at current HEAD `bd3843f`. This is a focused review, not a review of the full repository or every file in the 82 file application commit.
**Verdict**: Changes requested.

## Summary

You have three actionable findings. A backup can cross account boundaries during an identity change, account requests do not bound the wait for response headers, and alternate UUID spellings split online trip metadata. `[PARTIAL]` These defects remain unresolved in repository code. `[UNKNOWN]` Reproduction on the deployed application was not established. This review made no production requests or application code changes.

## Major

### P1, keep backup uploads bound to their originating account, `lib/services/trip_library_service.dart:58`

**Problem**: `_performBackups` checks the account at line 50 and generation at line 56, then awaits `device.exportTrip` at line 58. It sends the exported snapshot at lines 61 through 67 without checking the identity again. `AccountLibraryRepository.request` captures the current mutable session and generation at `lib/services/account_library_repository.dart:33` and `:34`, then uses that session's token at line 41.

**Trigger**: Start a backup for account A with a dirty local trip at revision zero. While its asynchronous SQLite export is pending, sign out and sign in to account B. When the export resumes, the repository captures B's session and sends A's snapshot using B's bearer token. B has no existing backup entry, so the expected revision of zero permits the insert. The outer generation check at service line 69 runs after the server write.

**Why it matters**: A's private plan can appear in B's account without either traveller choosing to transfer it. Navigation disposal does not prevent the background path: the singleton `AccountTripBackupWorker` creates its own service at `lib/services/trip_library_service.dart:238` and closes it only after completion at line 243. Its work survives disposal of the account screen.

**Suggested fix**: Bind the service's mutations to the identity and generation that originated the work. Recheck them immediately after asynchronous preparation and before sending a request. Review the other service operations that await local storage before making an account request for the same gap. Add a controlled identity transition regression that pauses export and verifies that no request sends A's payload with B's credentials.

**Evidence**: Static trace of asynchronous ordering, request credential capture and worker lifetime. This race was not exercised in a runtime reproduction during this review.

### P2, include sending and response headers in the request deadline, `lib/services/account_library_repository.dart:45`

**Problem**: Lines 45 through 47 await `client.send(request)` before applying the 30 second timeout to `http.Response.fromStream`. The timeout therefore bounds response body consumption only. `BackendClient.send` adds retry behavior but no deadline around connecting or waiting for response headers.

**Trigger**: An account request connects to an unresponsive server or encounters a network stall before response headers arrive. The send future remains pending, so the timeout has not started.

**Why it matters**: A preference save or My Trips request can remain busy beyond its advertised deadline. A stalled backup also leaves the singleton worker's `_pending` future set, causing subsequent sync attempts to wait on that same operation.

**Suggested fix**: Apply the deadline to the complete send and response consumption operation. Cancel or abort the transport when the deadline expires so that background work can finish and later retries can proceed. Add coverage with a client whose send future never produces response headers.

**Evidence**: Static trace of Dart await ordering and `BackendClient.send`. A stalled transport was not exercised in a runtime reproduction during this review.

### P2, normalize online trip UUIDs before using metadata keys, `backend/app/routers/account_library.py:230`

**Problem**: Online ownership lookup parses `UUID(trip_id)` at line 93, but metadata lookup at line 87 and creation at line 230 use the original path string. Compact or uppercase spellings therefore create separate `AccountTripEntry` keys for the same online trip. The library list and traveller access guard use canonical UUID strings, including `backend/app/core/trip_access.py:49`.

**Trigger**: Create an owned online trip. Call `update_entry` using `trip.id.hex`, with `expected_revision=0` and `state=deleted`. The mutation succeeds, but the canonical metadata key remains absent. The ordinary traveller access guard still permits the trip and the library list reports it as active.

**Why it matters**: Moving a trip to Trash through an accepted UUID spelling can silently fail to hide it. Archive state and revision counters can also diverge across spellings, undermining stale write checks for one logical trip.

**Suggested fix**: Convert online identities to `str(UUID(trip_id))` before metadata lookup, creation and copy provenance comparisons. Keep the separate offline identity contract intact. Add regression coverage for compact and uppercase online UUIDs, including lifecycle visibility and expected revision checks.

**Evidence**: Reproduced by invoking the actual router functions and access guard against isolated in memory SQLite. The mutation returned revision 1 and state `deleted`; the guard allowed access; the list returned state `active`; the canonical metadata lookup returned no row. No configured or deployed database was used.

## Strengths

The account routes enforce live traveller ownership and reject stale revisions in the ordinary canonical identity path. Existing tests cover account separation, recoverable Trash, copy integrity and local backup restoration. The review found no reason to replace those boundaries; the findings concern gaps in identity continuity and request handling.

## Test coverage

The primary reviewer ran these focused checks successfully on the reviewed code:

1. `flutter test test/library_controller_test.dart test/trip_library_test.dart test/my_trips_screen_test.dart test/auth_controller_test.dart --no-pub --reporter compact`, 23 passed.
2. From `backend/`, `.venv\Scripts\python.exe -m pytest tests/test_account_library.py tests/test_integrated_auth_admin.py -q --tb=short --basetemp=../tmp/review-account-verified-20261117`, 41 passed after sandbox escalation. The fixtures used isolated SQLite databases.

These passing checks do not establish coverage of the three trigger sequences above. The UUID finding has a separate isolated reproduction. The identity race and deadline findings are supported by static traces. No production access, production migration, provider probe or application fix formed part of this review.

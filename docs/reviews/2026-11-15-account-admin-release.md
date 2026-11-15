# Review, uncommitted release, 2026-11-15

**Reviewed by**: GPT-6.1 Terra (author on GPT-6)
**Scope**: 76 files, uncommitted
**Verdict**: Blocked

## Summary
[PARTIAL] The release adds an owner-scoped account library, profile editing and admin usability improvements. The account library's additive migration lacks database-side access protections, and concurrent duplicate retries can fail instead of returning the existing copy. The configured database's actual privileges were not inspected.

## Blockers
### 🔴 Protect private tables from the Supabase Data API, `backend/sql/add_account_library.sql:3`
**Problem**: The migration creates two private tables without enabling row-level security or revoking API-role privileges. Supabase documents that existing projects may grant `anon` and `authenticated` access to newly created public tables by default; SQL-created tables do not automatically receive RLS. See [Supabase API security](https://supabase.com/docs/guides/api/securing-your-api) and [table security](https://supabase.com/docs/guides/database/tables), verified 2026-11-15.
**Why it matters**: If these default grants apply to the configured project, its Data API can bypass the FastAPI owner checks and expose or modify every user's private preferences and trip backups. The configured project's grants remain unknown, so the migration must not depend on their current setting.
**Suggested fix**: Explicitly enable RLS with no client policies and revoke API-role access in the migration, verify the resulting catalog privileges and backend database role, and address any PostgreSQL metadata-based table creation path.

## Major
### 🟠 Handle concurrent duplicate retries, `backend/app/routers/account_library.py:282`
**Problem**: For an online source without an existing metadata row, concurrent requests with the same request ID can both pass the existence checks. The losing request raises an integrity error at `flush`, outside the commit error handler, rather than returning the already-created copy. Offline concurrent duplicates also return a conflict at commit rather than the existing copy.
**Why it matters**: A retried request can return a server error or conflict even though the copy was successfully created, violating the retry-safe contract and leaving the client uncertain about the result.
**Suggested fix**: Handle duplicate-key races around the whole transaction, roll back, then re-read the owner-scoped copy and provenance to return the same result for the same source and request ID; retain a conflict for a different source. Exercise concurrent requests on PostgreSQL.

## Strengths
- Owner checks and revision checks cover ordinary account access and stale updates, with tests for cross-account access and deactivation.
- Local backup writes preserve dirty state when the device payload changes during an upload.

## Test coverage
Existing tests exercise ownership, lifecycle, sequential duplicate retry, and revision conflicts. PostgreSQL role permissions and concurrent duplicate requests are not covered by the reported SQLite-based checks. Full release checks are in progress separately.

## Focused re-review, 2026-11-15

**Resolution verdict**: Both findings are resolved in the reviewed working tree. This focused re-review does not replace full release verification.

- The forward migration enables RLS and revokes `PUBLIC`, `anon` and `authenticated` access when those roles exist. Fresh PostgreSQL metadata-created tables receive the same guards. The new opt-in PostgreSQL tests inspect role privileges and RLS for forward migration, archive recovery and metadata creation. Actual target database configuration and application-role access still require deployment verification.
- Duplicate now catches integrity failures from the whole copy transaction, rolls back and re-reads owner-scoped provenance before returning an existing copy; unrelated collisions remain conflicts. A PostgreSQL test forces two online requests past the initial absent-copy check and verifies that both return the same copy.
- The author reports 13 PostgreSQL-focused tests passed. The full backend run reported 514 passed, one skipped and two solver timing failures under concurrent load; three relevant planner cases passed separately. The reviewer did not rerun these tests or inspect the configured database.

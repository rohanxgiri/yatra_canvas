# Account library delivery, 2026-11-15

`[IMPLEMENTED]` Repository implementation of the user's approved My Trips and durable
preferences slice. [Design](specs/0003-account-library.md),
[API](API_AND_DATA_SOURCES.md), [storage](DATA_MODEL.md).

`[IMPLEMENTED]` The subsequent authorized release applied the additive migration,
pushed the application to `main` and verified 26 hosted checks on Render. Full Flutter
checks passed and the new Android release APK is available. See
[current release evidence](RELEASE_2026-11-15.md), which supersedes the earlier
repository-only deployment limitations below. Physical acceptance remains separate.

## Delivered

Registered travellers can list account trips, reopen online plans, rename, archive,
duplicate and recover plans from Trash. Pagination appends results. Dates, duration,
destination and device/account backup status are visible. Incomplete legacy records
route back to setup without replacing their IDs. Profile statistics say Opened because
they count session presentation snapshots rather than inventing a full cloud total.

Favourites, pace and interests persist in account preferences and hydrate a private
native cache. Guests have a separate durable native preference key. New trip drafts
use saved pace and interests. Account writes require connection and roll back on failure.
Refreshes and mutations serialize; late responses cannot cross identity changes.

Prepared city plans retain their SQLite request, days, selections, locks and route in
private account snapshots. Native changes persist first and upload with expected
revisions. Digest checks retain edits made during upload. Another device can download
the snapshot with its installed city pack. Conflicts retain device data and offer a
copy or explicit replacement from the account. Metadata updates cannot acknowledge
an older device payload. Copies remap identities and clear route/execution state.
Guest plans are never silently adopted, and backups never write canonical pack/POI data.

## Verification

Final affected checks: 59 backend/documentation tests and 77 Flutter tests passed.
`flutter analyze` found no issues. `flutter build apk --debug --no-pub -t lib/main.dart`
produced the regular APK. The existing Kotlin Gradle migration warning remains nonblocking.
`git diff --check` passed. Test databases and temporary UI fixtures were isolated.

`[IMPLEMENTED]` Backend integration checks exercise owner/role/activity guards,
preferences and stale revisions, paged listing and incomplete legacy rows, lifecycle
operations, locked day remapping, retry safe copies, snapshot validation and table
rollback preservation. Existing authentication and admin regressions also pass.

`[IMPLEMENTED]` Flutter checks cover durable guest/account preferences, rapid saves,
refresh/save ordering, identity races, the real bundled Jaipur pack, two independent
SQLite stores, snapshot restoration, competing edits and explicit recovery. My Trips
widget tests exercise rename/archive/Trash/restore/copy, failed refresh, pagination,
late account responses and narrow layouts with enlarged text. A phone golden is stored
at `test/goldens/my_trips_393.png`; profile/settings goldens reflect durable controls.

`[IMPLEMENTED]` The regular debug Android APK builds. A disposable in-memory SQLite
FastAPI server and Android emulator exercised synthetic traveller login, account
preference hydration, My Trips listing, account snapshot download into native SQLite
and reopening the restored plan through the actual Trip details screen. Screenshots
are recorded in `docs/visual_checks/account_library_20261115/`.
Native rename, archive, Trash and restoration also passed. After stopping the local API
and force stopping/restarting the app, cached account headers remained visible with an
honest sync failure and Retry; the downloaded plan reopened from native SQLite.

## Deployment and limits

`[PARTIAL]` This is repository and isolated local verification, not a hosted release.
No production migration, hosted write, external provider change or canonical data
release was performed. Existing databases require `backend/sql/add_account_library.sql`
before this backend version. Review schema parity, backup and staging PostgreSQL first.
There is no ordered migration runner. `rollback_account_library.sql` archives both
tables without deleting rows; deploy the preceding app/backend version with rollback,
then restore archived names before re-enabling the new feature.

`[PARTIAL]` Native Android prepared city restoration requires the matching city pack.
Web supports account headers/preferences but cannot reopen native prepared city plans.
Native guest preferences and history remain device local; web guest caches remain in
memory. Account preference saves require connection and do not have an offline outbox.
Physical multi device checks, PostgreSQL staging, global quotas and operational backup
retention remain open. Trash is recoverable; permanent erasure is not implemented.
Managed identity, email reset, sharing and notifications remain separate work.

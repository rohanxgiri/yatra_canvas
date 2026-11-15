# Account library and durable traveller preferences

Date: 2026-11-15
Status: In Progress

`[PLANNED]` Build the user's approved next slice on local JWT identity, Flutter
ChangeNotifier/Navigator, PostgreSQL and existing native SQLite. No new provider.

## Contract

Account preferences store existing destination names used by Home favourites, default
pace and selected travel interests. Guest preferences persist on the device under a
separate identity. Accounts read the server and cache locally; signed in preference
writes require a successful server save. Expected revisions reject stale writes.

My Trips combines owner scoped backend Trip records and private account backups of
prepared-city SQLite plans. Backups preserve request, day, saved selection and itinerary
payloads rather than converting pack identities into backend POIs. Canonical city data
is never edited or populated from a backup. Guests are never silently uploaded.

New additive tables: account_preferences keyed by registered user UUID; account_trip_entries
keyed by user UUID and trip string identity. Entries contain title, active/archived/deleted
state, revision, copy provenance, optional offline snapshot and update timestamp. Trash
is recoverable deletion; canonical records and offline originals are retained. An owner
can rename, archive, restore, move to Trash and duplicate. Copies preserve selections
and day locks but require a new itinerary rather than copying execution history.

Local backups use the existing offline_UUID namespace, 1 to 30 days and at most 50
saved places, bounded to 2 MB per snapshot. Foreign trip/day IDs are rejected. They are
private data, not trusted provider records. Import requires the corresponding installed
city pack; version changes retain the existing stale itinerary behavior. Local mutations
remain durable before upload. Revisions reject competing backups; the app keeps the
device copy and explains the conflict rather than silently replacing either version.

## Acceptance

- A second signed in client can list and reopen the same online or prepared-city plan.
- Guest and other account libraries cannot be read, changed or adopted implicitly.
- Local saved places, day windows and route survive account backup and restoration.
- Favourites, pace and interests survive restart and restore through account reads.
- List pagination and active/archive/Trash views retain the original trip IDs.
- Rename and lifecycle actions update the library; deleted online trips are unavailable
  through traveller resource APIs until restored. Admin inspection remains read only.
- Duplicate is retry safe using a client UUID and preserves the original records.
- Failures and conflicts leave local records usable and offer explicit retry.
- Tests cover ownership, deactivation, revisions, clone integrity, rollback preservation,
  client identity races and the actual account/history UI.

`[PARTIAL]` Hosted deployment requires separately reviewed migration application.
Repository work must not apply these scripts to production. Sharing, full managed
identity lifecycle, permanent deletion and guest-to-account migration are separate work.

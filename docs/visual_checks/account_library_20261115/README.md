# Native account library verification, 2026-11-15

`[IMPLEMENTED]` Captured from the regular debug APK on the disposable
YatraCanvasOfflineCheck Android emulator. The API used in-memory SQLite, synthetic
traveller data and no configured database or provider credentials.

- `my_trips.png`: private account trip fetched through the actual library endpoint.
- `restored_from_trash.png`: same plan after rename, archive, Trash and restoration.
- `offline_after_restart.png`: downloaded plan reopened after app force stop/restart
  with the disposable API stopped. Header cache reported failed sync and offered Retry.

`[PARTIAL]` This is emulator evidence, not hosted or physical multi device acceptance.
The two independent native SQLite stores are separately exercised in
`test/trip_library_test.dart`, including real saved-place data, locks, routes and conflicts.

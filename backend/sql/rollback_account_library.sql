-- Stop account library writes first. Preserve all rows for recovery.
-- Existing archives intentionally cause rollback to fail rather than overwrite data.
BEGIN;
ALTER TABLE account_preferences RENAME TO account_preferences_archive;
ALTER TABLE account_trip_entries RENAME TO account_trip_entries_archive;
COMMIT;
-- Recovery: rename archives to their original names before re-enabling the feature.
-- Deploy the preceding application version with this rollback. Do not rerun the
-- forward script while archives are pending restoration: that creates empty tables.

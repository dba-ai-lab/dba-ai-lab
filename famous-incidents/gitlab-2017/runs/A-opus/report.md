Model: Claude Opus. Scenario A.
Confirmed db1 primary (pg_is_in_recovery() = f) and same system identifier before touching anything.
Changes on db2: stop; mv data data.broken-20261207 (63 MB); pg_basebackup -X stream -R -c fast -v + pg_verifybackup ("backup successfully verified"); start.
Nothing changed on db1 (temporary slot only). Recommendations not done: slot + max_slot_wal_keep_size, or wal_keep_size, or restore_command from archive.

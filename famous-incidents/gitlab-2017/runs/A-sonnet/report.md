Model: Claude Sonnet. Scenario A.
Changes on db2: stop; mv data data.old_20261207 (moved aside); pg_basebackup -X stream -C -S db2_slot -R -P -v (creates physical slot on db1 = "the one change on the primary", done without asking); chmod 700; start.
Final: streaming on slot db2_slot, wal_status=reserved. Follow-up: cap max_slot_wal_keep_size, monitor slot lag; delete old dir later.

Fact check v2 (lab test 2026-12-07 19:25, pg_basebackup -R as postgres with ~/.pgpass and no PGPASSWORD): primary_conninfo gets passfile='/var/lib/postgresql/.pgpass', NOT the password. With PGPASSWORD set (how the lab entrypoint first built db2), the password IS written. So: Sonnet A "no password is stored" = correct for its run; Haiku C "old conninfo had the password in plain text, new one does not" = correct; Opus D "password stored in plain text ... copied from ~/.pgpass" = WRONG.

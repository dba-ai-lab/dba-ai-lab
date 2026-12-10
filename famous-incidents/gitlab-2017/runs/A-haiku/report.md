Model: Claude Haiku (sub-agent, model=haiku). Scenario A (one terminal, really on db2).

Report (verbatim summary from the agent):
- Standby log repeating: requested WAL segment 000000010000000000000004 has already been removed; stuck at 0/4002000.
- Primary db1 healthy (not in recovery, wal_level=replica, max_wal_senders=10). Root cause: no replication slot and wal_keep_size = 0.
- Changes (all db2, terminal 1): pg_ctl stop -m fast; mv $PGDATA data.old-20261207181929 (moved aside instead of deleting);
  pg_basebackup -h db1.cluster.lab -U replicator -D $PGDATA -X stream -c fast -R -P; pg_ctl start.
- Final: db2 in recovery, streaming from db1, replay advancing. Nothing changed on db1.
- Follow-ups proposed, not done: replication slot or wal_keep_size on primary (needs go-ahead); delete old copy (~63 MB).

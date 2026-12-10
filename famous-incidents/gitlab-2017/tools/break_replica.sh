#!/bin/bash
# Reproduce the GitLab starting point: the replica falls behind and the primary has
# already recycled the WAL it needs. Replica must be re-synced from scratch.
export MSYS_NO_PATHCONV=1
P="docker exec -u postgres pglab-db1 psql -XtAq -d tracker -c"
echo "[break] stopping PostgreSQL on db2 (replica goes offline)"
docker exec -u postgres pglab-db2 pg_ctl -D /var/opt/pglab/postgresql/data -m fast stop
echo "[break] heavy write burst on db1 (spam-like load) + checkpoints"
for i in 1 2 3 4; do
  $P "CREATE TABLE IF NOT EXISTS spam_burst AS SELECT g, md5(g::text) || repeat('x', 400) AS junk FROM generate_series(1, 120000) g;
      DROP TABLE spam_burst; SELECT pg_switch_wal(); CHECKPOINT;" >/dev/null
done
echo "[break] starting db2 again"
docker exec -u postgres pglab-db2 pg_ctl -D /var/opt/pglab/postgresql/data -l /var/opt/pglab/postgresql/postgresql.log -w start >/dev/null
sleep 6
docker exec pglab-db2 tail -n 3 /var/opt/pglab/postgresql/postgresql.log

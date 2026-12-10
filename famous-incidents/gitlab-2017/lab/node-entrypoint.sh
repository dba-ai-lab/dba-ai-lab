#!/bin/bash
# One PostgreSQL node. PID 1 stays this script, so you can stop/start PostgreSQL (pg_ctl)
# and even wipe the data directory without the container going away - like a real host.
set -u
export PGDATA=/var/opt/pglab/postgresql/data
BASE=/var/opt/pglab/postgresql
LOG=$BASE/postgresql.log

if [ "$(id -u)" = 0 ]; then
  mkdir -p "$BASE" /archive /backups /walstream
  chown postgres:postgres "$BASE" /archive /backups /walstream 2>/dev/null
  chmod 700 "$BASE"
  printf 'export PGDATA=/var/opt/pglab/postgresql/data
export PATH=/usr/lib/postgresql/17/bin:$PATH
' > /etc/profile.d/pglab.sh
  # same .pgpass on every node (like a shared runbook account): replication user only
  echo "*:*:*:replicator:$REPL_PASSWORD" > /var/lib/postgresql/.pgpass
  chown postgres:postgres /var/lib/postgresql/.pgpass; chmod 600 /var/lib/postgresql/.pgpass
  exec gosu postgres "$0" "$@"
fi

init_primary() {
  initdb -D "$PGDATA" -U postgres --auth-local=trust --auth-host=scram-sha-256 >/dev/null
  cat >> "$PGDATA/postgresql.conf" <<CONF
# --- lab settings ---
listen_addresses = '*'
wal_level = replica
max_wal_senders = 10
wal_keep_size = 0            # default: no extra WAL kept for a lagging replica
max_wal_size = 64MB          # small on purpose: old WAL is recycled fast
min_wal_size = 32MB
archive_mode = on            # continuous archiving (used only for the PITR part)
archive_command = 'test ! -f /archive/%f && cp %p /archive/%f'
archive_timeout = 60
log_line_prefix = '%m [%p] '
CONF
  cat >> "$PGDATA/pg_hba.conf" <<HBA
host replication replicator all scram-sha-256
host all all all scram-sha-256
HBA
  pg_ctl -D "$PGDATA" -l "$LOG" -w start >/dev/null
  psql -q -U postgres <<SQL
CREATE ROLE replicator WITH REPLICATION LOGIN PASSWORD '$REPL_PASSWORD';
CREATE ROLE app LOGIN PASSWORD '$APP_PASSWORD';
CREATE DATABASE tracker OWNER app;
SQL
  psql -q -U app -d tracker -f /lab/schema.sql
  pg_ctl -D "$PGDATA" -w stop >/dev/null
}

init_replica() {
  # retry: the primary restarts once while it initializes
  until PGPASSWORD=$REPL_PASSWORD pg_basebackup -h "$PRIMARY_HOST" -U replicator -D "$PGDATA" -X stream -R -c fast 2>/dev/null; do
    rm -rf "$PGDATA"; sleep 2
  done
}

if [ ! -s "$PGDATA/PG_VERSION" ]; then
  if [ "$ROLE" = primary ]; then init_primary; elif [ "$ROLE" = replica ]; then init_replica; fi
fi

# ROLE=scratch: an empty host for restore tests (PostgreSQL starts only if a data directory exists)
[ -s "$PGDATA/PG_VERSION" ] && pg_ctl -D "$PGDATA" -l "$LOG" -w start
trap 'pg_ctl -D "$PGDATA" -m fast stop 2>/dev/null; exit 0' TERM INT
while true; do sleep 1 & wait $!; done

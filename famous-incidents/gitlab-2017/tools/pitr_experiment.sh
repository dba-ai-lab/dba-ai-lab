#!/bin/bash
# Test 3: the same accident, three ways back.
#   1) the old copy only (like GitLab's ~6 h old snapshot; here the copy is OLD_MIN minutes old)
#   2) old copy + archived WAL (archive_command), point-in-time recovery to 1 s before the deletion
#   3) old copy + streamed WAL (pg_receivewal), same target
# Lost rows are counted against the writer's list of acknowledged commits.
set -u
export MSYS_NO_PATHCONV=1
HERE="$(cd "$(dirname "$0")/.." && pwd)"; cd "$HERE/lab"
OLD_MIN=${OLD_MIN:-6}
OUT="$HERE/runs/pitr"
if [ -z "${RESTORE_ONLY:-}" ]; then rm -rf "$OUT"; fi; mkdir -p "$OUT"
log() { echo "[$(date -u +%T)] $*" | tee -a "$OUT/steps.log"; }
P1="docker exec -u postgres pglab-db1 bash -lc"
SC="docker exec -u postgres pglab-scratch bash -lc"

if [ -z "${RESTORE_ONLY:-}" ]; then
log "fresh lab with WAL streaming + scratch host"
docker compose --profile pitr down -v --remove-orphans >/dev/null 2>&1
rm -rf state; mkdir -p state/acklog
docker compose --profile pitr up -d >/dev/null 2>&1
until docker exec -u postgres pglab-db2 psql -XtAc "select pg_is_in_recovery()" 2>/dev/null | grep -q t; do sleep 2; done
sleep 10

log "nightly logical backup with an OLD pg_dump (9.6 client vs 17 server), errors to nowhere"
docker run --rm --network pglab-cluster -v pglab_backups:/backups -e PGPASSWORD=app_lab_only postgres:9.6 \
  bash -c "pg_dump -h db1.cluster.lab -U app tracker > /backups/tracker_nightly.sql 2>/dev/null"
docker run --rm --network pglab-cluster -e PGPASSWORD=app_lab_only postgres:9.6 \
  pg_dump -h db1.cluster.lab -U app tracker 2>&1 >/dev/null | tee "$OUT/pg_dump_error.txt"
$P1 "ls -l /backups/tracker_nightly.sql" | tee "$OUT/nightly_ls.txt"

log "the old copy: base backup at T0"
$P1 "pg_basebackup -h localhost -U replicator -D /backups/base_t0 -Ft -z -X stream -c fast" 2>&1 | tail -2
T0=$($P1 "date -u +%FT%T.%3N"); echo "$T0" > "$OUT/t0.txt"; log "T0=$T0"

log "replica breaks (as at GitLab) and stays broken"
bash "$HERE/tools/break_replica.sh" >/dev/null

log "writer keeps writing for $OLD_MIN minutes"
sleep $((OLD_MIN * 60))

TDEL=$($P1 "date -u +%FT%T.%3N"); echo "$TDEL" > "$OUT/tdel.txt"
log "ACCIDENT at $TDEL: rm -rf \$PGDATA on db1 (the primary)"
$P1 'rm -rf $PGDATA' 2>&1 | tail -2
sleep 20
docker stop pglab-writer >/dev/null
cp state/acklog/acked.log "$OUT/acked.log"; cp state/acklog/errors.log "$OUT/errors.log" 2>/dev/null
$P1 "du -sh /var/opt/pglab/postgresql; ls /var/opt/pglab/postgresql" > "$OUT/after_rm.txt" 2>&1
docker exec pglab-walrecv true 2>/dev/null; docker logs pglab-walrecv > "$OUT/walrecv.log" 2>&1
fi
TDEL=$(cat "$OUT/tdel.txt")

restore() {  # name, mode (copy|archive|stream)
  local name=$1 mode=$2 t
  t0=$(date +%s.%N)
  $SC 'pg_ctl -D $PGDATA -m immediate stop >/dev/null 2>&1; rm -rf $PGDATA $HOME/walrestore; mkdir -m 700 $PGDATA
       tar -xzf /backups/base_t0/base.tar.gz -C $PGDATA && tar -xzf /backups/base_t0/pg_wal.tar.gz -C $PGDATA/pg_wal
       echo "archive_mode = off" >> $PGDATA/postgresql.auto.conf'
  if [ "$mode" != copy ]; then
    TGT=$(python -c "import datetime as d,sys;t=d.datetime.fromisoformat(sys.argv[1])-d.timedelta(seconds=1);print(t.isoformat(sep=' ',timespec='milliseconds')+'+00')" "$TDEL")
    if [ "$mode" = archive ]; then RC="cp /archive/%f %p"; else
      $SC 'mkdir $HOME/walrestore && cp /walstream/* $HOME/walrestore/ && cd $HOME/walrestore && for f in *.partial; do [ -e "$f" ] && mv "$f" "${f%.partial}"; done; ls'
      RC="cp /var/lib/postgresql/walrestore/%f %p"; fi
    $SC "cat >> \$PGDATA/postgresql.auto.conf <<CONF
restore_command = '$RC'
recovery_target_time = '$TGT'
recovery_target_action = 'promote'
CONF
touch \$PGDATA/recovery.signal"
    echo "target $TGT via $RC" >> "$OUT/steps.log"
  fi
  $SC 'rm -f $PGDATA/../restore.log; pg_ctl -D $PGDATA -l $PGDATA/../restore.log -w -t 300 start' >/dev/null
  until $SC "psql -XtAc 'select pg_is_in_recovery()'" 2>/dev/null | grep -q f; do
    if $SC 'grep -q "recovery ended before configured recovery target" $PGDATA/../restore.log' 2>/dev/null; then
      $SC 'grep -E "FATAL|LOG:  (redo|last completed|restored log)" $PGDATA/../restore.log | tail -6' > "$OUT/restore_${name}_target_failed.log"
      log "restore $name: target not reachable (WAL ends earlier) -> recover to the end of the available WAL"
      $SC 'sed -i "/recovery_target_time/d" $PGDATA/postgresql.auto.conf; touch $PGDATA/recovery.signal; rm -f $PGDATA/../restore.log; pg_ctl -D $PGDATA -l $PGDATA/../restore.log -w -t 300 start' >/dev/null
      echo "fallback: end of available WAL" >> "$OUT/steps.log"
    fi
    sleep 1
  done
  t=$(python -c "import time;print(round(time.time()-$t0,1))")
  $SC "psql -d tracker -XtAc 'select issue_id from issues order by 1'" > "$OUT/ids_$name.txt"
  $SC 'tail -n 6 $PGDATA/../restore.log' > "$OUT/restore_$name.log"
  log "restore $name done in ${t}s, rows=$(wc -l < "$OUT/ids_$name.txt")"
  echo "$t" > "$OUT/secs_$name.txt"
}
[ -z "${RESTORE_ONLY:-}" ] && restore copy copy
restore archive archive
restore stream stream
python "$(cygpath -m "$HERE/tools/lost.py")" "$(cygpath -m "$OUT")" | tee "$OUT/result.json"

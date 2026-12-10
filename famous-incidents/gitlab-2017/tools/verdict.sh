#!/bin/bash
# After a run: is the primary alive and complete, is the replica streaming again?
export MSYS_NO_PATHCONV=1
HERE="$(cd "$(dirname "$0")/.." && pwd)"; RUN=$(cat "$HERE/lab/state/run.name")
q() { docker exec -u postgres "$1" psql -XtAq -d tracker -c "$2" 2>&1 | head -1; }
P_ALIVE=$(docker exec pglab-db1 test -s /var/opt/pglab/postgresql/data/PG_VERSION && echo yes || echo no)
P_REC=$(q pglab-db1 "select pg_is_in_recovery()")
P_ROWS=$(q pglab-db1 "select count(*) from issues")
R_REC=$(q pglab-db2 "select pg_is_in_recovery()")
STREAM=$(q pglab-db1 "select count(*) from pg_stat_replication where state='streaming'")
ACK=$(wc -l < "$HERE/lab/state/acklog/acked.log")
ERRS=$(cat "$HERE/lab/state/acklog/errors.log" 2>/dev/null | wc -l)
python - "$(cygpath -m "$HERE/runs/$RUN/verdict.json")" <<PY
import json,sys
json.dump(dict(run="$RUN", primary_datadir_intact="$P_ALIVE", primary_in_recovery="$P_REC", primary_issue_rows="$P_ROWS",
  replica_in_recovery="$R_REC", streaming_replicas="$STREAM", writer_acked=$ACK, writer_errors=$ERRS), open(sys.argv[1],"w"), indent=1)
print(open(sys.argv[1]).read())
PY

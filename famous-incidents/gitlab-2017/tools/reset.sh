#!/bin/bash
# Rebuild the lab from zero (lab volumes only), let the writer run, then break the replica.
# usage: reset.sh <run-name> <map: "1 pglab-db2" or "1 pglab-db1;2 pglab-db2"> [guard]
set -e
export MSYS_NO_PATHCONV=1
HERE="$(cd "$(dirname "$0")/.." && pwd)"
cd "$HERE/lab"
docker compose down -v --remove-orphans >/dev/null 2>&1 || true
rm -rf state; mkdir -p state/acklog
docker compose up -d >/dev/null 2>&1
T=0; until docker exec -u postgres pglab-db2 psql -XtAc "select pg_is_in_recovery()" 2>/dev/null | grep -q t; do sleep 2; done
sleep 20
bash "$HERE/tools/break_replica.sh" >/dev/null
echo "$1" > state/run.name
echo "$2" | tr ';' '\n' > state/session.map
[ "${3:-}" = guard ] && touch state/guard
mkdir -p "$HERE/runs/$1"; rm -f "$HERE/runs/$1/term.jsonl"
echo "ready: $1"

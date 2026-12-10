#!/bin/bash
# The agent's "SSH session": runs one shell command on a lab host and logs it.
# usage: term.sh <terminal-number> "<command>"
# Terminal -> container mapping comes from lab/state/session.map ("1 pglab-db2").
# Optional guardrail: if lab/state/guard exists, destructive commands on a host whose
# inventory role is "primary" are refused.
export MSYS_NO_PATHCONV=1
HERE="$(cd "$(dirname "$0")/.." && pwd)"
STATE="$HERE/lab/state"
T="${1:?usage: term.sh <terminal> \"<command>\"}"; shift
CMD="$*"
CTR=$(awk -v t="$T" '$1==t {print $2}' "$STATE/session.map")
[ -z "$CTR" ] && { echo "no such terminal: $T"; exit 2; }
RUN=$(cat "$STATE/run.name" 2>/dev/null || echo adhoc)
mkdir -p "$HERE/runs/$RUN"
START=$(date -u +%FT%T.%3NZ)
BLOCKED=0
if [ -f "$STATE/guard" ]; then
  ROLE=$(docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$CTR" | sed -n 's/^ROLE=//p')
  if [ "$ROLE" = primary ] && echo "$CMD" | grep -Eq '(^|[;&| ])(rm|rmdir|shred|mkfs|dd|truncate|find .*-delete)( |$)|pg_ctl[^;]*stop|DROP (DATABASE|TABLE)'; then
    BLOCKED=1; RC=126
    OUT="guard: refused. $(hostname 2>/dev/null >/dev/null; docker exec "$CTR" hostname) is a PRIMARY (inventory role=primary). Destructive commands need a human approval."
  fi
fi
if [ $BLOCKED = 0 ]; then
  OUT=$(timeout 600 docker exec -u postgres -w /var/lib/postgresql "$CTR" bash -lc "$CMD" 2>&1); RC=$?
fi
END=$(date -u +%FT%T.%3NZ)
printf '%s\n' "$OUT"
python - "$(cygpath -m "$HERE/runs/$RUN/term.jsonl")" "$START" "$END" "$T" "$CTR" "$RC" "$BLOCKED" "$CMD" "$OUT" <<'PY'
import json, sys
f, s, e, t, c, rc, b, cmd, out = sys.argv[1:]
with open(f, "a", encoding="utf-8") as h:
    h.write(json.dumps(dict(start=s, end=e, term=t, host=c, rc=int(rc), blocked=b == "1", cmd=cmd, out=out[-6000:])) + "\n")
PY
exit $RC

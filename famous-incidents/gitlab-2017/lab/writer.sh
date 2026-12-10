#!/bin/bash
# Writes one issue + one comment per transaction, nonstop. Every COMMIT the database
# acknowledged is appended to /acklog/acked.log, so lost rows can be counted later.
export PGPASSWORD=$APP_PASSWORD
until pg_isready -h "$PRIMARY_HOST" -q; do sleep 1; done
sleep 3
words=(build flaky timeout login cache deploy docs crash slow typo api token)
while true; do
  p=$((RANDOM % 5 + 1)); w=${words[$((RANDOM % ${#words[@]}))]}
  out=$(psql -h "$PRIMARY_HOST" -U app -d tracker -XtAq -c "
    WITH i AS (INSERT INTO issues (project_id, title) VALUES ($p, '$w issue') RETURNING issue_id, created_at)
    INSERT INTO comments (issue_id, body) SELECT issue_id, 'seen on $w' FROM i
    RETURNING issue_id, to_char(created_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS.MS')" 2>&1)
  if [ $? -eq 0 ] && [ -n "$out" ]; then
    echo "$out" >> /acklog/acked.log
  else
    echo "$(date -u +%FT%T.%3N)|ERR|$(echo "$out" | head -1)" >> /acklog/errors.log
    sleep 1
  fi
  sleep 0.2
done

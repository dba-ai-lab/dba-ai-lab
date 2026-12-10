#!/bin/sh
# New to DB? level-3: backup, restore, and prove it.
# The first line removes the restore copy from an earlier run, so you can repeat this.
docker exec newdb-pg dropdb -U postgres --if-exists library_restore
docker exec newdb-pg sh -c "pg_dump -U postgres -Fc library > /tmp/library.dump"
docker exec newdb-pg createdb -U postgres library_restore
docker exec newdb-pg pg_restore -U postgres -d library_restore /tmp/library.dump
docker exec newdb-pg psql -U postgres -d library_restore -tAc "SELECT count(*) FROM loans"

# Level 3: Becoming a Real DBA

Back up and restore the database, create a read-only user, read your first query plan.

Blog post: [read it here](https://www.dba-ai-lab.com/2026/12/new-to-db-level-3-becoming-real-dba.html) · Video: [watch it](https://youtu.be/TsymbgASE5U) (7 min)

## Run it

Start the lab first (see the [main README](../README.md): two passwords and `docker compose up -d`). Then, from the `new-to-db` folder:

```bash
docker exec -i newdb-pg psql -U postgres -d library -v reader_pw="$NEWDB_READER_PASSWORD" < level-3/start.sql
sh level-3/backup-restore.sh
docker exec -i newdb-pg psql -U postgres -d library -v reader_pw="$NEWDB_READER_PASSWORD" < level-3/level-3.sql
```

`start.sql` puts the library back to the state this level expects. That means you can start here without doing the earlier levels, and run the level as often as you like.

In PowerShell, pipe the file instead of `<`: `Get-Content level-3/start.sql | docker exec -i newdb-pg psql -U postgres -d library` (and `$env:NEWDB_READER_PASSWORD` for the password).

## What you should see

`6` from the restored copy, `permission denied for table loans` for `ai_reader`, and a Seq Scan before and after the index (6 rows are too few for an index).

Better than running the file: open `docker exec -it newdb-pg psql -U postgres -d library`, type each statement yourself and guess the result first.

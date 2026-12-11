# Level 4: AI in Daily DBA Work

Load 200,000 loans, find a slow query, add one index and measure before and after.

Blog post: [read it here](https://www.dba-ai-lab.com/2026/12/new-to-db-level-4-using-ai-in-your.html) · Video: [watch it](https://youtu.be/HX_HBfmxkRM) (6 min)

## Run it

Start the lab first (see the [main README](../README.md): two passwords and `docker compose up -d`). Then, from the `new-to-db` folder:

```bash
docker exec -i newdb-pg psql -U postgres -d library < level-4/start.sql
docker exec -i newdb-pg psql -U postgres -d library < level-4/level-4.sql
```

`start.sql` puts the library back to the state this level expects. That means you can start here without doing the earlier levels, and run the level as often as you like.

In PowerShell, pipe the file instead of `<`: `Get-Content level-4/start.sql | docker exec -i newdb-pg psql -U postgres -d library`.

## What you should see

A Seq Scan of about 15 ms, then a Bitmap Index Scan well under 1 ms. Your numbers will differ, the gap won't.

Better than running the file: open `docker exec -it newdb-pg psql -U postgres -d library`, type each statement yourself and guess the result first.

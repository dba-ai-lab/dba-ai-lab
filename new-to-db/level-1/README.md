# Level 1: Understanding Databases

Break a foreign key rule on purpose, then delete inside a transaction and undo it.

Blog post: [read it here](https://www.dba-ai-lab.com/2026/12/new-to-db-level-1-what-database-is-and.html) · Video: [watch it](https://youtu.be/XND3M6Fq7Ao) (8 min)

## Run it

Start the lab first (see the [main README](../README.md): two passwords and `docker compose up -d`). Then, from the `new-to-db` folder:

```bash
docker exec -i newdb-pg psql -U postgres -d library < level-1/start.sql
docker exec -i newdb-pg psql -U postgres -d library < level-1/level-1.sql
```

`start.sql` puts the library back to the state this level expects. That means you can start here without doing the earlier levels, and run the level as often as you like.

In PowerShell, pipe the file instead of `<`: `Get-Content level-1/start.sql | docker exec -i newdb-pg psql -U postgres -d library`.

## What you should see

`violates foreign key constraint "loans_member_id_fkey"`, then a count of 3 inside the transaction and 6 after `ROLLBACK`.

Better than running the file: open `docker exec -it newdb-pg psql -U postgres -d library`, type each statement yourself and guess the result first.

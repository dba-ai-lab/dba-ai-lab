# Level 2: SQL with AI

Four queries on the library, and the golden rule: look at the rows before you delete them.

Blog post: [read it here](https://www.dba-ai-lab.com/2026/12/new-to-db-level-2-learning-sql-with-ai.html) · Video: [watch it](https://youtu.be/1H3f_Lqy0kY) (7 min)

## Run it

Start the lab first (see the [main README](../README.md): two passwords and `docker compose up -d`). Then, from the `new-to-db` folder:

```bash
docker exec -i newdb-pg psql -U postgres -d library < level-2/start.sql
docker exec -i newdb-pg psql -U postgres -d library < level-2/level-2.sql
```

`start.sql` puts the library back to the state this level expects. That means you can start here without doing the earlier levels, and run the level as often as you like.

In PowerShell, pipe the file instead of `<`: `Get-Content level-2/start.sql | docker exec -i newdb-pg psql -U postgres -d library`.

## What you should see

Two late loans (Ada Brook 6 days, Ben Ortiz 1 day), Thriller on top with 3 loans, and 3 returned loans.

Better than running the file: open `docker exec -it newdb-pg psql -U postgres -d library`, type each statement yourself and guess the result first.

# Level 6: Your AI Team

Write team rules, create a first helper (a Claude Code subagent) and run a practice incident with it.

Blog post: [read it here](https://www.dba-ai-lab.com/2026/12/new-to-db-level-6-build-small-ai-team.html) · Video: [watch it](https://youtu.be/qpbbj_VWt0Q) (8 min)

## Run it

Start the lab first (see the [main README](../README.md): two passwords and `docker compose up -d`). Then, from the `new-to-db` folder:

```bash
docker exec -i newdb-pg psql -U postgres -d library < level-6/start.sql
docker exec -i newdb-pg psql -U postgres -d library < level-6/level-6.sql
```

`start.sql` puts the library back to the state this level expects. That means you can start here without doing the earlier levels, and run the level as often as you like.

In PowerShell, pipe the file instead of `<`: `Get-Content level-6/start.sql | docker exec -i newdb-pg psql -U postgres -d library`.

## The helper files

- `TEAM.md`: the rules every helper follows.
- `.claude/agents/explainer.md`: the Explainer subagent. Copy the `.claude` folder into your own `ai-dba-team` folder and start Claude Code there.

`start.sql` takes a few seconds: it loads the level 4 data (200,000 loans) and the index, so the incident has something to fix.

## What you should see

A slow Seq Scan after `DROP INDEX`, then fast again after you put the index back.

Better than running the file: open `docker exec -it newdb-pg psql -U postgres -d library`, type each statement yourself and guess the result first.

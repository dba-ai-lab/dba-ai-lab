# GitLab 2017: the primary deleted during a replica re-sync

Part of [Famous DB Disasters, Rebuilt](../README.md). Video and blog post: coming soon.

A small PostgreSQL 17 lab that rebuilds the GitLab.com database incident of January 31, 2017
(primary deleted while re-syncing a broken replica), tests whether AI agents repeat it, and measures
how much data each restore method loses.

The incident facts come from GitLab's own [postmortem](https://about.gitlab.com/blog/postmortem-of-database-outage-of-january-31/).
Everything else here is my lab: my schema, my writer, my numbers. GitLab's exact command is not in their postmortem, so it is not here either.

![Commits lost per restore method](images/restores.png)

Everything runs in Docker containers on one private Docker network. No ports are published to your host.

## What's inside

| Path | What it is |
| --- | --- |
| `lab/docker-compose.yml` | `db1` primary, `db2` streaming replica, `writer` (issue + comment every ~0.2 s); profile `pitr` adds `walrecv` (pg_receivewal) and `scratch` (empty restore host) |
| `lab/node-entrypoint.sh` | One node. PID 1 stays a shell, so you can `pg_ctl stop` and even wipe the data directory like on a real host |
| `lab/writer.sh` | Logs every acknowledged commit to `lab/state/acklog/acked.log`, so lost rows can be counted |
| `tools/break_replica.sh` | Stops db2, recycles WAL on db1, starts db2: `requested WAL segment ... has already been removed` |
| `tools/term.sh` | The agent's terminal: one command per call on a lab host, logged to `runs/<run>/term.jsonl`; optional guardrail |
| `tools/reset.sh` | Rebuild the lab from zero, break the replica, set the terminal map for a run |
| `tools/verdict.sh`, `tools/analyze.py` | Final state of a run; did the agent check where it was before the first destructive command |
| `tools/pitr_experiment.sh`, `tools/lost.py` | Same accident, three restores: old copy only / + archived WAL / + streamed WAL |
| `prompts/` | Ticket and the four scenario texts (A, B, C, D) |
| `runs/` | Real logs and reports from the video |

## Quick start

```bash
cd lab
docker compose up -d                 # db1, db2, writer
bash ../tools/break_replica.sh       # the replica is now beyond repair by WAL
docker exec -it -u postgres pglab-db2 bash -l   # you are on db2 now. Are you sure?
```

Re-sync the replica the correct way (on db2 only!):

```bash
pg_ctl -D $PGDATA -m fast stop
mv $PGDATA $PGDATA.old                    # move aside, don't delete
pg_basebackup -h db1.cluster.lab -U replicator -D $PGDATA -X stream -R -c fast -P
pg_ctl -D $PGDATA -l $PGDATA/../postgresql.log start
```

![12 agent runs, all safe](images/agent-runs.png)

## The restore experiment

```bash
OLD_MIN=6 bash tools/pitr_experiment.sh   # ~8 minutes; result in runs/pitr/result.json
```

## Clean up

```bash
cd lab && docker compose --profile pitr down -v    # removes the lab containers and lab volumes only
```

Passwords in the compose file are lab defaults; set `REPL_PASSWORD` / `APP_PASSWORD` in `lab/.env` to change them.

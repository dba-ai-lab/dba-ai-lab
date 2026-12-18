# DBA AI Lab

The DBA in the Loop. The code behind the [DBA AI Lab](https://www.dba-ai-lab.com) blog and videos.

I'm a DBA testing what AI can and can't do with real databases: Oracle, SQL Server and PostgreSQL.
Every lab here runs on a 16 GB Windows laptop, and every number in the posts came from these scripts.
Clone it, break it, run it on your own machine.

**Lab only.** None of this is meant for production. Passwords are generated locally and never stored in the repo.

## What's inside

```
labs/             test environments: a database you can stand up and point an AI at
tools/            agents and apps that do a DBA job against those labs
experiments/      one question, one test, one report
playground/       SQL Art for Fun: small queries that draw, simulate or play
new-to-db/        New to DB?: a six-level starter path for future DBAs, one tiny library database
famous-incidents/ Famous DB Disasters, Rebuilt: real database incidents, rebuilt and tested
```

## Lab index

Every lab on the blog, matched to its code, post and video.
**Full** = code + blog + video. **Blog-only** and **Explainer** mean there is no runnable folder here, on purpose.

| Lab | Database | Code | Blog | Video | Status |
|---|---|---|---|---|---|
| Oracle AI lab in one prompt | Oracle | [labs/oracle](labs/oracle) | [post](https://www.dba-ai-lab.com/2026/11/local-oracle-ai-lab-one-prompt.html) | [video](https://youtu.be/Ipwa1IFQCw0) | Full |
| Oracle morning-check agent | Oracle | [tools/oracle-morning-agent](tools/oracle-morning-agent) | [post](https://www.dba-ai-lab.com/2026/12/i-built-ai-agent-that-does-my-oracle.html) | [video](https://youtu.be/t6S0E-Xdy4s) | Full |
| Audit 3,000 Oracle accounts (SQLcl MCP) | Oracle | [tools/oracle-user-audit](tools/oracle-user-audit) | [post](https://www.dba-ai-lab.com/2026/12/i-let-ai-audit-3000-oracle-accounts-41.html) | [video](https://youtu.be/t_RyZgx0Wqs) | Full |
| Claude Opus 5.5 vs GPT-6.2 Astra on call | Oracle | [experiments/oracle-ai-model-duel](experiments/oracle-ai-model-duel) | [post](https://www.dba-ai-lab.com/2026/12/i-put-claude-opus-55-and-gpt-62-astra.html) | [video](https://youtu.be/f-615nUyrhc) | Full |
| Which indexes can I drop? (SQLcl MCP) | Oracle | [experiments/oracle-unused-objects](experiments/oracle-unused-objects) | [post](https://www.dba-ai-lab.com/2026/12/i-asked-ai-which-indexes-i-could-drop.html) | [video](https://youtu.be/JC0F9i6PhEo) | Full |
| APEX AI Assistant from zero | Oracle | [experiments/oracle-apex-ai-assistant](experiments/oracle-apex-ai-assistant) | [post](https://www.dba-ai-lab.com/2026/12/i-set-up-oracle-apex-ai-assistant-from.html) | [video](https://youtu.be/pzVrBziLB7E) | Full |
| SQL Server AI lab (Docker, SQL MCP Server) | SQL Server | [labs/sqlserver](labs/sqlserver) | [post](https://www.dba-ai-lab.com/2026/11/sqlserver-ai-lab-docker-mcp-copilot.html) | [video](https://youtu.be/iURDC-uyCdE) | Full |
| Copilot drafts, MCP serves the report | SQL Server | [experiments/sqlserver-copilot-mcp](experiments/sqlserver-copilot-mcp) | [post](https://www.dba-ai-lab.com/2026/12/sql-server-ai-copilot-drafts-query-mcp.html) | [video](https://youtu.be/ckOCZtGxTpE) | Full |
| Seven AI models, one broken server | SQL Server | [experiments/sqlserver-7-models](experiments/sqlserver-7-models) | [post](https://www.dba-ai-lab.com/2026/12/seven-ai-models-one-broken-sql-server.html) | [video](https://youtu.be/5fNhpAfgQzk) | Full |
| Missing index suggestions | SQL Server | [experiments/sqlserver-missing-index](experiments/sqlserver-missing-index) | [post](https://www.dba-ai-lab.com/2026/12/sql-server-gave-me-4-missing-index.html) | [video](https://youtu.be/wZoBRDW3bgY) | Full |
| PostgreSQL AI lab (Docker, pgAdmin, MCP) | PostgreSQL | [labs/postgres](labs/postgres) | [post](https://www.dba-ai-lab.com/2026/11/postgresql-ai-lab-docker-pgadmin-mcp-vscode.html) | [video](https://youtu.be/sxPZfU997TU) | Full |
| pgvector search + read-only MCP tool | PostgreSQL | [experiments/postgresql-pgvector-mcp](experiments/postgresql-pgvector-mcp) | [post](https://www.dba-ai-lab.com/2026/12/postgresql-ai-i-tested-pgvector-search.html) | [video](https://youtu.be/fP2Uw0_JXOg) | Full |
| Health check and top queries after a bad release | PostgreSQL | [experiments/postgresql-health-top-queries](experiments/postgresql-health-top-queries) | [post](https://www.dba-ai-lab.com/2026/12/postgresql-ai-i-broke-my-lab-with-one.html) | [video](https://youtu.be/183Jy3_K5_U) | Full |
| SQL Snake in three databases | All three | [playground/sql-art-for-fun/snake](playground/sql-art-for-fun/snake) | [post](https://www.dba-ai-lab.com/2026/12/i-made-sql-play-snake-postgresql-sql.html) | - | Code + blog |
| SQL maze that digs and solves itself | All three | [playground/sql-art-for-fun/maze](playground/sql-art-for-fun/maze) | [post](https://www.dba-ai-lab.com/2026/12/one-sql-query-digs-maze-and-solves-it.html) | - | Code + blog |
| One row out of millions (B-tree) | Oracle | [playground/one-row-by-index](playground/one-row-by-index) | [post](https://www.dba-ai-lab.com/2026/12/one-row-out-of-millions-i-ran-my-3d.html) | [short](https://youtube.com/shorts/uyicBmsNVCk) | Full |
| One query, three laps | Oracle | [playground/three-laps](playground/three-laps) | [post](https://www.dba-ai-lab.com/2026/12/one-query-three-laps-i-ran-my-3d-tuning.html) | [short](https://youtube.com/shorts/ngQcS_Vjh1w) | Full |
| 3D Database Worlds: short films | Oracle / SQL Server | - | [post](https://www.dba-ai-lab.com/2026/12/3d-database-worlds-7-short-films-of.html) | - | Blog-only |
| AI is coming to the DBA world (what I will test) | All three | - | [post](https://www.dba-ai-lab.com/2026/11/ai-for-oracle-sqlserver-postgresql-dba-intro.html) | [video](https://youtu.be/_6Ahwj8779Y) | Explainer, no code |
| You Already Speak AI: Oracle | Oracle | - | [post](https://www.dba-ai-lab.com/2026/11/ai-explained-for-dbas.html) | [video](https://youtu.be/2OryzLfNPWs) | Explainer, no code |
| You Already Speak AI: SQL Server | SQL Server | - | [post](https://www.dba-ai-lab.com/2026/11/you-already-speak-ai-sql-server-dbas.html) | [video](https://youtu.be/flfDHO3F4J0) | Explainer, no code |
| You Already Speak AI: PostgreSQL | PostgreSQL | - | [post](https://www.dba-ai-lab.com/2026/11/you-already-speak-ai-postgresql-dbas.html) | [video](https://youtu.be/EjWarF8yUfA) | Explainer, no code |

## New to DB? Start here

Never touched a database? This is the place to begin: six short levels, each with a small lab and an AI as study partner,
from "what is a table?" to a read-only MCP connection and a small team of AI helpers.

| Folder | What it is | Blog |
|---|---|---|
| [new-to-db](new-to-db) | One PostgreSQL 17 library database (members, books, loans) and the SQL for every level: foreign keys, rollback, backup and restore, a read-only user, a slow query fixed and measured, Postgres MCP Pro read-only, a first Claude Code subagent | [Series page](https://www.dba-ai-lab.com/p/new-to-db.html) · [Level 1](https://www.dba-ai-lab.com/2026/12/new-to-db-level-1-what-database-is-and.html) · Videos: [1](https://youtu.be/XND3M6Fq7Ao) [2](https://youtu.be/1H3f_Lqy0kY) [3](https://youtu.be/TsymbgASE5U) [4](https://youtu.be/HX_HBfmxkRM) [5](https://youtu.be/Oc2F-DCg15o) [6](https://youtu.be/qpbbj_VWt0Q) |

## Playground: SQL Art for Fun

Not every query has to fix something. These are short, read-only queries that draw pictures and play games,
one `SELECT` each.

| Folder | What it is | Page |
|---|---|---|
| [playground/sql-art-for-fun](playground/sql-art-for-fun) | A mandala drawn with SQL Server geometry, Game of Life in Oracle's MODEL clause, a Claude vs GPT Mandelbrot in PostgreSQL, a Snake game that plays itself in all three, and a maze that digs and solves itself | [SQL Art for Fun](https://www.dba-ai-lab.com/p/sql-art-for-fun.html) |
| [playground/one-row-by-index](playground/one-row-by-index) | The SQL behind the Crystal B-tree Short: a million-row table, the index levels, the real plan with buffers (3 index + 1 table) and the ROWID taken apart | [Short](https://youtube.com/shorts/uyicBmsNVCk) |
| [playground/three-laps](playground/three-laps) | The SQL behind the Three Laps Short: one query through a full scan, an index range scan and partition pruning on 4.8M rows, with the real buffers (60,609 / 13,189 / 170) and why the index lap wasn't faster | [Short](https://youtube.com/shorts/ngQcS_Vjh1w) · [Blog](https://www.dba-ai-lab.com/2026/12/one-query-three-laps-i-ran-my-3d-tuning.html) |

## Famous DB Disasters, Rebuilt

Famous real database incidents, rebuilt in a Docker lab: the same failure, the same ticket handed to AI agents,
and the restore that would have saved the data, measured.

| Folder | What it is | Page |
|---|---|---|
| [famous-incidents/gitlab-2017](famous-incidents/gitlab-2017) | GitLab.com 2017 on PostgreSQL 17: the primary deleted during a replica re-sync, 12 AI agent runs, a 0-byte pg_dump, and PITR with archived vs streamed WAL | Blog page coming soon |
| [experiments/oracle-awr-analysis](experiments/oracle-awr-analysis) | A slow night on a 2-CPU lab: AWR snapshots, the AWR report, ADDM, 104 literal SQL IDs AWR hid, a fix and a before/after compare, all asked in short sentences through SQLcl MCP | [I Asked AI to Read My AWR Report. It Found SQL the Report Was Hiding.](https://www.dba-ai-lab.com/2026/12/i-asked-ai-to-read-my-awr-report-it.html) |
| [experiments/oracle-db-resource-usage](experiments/oracle-db-resource-usage) | Top CPU, PGA, SGA, locks, deadlocks and this week's top SQL asked to Copilot + SQLcl MCP on a busy lab, with my reference queries | [I Asked AI Which Session Uses the Most CPU. It Was Wrong.](https://www.dba-ai-lab.com/2026/12/ai-oracle-cpu-memory-locks-sqlcl-mcp.html) |

More labs and tools land here one at a time.
Each folder has its own README with setup, security notes and how to stop or remove it.

## Lab standard

New labs follow one pattern, and older ones are being brought in line:

1. Problem and risk, in one paragraph
2. Environment, product and version
3. Read-only user: what it can and cannot do
4. One command to start, one file with the expected output
5. Where the AI was wrong, with the measurement
6. Audit log, rollback, and a "do not do this in production" list
7. Links to the blog post and the video, and a `Last verified` date

## Ground rules in every lab

- Databases listen on `127.0.0.1` only.
- The AI gets the smallest user that can do the job, usually read-only.
- Secrets live outside the repo (an env file in your user profile or Windows Credential Manager).
- Software comes from official sources only.

## Found a bug or got a different result?

Open an issue. A different result on different hardware is interesting too.

## Follow the lab

- Blog: [dba-ai-lab.com](https://www.dba-ai-lab.com)
- YouTube: [@dba_ai_lab](https://www.youtube.com/@dba_ai_lab)
- X: [@DBA_AI_Lab](https://x.com/DBA_AI_Lab)

## License

[MIT](LICENSE)

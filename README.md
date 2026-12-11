# DBA AI Lab

The code behind the [DBA AI Lab](https://www.dba-ai-lab.com) blog and videos.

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

| Folder | What it is | Blog post |
|---|---|---|
| [labs/oracle](labs/oracle) | Oracle Database Free in Docker + Ollama + VS Code, step by step | [I Let an AI Agent Build My Oracle AI Lab](https://www.dba-ai-lab.com/2026/11/local-oracle-ai-lab-one-prompt.html) |
| [labs/sqlserver](labs/sqlserver) | SQL Server 2022 in Docker, sample data, SQL MCP Server for Copilot | [I Built a SQL Server Lab for AI Tests](https://www.dba-ai-lab.com/2026/11/sqlserver-ai-lab-docker-mcp-copilot.html) |
| [experiments/postgresql-pgvector-mcp](experiments/postgresql-pgvector-mcp) | pgvector cosine search and a read-only MCP Toolbox tool on PostgreSQL 17 | [PostgreSQL + AI: I Tested pgvector Search and a Read-Only MCP Tool](https://www.dba-ai-lab.com/2026/12/postgresql-ai-i-tested-pgvector-search.html) |
| [experiments/sqlserver-copilot-mcp](experiments/sqlserver-copilot-mcp) | A T-SQL report Copilot drafts and I review, then served read-only through SQL MCP Server (Data API builder) | [SQL Server + AI: Copilot Drafts the Query, MCP Serves the Report](https://www.dba-ai-lab.com/2026/12/sql-server-ai-copilot-drafts-query-mcp.html) |
| [labs/postgres](labs/postgres) | PostgreSQL 17 + pgvector + pgAdmin, MCP server for VS Code | [A PostgreSQL Lab for AI Tests](https://www.dba-ai-lab.com/2026/11/postgresql-ai-lab-docker-pgadmin-mcp-vscode.html) |
| [experiments/postgresql-health-top-queries](experiments/postgresql-health-top-queries) | A rushed release, an AI health check over read-only MCP, top queries from pg_stat_statements, every fix measured with pgbench | [PostgreSQL + AI: I Broke My Lab With One Release, Then Let an AI Run the Health Check](https://www.dba-ai-lab.com/2026/12/postgresql-ai-i-broke-my-lab-with-one.html) |
| [experiments/oracle-apex-ai-assistant](experiments/oracle-apex-ai-assistant) | APEX 26.2 AI Assistant on a local Ollama model: the DBA setup (ORDS, one-host ACL, token budget), four real prompts checked against a truth query | [I Set Up the Oracle APEX AI Assistant From Zero. Then I Checked Its SQL.](https://www.dba-ai-lab.com/2026/12/i-set-up-oracle-apex-ai-assistant-from.html) |
| [tools/oracle-morning-agent](tools/oracle-morning-agent) | Read-only morning checks, a local model reads them, HTML report by mail | [I Built an AI Agent That Does My Oracle Morning Check](https://www.dba-ai-lab.com/2026/12/i-built-ai-agent-that-does-my-oracle.html) |
| [tools/oracle-user-audit](tools/oracle-user-audit) | AI audits every Oracle account through SQLcl MCP, read-only | [I Let an AI Audit 3,000 Oracle Accounts](https://www.dba-ai-lab.com/2026/12/i-let-ai-audit-3000-oracle-accounts-41.html) |
| [experiments/sqlserver-7-models](experiments/sqlserver-7-models) | One broken SQL Server case, seven AI models, every fix measured | [Seven AI Models, One Broken SQL Server](https://www.dba-ai-lab.com/2026/12/seven-ai-models-one-broken-sql-server.html) |
| [experiments/oracle-ai-model-duel](experiments/oracle-ai-model-duel) | Claude Opus 5.5 vs GPT-6.2 Astra on call for the same Oracle incident under load, 8 runs, every statement logged and scored | [I Put Claude Opus 5.5 and GPT-6.2 Astra On Call for My Oracle Database](https://www.dba-ai-lab.com/2026/12/i-put-claude-opus-55-and-gpt-62-astra.html) |
| [experiments/sqlserver-missing-index](experiments/sqlserver-missing-index) | Four SQL Server missing index suggestions read by an AI through SQL MCP Server, one CREATE INDEX that cleared them all, wide vs narrow, page splits and a restart, every step measured | [SQL Server Gave Me 4 Missing Index Suggestions. One Index Made Them All Disappear.](https://www.dba-ai-lab.com/2026/12/sql-server-gave-me-4-missing-index.html) |
| [experiments/oracle-unused-objects](experiments/oracle-unused-objects) | An AI finds unused indexes and forgotten tables through SQLcl MCP, then explains which ones must stay: FK index, 34-minute window, a costly duplicate | [I Asked AI Which Indexes I Could Drop. It Said No.](https://www.dba-ai-lab.com/2026/12/i-asked-ai-which-indexes-i-could-drop.html) |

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

More labs and tools land here one at a time.
Each folder has its own README with setup, security notes and how to stop or remove it.

## Ground rules in every lab

- Databases listen on `127.0.0.1` only.
- The AI gets the smallest user that can do the job, usually read-only.
- Secrets live outside the repo (an env file in your user profile or Windows Credential Manager).
- Software comes from official sources only.

## Found a bug or got a different result?

Open an issue. A different result on different hardware is interesting too.

## Follow the lab

- Blog: [dba-ai-lab.com](https://www.dba-ai-lab.com)
- YouTube: [@diy_ai_dba](https://www.youtube.com/@diy_ai_dba)
- X: [@DBA_AI_Lab](https://x.com/DBA_AI_Lab)

## License

[MIT](LICENSE)

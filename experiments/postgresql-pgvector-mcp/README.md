# PostgreSQL + AI: pgvector search and a read-only MCP tool

Two questions from one small support lab:

1. A ticket says "my dashboard data is stale". Can PostgreSQL find the runbook that calls it a "delayed refresh"? (pgvector, cosine distance)
2. How many open tickets are in each queue? (Google's MCP Toolbox for Databases, one fixed SQL tool, a SELECT-only login)

Everything is synthetic: 3 runbooks with hand-picked 3-dimensional vectors (so you can check the math on paper)
and 17 tickets in 3 queues.

## What you need

- Windows with Docker Desktop and Python 3 (no extra packages)
- Image `pgvector/pgvector:pg17` (pulled on first run, about 650 MB)
- MCP Toolbox for Databases **v1.16.0**, Windows amd64 binary, from the official release
  ([docs](https://mcp-toolbox.dev/)). Save it as `toolbox.exe` in this folder. It's ignored by git.
  The file I tested had SHA-256 `326c9783187f7a3d639baa0a2a78ef3f452ea945aa31b6d5ff82f75d505b7e7f`.

## Run it

```powershell
.\run-lab.ps1          # starts the container, runs every check, removes the container
.\run-lab.ps1 -Keep    # same, but leaves the container running
```

The script generates random passwords for the admin and for `support_reader` on every run.
They exist only in that PowerShell process.

## What's in here

| File | What it does |
|---|---|
| `lab.sql` | pgvector extension, `runbooks` table, `support.tickets`, the `support_reader` role (CONNECT, USAGE, SELECT on one table, 3 s timeout) |
| `search.sql` | The cosine distance query, top 2 runbooks for the vector `[1,0,0]` |
| `tools.yaml` | MCP Toolbox config: one `postgres` source, one `postgres-sql` tool `ticket-counts-by-queue` with a `status` parameter |
| `call_tool.py` | A tiny JSON-RPC client: starts `toolbox.exe --stdio`, lists tools, calls the tool. No AI model involved |
| `run-lab.ps1` | Runs all of the above end to end |

## Expected vs. actual (my run, 2026-12-04, PostgreSQL 17.12, pgvector 0.8.7)

| Check | Expected | Actual |
|---|---|---|
| Runbook 201 `[4,0,0]` | first, distance 0 | 0.000 |
| Runbook 203 `[3,4,0]` | second, 1 - 3/5 = 0.4 | 0.400 |
| Runbook 202 `[0,1,0]` | distance 1, not in top 2 | not returned |
| Open tickets via MCP tool | Billing 6, Access 3, Delivery 2 | Billing 6, Access 3, Delivery 2 |
| `support_reader`: `DELETE FROM support.tickets` | refused | permission denied |
| `support_reader`: `SELECT * FROM runbooks` | refused | permission denied |
| `support_reader`: `SELECT pg_sleep(5)` | stopped at 3 s | canceled by statement timeout |

## Use it from a real MCP client

Point any stdio MCP client at the same config, and give the client process `SUPPORT_READER_PASSWORD`
(with `-Keep` the password is gone once the script ends, so set your own with `ALTER ROLE` first):

```json
{
  "type": "stdio",
  "command": "C:\\path\\to\\toolbox.exe",
  "args": ["--config", "C:\\path\\to\\tools.yaml", "--stdio"]
}
```

## Limits

- The vectors are hand-picked. A real setup needs an embedding model, the same one for documents and questions,
  and the column size must match its output.
- Exact search only. For big tables try HNSW or IVFFlat (`vector_cosine_ops`) and compare recall with exact search.
- `GROUP BY` drops queues with zero tickets. Use a queue catalog and `LEFT JOIN` if you need the zeros.
- The tool only understands `status`. "Overdue" needs its own reviewed tool.
- The tool description is a hint for the model. The database role is the real boundary.

## Stop / remove

- Without `-Keep` nothing is left behind.
- With `-Keep`: `docker rm -f pg-ai-lab`
- Remove the image: `docker rmi pgvector/pgvector:pg17`

Blog post: https://www.dba-ai-lab.com/2026/12/postgresql-ai-i-tested-pgvector-search.html
Video: https://youtu.be/fP2Uw0_JXOg

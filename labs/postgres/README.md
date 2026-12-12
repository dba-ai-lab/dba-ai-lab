# PostgreSQL AI Lab

A small, local PostgreSQL lab for AI and MCP tests on a 16 GB Windows laptop.

Blog post: [A PostgreSQL Lab for AI Tests: Docker, pgAdmin, an MCP Server and VS Code](https://www.dba-ai-lab.com/2026/11/postgresql-ai-lab-docker-pgadmin-mcp-vscode.html) · Video: https://youtu.be/sxPZfU997TU

| Part | What | Where |
|---|---|---|
| PostgreSQL 17 | `pgvector/pgvector:pg17` + `hypopg` (PGDG apt) | `127.0.0.1:5433` |
| pgAdmin 4 | `dpage/pgadmin4`, desktop mode, server pre-registered | http://127.0.0.1:5050 |
| MCP server | Postgres MCP Pro (`crystaldba/postgres-mcp`), restricted mode, always on | SSE on `127.0.0.1:8000` |
| MCP bridge | `tools/mcp_bridge.py` (MCP SDK 1.x), started by VS Code | stdio |
| Sample data | `library` schema: branches, books (20k), members (8k), loans (400k) | database `labdb` |

Everything listens on 127.0.0.1 only. Memory limits: Postgres 1 GB, pgAdmin 512 MB, MCP server 256 MB.

## Set up

1. Tools: run `.\tools\check-tools.ps1`. It shows what is installed and prints the winget command for anything
   missing. On a fresh machine (admin PowerShell, once):
   ```
   wsl --install                                   # reboot after
   winget install -e --id Docker.DockerDesktop
   winget install -e --id Microsoft.VisualStudioCode   # then sign in to GitHub Copilot in VS Code
   winget install -e --id Git.Git
   winget install -e --id Python.Python.3.12
   ```
2. Secrets: run `.\tools\new-secrets.ps1`. It writes random passwords to `%USERPROFILE%\.pglab`
   (`postgres.env`, `pgadmin.env`, `mcp.env`), outside the project and readable only by you.
   Never put them in the workspace: Copilot agent mode can read workspace files without asking.
3. Images: `docker compose pull --ignore-buildable`
4. Start the lab: `docker compose up -d --build --wait`
   The init scripts in `sql/` create the sample data, the extensions
   (`pg_stat_statements`, `vector`, `hypopg`) and the read-only role `mcp_reader`.
   This also starts `pglab-mcp` (Postgres MCP Pro, SSE, restricted, as `mcp_reader`).
5. Create the bridge venv (MCP SDK 1.x):
   ```
   python -m venv .venv-bridge
   .venv-bridge\Scripts\pip install "mcp>=1.20,<2"
   ```
6. Open this folder in VS Code and trust it. `.vscode/mcp.json` starts the bridge.
7. Open Copilot Chat in **Agent** mode and ask a question about the library data, for example
   "Which branch in the postgres lab has the most overdue loans, and would an index help that query?"

## Check it without an AI model

```
python -m venv .venv
.venv\Scripts\pip install mcp playwright
.venv\Scripts\python tools\mcp_check.py
```

Connects to the SSE server, lists the 9 MCP tools, runs a read query and shows that a `DELETE` is blocked.

## Security choices

- MCP logs in as `mcp_reader`: `pg_read_all_data` + `pg_monitor`, `default_transaction_read_only=on`,
  `statement_timeout=30s`, connection limit 5.
- Postgres MCP Pro runs with `--access-mode=restricted` (read-only transactions, time limit).
- Passwords live only in `%USERPROFILE%\.pglab` (outside the workspace, user-only ACL). `mcp.json` and the
  compose file hold no secret. Rotate with `tools\new-secrets.ps1 -Rotate` + `tools\rotate-passwords.ps1`.
- The MCP container gets only `DATABASE_URI` (from `.pglab\mcp.env`), not the admin password.
- The SSE transport has no authentication: port 8000 must stay on 127.0.0.1.
- Copilot asks before every MCP tool call.
- pgAdmin runs in desktop mode (no login) and is bound to 127.0.0.1 only.

## Lessons from the setup

- `pg_isready` passes while the init scripts are still running (the temporary server listens on the
  socket). The health check uses `-h 127.0.0.1`, so it waits for the real server.
- pgAdmin rejects reserved e-mail domains such as `.test` for `PGADMIN_DEFAULT_EMAIL`.
- Copilot agent mode reads workspace files (like `.env`) without asking, so secrets moved out of the repo
  folder and the passwords were rotated.
- VS Code's `envFile` did not reach a `docker run` MCP server through the agent host; docker's own
  `--env-file` works.
- VS Code 1.148 opens with the newer MCP request `server/discover`. Postgres MCP Pro 1.6.0 (current Docker
  image) crashes on it over stdio, VS Code's agent host did not fall back to SSE, and the PyPI release
  (0.3.0) does not install (pinned `pglast==7.2.0` is gone). MCP SDK 2.x switches to the 2026 protocol after
  discover and then rejects VS Code's classic `initialize`; SDK 1.x crashes on discover too.
  `tools/mcp_bridge.py` answers `server/discover` with JSON-RPC -32601 and forwards everything else, so VS Code
  falls back to the classic handshake. Re-test without the bridge when a newer server image ships.
- `docker run -i` may keep running after the MCP client exits on Windows (not used any more, the server is
  a compose service now).

## Availability, stop, remove

- Docker Desktop starts at log-on and the containers use `restart: unless-stopped`,
  so the lab comes back after a reboot or a crash.
- Stop (keeps data): `docker compose stop`
- Start again: `docker compose start`
- Turn off auto-start: `docker compose stop` (a stopped container stays stopped), or
  `docker update --restart=no pglab-postgres pglab-pgadmin pglab-mcp`
- Remove everything including data: `docker compose down -v`

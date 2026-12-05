# Oracle APEX AI Assistant, set up by a DBA and checked against real numbers

One question: if I switch on the AI Assistant in Oracle APEX 26.2 with a local model, can I trust the SQL it writes?

Short answer from my run: not yet. The setup is mostly DBA work and goes fine. The first query the Assistant wrote
failed with ORA-00904, and even with the names fixed it would have summed a cumulative meter counter.
Explain Selection was the useful part.

Everything stays on the laptop: the LLM is a local model in Ollama, ORDS listens on `127.0.0.1` only, and the
APEX engine may reach exactly one host and port, the Ollama server.

## What you need

- The Oracle lab from [labs/oracle](../../labs/oracle), running (container `oracle-free`, Ollama on the host)
- About 4 GB free disk, and about 30 minutes for the APEX install itself
- From oracle.com: **APEX 26.2** (`apex_26.2_en.zip`, English only is enough) and **ORDS 26.3** or newer
- Java 17 or newer for ORDS (SQL Developer for VS Code ships one)
- A local model: `ollama pull gemma3:4b`

## Run it

All commands from this folder, in **your own** PowerShell window. Passwords are typed when asked, never stored.

```powershell
# 0. Copy the scripts into the container once
docker cp . oracle-free:/tmp/apexai

# 1. Is the database ready for APEX 26.2? (26ai 23.26.0+, SGA >= 1200 MB, PGA >= 300 MB)
docker exec -it oracle-free sqlplus -s / as sysdba @/tmp/apexai/01-check.sql
```

**2. ORDS first, then APEX.** Since APEX 26.1 Oracle recommends installing ORDS before APEX. Unzip ORDS to
`C:\lab\apex\ords`, then (it asks for the SYS password and a new ORDS_PUBLIC_USER password):

```powershell
cd C:\lab\apex
.\ords\bin\ords.exe --config .\ords-config install --admin-user SYS --db-hostname localhost --db-port 1521 `
  --db-servicename FREEPDB1 --feature-sdw true
.\ords\bin\ords.exe --config .\ords-config config set plsql.gateway.mode proxied
.\ords\bin\ords.exe --config .\ords-config config set --global standalone.binds 127.0.0.1
.\ords\bin\ords.exe --config .\ords-config config set --global standalone.http.port 8181
```

**3. APEX.** Unzip `apex_26.2_en.zip` to `C:\lab\apex` and copy it into the container. The install takes 20 to 25 minutes:

```powershell
docker cp C:\lab\apex\apex oracle-free:/tmp/apex
docker exec -u root oracle-free chown -R oracle:oinstall /tmp/apex /tmp/apexai   # docker cp leaves root as owner
docker exec -it -w /tmp/apex oracle-free sqlplus / as sysdba
```
```sql
alter session set container = FREEPDB1;
@apexins.sql SYSAUX SYSAUX TEMP /i/
@apxchpwd.sql            -- the instance admin (ADMIN) and its password
@apex_rest_config.sql    -- APEX_LISTENER and APEX_REST_PUBLIC_USER passwords
exit
```

```powershell
# 4. The DBA part: CDN for static files, and a network ACL for one host and one port
docker exec -it oracle-free sqlplus -s / as sysdba @/tmp/apexai/02-after-apex-install.sql

# 5. Demo schema and APEX workspace (each asks for a new password, hidden)
docker exec -it oracle-free sqlplus / as sysdba @/tmp/apexai/03-waterlab.sql
docker exec -it oracle-free sqlplus / as sysdba @/tmp/apexai/04-workspace.sql

# 6. A local model with a smaller context window (Ollama's default context was a lot of RAM on a laptop)
ollama create gemma3-apex -f .\Modelfile.apex

# 7. Can the APEX engine reach Ollama, and only Ollama? (asks for the WATERLAB password)
docker exec -it oracle-free sqlplus -s waterlab@localhost:1521/FREEPDB1 @/tmp/apexai/05-llm-reach.sql

# 8. Start ORDS (leave this window open), then open http://127.0.0.1:8181/ords/apex
C:\lab\apex\ords\bin\ords.exe --config C:\lab\apex\ords-config serve
```

**9. The AI switches, in the browser.** These I set by hand:

1. Sign in to workspace `INTERNAL` as `ADMIN`. **Manage Instance > Security > AI Enabled** = Yes (it was already Yes on my install).
2. **Manage Workspaces > Existing Workspaces > WATERLAB > AI Services**: AI Enabled = Yes, Maximum AI Tokens = 200000 (per 24 hours).
   `04-workspace.sql` already set both; this is where you check or change them.
3. Sign in to workspace `WATERLAB` as `LABDEV`. **App Builder > Workspace Utilities > Generative AI > Create**:
   - Provider: **Ollama**. The form fills in `https://ollama.com` and `gpt-oss:20b-cloud`. That's Ollama's cloud, change both.
   - Base URL: `http://host.docker.internal:11434`. **No `/v1` at the end**: APEX adds it, with it you get `/v1/v1/responses` and a 404.
   - Model: `gemma3-apex`. Create Credentials: leave it off (a local Ollama needs no key; every cloud provider does).
   - **Used by App Builder**: on. It's off by default, and without it there is no APEX Assistant button.
   - Server Timeout: 900. A slow local answer that comes after the timeout is dropped without a message.
   - Static ID: `local_ollama`. Test Connection should say "Connection Succeeded!".

**10. The test.** SQL Workshop > SQL Commands > **APEX Assistant** (accept the terms the first time), then:

| Mode | What I asked |
|---|---|
| Query Builder | `water used per district in the last 30 days` |
| General Assistance, Use Selection (on the query it wrote) | `this fails with ORA-00904 MR.CREW_ID invalid identifier. fix it for Oracle` |
| Explain Selection | the body of `water_billing.usage_m3` |
| Improve Selection | the same package body |

Clear Chat between questions: every follow-up resends the whole history.
Then check the answers against the real numbers and look at what each call cost:

```powershell
docker exec -it oracle-free sqlplus -s waterlab@localhost:1521/FREEPDB1 @/tmp/apexai/06-truth.sql
docker exec -it oracle-free sqlplus -s waterlab@localhost:1521/FREEPDB1 @/tmp/apexai/07-ai-call-log.sql
# and the Query Builder SQL itself (ORA-00904):
docker exec -it oracle-free sqlplus -s waterlab@localhost:1521/FREEPDB1 @/tmp/apexai/ai-answers/query-builder.sql
```

## What's in here

| File | What it does |
|---|---|
| `01-check.sql` | DB version, SGA/PGA, PDBs, APEX/XDB in the registry |
| `02-after-apex-install.sql` | `IMAGE_PREFIX` to the Oracle CDN, `DBMS_NETWORK_ACL_ADMIN.APPEND_HOST_ACE` for the APEX engine schema on `host.docker.internal:11434` only, and the check |
| `03-waterlab.sql` | WATERLAB, a small water utility: 8 districts, 5,054 meters, 60 daily **cumulative** readings each (303,240 rows), 312 leak tickets, and a billing package with a slow `to_char(read_at, 'YYYY-MM')` filter on purpose. Seeded random data |
| `04-workspace.sql` | APEX workspace WATERLAB on that schema, developer LABDEV |
| `05-llm-reach.sql` | `APEX_WEB_SERVICE` call to Ollama (allowed) and to another port on the same host (must be blocked) |
| `06-truth.sql` | The query I trust (last minus first reading per meter), the wrong one (summing the counter), open tickets |
| `07-ai-call-log.sql` | `APEX_WEBSERVICE_LOG` with `AI_TOKENS_CONSUMED`, one row per AI call |
| `Modelfile.apex` | `gemma3:4b` with `num_ctx 8192`, temperature 0.2 |
| `ai-answers/` | What the Assistant answered, as it came: [answers.md](ai-answers/answers.md) and the Query Builder SQL in [query-builder.sql](ai-answers/query-builder.sql) |

## Expected vs. actual (my run, 2026-12-02, APEX 26.2, ORDS 26.3.2, 26ai Free 23.26.3, gemma3:4b)

| Check | Expected | Actual |
|---|---|---|
| APEX install | clean | 25.5 minutes, no errors |
| Ollama provider defaults | local | `https://ollama.com` + `gpt-oss:20b-cloud` (cloud) |
| Base URL with `/v1` | works | HTTP 404, APEX called `/v1/v1/responses` |
| Assistant button | there | missing until **Used by App Builder** was on |
| Query Builder SQL | districts, meters, readings, last minus first | `sum(mt.m3_total)` (no alias `mt`), join on `mr.crew_id` (no such column), `reading_at` (it's `read_at`), PostgreSQL's `date_trunc`. Run: **ORA-00904** |
| "Fix it" | the join removed, Oracle date logic | right diagnosis, **the same SQL returned**, line for line |
| Explain Selection | short and correct | good: min and max of the counter per meter and month. One wrong sentence about NVL |
| Improve Selection | a date range instead of `to_char` | input checks, a `when others` block, a "try...except" mention, an index that already exists. Missed the `to_char` |
| Old Harbour, last 30 days | last minus first per meter | 37,123 m³. Summing the counter gives 63,003,083 |
| Tokens per call (`APEX_WEBSERVICE_LOG`) | a few hundred | Test Connection about 60; real questions 4 to 5 KB sent, 1,346 to 1,823 tokens |

So a 200,000 token budget is a bit over a hundred Assistant questions a day for one workspace.

Re-tested on 2026-12-05 from a fresh clone of this repo, in a second, isolated database (own container, port and volume):
ORDS install 1 minute, APEX install 18 minutes with no errors, the same row counts (8 / 5,054 / 303,240 / 312),
Ollama reachable and port 11435 refused with ORA-24247, the same Ollama defaults on the form, "Connection Succeeded!",
the Assistant button there with "Used by App Builder" on, `APEX_AI.GENERATE` answering through the new service, and the
Query Builder SQL failing with the same ORA-00904. Old Harbour came out at 36,278 m³ (summed counter: 63,726,989),
because the data is built around the day you load it.

Your numbers will differ: the readings end yesterday and the window moves with `sysdate`, and another model
(or the same one on another day) answers differently. The pattern is the point.

## Things to know

- The APEX engine schema (`APEX_260200`) is the one that needs the ACL, not your workspace schema.
  With `WEBSERVICE_USE_SCHEMA_ACL = Y` APEX uses the parsing schema's ACL instead.
- Query Builder sees table and column names, not meaning. Nothing tells it that `m3_total` is a running counter.
  A column comment is cheap to add and worth a re-test.
- The Assistant sends your table and column names to the LLM. With a cloud provider they leave the building.
- Only one Generative AI Service per workspace can be "Used by App Builder".
- API keys for cloud providers go into Web Credentials and are not exported with an application.
- `APEX_AI.GENERATE` from a SYS session fails with ORA-06598 (INHERIT PRIVILEGES). Call it as the workspace schema.

## Undo

```powershell
# stop ORDS first (Ctrl+C in its window). While ORDS is connected, apxremov.sql can't drop
# APEX_PUBLIC_USER and APEX_PUBLIC_ROUTER (ORA-01940), and afterwards they can't be dropped by hand (ORA-28014)
docker exec -it -w /tmp/apex oracle-free sqlplus / as sysdba
```
```sql
alter session set container = FREEPDB1;
@apxremov.sql
drop user waterlab cascade;
```
Then remove `C:\lab\apex` and `ollama rm gemma3-apex`. ORDS's own schemas go with
`ords --config .\ords-config uninstall`. Or start the whole Oracle lab from scratch with `docker compose down -v`
in `C:\lab\oracle` (this deletes the database).

Blog post: https://www.dba-ai-lab.com/2026/12/i-set-up-oracle-apex-ai-assistant-from.html
Video: https://youtu.be/pzVrBziLB7E

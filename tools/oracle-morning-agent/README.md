# Oracle morning check agent

Every morning at 07:00 this agent runs ten read-only DBA checks against an Oracle database, lets a **local** AI
model read the results like a DBA, writes an HTML report and mails it. Nothing leaves your machine: the model runs
in Ollama and the mail goes to the SMTP server you configure.

Blog post: [I Built an AI Agent That Does My Oracle Morning Check. It Got Three Things Wrong.](https://www.dba-ai-lab.com/2026/12/i-built-ai-agent-that-does-my-oracle.html) · Video: https://youtu.be/t6S0E-Xdy4s

```
SQL checks (read-only)  ->  fixed rules: OK / WARN / CRIT  ->  local model (Ollama)  ->  HTML report  ->  mail
```

The colours always come from fixed rules in the code. The model only explains, links findings and suggests what to
do first. Every report ends with the raw SQL results, so you can check every number.

## 1. What you need

| Piece | Version used | Install |
| --- | --- | --- |
| Oracle Database | 23ai/26ai Free in Docker (any 19c+ works) | your database, or `gvenzl/oracle-free` |
| Python | 3.12 | `winget install Python.Python.3.12` |
| Ollama + model | 0.40, `gemma3:4b` (3.4 GB) | `winget install Ollama.Ollama`, then `ollama pull gemma3:4b` |
| Mail | Mailpit for the lab, your relay in production | `docker run -d --name mailpit --restart unless-stopped -p 127.0.0.1:8025:8025 -p 127.0.0.1:1025:1025 axllent/mailpit` |

## 2. Files

```
agent/checks.py      the ten checks: id, title, one SELECT each
agent/agent.py       collect -> rate -> ai_review -> report -> send_mail
config.example.json  copy to config.json and edit
requirements.txt     oracledb, requests, keyring
run-agent.ps1        what Task Scheduler runs
lab/                 the PARKSYS lab scenario used in the video (optional)
```

## 3. Python environment

```powershell
py -3.12 -m venv .venv
.\.venv\Scripts\pip install -r requirements.txt
```

`oracledb` runs in thin mode: no Oracle Client install needed.

## 4. A read-only database account

Run as a DBA in the PDB you want to check:

```sql
create user dba_morning identified by "<a strong password>";
grant create session, select_catalog_role to dba_morning;
grant select on sys.v_$diag_alert_ext to dba_morning;   -- not part of SELECT_CATALOG_ROLE
```

## 5. Password in Windows Credential Manager (never in a file)

```powershell
.\.venv\Scripts\python -c "import keyring, getpass; keyring.set_password('oracle-morning-agent', 'DBA_MORNING', getpass.getpass())"
```

## 6. Configure

Copy `config.example.json` to `config.json` and set `dsn`, `db_user`, `ollama_model`, `smtp_host`, `smtp_port`,
`smtp_starttls`, `mail_from`, `mail_to`. For a company relay set `smtp_starttls` to `true`.

## 7. First run

```powershell
.\run-agent.ps1
```

You get `logs/agent-YYYYMMDD.log`, `reports/morning-check-*.html` and a mail. On a laptop CPU the SQL takes seconds,
the model a few minutes.

## 8. Every morning at 07:00

```powershell
$a = New-ScheduledTaskAction -Execute powershell.exe -Argument '-WindowStyle Hidden -NoProfile -ExecutionPolicy Bypass -File "<agent folder>\run-agent.ps1"' -WorkingDirectory "<agent folder>"
$t = New-ScheduledTaskTrigger -Daily -At 07:00
$s = New-ScheduledTaskSettingsSet -StartWhenAvailable -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 5) -ExecutionTimeLimit (New-TimeSpan -Hours 1)
Register-ScheduledTask "Oracle Morning Check Agent" -Action $a -Trigger $t -Settings $s
```

Stop: `Disable-ScheduledTask "Oracle Morning Check Agent"`. Remove: `Unregister-ScheduledTask "Oracle Morning Check Agent" -Confirm:$false`.

## 9. Add your own check

Add one entry to `CHECKS` in `agent/checks.py` (`id`, `title`, `sql`) and one rule line in `rate()` in `agent/agent.py`.

## What we learned with a 4B local model

- Without DBA notes in the prompt it skipped backups and blamed the wrong cause for a failed job.
- With DBA notes it linked ORA-04063 to the invalid package, but still skipped three red checks.
- The self-check loop (ask again about skipped CRIT/WARN checks) made every red check appear.
- It can still invent things (it once said SYSTEM was full at 0 %). Read the raw results before you act.

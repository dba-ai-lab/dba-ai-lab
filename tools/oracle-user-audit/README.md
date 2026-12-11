# Oracle user audit with AI

An AI (through the SQLcl MCP server, read-only) audits every database account: locked, idle or never used,
passwords from years ago, accounts on the wrong profile, passwords about to expire, failed logins nobody saw,
and the DBA role in the wrong hands. The result is one HTML report for the security team.

## Lab card

| | |
|---|---|
| **Problem and risk** | Audit every database account: locked, idle, old passwords, wrong profile, failed logins nobody saw, the DBA role in the wrong hands. Risk: giving an AI a powerful saved connection. |
| **Environment** | Oracle 23ai/26ai (lab: Docker, `FREEPDB1`, 2,949 synthetic accounts), SQLcl MCP server in VS Code, Python 3.12 (`oracledb`, `keyring`). |
| **Permission model** | The AI is told read-only and to only suggest DDL (`.github/copilot-instructions.md`). The report runs as `AUDIT_READER` (`CREATE SESSION`, `SELECT_CATALOG_ROLE`, `AUDIT_VIEWER`). The lab MCP connection uses SYSTEM; on a real database save a read-only account. |
| **Run it** | Setup in **1. Setup** below, questions in **2. Questions asked**, then `python tools\make_report.py` (after `pip install -r requirements.txt`). |
| **Expected output** | `reports/user-audit-*.html`: one HTML report for the security team. |
| **Where the AI was wrong** | Not recorded in this README; see the post. |
| **Measured** | Counts per finding. Cost: not measured. |
| **Audit log** | `audit policy ora_logon_failures` must be on, otherwise failed logins are not recorded at all. The AI's SQL goes through the SQLcl MCP server. |
| **Rollback** | The AI never locks or drops an account; it only suggests DDL. Lab scenario scripts are in `lab/`. |
| **Do NOT do in production** | Do not save a SYSTEM connection for the AI. Do not run `lab/failed_logins.py` or `lab/make_users.py` on a real database. Always pass `machine=` so your PC name never lands in the audit trail. |
| **Links** | [Post](https://www.dba-ai-lab.com/2026/12/i-let-ai-audit-3000-oracle-accounts-41.html) · [Video](https://youtu.be/t_RyZgx0Wqs) · this folder |
| **Last verified** | First run, December 2026. Fresh-clone re-run: pending. |

## 1. Setup

1. SQLcl MCP server in VS Code, `.vscode/mcp.json`:

   ```json
   { "servers": { "sqlcl": { "type": "stdio", "command": "C:\\tools\\sqlcl\\bin\\sql.exe", "args": ["-mcp"] } } }
   ```

2. A saved SQLcl connection (the AI only sees its name):

   ```
   sql /nolog
   SQL> connect -save lab-freepdb1-system -savepwd system/<password>@localhost:1521/FREEPDB1
   ```

   The lab uses SYSTEM. On a real database save a read-only account.

3. Instructions for the chat (`.github/copilot-instructions.md`): read-only, where the live state is, show SQL, result,
   analysis; never lock or drop an account, only suggest the DDL.

4. Database side:

   ```sql
   audit policy ora_logon_failures;      -- otherwise failed logins are not recorded at all
   create user audit_reader identified by "<a strong password>";
   grant create session, select_catalog_role, audit_viewer to audit_reader;
   ```

   Store its password once: `python -c "import keyring, getpass; keyring.set_password('oracle-user-audit', 'AUDIT_READER', getpass.getpass())"`

## 2. Questions asked (one plain sentence each)

1. Give me an overview of all database accounts and their profiles.
2. Who hasn't logged in for a long time, or never?
3. Whose password is years old, and who's on the wrong profile?
4. Which passwords expire in the next two weeks?
5. Any failed logins nobody noticed?
6. Who has the DBA role that shouldn't?

## 3. The report

Python 3.12 with `pip install -r requirements.txt` (oracledb, keyring).
`tools/make_report.py` runs the same SQL as `AUDIT_READER` and writes `reports/user-audit-*.html`.
`SECTIONS` is a list of (id, severity, title, SQL, AI comment, suggested DDL): add a tuple to add a section.

```powershell
python tools\make_report.py
```

## Lab scenario (optional)

`lab/01-profiles.sql`, `lab/make_users.py` (2,949 accounts, names from five cultures), `lab/04-real-states.sql`,
`lab/failed_logins.py` (real wrong-password logins with fake host names; always pass `machine=` so your PC name never
lands in the audit trail). Oracle 23ai/26ai refuses writes to `SYS.USER$` (ORA-41900), so history dates live in
`AUDIT_LAB.USERS_SNAPSHOT`, a table with the same columns as `DBA_USERS`.

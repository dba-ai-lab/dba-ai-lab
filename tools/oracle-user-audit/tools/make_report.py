"""Oracle user audit -> one HTML report for the security team.
The SQL is the same the AI ran over SQLcl MCP; the comments are the AI's analysis of those results.
Runs as AUDIT_READER (read-only; password from Windows Credential Manager)."""
import datetime as dt
import html
from pathlib import Path

import keyring
import oracledb

ROOT = Path(__file__).resolve().parent.parent
pw = keyring.get_password("oracle-user-audit", "AUDIT_READER")
con = oracledb.connect(user="AUDIT_READER", password=pw, dsn="localhost:1521/FREEPDB1")
cur = con.cursor()


def q(sql):
    cur.execute(sql)
    cols = [d[0].lower() for d in cur.description]
    return cols, cur.fetchall()


def one(sql):
    cur.execute(sql)
    return cur.fetchone()[0]


SNAP = "audit_lab.users_snapshot"
total = one("select count(*) from dba_users where oracle_maintained = 'N'")
k_idle = one(f"select count(*) from {SNAP} where account_status = 'OPEN' and (last_login < sysdate - 90 or last_login is null)")
k_old = one(f"select count(*) from {SNAP} where account_status = 'OPEN' and password_change_date < add_months(sysdate, -24)")
k_exp = one(f"select count(*) from {SNAP} where account_status in ('OPEN','EXPIRED(GRACE)') and expiry_date between sysdate and sysdate + 14")
k_fail = one("select count(*) from unified_audit_trail where action_name = 'LOGON' and return_code <> 0")
k_dba = one("select count(*) from dba_role_privs r join dba_users u on u.username = r.grantee "
            "where r.granted_role = 'DBA' and u.oracle_maintained = 'N'")

WRONG = """
select problem, username, profile, account_status from (
  select username, profile, account_status,
         case
           when substr(username, 1, 4) = 'SVC_' and profile <> 'APP_SERVICE' then 'service account on a user profile'
           when substr(username, 1, 4) = 'ADM_' and profile <> 'PRIV_ADMIN' then 'admin not on PRIV_ADMIN'
           when substr(username, 1, 4) = 'EXT_' and profile <> 'CONTRACTOR' then 'contractor not on CONTRACTOR'
           when substr(username, 1, 4) = 'APP_' and profile <> 'APP_SERVICE' then 'app schema not on APP_SERVICE'
           when not regexp_like(username, '^(SVC|ADM|EXT|APP)_')
                and profile in ('APP_SERVICE', 'LEGACY_NOEXPIRE', 'DEFAULT') then 'person on a never-expire profile'
         end problem
  from dba_users where oracle_maintained = 'N')
where problem is not null order by problem, username"""

SECTIONS = [
    ("expire", "CRIT", "Service accounts whose password expires in the next 14 days",
     f"""select username, profile, to_char(expiry_date, 'YYYY-MM-DD') expires, round(expiry_date - sysdate, 1) days_left,
                to_char(last_login, 'YYYY-MM-DD HH24:MI') last_login
         from {SNAP} where account_status in ('OPEN','EXPIRED(GRACE)') and expiry_date between sysdate - 7 and sysdate + 14
           and (substr(username, 1, 4) in ('SVC_', 'APP_'))
         order by expiry_date""",
     "These accounts are used by applications and logged in during the last hours. When the password expires the "
     "application stops. They sit on END_USER (90 days) or DEFAULT. Agree a new password with each app team and "
     "move them to APP_SERVICE.", "alter user SVC_FLEET_RW profile APP_SERVICE;"),
    ("failed", "CRIT", "Failed logins (unified audit trail, ORA_LOGON_FAILURES)",
     """select a.dbusername, count(*) failed, max(a.return_code) last_error, min(a.userhost) from_host,
               nvl(u.profile, '(no such user)') profile, nvl(u.account_status, '-') status
        from unified_audit_trail a left join dba_users u on u.username = a.dbusername
        where a.action_name = 'LOGON' and a.return_code <> 0
        group by a.dbusername, u.profile, u.account_status order by failed desc""",
     "Accounts on profiles with unlimited failed logins never lock, so nobody notices a password guesser: SVC_BACKUP 41 "
     "tries, SVC_PARTNER 26. ADMIN and ORACLE do not exist and come from the same unknown host: someone is guessing names. "
     "END_USER and CONTRACTOR accounts locked as designed (ORA-28000).", "-- find host unknown-7f3a with the network team"),
    ("dba", "CRIT", "DBA role outside the admin group, or on idle admins",
     f"""select r.grantee, u.profile, u.account_status, to_char(s.last_login, 'YYYY-MM-DD') last_login
         from dba_role_privs r join dba_users u on u.username = r.grantee
         left join {SNAP} s on s.username = r.grantee
         where r.granted_role = 'DBA' and u.oracle_maintained = 'N'
           and (substr(r.grantee, 1, 4) <> 'ADM_' or s.last_login < sysdate - 90 or u.profile <> 'PRIV_ADMIN')
         order by s.last_login nulls first""",
     "SUPPORT is a shared generic account with DBA, last login 2022. Two normal users have DBA. Three admins have not "
     "logged in for months and are still OPEN. Every admin listed is on DEFAULT instead of PRIV_ADMIN.",
     "alter user SUPPORT account lock;\nrevoke dba from SUPPORT;"),
    ("idle", "WARN", "Open accounts with no login for 90+ days, or never",
     f"""select username, profile, to_char(created, 'YYYY-MM-DD') created, to_char(last_login, 'YYYY-MM-DD') last_login,
                round(sysdate - cast(last_login as date)) days_idle
         from {SNAP} where account_status = 'OPEN' and (last_login < sysdate - 90 or last_login is null)
         order by last_login nulls first""",
     "Leavers and retired apps that nobody locked. Check with HR (people) and the app owners (SVC_/APP_) first, "
     "then lock. LAST_LOGIN is not set for SYSDBA-style logins.", "alter user TEST02 account lock;"),
    ("wrong", "WARN", "Accounts on the wrong profile", WRONG,
     "Naming rule check. People on never-expire profiles keep the same password forever. Note: the 'person' group also "
     "contains lab schemas (AUDIT_LAB, AWRDEMO, HOTELAPP...) that are not people; review by hand.",
     "alter user ADM_DSANCHEZ profile PRIV_ADMIN;"),
    ("old", "WARN", "Open accounts with a password older than 2 years",
     f"""select username, profile, to_char(password_change_date, 'YYYY-MM-DD') pw_changed,
                round((sysdate - password_change_date) / 365, 1) years
         from {SNAP} where account_status = 'OPEN' and password_change_date < add_months(sysdate, -24)
         order by password_change_date""",
     "Mostly app schemas and service accounts on APP_SERVICE, up to 9.8 years old. Normal for app accounts, but plan "
     "a rotation: everyone who ever saw a config file still knows these.", "-- rotate with the app team, one system at a time"),
    ("locked", "INFO", "Locked and expired accounts (live DBA_USERS)",
     """select account_status, profile, count(*) accounts from dba_users where oracle_maintained = 'N'
          and account_status <> 'OPEN' group by account_status, profile order by accounts desc""",
     "Expired and locked accounts are not a risk by themselves. Old ones can be dropped after the retention period.", ""),
    ("profiles", "INFO", "Profile password limits (live DBA_PROFILES)",
     """select profile,
               max(decode(resource_name, 'PASSWORD_LIFE_TIME', limit)) life_time,
               max(decode(resource_name, 'PASSWORD_GRACE_TIME', limit)) grace,
               max(decode(resource_name, 'FAILED_LOGIN_ATTEMPTS', limit)) failed_logins,
               max(decode(resource_name, 'INACTIVE_ACCOUNT_TIME', limit)) inactive,
               max(decode(resource_name, 'PASSWORD_VERIFY_FUNCTION', limit)) verify_function,
               (select count(*) from dba_users u where u.profile = p.profile and u.oracle_maintained = 'N') accounts
        from dba_profiles p where resource_type = 'PASSWORD'
          and profile in (select profile from dba_users where oracle_maintained = 'N')
        group by profile order by profile""",
     "APP_SERVICE, LEGACY_NOEXPIRE and DEFAULT allow unlimited failed logins. DEFAULT has no verify function.", ""),
]

C = {"CRIT": "#F0444E", "WARN": "#F2B33D", "INFO": "#20D6C7"}


def badge(s):
    return f'<span class="b" style="background:{C[s]}">{s}</span>'


def table(cols, rows, limit=25):
    h = "".join(f"<th>{html.escape(c)}</th>" for c in cols)
    b = "".join("<tr>" + "".join(f"<td>{html.escape('' if v is None else str(v))}</td>" for v in r) + "</tr>"
                for r in rows[:limit])
    more = f'<p class="more">+ {len(rows) - limit} more rows in the CSV export</p>' if len(rows) > limit else ""
    return f"<table><tr>{h}</tr>{b}</table>{more}"


now = dt.datetime.now()
body, toc = [], []
for sid, sev, title, sql, comment, ddl in SECTIONS:
    cols, rows = q(sql)
    n = len(rows) if sid not in ("locked", "profiles") else sum(r[-1] for r in rows) if sid == "locked" else len(rows)
    toc.append(f'<tr><td>{badge(sev)}</td><td><a href="#{sid}">{html.escape(title)}</a></td><td class="n">{n}</td></tr>')
    ddl_html = f'<pre>{html.escape(ddl)}</pre>' if ddl else ""
    body.append(f'<section id="{sid}"><h2>{badge(sev)} {html.escape(title)} <span class="cnt">{n}</span></h2>'
                f'<div class="ai"><b>AI analysis</b><p>{html.escape(comment)}</p>'
                f'{"<b>Suggested (the DBA runs it)</b>" + ddl_html if ddl else ""}</div>{table(cols, rows)}</section>')

page = f"""<!doctype html><html><head><meta charset="utf-8"><title>Oracle user audit FREEPDB1</title><style>
body{{background:#0B1220;color:#F4F6F8;font-family:Segoe UI,Arial,sans-serif;margin:0;padding:28px 40px}}
h1{{font-size:28px;margin:0}} .sub{{color:#8A97AB;font-size:13px;margin:4px 0 20px}}
.kpis{{display:flex;gap:14px;margin:10px 0 24px}} .k{{background:#111B2E;border:1px solid #1E2A40;border-radius:10px;padding:12px 18px;flex:1}}
.k .v{{font-size:30px;font-weight:700}} .k .l{{color:#8A97AB;font-size:13px}}
h2{{font-size:19px;margin:30px 0 10px}} .cnt{{color:#8A97AB;font-weight:400;font-size:15px}}
.b{{color:#0B1220;font-weight:700;font-size:12px;padding:2px 8px;border-radius:4px;vertical-align:middle}}
.ai{{background:#0F2A2E;border-left:4px solid #20D6C7;padding:10px 16px;border-radius:6px;margin:8px 0 12px;font-size:14px}}
.ai p{{margin:4px 0 8px;line-height:1.45}} pre{{background:#0B1220;color:#20D6C7;padding:8px 12px;border-radius:6px;margin:4px 0;font-size:13px}}
table{{border-collapse:collapse;width:100%;font-size:12.5px}} th{{text-align:left;color:#8A97AB;border-bottom:1px solid #1E2A40;padding:5px 7px}}
td{{border-bottom:1px solid #16213A;padding:4px 7px;font-family:Consolas,monospace}} .toc td{{font-family:Segoe UI;font-size:14px}}
.toc a{{color:#F4F6F8;text-decoration:none}} .n{{text-align:right;color:#8A97AB}} .more{{color:#8A97AB;font-size:12px}}
.foot{{color:#8A97AB;font-size:12px;margin-top:30px}}
</style></head><body>
<h1>Oracle user audit &middot; FREEPDB1</h1>
<div class="sub">{now:%A %d %B %Y, %H:%M} &middot; {total:,} accounts (not Oracle-maintained) &middot; for the security team</div>
<div class="kpis">
<div class="k"><div class="v" style="color:#F0444E">{k_exp}</div><div class="l">passwords expire in 14 days</div></div>
<div class="k"><div class="v" style="color:#F0444E">{k_fail}</div><div class="l">failed logins in the audit trail</div></div>
<div class="k"><div class="v" style="color:#F2B33D">{k_idle}</div><div class="l">open accounts idle 90+ days</div></div>
<div class="k"><div class="v" style="color:#F2B33D">{k_old}</div><div class="l">open, password older than 2 years</div></div>
<div class="k"><div class="v">{k_dba}</div><div class="l">accounts with the DBA role</div></div>
</div>
<table class="toc">{''.join(toc)}</table>
{''.join(body)}
<div class="foot">Live data: DBA_USERS, DBA_PROFILES, DBA_ROLE_PRIVS, UNIFIED_AUDIT_TRAIL. History dates (created, last login,
password change, expiry) come from AUDIT_LAB.USERS_SNAPSHOT, a lab snapshot with the same columns as DBA_USERS.
AI analysis written from these results; check the rows before you act. Read-only account AUDIT_READER.</div>
</body></html>"""
(ROOT / "reports").mkdir(exist_ok=True)
out = ROOT / "reports" / f"user-audit-{now:%Y%m%d-%H%M}.html"
out.write_text(page, encoding="utf-8")
(ROOT / "reports" / "user-audit.html").write_text(page, encoding="utf-8")
print(f"accounts checked:            {total:,}")
print(f"passwords expire in 14 days: {k_exp}")
print(f"failed logins (audit trail): {k_fail}")
print(f"open accounts idle 90+ days: {k_idle}")
print(f"open, password > 2 years:    {k_old}")
print(f"report written: {out.relative_to(ROOT)}")

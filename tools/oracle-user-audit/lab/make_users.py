"""Builds the user population of a 'ten-year-old' company database (about 3,000 accounts).
Writes lab/02-users.sql (CREATE USER + grants) and lab/03-age.sql (writes history dates into SYS.USER$).

03-age.sql is a LAB-ONLY trick: the lab database is one day old, so creation, password-change, lock and
last-login dates are written straight into the dictionary to look like years of history.
Never do this on a real database.
Names come from five cultures, spread evenly (Turkish, American, French, Spanish, Chinese).
"""
import datetime as dt
import random
from pathlib import Path

R = random.Random(2026)
TODAY = dt.datetime(2026, 12, 1, 6, 0)
HERE = Path(__file__).resolve().parent

NAMES = {
    "tr": (["Ahmet", "Elif", "Mehmet", "Zeynep", "Burak", "Selin", "Emre", "Ayse", "Can", "Deniz", "Kerem", "Ece"],
           ["Yilmaz", "Kaya", "Demir", "Sahin", "Celik", "Arslan", "Dogan", "Kilic", "Aydin", "Ozturk", "Koc", "Polat"]),
    "us": (["James", "Emily", "Michael", "Sarah", "David", "Jessica", "Ryan", "Ashley", "Kevin", "Megan", "Brian", "Laura"],
           ["Smith", "Johnson", "Brown", "Miller", "Davis", "Wilson", "Moore", "Taylor", "Anderson", "Clark", "Lewis", "Walker"]),
    "fr": (["Julien", "Camille", "Thomas", "Chloe", "Nicolas", "Manon", "Antoine", "Lea", "Mathieu", "Claire", "Hugo", "Ines"],
           ["Martin", "Bernard", "Dubois", "Durand", "Lefebvre", "Moreau", "Laurent", "Simon", "Michel", "Garnier", "Roux", "Fontaine"]),
    "es": (["Carlos", "Lucia", "Javier", "Maria", "Pablo", "Sofia", "Diego", "Elena", "Alvaro", "Carmen", "Sergio", "Paula"],
           ["Garcia", "Fernandez", "Lopez", "Martinez", "Sanchez", "Perez", "Gomez", "Ruiz", "Diaz", "Moreno", "Navarro", "Romero"]),
    "cn": (["Wei", "Li", "Jun", "Mei", "Hao", "Xin", "Lei", "Yan", "Bo", "Ling", "Tao", "Hui"],
           ["Wang", "Zhang", "Liu", "Chen", "Yang", "Huang", "Zhao", "Wu", "Zhou", "Xu", "Sun", "Ma"]),
}
CULTURES = list(NAMES)
SYSTEMS = ["PAYROLL", "BILLING", "CRM", "HR", "SHOP", "LOGISTICS", "INVOICE", "LOYALTY", "FLEET", "TICKETS",
           "WAREHOUSE", "PAYMENT_API", "REPORTS", "ETL", "BACKUP", "MONITOR", "SEARCH", "MOBILE", "PARTNER", "AUDIT"]
used = set()


def uname(prefix=""):
    i = len(used)
    c = CULTURES[i % 5]
    first, last = R.choice(NAMES[c][0]), R.choice(NAMES[c][1])
    base = (prefix + first[0] + last).upper()[:26]
    u, k = base, 1
    while u in used:
        k += 1
        u = f"{base}{k}"
    used.add(u)
    return u


def days_ago(a, b):
    return TODAY - dt.timedelta(days=R.uniform(a, b))


users = []   # dict(name, profile, kind, created, ptime, last, status, ltime, exptime, roles)


def add(name, profile, kind, created, ptime, last, status=0, ltime=None, roles=("CONNECT",)):
    users.append(dict(name=name, profile=profile, kind=kind, created=created, ptime=ptime, last=last,
                      status=status, ltime=ltime, roles=list(roles)))


# ---------------------------------------------------------------- personal accounts on END_USER (90 days)
for i in range(2280):
    created = days_ago(40, 3600)
    r = R.random()
    last = days_ago(0, 25)
    ptime = days_ago(5, 80)
    status, ltime = 0, None
    if r < 0.035:                     # password expires within 14 days
        ptime = TODAY - dt.timedelta(days=R.uniform(77, 89.5))
    elif r < 0.05:                    # in grace period
        ptime = TODAY - dt.timedelta(days=R.uniform(91, 96)); status = 2
    elif r < 0.07:                    # expired, user never came back
        ptime = days_ago(100, 700); status = 1; last = days_ago(100, 700)
    elif r < 0.10:                    # locked by an admin long ago (leaver)
        status, ltime = 8, days_ago(200, 2400); last = ltime - dt.timedelta(days=R.uniform(1, 30)); ptime = last - dt.timedelta(days=20)
    elif r < 0.155:                   # still OPEN, no login for 6 months to 4 years (leavers nobody locked)
        last = days_ago(180, 1500); ptime = last - dt.timedelta(days=R.uniform(0, 60)); status = 1 if R.random() < 0.6 else 0
    elif r < 0.175:                   # created, never logged in
        last = None; created = days_ago(120, 2000); ptime = created
        status = 1
    created = min(created, ptime, last or TODAY)
    add(uname(), "END_USER", "person", created, ptime, last, status, ltime)

# personal accounts on the WRONG profile: never expire, passwords from years ago
for i in range(64):
    created = days_ago(1800, 3600)
    ptime = created + dt.timedelta(days=R.uniform(0, 300))
    add(uname(), R.choice(["APP_SERVICE", "LEGACY_NOEXPIRE", "DEFAULT"]) if i % 4 else "LEGACY_NOEXPIRE",
        "person", created, ptime, days_ago(0, 20))

# ---------------------------------------------------------------- service accounts
for i in range(250):
    sysn = SYSTEMS[i % len(SYSTEMS)]
    name = f"SVC_{sysn}" if i < len(SYSTEMS) else f"SVC_{sysn}_{i // len(SYSTEMS):02d}"
    used.add(name)
    created = days_ago(400, 3650)
    ptime = created + dt.timedelta(days=R.uniform(0, 200)) if R.random() < 0.7 else days_ago(30, 700)
    last = days_ago(0, 1) if R.random() < 0.85 else days_ago(200, 1400)
    add(name, "APP_SERVICE", "service", created, min(ptime, TODAY), last)
# service accounts on END_USER (90 days): will expire and break the application
for i, sysn in enumerate(["PAYMENT_API", "PAYROLL", "INVOICE", "FLEET", "TICKETS", "PARTNER", "MOBILE", "ETL",
                          "SEARCH", "LOYALTY", "SHOP", "CRM", "WAREHOUSE", "HR"]):
    name = f"SVC_{sysn}_RW"; used.add(name)
    ptime = TODAY - dt.timedelta(days=[86, 87, 88, 89.3, 84, 81, 79, 95, 93, 60, 40, 30, 20, 10][i])
    status = 2 if (TODAY - ptime).days > 90 else 0
    add(name, "END_USER", "service", days_ago(700, 2000), ptime, days_ago(0, 0.2), status)

# ---------------------------------------------------------------- application schemas
for i in range(118):
    sysn = SYSTEMS[i % len(SYSTEMS)]
    name = f"APP_{sysn}" if i < len(SYSTEMS) else f"APP_{sysn}_{i // len(SYSTEMS)}"
    used.add(name)
    created = days_ago(600, 3650)
    prof = "APP_SERVICE" if i % 13 else "DEFAULT"          # a few schemas on DEFAULT (180 days)
    ptime = created + dt.timedelta(days=R.uniform(0, 100)) if prof == "APP_SERVICE" else TODAY - dt.timedelta(days=R.uniform(150, 178))
    add(name, prof, "schema", created, ptime, days_ago(0, 3) if R.random() < 0.8 else None,
        roles=("CONNECT", "RESOURCE"))

# ---------------------------------------------------------------- admins
for i in range(58):
    created = days_ago(300, 3000)
    ptime = days_ago(5, 55)
    last = days_ago(0, 10)
    prof = "PRIV_ADMIN" if i % 7 else "DEFAULT"            # some admins on DEFAULT
    if i in (3, 17, 40):                                   # admins gone for months, still OPEN with DBA role
        last = days_ago(250, 900); ptime = last - dt.timedelta(days=10); prof = "DEFAULT"
    add(uname("ADM_"), prof, "admin", created, ptime, last, roles=("CONNECT", "DBA"))

# ---------------------------------------------------------------- contractors
for i in range(150):
    created = days_ago(20, 1200)
    ptime = days_ago(2, 28)
    last = days_ago(0, 20)
    prof = "CONTRACTOR" if i % 9 else "END_USER"
    status, ltime = 0, None
    if R.random() < 0.18:                                  # contract ended, account forgotten
        last = days_ago(90, 900); ptime = last - dt.timedelta(days=5); status = 1
    add(uname("EXT_"), prof, "contractor", min(created, ptime), ptime, last, status, ltime)

# ---------------------------------------------------------------- generic / test accounts
for name in ["TEST", "TEST01", "TEST02", "DEMO", "TEMP_LOAD", "TMP_MIGRATION", "OLD_SCOTT", "TRAINING01", "TRAINING02",
             "QA_USER", "UAT_LOAD", "SUPPORT", "VENDOR_X", "BI_TEST", "PERF_TEST"]:
    used.add(name)
    created = days_ago(900, 3600)
    add(name, R.choice(["DEFAULT", "LEGACY_NOEXPIRE"]), "generic", created, created + dt.timedelta(days=2),
        None if R.random() < 0.5 else days_ago(400, 2500), roles=("CONNECT", "RESOURCE") if name != "SUPPORT" else ("CONNECT", "DBA"))

# two people with DBA role who are not admins
for u in R.sample([x for x in users if x["kind"] == "person" and x["profile"] == "END_USER" and x["status"] == 0], 2):
    u["roles"].append("DBA")

# ---------------------------------------------------------------- write SQL
pw = "Lab#Pw_" + "2026x"
ddl = ["-- generated by make_users.py", "alter session set container = FREEPDB1;", "set echo off feedback off"]
for u in users:
    ddl.append(f'create user {u["name"]} identified by "{pw}" profile {u["profile"]};')
    ddl.append(f'grant {", ".join(u["roles"])} to {u["name"]};')
ddl.append("exit")
(HERE / "02-users.sql").write_text("\n".join(ddl), encoding="utf-8")


def d(x):
    return "null" if x is None else f"timestamp '{x:%Y-%m-%d %H:%M:%S}'"


LIFE = {"END_USER": (90, 7), "CONTRACTOR": (30, 3), "PRIV_ADMIN": (60, 5), "DEFAULT": (180, 7), "REPORTING": (180, 7)}
STATUS = {0: "OPEN", 1: "EXPIRED", 2: "EXPIRED(GRACE)", 8: "LOCKED"}
snap = ["-- LAB ONLY: history snapshot with the same columns as DBA_USERS (dates of a ten-year-old database)",
        "alter session set container = FREEPDB1;", "set echo off feedback off",
        "create user audit_lab no authentication;",
        "grant unlimited tablespace to audit_lab;",
        "create table audit_lab.users_snapshot (username varchar2(128) primary key, account_status varchar2(32),",
        "  lock_date date, expiry_date date, profile varchar2(128), created date, last_login timestamp,",
        "  password_change_date date, authentication_type varchar2(8), snapshot_time date);"]
real = ["-- real states that Oracle lets us set: locked and expired accounts",
        "alter session set container = FREEPDB1;", "set echo off feedback off"]
for u in users:
    life = LIFE.get(u["profile"])
    if u["status"] in (1, 2) and life:
        exp = u["ptime"] + dt.timedelta(days=life[0] + (life[1] if u["status"] == 2 else 0))
    elif life:
        exp = u["ptime"] + dt.timedelta(days=life[0])
    else:
        exp = None
    snap.append(f"insert into audit_lab.users_snapshot values ('{u['name']}', '{STATUS[u['status']]}', {d(u['ltime'])}, "
                f"{d(exp)}, '{u['profile']}', {d(u['created'])}, {d(u['last'])}, {d(u['ptime'])}, 'PASSWORD', {d(TODAY)});")
    if u["status"] == 8:
        real.append(f"alter user {u['name']} account lock;")
    elif u["status"] == 1:
        real.append(f"alter user {u['name']} password expire;")
snap += ["commit;", "exit"]
real += ["exit"]
(HERE / "03-history-snapshot.sql").write_text(chr(10).join(snap), encoding="utf-8")
(HERE / "04-real-states.sql").write_text(chr(10).join(real), encoding="utf-8")

from collections import Counter
print(len(users), "users", Counter(u["kind"] for u in users), Counter(u["profile"] for u in users), Counter(u["status"] for u in users))

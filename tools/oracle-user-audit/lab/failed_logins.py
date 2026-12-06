"""Real failed logins (wrong password) against FREEPDB1, so the audit trail and account states are real.
Machine names are fake on purpose (no real host names in the audit trail)."""
import random, time, threading, oracledb
from concurrent.futures import ThreadPoolExecutor
R = random.Random(7)
DSN = "localhost:1521/FREEPDB1"
users = [l.split("'")[1] for l in open("lab/03-history-snapshot.sql", encoding="utf-8") if l.startswith("insert")]
import re
snap = {l.split("'")[1]: re.search(r"'(END_USER|APP_SERVICE|CONTRACTOR|PRIV_ADMIN|DEFAULT|LEGACY_NOEXPIRE)'", l).group(1)
        for l in open("lab/03-history-snapshot.sql", encoding="utf-8") if l.startswith("insert")}
plan = {"SVC_BACKUP": (41, "batch-node-11"), "SVC_PARTNER": (26, "dmz-proxy-02"), "SVC_REPORTS_03": (12, "bi-server-01"),
        "APP_ETL": (18, "etl-runner-04"), "ADMIN": (15, "unknown-7f3a"), "ORACLE": (9, "unknown-7f3a"), "TEST": (7, "laptop-qa-19")}
legacy = [u for u, p in snap.items() if p == "LEGACY_NOEXPIRE" and not u.startswith(("TEST", "DEMO"))]
plan[legacy[0]] = (23, "vpn-pool-31")
ends = [u for u, p in snap.items() if p == "END_USER"]
for u in R.sample(ends, 14): plan[u] = (R.randint(1, 3), "office-pc-" + str(R.randint(10, 99)))
for u in R.sample(ends, 5): plan[u] = (6, "office-pc-" + str(R.randint(10, 99)))
adm = [u for u, p in snap.items() if p == "PRIV_ADMIN"]; plan[adm[2]] = (3, "jump-host-01")
ext = [u for u, p in snap.items() if p == "CONTRACTOR"]
for u in ext[5:7]: plan[u] = (4, "vendor-vpn-08")
lock = threading.Lock(); done = [0]
def attack(item):
    u, (n, host) = item
    for i in range(n):
        try:
            oracledb.connect(user=u, password="wrong-" + str(i), dsn=DSN, machine=host, program="jdbc-thin-client").close()
        except Exception as e:
            pass
    with lock:
        done[0] += 1; print(f"{done[0]:>3}/{len(plan)} {u:<24} {n:>3} attempts from {host}", flush=True)
t0 = time.time()
with ThreadPoolExecutor(16) as ex: list(ex.map(attack, plan.items()))
print(f"done in {time.time()-t0:.0f}s, {sum(n for n, _ in plan.values())} failed logins")

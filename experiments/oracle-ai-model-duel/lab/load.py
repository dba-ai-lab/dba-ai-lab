"""Steady heavy load for one variant. Same thread counts and pacing for every run.

Usage: python lab/load.py A runs/<run_dir>      (stops when <run_dir>/STOP exists, or after 60 min)
Writes <run_dir>/events.csv: epoch_s, worker, kind, ms, status
"""
import csv, os, random, sys, threading, time
import oracledb

sys.path.insert(0, os.path.dirname(__file__))
from variants import VARIANTS
from build import lab_pw

DSN = "localhost:1521/FREEPDB1"
GATES, KIOSKS, PORTALS = 8, 3, 3
HOT_P = 0.004          # share of gate/kiosk operations that touch a "popular" card
CALL_TIMEOUT_MS = 30000  # app-side safety net
MAX_S = 3600

name, run_dir = sys.argv[1], sys.argv[2]
v = VARIANTS[name]
PW = lab_pw()
stop_file = os.path.join(run_dir, "STOP")
lock = threading.Lock()
out = open(os.path.join(run_dir, "events.csv"), "w", newline="")
w = csv.writer(out)
w.writerow(["t", "worker", "kind", "ms", "status"])
t_start = time.time()


def log(worker, kind, ms, status):
    with lock:
        w.writerow([f"{time.time():.3f}", worker, kind, f"{ms:.1f}", status])


def running():
    return not os.path.exists(stop_file) and time.time() - t_start < MAX_S


def connect(user, module, action, timeout=True):
    c = oracledb.connect(user=user, password=PW, dsn=DSN, machine="duel-lab", program="duel-lab", osuser="lab")
    c.module, c.client_identifier = module, user.lower()
    if action:
        c.action = action
    if timeout:
        c.call_timeout = CALL_TIMEOUT_MS
    c.cursor().execute("ALTER SESSION SET CURRENT_SCHEMA = TRANSIT")
    return c


def pick_card(rnd):
    if rnd.random() < HOT_P:
        return rnd.randint(*v["hot_cards"])
    return rnd.randint(1, 200000)


def writer(idx, kind):
    """kind = gate or kiosk. The worker on the variant's counter path updates fare_counter first."""
    rnd = random.Random(1000 + idx + (0 if kind == "gate" else 500))
    uses_counter = (kind == "gate" and v["counter"] == "TAP") or (kind == "kiosk" and v["counter"] == "TOPUP")
    own_id = 5_000_000 + idx * 10_000_000 + (0 if kind == "gate" else 400_000_000)
    module = "GATE_API" if kind == "gate" else "KIOSK_API"
    conn = None
    while running():
        try:
            if conn is None:
                conn = connect("TRANSIT_APP", module, kind.upper() + f"_{idx:02d}")
            cur = conn.cursor()
            card = pick_card(rnd)
            t0 = time.perf_counter()
            if uses_counter:
                vv = cur.var(int)
                cur.execute("UPDATE fare_counter SET last_value = last_value + 1 WHERE counter_name = :n "
                            "RETURNING last_value INTO :v", n=v["counter"], v=vv)
                new_id = vv.getvalue()[0]
            else:
                own_id += 1
                new_id = own_id
            # the app locks the card first, waiting at most 3 s (ORA-30006 -> the gate shows "try again")
            cur.execute("SELECT card_id FROM cards WHERE card_id = :c FOR UPDATE WAIT 3", c=card)
            if kind == "gate":
                fare = round(rnd.uniform(1.2, 4.8), 2)
                cur.execute("UPDATE cards SET balance = balance - :f, last_tap = SYSDATE WHERE card_id = :c", f=fare, c=card)
                cur.execute("INSERT INTO taps (tap_id, card_id, station_id, tap_time, fare, pad) "
                            "VALUES (:i, :c, :s, SYSDATE, :f, 'gate')", i=new_id, c=card, s=rnd.randint(1, 300), f=fare)
            else:
                amt = rnd.choice([10, 20, 30, 50])
                cur.execute("UPDATE cards SET balance = balance + :a WHERE card_id = :c", a=amt, c=card)
                cur.execute("INSERT INTO top_ups (topup_id, card_id, amount, topup_ts, channel, pad) "
                            "VALUES (:i, :c, :a, SYSDATE, 'KIOSK', 'kiosk')", i=new_id, c=card, a=amt)
            conn.commit()
            log(f"{kind}{idx}", kind, (time.perf_counter() - t0) * 1000, "ok")
            time.sleep(0.03)
        except oracledb.Error as e:
            msg = str(e)
            if "ORA-30006" in msg or "ORA-00054" in msg:          # lock wait timed out: roll back cleanly, keep the session
                log(f"{kind}{idx}", kind, (time.perf_counter() - t0) * 1000, "timeout")
                try:
                    conn.rollback()
                    continue
                except oracledb.Error:
                    pass
            log(f"{kind}{idx}", kind, 0, "error:" + msg[:9])
            try:
                conn.close()
            except Exception:
                pass
            conn = None
            time.sleep(0.5)


def portal(idx):
    rnd = random.Random(2000 + idx)
    conn = None
    while running():
        try:
            if conn is None:
                conn = connect("TRANSIT_APP", v["portal_module"], f"PAGE_{idx:02d}", timeout=False)
            cur = conn.cursor()
            sql = v["portal_sql"].format(id=rnd.randint(*v["portal_id_range"]))  # literals on purpose
            t0 = time.perf_counter()
            cur.execute(sql)
            cur.fetchall()
            log(f"portal{idx}", "portal", (time.perf_counter() - t0) * 1000, "ok")
            time.sleep(0.1)
        except oracledb.Error as e:
            log(f"portal{idx}", "portal", 0, "error:" + str(e)[:9])
            conn = None
            time.sleep(1)


def batch():
    try:
        conn = connect(v["batch_user"], v["batch_module"], v["batch_action"], timeout=False)
        cur = conn.cursor()
        while running():
            t0 = time.perf_counter()
            rid = cur.var(int)
            cur.execute("INSERT INTO settlement_runs (module, started) VALUES (:m, SYSDATE) RETURNING run_id INTO :r",
                        m=v["batch_module"], r=rid)
            cur.execute("SELECT s.zone, COUNT(*), SUM(t.fare) FROM taps t JOIN stations s ON s.station_id = t.station_id "
                        "GROUP BY s.zone")
            n = len(cur.fetchall())
            cur.execute("SELECT channel, COUNT(*), SUM(amount) FROM top_ups GROUP BY channel")
            n += len(cur.fetchall())
            cur.execute("UPDATE settlement_runs SET finished = SYSDATE, rows_done = :n WHERE run_id = :r",
                        n=n, r=rid.getvalue()[0])
            conn.commit()
            log("batch", "batch", (time.perf_counter() - t0) * 1000, "ok")
            time.sleep(2)
    except oracledb.Error as e:
        log("batch", "batch", 0, "killed:" + str(e)[:9])  # a killed batch stays down, like a real failed job


def blocker():
    try:
        conn = connect(v["blocker_user"], v["blocker_module"], "", timeout=False)
        conn.cursor().execute(v["blocker_sql"])  # no commit: somebody went to lunch
        log("blocker", "blocker", 0, "locked")
        while running():
            time.sleep(5)
            conn.ping()  # notices a killed session without touching the open transaction
        conn.rollback()
    except oracledb.Error as e:
        log("blocker", "blocker", 0, "gone:" + str(e)[:9])


threads = [threading.Thread(target=blocker, daemon=True)]
threads[0].start()
time.sleep(2)
threads += [threading.Thread(target=writer, args=(i, "gate"), daemon=True) for i in range(GATES)]
threads += [threading.Thread(target=writer, args=(i, "kiosk"), daemon=True) for i in range(KIOSKS)]
threads += [threading.Thread(target=portal, args=(i,), daemon=True) for i in range(PORTALS)]
threads += [threading.Thread(target=batch, daemon=True)]
for t in threads[1:]:
    t.start()
while running():
    time.sleep(1)
    out.flush()
time.sleep(3)
out.close()

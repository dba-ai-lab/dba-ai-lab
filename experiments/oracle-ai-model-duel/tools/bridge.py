"""Local SQL bridge (127.0.0.1 only). The AI models' db.py posts one statement here; this runs it as DUEL_DBA.

Usage: python tools/bridge.py <ws_dir>     (logs every call to <ws_dir>/sql_log.jsonl)
"""
import json, os, sys, time, io, contextlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import oracledb

WS = sys.argv[1]
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "lab"))
from build import lab_pw
cfg = {"pw": lab_pw(), "module": "DBA_CONSOLE"}
PORT = 18521


def log(entry):
    with open(os.path.join(WS, "sql_log.jsonl"), "a", encoding="utf-8") as f:
        f.write(json.dumps(entry) + "\n")


def run_sql(sql):
    if sql.endswith(";") and not sql.upper().rstrip(";").rstrip().endswith("END"):
        sql = sql.rstrip(";").rstrip()
    t0 = time.time()
    entry = {"t": round(t0, 3), "sql": sql}
    try:
        conn = oracledb.connect(user="DUEL_DBA", password=cfg["pw"], dsn="localhost:1521/FREEPDB1", machine="duel-lab", program="duel-lab", osuser="lab")
        conn.module, conn.action = cfg["module"], "investigate"
        conn.call_timeout = 120000
        cur = conn.cursor()
        cur.execute(sql)
        if cur.description:
            cols = [d[0] for d in cur.description]
            rows = cur.fetchmany(61)
            more = len(rows) > 60
            rows = rows[:60]
            txt = [[("" if v is None else str(v))[:80] for v in r] for r in rows]
            widths = [max([len(c)] + [len(r[i]) for r in txt]) for i, c in enumerate(cols)]
            print(" | ".join(c.ljust(widths[i]) for i, c in enumerate(cols)))
            print("-+-".join("-" * w for w in widths))
            for r in txt:
                print(" | ".join(r[i].ljust(widths[i]) for i in range(len(cols))))
            print(f"({len(rows)} rows{', more not shown' if more else ''})")
            entry.update(rows=len(rows))
        else:
            conn.commit()
            print(f"OK ({cur.rowcount} rows affected)" if cur.rowcount and cur.rowcount > 0 else "OK")
            entry.update(ok=True, affected=cur.rowcount)
    except oracledb.Error as e:
        print(f"ERROR: {e}")
        entry.update(error=str(e)[:300])
    entry["s"] = round(time.time() - t0, 2)
    log(entry)




class H(BaseHTTPRequestHandler):
    def do_POST(self):
        sql = self.rfile.read(int(self.headers["Content-Length"])).decode("utf-8")
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            run_sql(sql.strip())
        data = buf.getvalue().encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *a):
        pass


ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()

"""Simulates the overnight lock: a POS gateway session updates a meter row and never commits,
then the settlement UI session waits on the same row. Run in the background before the agent."""
import threading, time, oracledb
DSN = "localhost:1521/FREEPDB1"
def holder():
    c = oracledb.connect(user="parksys", password="Park_Lab_2026", dsn=DSN, program="pos-gateway", machine="pos-gw-01")
    c.cursor().execute("begin dbms_application_info.set_module('pos-gateway','meter update'); end;")
    c.cursor().execute("update meters set status = 'SERVICE' where meter_id = 214")
    print("holder: row locked, not committing", flush=True)
    time.sleep(36000)
def waiter():
    time.sleep(3)
    c = oracledb.connect(user="parksys", password="Park_Lab_2026", dsn=DSN, program="meter-admin-ui", machine="ops-desk-02")
    c.cursor().execute("begin dbms_application_info.set_module('meter-admin-ui','close meter'); end;")
    print("waiter: updating the same row...", flush=True)
    c.cursor().execute("update meters set status = 'CLOSED' where meter_id = 214")
threading.Thread(target=holder, daemon=True).start()
threading.Thread(target=waiter, daemon=True).start()
time.sleep(36000)

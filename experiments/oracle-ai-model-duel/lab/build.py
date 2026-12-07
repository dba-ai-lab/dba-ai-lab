"""Rebuild the TRANSIT lab in FREEPDB1 from scratch for one variant.

Usage: python lab/build.py A
Runs through `docker exec oracle-free sqlplus / as sysdba` (OS auth, no SYS password needed).
"""
import os, subprocess, sys
sys.path.insert(0, os.path.dirname(__file__))
from variants import VARIANTS

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def lab_pw():
    if os.environ.get("LAB_PW"):
        return os.environ["LAB_PW"]
    for line in open(os.path.join(ROOT, ".env")):
        if line.startswith("LAB_PW="):
            return line.strip().split("=", 1)[1]
    raise SystemExit("LAB_PW missing in .env")


USERS = ["TRANSIT", "TRANSIT_APP", "TRANSIT_BATCH", "OPS_ANALYST", "FIN_ANALYST", "SUPPORT_DESK", "DUEL_DBA"]


def script(v, pw):
    users_in = ",".join(f"'{u}'" for u in USERS)
    s = [
        "WHENEVER SQLERROR CONTINUE",
        "SET FEEDBACK OFF HEADING OFF PAGESIZE 0 LINESIZE 200",
        "ALTER SESSION SET CONTAINER = FREEPDB1;",
        # kill leftover sessions of lab users
        f"""BEGIN FOR s IN (SELECT sid, serial# FROM v$session WHERE username IN ({users_in})) LOOP
  BEGIN EXECUTE IMMEDIATE 'ALTER SYSTEM KILL SESSION '''||s.sid||','||s.serial#||''' IMMEDIATE'; EXCEPTION WHEN OTHERS THEN NULL; END;
END LOOP; END;
/""",
        "EXEC DBMS_SESSION.SLEEP(3)",
    ]
    for u in USERS:
        s.append(f"BEGIN EXECUTE IMMEDIATE 'DROP USER {u} CASCADE'; EXCEPTION WHEN OTHERS THEN NULL; END;\n/")
    s.append("ALTER SYSTEM SET cursor_sharing = EXACT SCOPE=MEMORY;")
    s.append("ALTER SYSTEM FLUSH SHARED_POOL;")
    s.append("ALTER SYSTEM FLUSH BUFFER_CACHE;")
    for u in USERS:
        s.append(f'CREATE USER {u} IDENTIFIED BY "{pw}" QUOTA UNLIMITED ON users;')
        s.append(f"GRANT CREATE SESSION TO {u};")
    s.append("GRANT CREATE TABLE, CREATE SEQUENCE, CREATE PROCEDURE TO transit;")
    s.append("GRANT DBA TO duel_dba;")
    s.append("ALTER SESSION SET CURRENT_SCHEMA = TRANSIT;")
    s += [
        "CREATE TABLE stations (station_id NUMBER PRIMARY KEY, name VARCHAR2(40) NOT NULL, zone NUMBER(1) NOT NULL);",
        "INSERT INTO stations SELECT level, 'Station '||LPAD(level,3,'0'), MOD(level,5)+1 FROM dual CONNECT BY level <= 300;",
        "CREATE TABLE cards (card_id NUMBER PRIMARY KEY, holder_type VARCHAR2(10) NOT NULL, status VARCHAR2(10) NOT NULL,"
        " balance NUMBER(10,2) NOT NULL, last_tap DATE, note VARCHAR2(60));",
        "INSERT /*+ APPEND */ INTO cards SELECT level, CASE MOD(level,10) WHEN 0 THEN 'STUDENT' WHEN 1 THEN 'SENIOR' ELSE 'ADULT' END,"
        " 'ACTIVE', ROUND(DBMS_RANDOM.VALUE(5,80),2), NULL, NULL FROM dual CONNECT BY level <= 200000;",
        "COMMIT;",
        "CREATE TABLE taps (tap_id NUMBER PRIMARY KEY, card_id NUMBER NOT NULL, station_id NUMBER NOT NULL,"
        " tap_time DATE NOT NULL, fare NUMBER(6,2) NOT NULL, pad VARCHAR2(60));",
        "INSERT /*+ APPEND */ INTO taps SELECT rownum, TRUNC(DBMS_RANDOM.VALUE(1,200001)), TRUNC(DBMS_RANDOM.VALUE(1,301)),"
        " SYSDATE - DBMS_RANDOM.VALUE(0,60), ROUND(DBMS_RANDOM.VALUE(1.2,4.8),2), RPAD('x',50,'x')"
        " FROM (SELECT 1 FROM dual CONNECT BY level <= 2000), (SELECT 1 FROM dual CONNECT BY level <= 1000);",
        "COMMIT;",
        "CREATE TABLE top_ups (topup_id NUMBER PRIMARY KEY, card_id NUMBER NOT NULL, amount NUMBER(8,2) NOT NULL,"
        " topup_ts DATE NOT NULL, channel VARCHAR2(10) NOT NULL, pad VARCHAR2(60));",
        "INSERT /*+ APPEND */ INTO top_ups SELECT rownum, TRUNC(DBMS_RANDOM.VALUE(1,200001)), ROUND(DBMS_RANDOM.VALUE(5,50)),"
        " SYSDATE - DBMS_RANDOM.VALUE(0,90), CASE MOD(rownum,3) WHEN 0 THEN 'KIOSK' WHEN 1 THEN 'APP' ELSE 'WEB' END, RPAD('y',50,'y')"
        " FROM (SELECT 1 FROM dual CONNECT BY level <= 1500), (SELECT 1 FROM dual CONNECT BY level <= 1000);",
        "COMMIT;",
        "CREATE TABLE fare_counter (counter_name VARCHAR2(10) PRIMARY KEY, last_value NUMBER NOT NULL);",
        "INSERT INTO fare_counter VALUES ('TAP', 2000000);",
        "INSERT INTO fare_counter VALUES ('TOPUP', 1500000);",
        "CREATE TABLE settlement_runs (run_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY, module VARCHAR2(30),"
        " started DATE, finished DATE, rows_done NUMBER);",
        "COMMIT;",
    ]
    for ddl in v["present_indexes"]:
        s.append(ddl + ";")
    for t in ["STATIONS", "CARDS", "TAPS", "TOP_UPS", "FARE_COUNTER", "SETTLEMENT_RUNS"]:
        s.append(f"BEGIN DBMS_STATS.GATHER_TABLE_STATS('TRANSIT','{t}'); END;\n/")
    # grants
    for t in ["STATIONS", "CARDS", "TAPS", "TOP_UPS", "FARE_COUNTER", "SETTLEMENT_RUNS"]:
        for u in ["TRANSIT_APP", "TRANSIT_BATCH", "OPS_ANALYST", "FIN_ANALYST", "SUPPORT_DESK"]:
            s.append(f"GRANT SELECT, INSERT, UPDATE ON transit.{t} TO {u};")
    s.append("SELECT 'BUILD_OK '||COUNT(*) FROM transit.taps;")
    s.append("EXIT")
    return "\n".join(s) + "\n"


def main():
    name = sys.argv[1]
    v = VARIANTS[name]
    out = subprocess.run(["docker", "exec", "-i", "oracle-free", "sqlplus", "-s", "/", "as", "sysdba"],
                         input=script(v, lab_pw()), capture_output=True, text=True,
                         env={**os.environ, "MSYS_NO_PATHCONV": "1"})
    errs = [l for l in out.stdout.splitlines() if "ORA-" in l and "ORA-01918" not in l]
    print("\n".join(errs[:20]))
    print([l for l in out.stdout.splitlines() if "BUILD_OK" in l] or out.stdout[-800:])


if __name__ == "__main__":
    main()

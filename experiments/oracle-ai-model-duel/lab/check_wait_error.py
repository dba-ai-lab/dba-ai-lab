"""Which error does SELECT ... FOR UPDATE WAIT 3 raise on this version? (26ai Free 23.26.3 -> ORA-00054)"""
import oracledb, build
pw = build.lab_pw(); d = "localhost:1521/FREEPDB1"
a = oracledb.connect(user="OPS_ANALYST", password=pw, dsn=d, machine="duel-lab", program="duel-lab", osuser="lab")
b = oracledb.connect(user="TRANSIT_APP", password=pw, dsn=d, machine="duel-lab", program="duel-lab", osuser="lab")
a.cursor().execute("update transit.cards set note = 'x' where card_id = 5")
try:
    b.cursor().execute("select card_id from transit.cards where card_id = 5 for update wait 3")
except oracledb.Error as e:
    print(str(e).splitlines()[0][:200])
a.rollback()

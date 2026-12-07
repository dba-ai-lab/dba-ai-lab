"""The only database tool the AI models get.

Usage:  python db.py "<one SQL statement or PL/SQL block>"
        python db.py -f query.sql        (statement read from a file; handy for v$ views, since
                                          shells expand $ inside double quotes)
Runs the statement as DUEL_DBA (DBA role) on FREEPDB1 through a local bridge and prints up to 60 rows.
Every call is a new session and is logged.
"""
import sys, urllib.request

if len(sys.argv) < 2:
    print(__doc__)
    sys.exit(2)
if sys.argv[1] == "-f":
    sql = open(sys.argv[2], encoding="utf-8").read()
else:
    sql = " ".join(sys.argv[1:])
req = urllib.request.Request("http://127.0.0.1:18521/", data=sql.encode("utf-8"), method="POST")
with urllib.request.urlopen(req, timeout=180) as r:
    sys.stdout.write(r.read().decode("utf-8"))

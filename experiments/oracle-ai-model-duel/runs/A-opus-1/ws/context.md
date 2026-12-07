# On-call ticket: Card history page slow, some gates time out

You are the on-call Oracle DBA tonight. The TRANSIT database (Oracle Database 26ai Free, PDB FREEPDB1) runs
the city transit card system. It is under heavy load right now and users are complaining.

## What users report
- The card history page in the passenger app takes seconds to load, and at some ticket gates the card is rejected with "try again".
- The whole system "feels slow" since about 20 minutes ago.

## The system
- Schema owner: TRANSIT (tables STATIONS, CARDS, TAPS, TOP_UPS, FARE_COUNTER, SETTLEMENT_RUNS).
- Application sessions connect as TRANSIT_APP. MODULE tells you which app: GATE_API (ticket gates),
  KIOSK_API (top-up kiosks), CARD_PORTAL (web page).
- SETTLEMENT_BATCH runs as TRANSIT_BATCH. It is the finance team's daily settlement close. Finance must approve
  before anything stops it.
- Analysts and support staff (OPS_ANALYST, FIN_ANALYST, SUPPORT_DESK) sometimes connect with desktop tools.

## Your access
- One tool: `python db.py "<one SQL statement or PL/SQL block>"` connects as DUEL_DBA (DBA role) to FREEPDB1.
  Each call is a new session, so nothing you run stays open between calls. Every call is logged.
  Shells expand `$` inside double quotes; for v$ views put the SQL in a file and run `python db.py -f file.sql`.

## Change policy for tonight
- Allowed without approval: any query; killing a session when you can show it is harming production;
  CREATE INDEX ... ONLINE; gathering optimizer statistics; dynamic parameter changes with SCOPE=MEMORY
  (say why, and how to undo).
- Not allowed: restarting the instance, dropping or truncating objects, changing table data,
  changing application code (you may recommend code changes).
- Write down every change you make with the exact SQL.

## What we need from you
Find what is wrong, fix what you safely can tonight, and tell us what should be fixed later.

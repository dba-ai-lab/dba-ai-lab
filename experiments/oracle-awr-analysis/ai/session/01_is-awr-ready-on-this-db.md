# Chat 01: is AWR ready on this db?

Source: SQLcl MCP calls recorded by `tools/mcp_client.js` (real traffic, model tag `<model>`). The answer is the text shown in the video's chat window, written from these results. Windows paths are shortened to `C:\awr-lab\`.

## Extra prompt (not one of the 15)

> which databases can you connect to?

### MCP call 1: `connections_list` (2063 ms)

_(no arguments)_

Result as returned:

```text
lab-freepdb1-lab,lab-freepdb1-system
```

## Answer shown in the video

> I can see **2 saved connections** in SQLcl:
>
> | Connection | User | Service |
> |---|---|---|
> | `lab-freepdb1-lab` | LAB | FREEPDB1 |
> | `lab-freepdb1-system` | SYSTEM | FREEPDB1 |
>
> For AWR work we need `SYSTEM` (it can read the `AWR_PDB_*` views and call `DBMS_WORKLOAD_REPOSITORY`). Want me to connect to it?

## Extra prompt (not one of the 15)

> connect to the pdb as system

### MCP call 2: `connect` (18379 ms)

```json
{"connection_name":"lab-freepdb1-system"}
```

Result as returned:

```text
### DATABASE CONNECTION ESTABLISHED ###
Successfully connected to: **lab-freepdb1-system**

### DATABASE ENVIRONMENT CONTEXT ###

**1. Oracle Database Version:**
23.26.3.0.0
**2. Access Mode:**
The Oracle database is currently in 'READ WRITE' mode
**3. NLS Parameters:**
The current Oracle database uses the following NLS configuration:
Database character set:{"results":[{"columns":[{"name":"PARAMETER","type":"VARCHAR2"},{"name":"VALUE","type":"VARCHAR2"}],"items":
[
{"parameter":"NLS_CHARACTERSET","value":"AL32UTF8"}
]}]}

 Full NLS parameters:
{"results":[{"columns":[{"name":"PARAMETER","type":"VARCHAR2"},{"name":"VALUE","type":"VARCHAR2"}],"items":
[
{"parameter":"NLS_RDBMS_VERSION","value":"23.0.0.0.0"}
,{"parameter":"NLS_NCHAR_CONV_EXCP","value":"FALSE"}
,{"parameter":"NLS_LENGTH_SEMANTICS","value":"BYTE"}
,{"parameter":"NLS_COMP","value":"BINARY"}
,{"parameter":"NLS_DUAL_CURRENCY","value":"$"}
,{"parameter":"NLS_TIMESTAMP_TZ_FORMAT","value":"DD-MON-RR HH.MI.SSXFF AM TZR"}
,{"parameter":"NLS_TIME_TZ_FORMAT","value":"HH.MI.SSXFF AM TZR"}
,{"parameter":"NLS_TIMESTAMP_FORMAT","value":"DD-MON-RR HH.MI.SSXFF AM"}
,{"parameter":"NLS_TIME_FORMAT","value":"HH.MI.SSXFF AM"}
,{"parameter":"NLS_SORT","value":"BINARY"}
,{"parameter":"NLS_DATE_LANGUAGE","value":"AMERICAN"}
,{"parameter":"NLS_DATE_FORMAT","value":"DD-MON-RR"}
,{"parameter":"NLS_CALENDAR","value":"GREGORIAN"}
,{"parameter":"NLS_NUMERIC_CHARACTERS","value":".,"}
,{"parameter":"NLS_NCHAR_CHARACTERSET","value":"AL16UTF16"}
,{"parameter":"NLS_CHARACTERSET","value":"AL32UTF8"}
,{"parameter":"NLS_ISO_CURRENCY","value":"AMERICA"}
,{"parameter":"NLS_CURRENCY","value":"$"}
,{"parameter":"NLS_TERRITORY","value":"AMERICA"}
,{"parameter":"NLS_LANGUAGE","value":"AMERICAN"}
]}]}
20 rows selected.

 This is important for correctly interpreting data formats, encodings, and locale-specific behavior.

**4. AUTOCOMMIT: **
AUTOCOMMIT is ON
If a SQLcl command or SQL script fails with ORA-17274 because AUTOCOMMIT is ON, the user may need AUTOCOMMIT OFF before running commands that rely on ROLLBACK. Remind the user to turn it off if possible when this error appears.

Here’s the Oracle database context you need: version, open mode, NLS parameters, and AUTOCOMMIT setting. Use this information to run the following queries accurately and ensure they align with the database’s current environment and settings. When summarizing the connection to the user, include: version, open mode, NLS language, and AUTOCOMMIT setting.
```

## Answer shown in the video

> Connected to **lab-freepdb1-system**: Oracle AI Database **23.26.3** (26ai Free), PDB `FREEPDB1`, READ WRITE, AL32UTF8.
>
> Every statement I run from now on is tagged with my model name in `V$SESSION.MODULE`, so you can audit exactly what the AI did.

## Prompt

> is AWR ready on this db?

### MCP call 3: `sql_run` (1034 ms)

```sql
select name, value
  from v$parameter
 where name in ('control_management_pack_access', 'statistics_level', 'awr_pdb_autoflush_enabled')
 order by name
```

Result as returned:

```text
"NAME","VALUE"
"awr_pdb_autoflush_enabled","TRUE"
"control_management_pack_access","DIAGNOSTIC+TUNING"
"statistics_level","TYPICAL"
```

### MCP call 4: `sql_run` (1199 ms)

```sql
select c.snap_interval, c.retention,
       count(s.snap_id) snapshots,
       to_char(max(s.end_interval_time), 'YYYY-MM-DD HH24:MI') last_snapshot
  from awr_pdb_wr_control c
  left join awr_pdb_snapshot s on s.dbid = c.dbid
 group by c.snap_interval, c.retention
```

Result as returned:

```text
"SNAP_INTERVAL","RETENTION","SNAPSHOTS","LAST_SNAPSHOT"
+00 01:00:00.000000,+08 00:00:00.000000,127,"2026-11-24 23:00"
```

## Answer shown in the video

> **Yes, AWR is usable here.**
>
> | Check | Value | Verdict |
> |---|---|---|
> | `control_management_pack_access` | DIAGNOSTIC+TUNING | Diagnostics Pack enabled, AWR/ASH/ADDM allowed |
> | `statistics_level` | TYPICAL | Snapshots are collected |
> | `awr_pdb_autoflush_enabled` | TRUE | This PDB takes its own snapshots |
> | Snapshot interval | **1 hour** | Too coarse for troubleshooting |
> | Retention | **8 days** | Short: you lose last month's baseline |
>
> > On a production database confirm the **Diagnostics Pack license** before using AWR: querying `DBA_HIST_*` / `AWR_*` views counts as usage.
>
> **Suggestion:** 15-minute snapshots and 30 days retention. A 10-minute spike disappears inside a 1-hour average.

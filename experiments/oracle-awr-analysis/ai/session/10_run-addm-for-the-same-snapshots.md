# Chat 10: run ADDM for the same snapshots

Source: SQLcl MCP calls recorded by `tools/mcp_client.js` (real traffic, model tag `<model>`). The answer is the text shown in the video's chat window, written from these results. Windows paths are shortened to `C:\awr-lab\`.

## Prompt

> run ADDM for the same snapshots

### MCP call 1: `sql_run` (25841 ms)

```sql
declare
  l_task varchar2(64) := 'ADDM_INCIDENT_128_129';
begin
  begin dbms_addm.delete(l_task); exception when others then null; end;
  dbms_addm.analyze_db(l_task, 128, 129);
end;
```

Result as returned:

```text
PL/SQL procedure successfully completed.

Commit Failed
ORA-17273: Could not commit with auto-commit enabled.
https://docs.oracle.com/error-help/db/ora-17273/
```

### MCP call 2: `sql_run` (2552 ms) - not shown in the video: the first findings query, it failed with ORA-00904

```sql
select f.finding_id id,
       round(f.impact / 1e6) impact_s,
       round(100 * f.impact / nullif(t.db_time, 0), 1) pct_db_time,
       f.message
  from dba_advisor_findings f
  join (select task_name, max(to_number(value)) db_time
          from dba_advisor_parameters
         where parameter_name = 'DB_ELAPSED_TIME'
         group by task_name) t on t.task_name = f.task_name
 where f.task_name = 'ADDM_INCIDENT_128_129'
   and f.type = 'PROBLEM'
 order by f.impact desc
```

Result as returned:

```text
Error starting at line : 1 in command -
select /* LLM in use is <model> */ f.finding_id id,
       round(f.impact / 1e6) impact_s,
       round(100 * f.impact / nullif(t.db_time, 0), 1) pct_db_time,
       f.message
  from dba_advisor_findings f
  join (select task_name, max(to_number(value)) db_time
          from dba_advisor_parameters
         where parameter_name = 'DB_ELAPSED_TIME'
         group by task_name) t on t.task_name = f.task_name
 where f.task_name = 'ADDM_INCIDENT_128_129'
   and f.type = 'PROBLEM'
 order by f.impact desc
Error at Command Line : 6 Column : 41
Error report -
SQL Error: ORA-00904: "VALUE": invalid identifier
Help: https://docs.oracle.com/error-help/db/ora-00904/
```

### MCP call 3: `sql_run` (2074 ms)

```sql
select f.finding_id id,
       round(f.impact / 1e6) impact_s,
       round(100 * f.impact / sum(f.impact) over (), 1) pct_of_findings,
       substr(f.message, 1, 90) finding
  from dba_advisor_findings f
 where f.task_name = 'ADDM_INCIDENT_128_129'
   and f.type = 'PROBLEM'
 order by f.impact desc
```

Result as returned:

```text
"ID","IMPACT_S","PCT_OF_FINDINGS","FINDING"
8,6124,42.6,"SQL statements consuming significant database time were found. These statements offer a go"
3,4073,28.4,"CPU Resource Manager is enabled and database sessions were found waiting for CPU."
1,2215,15.4,"SQL statements were found waiting for row lock waits."
7,1145,8,"PL/SQL execution consumed significant database time."
5,808,5.6,"Individual database segments responsible for significant ""User I/O"" and ""Cluster"" waits we"
```

### MCP call 4: `sql_run` (2468 ms)

```sql
select f.finding_id id,
       substr(f.message, 1, 45) finding,
       substr(a.message, 1, 110) recommended_action
  from dba_advisor_findings f
  join dba_advisor_recommendations r
    on r.task_name = f.task_name and r.finding_id = f.finding_id
  join dba_advisor_actions a
    on a.task_name = r.task_name and a.rec_id = r.rec_id
 where f.task_name = 'ADDM_INCIDENT_128_129'
 order by f.impact desc, r.rank
 fetch first 12 rows only
```

Result as returned:

```text
"ID","FINDING","RECOMMENDED_ACTION"
8,"SQL statements consuming significant database","Investigate the UPDATE statement with SQL_ID ""50rt10yn27jkq"" for possible performance improvements. You can su"
8,"SQL statements consuming significant database","Investigate the INSERT statement with SQL_ID ""81g4s9xfztnbn"" for possible performance improvements. You can su"
8,"SQL statements consuming significant database","Run SQL Tuning Advisor on the SELECT statement with SQL_ID ""2wd6fdypudvr6"". Additionally, investigate this sta"
8,"SQL statements consuming significant database","Run SQL Tuning Advisor on the SELECT statement with SQL_ID ""7x2hak4c2s7f7"". Additionally, investigate this sta"
8,"SQL statements consuming significant database","Investigate the PL/SQL statement with SQL_ID ""a4f7hnpsc9vt4"" for possible performance improvements. You can su"
8,"SQL statements consuming significant database","Investigate the UPDATE statement with SQL_ID ""d33gjwptz9c11"" for possible performance improvements. You can su"
3,"CPU Resource Manager is enabled and database ","Session CPU consumption was throttled by the Oracle Resource Manager. Consider revising the resource plan that"
3,"CPU Resource Manager is enabled and database ","Consider increasing the CPU quota for this PDB. This action must be done in the CDB root."
1,"SQL statements were found waiting for row loc","Significant row contention was detected in the TABLE ""RUDEMO.ACCOUNTS"" with object ID 75723. Trace the cause o"
1,"SQL statements were found waiting for row loc","Significant row contention was detected in the TABLE ""AWRDEMO.ORDERS"" with object ID 75703. Trace the cause of"
7,"PL/SQL execution consumed significant databas","Tune the entry point PL/SQL ""RUDEMO.W_CPU_PLSQL"" of type ""PROCEDURE"" and ID 75727. Refer to the PL/SQL documen"
7,"PL/SQL execution consumed significant databas","Tune the entry point PL/SQL ""RUDEMO.W_GOOD_BINDS"" of type ""PROCEDURE"" and ID 75737. Refer to the PL/SQL docume"

12 rows selected.
```

### MCP call 5: `sql_run` (1435 ms) - not shown in the video: asked for sequence time-model statistics, no rows

```sql
select stat_name, round((e.value - b.value) / 1e6) secs
  from awr_pdb_sys_time_model b
  join awr_pdb_sys_time_model e using (dbid, stat_id, stat_name)
 where b.snap_id = 128 and e.snap_id = 129
   and dbid = sys_context('USERENV', 'CON_DBID')
   and stat_name like 'sequence%'
```

Result as returned:

```text
"STAT_NAME","SECS"
no rows selected
```

## Answer shown in the video

> ADDM agrees with what we found by hand:
>
> 1. **Top SQL (42.6%)**: the `UPDATE` `50rt10yn27jkq` (row lock) and the `INSERT` `81g4s9xfztnbn` from `ORDER_API` (one row + commit, sequence based).
> 2. **CPU throttled by Resource Manager (28.4%)**: demand is above the PDB CPU limit. Fixing the waste comes before adding CPU.
> 3. **Row lock waits (15.4%)**: `RUDEMO.ACCOUNTS` and `AWRDEMO.ORDERS`.
> 4. **Segment I/O (5.6%)**: the full scans on `ORDERS` and `SALES`.
>
> ADDM tells you **what** costs time. It does not know that `NIGHTLY_BATCH` sleeps with an open transaction, or that `SALES_REPORT` uses literals. That part came from ASH and `V$SESSION`.

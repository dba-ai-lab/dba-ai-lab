# Chat 09: Group the shared pool SQL by FORCE_MATCHING_SIGNATURE, I bet some app isn't using bind variables.

- Session ID: `1611276d-1891-47c0-83b5-7e1def73883f`
- Started: 2026-11-25 08:59:45 +0100
- Source: the Copilot Chat session log (events.jsonl)

### User prompt
_2026-11-25 08:59:52 +0100_

Group the shared pool SQL by FORCE_MATCHING_SIGNATURE, I bet some app isn't using bind variables.

### Assistant text (intermediate)
_2026-11-25 08:59:56 +0100_

I’ll query the live shared pool, grouping statements by `FORCE_MATCHING_SIGNATURE` and highlighting signatures with multiple SQL texts.

### Tool call: `tool_search_tool`
_2026-11-25 08:59:56 +0100_ · call id `call_4b4f760c6ae740a78fa1680e4ff548b4` · Search tools

```json
{
  "query": "SQLcl Oracle database run read-only SELECT on saved connection lab-freepdb1-system; find sql_run tool and required parameters"
}
```

### Tool result (call id `call_4b4f760c6ae740a78fa1680e4ff548b4`, success)
_2026-11-25 08:59:58 +0100_

```text
["SQLcl---SQL-Developer-sql_run","SQLcl---SQL-Developer-sqlcl_run","SQLcl---SQL-Developer-connect","SQLcl---SQL-Developer-skills_sync","SQLcl---SQL-Developer-connections_list"]
```

### Tool call: `tool_search_tool`
_2026-11-25 09:00:01 +0100_ · call id `call_455961b734694a9cb4556c656b4110d8` · Search tools

```json
{
  "query": "SQLcl SQL Developer retrieve current active database connection status and schema information"
}
```

### Tool result (call id `call_455961b734694a9cb4556c656b4110d8`, success)
_2026-11-25 09:00:03 +0100_

```text
["SQLcl---SQL-Developer-connect","SQLcl---SQL-Developer-connections_list","SQLcl---SQL-Developer-schema_information","SQLcl---SQL-Developer-sqlcl_run","SQLcl---SQL-Developer-request_status"]
```

### Tool call: `tool_search_tool`
_2026-11-25 09:00:06 +0100_ · call id `call_3f6152e8ec1040af8463436100c9f0f3` · Search tools

```json
{
  "query": "SQLcl MCP context_retrieve current active connection information; current session connection name"
}
```

### Tool result (call id `call_3f6152e8ec1040af8463436100c9f0f3`, success)
_2026-11-25 09:00:08 +0100_

```text
["SQLcl---SQL-Developer-context_retrieve","SQLcl---SQL-Developer-connections_list","SQLcl---SQL-Developer-connect","SQLcl---SQL-Developer-disconnect","SQLcl---SQL-Developer-request_status"]
```

### Tool call: `SQLcl---SQL-Developer-connect`
_2026-11-25 09:00:14 +0100_ · call id `call_78bbaaf1913340e1ae638b58980e9308` · Connect

```json
{
  "connection_name": "lab-freepdb1-system"
}
```

### Tool result (call id `call_78bbaaf1913340e1ae638b58980e9308`, success)
_2026-11-25 09:00:54 +0100_

```text
### DATABASE CONNECTION ESTABLISHED ###
Successfully connected to: **lab-freepdb1-system**
### DATABASE ENVIRONMENT CONTEXT ###
**1. Oracle Database Version:** 
23.26.3.0.0**2. Access Mode:** 
The Oracle database is currently in 'READ WRITE' mode**3. NLS Parameters:** 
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

### Tool call: `SQLcl---SQL-Developer-schema_information`
_2026-11-25 09:00:57 +0100_ · call id `call_6eb5348d06b44fbf924394b123305b63` · Schema Information

```json
{
  "level": "BRIEF"
}
```

### Tool result (call id `call_6eb5348d06b44fbf924394b123305b63`, success)
_2026-11-25 09:01:00 +0100_

```text
Basic Schema Objects Listing:
"OWNER","OBJECT_TYPE","OBJECT_NAME"
"SYSTEM","INDEX","AQ$_SCHEDULES_CHECK"
"SYSTEM","INDEX","AQ$_SCHEDULES_PRIMARY"
"SYSTEM","INDEX","HELP_TOPIC_SEQ"
"SYSTEM","INDEX","MVIEW$_ADV_AJG_PK"
"SYSTEM","INDEX","MVIEW$_ADV_BASETABLE_IDX_01"
"SYSTEM","INDEX","MVIEW$_ADV_CLIQUE_PK"
"SYSTEM","INDEX","MVIEW$_ADV_ELIGIBLE_PK"
"SYSTEM","INDEX","MVIEW$_ADV_FILTER_PK"
"SYSTEM","INDEX","MVIEW$_ADV_FJG_PK"
"SYSTEM","INDEX","MVIEW$_ADV_GC_PK"
"SYSTEM","INDEX","MVIEW$_ADV_INFO_PK"
"SYSTEM","INDEX","MVIEW$_ADV_JOURNAL_PK"
"SYSTEM","INDEX","MVIEW$_ADV_LEVEL_PK"
"SYSTEM","INDEX","MVIEW$_ADV_LOG_PK"
"SYSTEM","INDEX","MVIEW$_ADV_OUTPUT_PK"
"SYSTEM","INDEX","MVIEW$_ADV_PARAMETERS_PK"
"SYSTEM","INDEX","MVIEW$_ADV_PRETTY_IDX_01"
"SYSTEM","INDEX","MVIEW$_ADV_ROLLUP_PK"
"SYSTEM","INDEX","MVIEW$_ADV_SQLDEPEND_IDX_01"
"SYSTEM","INDEX","MVIEW$_ADV_TEMP_IDX_01"
"SYSTEM","INDEX","MVIEW$_ADV_WORKLOAD_IDX_01"
"SYSTEM","INDEX","MVIEW$_ADV_WORKLOAD_PK"
"SYSTEM","INDEX","OL$HNT_NUM"
"SYSTEM","INDEX","OL$NAME"
"SYSTEM","INDEX","OL$SIGNATURE"
"SYSTEM","INDEX","REDO_DB_IDX"
"SYSTEM","INDEX","REDO_LOG_IDX"
"SYSTEM","INDEX","SYS_C008735"
"SYSTEM","LOB","SYS_LOB0000011143C00021$$"
"SYSTEM","LOB","SYS_LOB0000017561C00008$$"
"SYSTEM","LOB","SYS_LOB0000017564C00007$$"
"SYSTEM","LOB","SYS_LOB0000073326C00006$$"
"SYSTEM","SEQUENCE","ISEQ$$_73326"
"SYSTEM","SEQUENCE","MVIEW$_ADVSEQ_GENERIC"
"SYSTEM","SEQUENCE","MVIEW$_ADVSEQ_ID"
"SYSTEM","SYNONYM","AQ$_INTERNET_AGENTS"
"SYSTEM","SYNONYM","AQ$_INTERNET_AGENT_PRIVS"
"SYSTEM","SYNONYM","AQ$_KEY_SHARD_MAP"
"SYSTEM","SYNONYM","AQ$_QUEUES"
"SYSTEM","SYNONYM","AQ$_QUEUE_TABLES"
"SYSTEM","SYNONYM","CATALOG"
"SYSTEM","SYNONYM","COL"
"SYSTEM","SYNONYM","PRODUCT_USER_PROFILE"
"SYSTEM","SYNONYM","PUBLICSYN"
"SYSTEM","SYNONYM","SYSCATALOG"
"SYSTEM","SYNONYM","SYSFILES"
"SYSTEM","SYNONYM","TAB"
"SYSTEM","SYNONYM","TABQUOTAS"
"SYSTEM","TABLE","AQ$_SCHEDULES"
"SYSTEM","TABLE","DBTOOLS$MCP_LOG"
"SYSTEM","TABLE","HELP"
"SYSTEM","TABLE","MVIEW$_ADV_AJG"
"SYSTEM","TABLE","MVIEW$_ADV_BASETABLE"
"SYSTEM","TABLE","MVIEW$_ADV_CLIQUE"
"SYSTEM","TABLE","MVIEW$_ADV_ELIGIBLE"
"SYSTEM","TABLE","MVIEW$_ADV_EXCEPTIONS"
"SYSTEM","TABLE","MVIEW$_ADV_FILTER"
"SYSTEM","TABLE","MVIEW$_ADV_FILTERINSTANCE"
"SYSTEM","TABLE","MVIEW$_ADV_FJG"
"SYSTEM","TABLE","MVIEW$_ADV_GC"
"SYSTEM","TABLE","MVIEW$_ADV_INFO"
"SYSTEM","TABLE","MVIEW$_ADV_JOURNAL"
"SYSTEM","TABLE","MVIEW$_ADV_LEVEL"
"SYSTEM","TABLE","MVIEW$_ADV_LOG"
"SYSTEM","TABLE","MVIEW$_ADV_OUTPUT"
"SYSTEM","TABLE","MVIEW$_ADV_PARAMETERS"
"SYSTEM","TABLE","MVIEW$_ADV_PLAN"
"SYSTEM","TABLE","MVIEW$_ADV_PRETTY"
"SYSTEM","TABLE","MVIEW$_ADV_ROLLUP"
"SYSTEM","TABLE","MVIEW$_ADV_SQLDEPEND"
"SYSTEM","TABLE","MVIEW$_ADV_TEMP"
"SYSTEM","TABLE","MVIEW$_ADV_WORKLOAD"
"SYSTEM","TABLE","OL$"
"SYSTEM","TABLE","OL$HINTS"
"SYSTEM","TABLE","OL$NODES"
"SYSTEM","TABLE","REDO_DB"
"SYSTEM","TABLE","REDO_LOG"
"SYSTEM","TABLE","SCHEDULER_JOB_ARGS_TBL"
"SYSTEM","TABLE","SCHEDULER_PROGRAM_ARGS_TBL"
"SYSTEM","TABLE","SQLPLUS_PRODUCT_PROFILE"
"SYSTEM","VIEW","MVIEW_EVALUATIONS"
"SYSTEM","VIEW","MVIEW_EXCEPTIONS"
"SYSTEM","VIEW","MVIEW_FILTER"
"SYSTEM","VIEW","MVIEW_FILTERINSTANCE"
"SYSTEM","VIEW","MVIEW_LOG"
"SYSTEM","VIEW","MVIEW_RECOMMENDATIONS"
"SYSTEM","VIEW","MVIEW_WORKLOAD"
"SYSTEM","VIEW","PRODUCT_PRIVS"
"SYSTEM","VIEW","SCHEDULER_JOB_ARGS"
"SYSTEM","VIEW","SCHEDULER_PROGRAM_ARGS"

```

### Tool call: `SQLcl---SQL-Developer-sql_run`
_2026-11-25 09:01:09 +0100_ · call id `call_3341074d5c394f3586c594aedd261dbc` · Run SQL

```json
{
  "execution_type": "SYNCHRONOUS",
  "model": "GPT-5.3-Codex",
  "sql": "SELECT force_matching_signature,\n       COUNT(DISTINCT sql_id) AS sql_texts,\n       SUM(parse_calls) AS parse_calls,\n       SUM(executions) AS executions,\n       SUM(loads) AS loads,\n       SUM(invalidations) AS invalidations,\n       COUNT(DISTINCT parsing_schema_name) AS schemas,\n       COUNT(DISTINCT module) AS modules,\n       MIN(parsing_schema_name) AS sample_schema,\n       MIN(module) AS sample_module,\n       MIN(sql_text) AS sample_sql\nFROM v$sqlarea\nWHERE force_matching_signature <> 0\nGROUP BY force_matching_signature\nHAVING COUNT(DISTINCT sql_id) > 1\nORDER BY sql_texts DESC, parse_calls DESC\nFETCH FIRST 30 ROWS ONLY"
}
```

### Tool result (call id `call_3341074d5c394f3586c594aedd261dbc`, success)
_2026-11-25 09:01:25 +0100_

```text
"FORCE_MATCHING_SIGNATURE","SQL_TEXTS","PARSE_CALLS","EXECUTIONS","LOADS","INVALIDATIONS","SCHEMAS","MODULES","SAMPLE_SCHEMA","SAMPLE_MODULE","SAMPLE_SQL"
10459180577016774927,2000,17024639,17033915,2723,723,1,1,"RUDEMO","LEGACY_APP","select name from products where product_id = 1"
8223445831831340983,4,4,4,4,0,1,1,"SYS","DBMS_SCHEDULER","SELECT MIN(TRACK_TIME), MAX(TRACK_TIME), (SYSDATE - AVG(SYSDATE-TRACK_TIME)) FROM HEAT_MAP_STAT$ WHERE TS# = :B1 AND BITAND(SEGMENT_ACCESS,1) = 1"
4801879055646201282,2,6982,6982,2,0,1,1,"SYS","sys$bsg_timeout","SELECT nvl(   min(json_value(idx_spare2, '$.jrnl_scan_scn' returning number)), 0)FROM VECSYS.vector$index WHERE json_value(IDX_PARAMS, '$.type' returning varchar) = 'IVF_FLAT' "
7899384315837330076,2,551,10584,6,0,1,1,"SYS","DBMS_SCHEDULER","SELECT VALUE FROM SYS.NLS_SESSION_PARAMETERS WHERE PARAMETER = 'NLS_COMP'"
15854158625423118721,2,382,5825,8,1,1,2,"SYS","dbms_stats: gather index stats","SELECT /*+ leading(u) use_nl_with_index(o)                     OPT_PARAM('_parallel_syspls_obey_force' 'false') */ O.OBJ#, O.TYPE# FROM SYS.USER$ U, SYS.OBJ$ O WHERE U.NAME = :B3 AND O.OWNER# = U.USER# AND O.NAME = :B2 AND O.NAMESPACE = 1 AND O.REMOTEOWNER IS NULL AND O.LINKNAME IS NULL AND (O.SUBNAME IS NULL AND :B1 IS NULL OR O.SUBNAME = :B1 ) AND O.TYPE# IN (2,19,34)"
13389370700329599909,2,40,40,6,0,2,2,"SYS","DBMS_SCHEDULER","SELECT SYS_CONTEXT('USERENV', 'CURRENT_SCHEMA') FROM DUAL"
3880536790539748840,2,18,18,6,0,1,1,"SYS","PERFHUB","SELECT APPENDCHILDXML(:B2 , '/*', :B1 ) FROM SYS.DUAL"
7464632073681506870,2,14,52,6,0,1,1,"SYS","DBMS_SCHEDULER","select property  from SYS.wri$_adv_tasks where id = :task_id"
132178195678285246,2,10,10,8,0,1,0,"SYS","","SELECT DECODE(VALUE, 'UNUSED', NULL, TO_NUMBER(VALUE)) FROM WRI$_ADV_PARAMETERS WHERE TASK_ID = :B1 AND NAME = 'END_SNAPSHOT'"
1106079721427269753,2,3,11,5,0,1,1,"SYS","DBMS_SCHEDULER","SELECT VALUE FROM V$PARAMETER WHERE NAME='compatible'"
11073721516687803508,2,2,2,2,0,1,0,"SYS","","SELECT /* DS_SVC */ /*+ dynamic_sampling(0) no_sql_tune no_monitoring optimizer_features_enable(default) no_parallel  */ NVL(SUM(C1),0) FROM (SELECT /*+ qb_name(""innerQuery"") NO_INDEX_FFS( ""C"")  */ 1 AS C1 FROM ""SYS"".""WRI$_SQLSET_STATISTICS"" ""C"" WHERE (""C"".""LAST_EXEC_START_TIME""<'2025-11-17/07:07:46')) innerQuery"

11 rows selected. 


```

### Tool call: `SQLcl---SQL-Developer-sql_run`
_2026-11-25 09:01:28 +0100_ · call id `call_69b6db3f3b4540f7a95fd80b4d93c14b` · Run SQL

```json
{
  "execution_type": "SYNCHRONOUS",
  "model": "GPT-5.3-Codex",
  "sql": "SELECT sql_id,\n       parsing_schema_name,\n       module,\n       parse_calls,\n       executions,\n       sql_text\nFROM v$sqlarea\nWHERE force_matching_signature = 10459180577016774927\nORDER BY parse_calls DESC\nFETCH FIRST 10 ROWS ONLY"
}
```

### Tool result (call id `call_69b6db3f3b4540f7a95fd80b4d93c14b`, success)
_2026-11-25 09:01:31 +0100_

```text
"SQL_ID","PARSING_SCHEMA_NAME","MODULE","PARSE_CALLS","EXECUTIONS","SQL_TEXT"
"1wwphrk2avqtk","RUDEMO","LEGACY_APP",13088,13095,"select name from products where product_id = 1688"
"6vr2gzydn0sbn","RUDEMO","LEGACY_APP",13085,13088,"select name from products where product_id = 549"
"f12jwny3fdj8j","RUDEMO","LEGACY_APP",13079,13088,"select name from products where product_id = 206"
"6gdb7g60ra9uf","RUDEMO","LEGACY_APP",13073,13080,"select name from products where product_id = 401"
"8m4f9gjr0t1rp","RUDEMO","LEGACY_APP",13061,13068,"select name from products where product_id = 920"
"dy86qdp8wrp4g","RUDEMO","LEGACY_APP",13052,13067,"select name from products where product_id = 1740"
"9xtyn77g59anh","RUDEMO","LEGACY_APP",13047,13051,"select name from products where product_id = 993"
"5kbx19ztqw73c","RUDEMO","LEGACY_APP",13036,13046,"select name from products where product_id = 1197"
"b234k0xw018xf","RUDEMO","LEGACY_APP",13036,13046,"select name from products where product_id = 506"
"fhtg0curtu1jy","RUDEMO","LEGACY_APP",13031,13037,"select name from products where product_id = 1652"

10 rows selected. 


```

### Assistant final answer
_2026-11-25 09:01:46 +0100_

**Yes—`LEGACY_APP` is issuing literalized SQL instead of reusing a bind.** Its statements share one force-matching signature, but the shared pool contains 2,000 distinct SQL IDs for them.

### Grouped shared-pool results

```sql
SELECT force_matching_signature,
       COUNT(DISTINCT sql_id) AS sql_texts,
       SUM(parse_calls) AS parse_calls,
       SUM(executions) AS executions,
       SUM(loads) AS loads,
       SUM(invalidations) AS invalidations,
       COUNT(DISTINCT parsing_schema_name) AS schemas,
       COUNT(DISTINCT module) AS modules,
       MIN(parsing_schema_name) AS sample_schema,
       MIN(module) AS sample_module,
       MIN(sql_text) AS sample_sql
FROM v$sqlarea
WHERE force_matching_signature <> 0
GROUP BY force_matching_signature
HAVING COUNT(DISTINCT sql_id) > 1
ORDER BY sql_texts DESC, parse_calls DESC
FETCH FIRST 30 ROWS ONLY
```

| FORCE_MATCHING_SIGNATURE | SQL texts | Parse calls | Executions | Loads | Invalidations | Schemas | Modules | Sample schema | Sample module | Sample SQL |
|---:|---:|---:|---:|---:|---:|---:|---:|---|---|---|
| 10459180577016774927 | 2,000 | 17,024,639 | 17,033,915 | 2,723 | 723 | 1 | 1 | RUDEMO | LEGACY_APP | `select name from products where product_id = 1` |
| 8223445831831340983 | 4 | 4 | 4 | 4 | 0 | 1 | 1 | SYS | DBMS_SCHEDULER | Heat-map query |
| 4801879055646201282 | 2 | 6,982 | 6,982 | 2 | 0 | 1 | 1 | SYS | sys$bsg_timeout | Vector-index JSON query |
| 7899384315837330076 | 2 | 551 | 10,584 | 6 | 0 | 1 | 1 | SYS | DBMS_SCHEDULER | NLS session parameter query |
| 15854158625423118721 | 2 | 382 | 5,825 | 8 | 1 | 1 | 2 | SYS | dbms_stats: gather index stats | Dictionary query |
| 13389370700329599909 | 2 | 40 | 40 | 6 | 0 | 2 | 2 | SYS | DBMS_SCHEDULER | `SYS_CONTEXT` query |
| 3880536790539748840 | 2 | 18 | 18 | 6 | 0 | 1 | 1 | SYS | PERFHUB | `APPENDCHILDXML` query |
| 7464632073681506870 | 2 | 14 | 52 | 6 | 0 | 1 | 1 | SYS | DBMS_SCHEDULER | Advisor task query |
| 132178195678285246 | 2 | 10 | 10 | 8 | 0 | 1 | 0 | SYS | — | Advisor parameter query |
| 1106079721427269753 | 2 | 3 | 11 | 5 | 0 | 1 | 1 | SYS | DBMS_SCHEDULER | `V$PARAMETER` query |
| 11073721516687803508 | 2 | 2 | 2 | 2 | 0 | 1 | 0 | SYS | — | SQL tuning query |

I checked the leading signature’s SQL texts:

```sql
SELECT sql_id,
       parsing_schema_name,
       module,
       parse_calls,
       executions,
       sql_text
FROM v$sqlarea
WHERE force_matching_signature = 10459180577016774927
ORDER BY parse_calls DESC
FETCH FIRST 10 ROWS ONLY
```

| SQL_ID | Schema | Module | Parse calls | Executions | SQL text |
|---|---|---|---:|---:|---|
| 1wwphrk2avqtk | RUDEMO | LEGACY_APP | 13,088 | 13,095 | `select name from products where product_id = 1688` |
| 6vr2gzydn0sbn | RUDEMO | LEGACY_APP | 13,085 | 13,088 | `select name from products where product_id = 549` |
| f12jwny3fdj8j | RUDEMO | LEGACY_APP | 13,079 | 13,088 | `select name from products where product_id = 206` |
| 6gdb7g60ra9uf | RUDEMO | LEGACY_APP | 13,073 | 13,080 | `select name from products where product_id = 401` |
| 8m4f9gjr0t1rp | RUDEMO | LEGACY_APP | 13,061 | 13,068 | `select name from products where product_id = 920` |
| dy86qdp8wrp4g | RUDEMO | LEGACY_APP | 13,052 | 13,067 | `select name from products where product_id = 1740` |
| 9xtyn77g59anh | RUDEMO | LEGACY_APP | 13,047 | 13,051 | `select name from products where product_id = 993` |
| 5kbx19ztqw73c | RUDEMO | LEGACY_APP | 13,036 | 13,046 | `select name from products where product_id = 1197` |
| b234k0xw018xf | RUDEMO | LEGACY_APP | 13,036 | 13,046 | `select name from products where product_id = 506` |
| fhtg0curtu1jy | RUDEMO | LEGACY_APP | 13,031 | 13,037 | `select name from products where product_id = 1652` |

### DBA analysis

The varying `product_id` literals confirm the application is generating different SQL texts where a bind could be used. The group has nearly as many parse calls as executions, indicating frequent reparsing; parse calls are not themselves a hard-parse count. Recommend changing the application query to `... where product_id = :product_id` and reusing a prepared statement. Then compare SQL-ID count, parse activity, and shared-pool usage after deployment.

This is a live shared-pool snapshot. Connected to Oracle **23.26.3.0.0**, database open mode **READ WRITE**, NLS language **AMERICAN**; SQLcl reports **AUTOCOMMIT ON**.

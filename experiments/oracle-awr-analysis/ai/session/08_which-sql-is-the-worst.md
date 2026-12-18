# Chat 08: which sql is the worst?

Source: SQLcl MCP calls recorded by `tools/mcp_client.js` (real traffic, model tag `<model>`). The answer is the text shown in the video's chat window, written from these results. Windows paths are shortened to `C:\awr-lab\`.

## Prompt

> which sql is the worst?

### MCP call 1: `sql_run` (4065 ms)

```sql
select s.sql_id, s.module,
       sum(s.executions_delta)                       execs,
       round(sum(s.elapsed_time_delta) / 1e6)       elapsed_s,
       round(sum(s.cpu_time_delta) / 1e6)           cpu_s,
       round(sum(s.ccwait_delta + s.clwait_delta + s.apwait_delta) / 1e6) app_wait_s,
       round(sum(s.iowait_delta) / 1e6)             io_wait_s,
       substr(dbms_lob.substr(t.sql_text, 60, 1), 1, 60) sql_text
  from awr_pdb_sqlstat s
  left join awr_pdb_sqltext t on t.sql_id = s.sql_id and t.dbid = s.dbid
 where s.snap_id = 129
   and s.dbid = sys_context('USERENV', 'CON_DBID')
   and s.module not like 'claude%'
 group by s.sql_id, s.module, dbms_lob.substr(t.sql_text, 60, 1)
 order by elapsed_s desc
 fetch first 10 rows only
```

Result as returned:

```text
"SQL_ID","MODULE","EXECS","ELAPSED_S","CPU_S","APP_WAIT_S","IO_WAIT_S","SQL_TEXT"
"50rt10yn27jkq","WEB_APP",30883,1892,9,1783,0,"UPDATE ACCOUNTS SET BALANCE = BALANCE + 1 WHERE ACCOUNT_ID ="
"8ukc3gws5wwbz","SQL*Plus",2,1204,149,59,301,"BEGIN awrdemo.w_report_literals(600); END;
"
"20h7gwht8f6yv","SQL*Plus",2,1200,118,35,1,"BEGIN awrdemo.w_oltp_commit(600); END;
"
"1qab1msj0g366","SQL*Plus",0,966,8,896,0,"BEGIN rudemo.w_lock_waiter(7200,'WEB_APP'); END;
"
"846gm5df5dbts","SQL*Plus",0,965,132,1,0,"BEGIN rudemo.w_literals(7200); END;
"
"85tg3nkudgk79","SQL*Plus",0,965,119,1,0,"BEGIN rudemo.w_cpu_sql(7200); END;
"
"454p80x896w1b","SQL*Plus",0,965,121,0,158,"BEGIN rudemo.w_sort_rank(7200); END;
"
"5zw6st65bct08","SQL*Plus",0,965,117,8,0,"BEGIN rudemo.w_good_binds(7200); END;
"
"a4f7hnpsc9vt4","SQL*Plus",0,965,276,0,0,"BEGIN rudemo.w_cpu_plsql(7200); END;
"
"4sqp0v122m8h6","SQL*Plus",0,964,164,0,388,"BEGIN rudemo.w_io_scan(7200); END;
"

10 rows selected.
```

## Answer shown in the video

> **#1 is `50rt10yn27jkq` (WEB_APP): 1,892 s elapsed, 1,783 s of it is application wait. Only 9 s was real CPU work.**
>
> That is a single-row `UPDATE ACCOUNTS` that waits on a row lock **94% of the time**. Tuning the SQL itself will not help; the problem is the session that holds the lock.
>
> The rest of the list are PL/SQL entry points (`BEGIN ... END;` from SQL*Plus), each running ~965-1,200 s: batch jobs that stayed active for the whole window. Their real cost is in the SQL they call.
>
> Also, `SALES_REPORT` caused direct path reads in ASH but **is not in this list**. That is suspicious.

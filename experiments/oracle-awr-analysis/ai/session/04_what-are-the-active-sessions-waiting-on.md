# Chat 04: what are the active sessions waiting on right now?

Source: SQLcl MCP calls recorded by `tools/mcp_client.js` (real traffic, model tag `<model>`). The answer is the text shown in the video's chat window, written from these results. Windows paths are shortened to `C:\awr-lab\`.

## Prompt

> what are the active sessions waiting on right now?

### MCP call 1: `sql_run` (2891 ms)

```sql
select s.sid, s.module, s.action, s.sql_id,
       case when s.state = 'WAITING' then s.event else 'ON CPU' end activity,
       s.wait_class, s.seconds_in_wait secs, s.blocking_session blocker
  from v$session s
 where s.status = 'ACTIVE'
   and s.type = 'USER'
   and s.sid <> sys_context('USERENV', 'SID')
 order by s.wait_class, s.module
```

Result as returned:

```text
"SID","MODULE","ACTION","SQL_ID","ACTIVITY","WAIT_CLASS","SECS","BLOCKER"
224,"MOBILE_APP","update_account_1","50rt10yn27jkq","enq: TX - row lock contention","Application",7,219
18,"WEB_APP","update_account_1","50rt10yn27jkq","enq: TX - row lock contention","Application",7,219
45,"WEB_APP","update_order_1","d33gjwptz9c11","enq: TX - row lock contention","Application",8,54
219,"NIGHTLY_BATCH","hold_account_1","5htafv2jqby9b","PL/SQL lock timer","Idle",7,
54,"NIGHTLY_BATCH","hold_order_1","cvv4gs8bj3grn","PL/SQL lock timer","Idle",8,
66,"PAYMENTS","transfer_11_to_10","0x4f22g12zgm7","PL/SQL lock timer","Idle",40,
60,"PAYMENTS","transfer_10_to_11","af1uwcvyad0ga","PL/SQL lock timer","Idle",45,
72,"UNKNOWN-LLM","sql_run","4rdkfwh29bfs6","ON CPU","Other",0,
212,"ANALYTICS","rank_customers","ards1hun20t32","resmgr:cpu quantum","Scheduler",0,
62,"BILLING","price_matrix","7x2hak4c2s7f7","resmgr:cpu quantum","Scheduler",0,
67,"CUSTOMER_API","get_product","b3b80j5th3wst","resmgr:cpu quantum","Scheduler",0,
235,"CUSTOMER_API","get_customer","9j79p93x0n500","ON CPU","Scheduler",0,
216,"DATA_EXPORT","load_to_memory","144dta9k1h235","resmgr:cpu quantum","Scheduler",0,
51,"LEGACY_APP","get_product","851rcbmyvmjy0","resmgr:cpu quantum","Scheduler",0,
215,"ORDER_API","event_insert","8jgd44npym4jy","resmgr:cpu quantum","Scheduler",0,
238,"ORDER_API","audit_insert","81g4s9xfztnbn","resmgr:cpu quantum","Scheduler",0,
46,"ORDER_API","audit_insert","81g4s9xfztnbn","resmgr:cpu quantum","Scheduler",0,
63,"RISK_ENGINE","monte_carlo","a4f7hnpsc9vt4","ON CPU","Scheduler",1,
227,"SALES_REPORT","customer_totals","dpqy5dszvf5kh","resmgr:cpu quantum","Scheduler",0,
233,"SALES_REPORT","customer_totals","6ksz92snkxqua","ON CPU","Scheduler",0,
70,"SYS_AUTO_STS_MODULE","CAPTURE_CURSOR_CACHE","b7wvutrbhf7jg","resmgr:cpu quantum","Scheduler",0,
53,"SALES_REPORT","region_totals","2wd6fdypudvr6","ON CPU","User I/O",0,

22 rows selected.
```

## Answer shown in the video

> **22 active user sessions on a 2-CPU instance.** Two separate problems are visible right now:
>
> 1. **Row locks (Application class):** `WEB_APP` and `MOBILE_APP` are stuck on `enq: TX - row lock contention`. Their blockers are sessions **219** and **54**, both `NIGHTLY_BATCH`, and both are *idle* in `PL/SQL lock timer`: they hold a lock and sleep.
> 2. **CPU queue (Scheduler class):** 12 sessions wait on `resmgr:cpu quantum`. Resource Manager is throttling because demand is far above the CPU limit.
>
> `SALES_REPORT` also shows up on `User I/O`. I will check that in the AWR report.

## Extra prompt (not one of the 15)

> and the last 5 minutes from ASH?

### MCP call 2: `sql_run` (2547 ms)

```sql
select nvl(event, 'ON CPU') activity, wait_class,
       count(*) ash_samples,
       round(100 * ratio_to_report(count(*)) over (), 1) pct
  from v$active_session_history
 where sample_time > sysdate - interval '5' minute
   and session_type = 'FOREGROUND'
 group by nvl(event, 'ON CPU'), wait_class
 order by ash_samples desc
 fetch first 8 rows only
```

Result as returned:

```text
"ACTIVITY","WAIT_CLASS","ASH_SAMPLES","PCT"
"ON CPU","",1692,41.8
"resmgr:cpu quantum","Scheduler",1268,31.3
"enq: TX - row lock contention","Application",694,17.1
"direct path read","User I/O",264,6.5
"db file sequential read","User I/O",28,0.7
"enq: CR - block range reuse ckpt","Other",14,0.3
"enq: KO - fast object checkpoint","Application",14,0.3
"log file switch (checkpoint incomplete)","Configuration",12,0.3

8 rows selected.
```

## Answer shown in the video

> Last 5 minutes from ASH (1 sample = 1 second of one active session):
>
> | Activity | Share | Meaning |
> |---|---|---|
> | ON CPU | **41.8%** | Real work, but… |
> | resmgr:cpu quantum | **31.3%** | …another third is *waiting for* CPU |
> | enq: TX - row lock contention | **17.1%** | Sessions blocked by `NIGHTLY_BATCH` |
> | direct path read | 6.5% | Full table scans reading past the buffer cache |
>
> ~4,000 samples in 300 s means about **13 active sessions on average** for 2 CPUs.

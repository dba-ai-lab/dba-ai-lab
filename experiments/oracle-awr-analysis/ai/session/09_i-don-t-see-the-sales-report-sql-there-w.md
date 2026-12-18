# Chat 09: i don't see the sales report sql there, why?

Source: SQLcl MCP calls recorded by `tools/mcp_client.js` (real traffic, model tag `<model>`). The answer is the text shown in the video's chat window, written from these results. Windows paths are shortened to `C:\awr-lab\`.

## Prompt

> i don't see the sales report sql there, why?

### MCP call 1: `sql_run` (1515 ms)

```sql
select h.module,
       h.force_matching_signature,
       count(distinct h.sql_id)   distinct_sql_ids,
       count(*) * 10              db_time_s,
       min(h.sql_id)              sample_sql_id
  from awr_pdb_active_sess_history h
 where h.snap_id = 129
   and h.dbid = sys_context('USERENV', 'CON_DBID')
   and h.force_matching_signature <> 0
 group by h.module, h.force_matching_signature
having count(distinct h.sql_id) > 5
 order by distinct_sql_ids desc
```

Result as returned:

```text
"MODULE","FORCE_MATCHING_SIGNATURE","DISTINCT_SQL_IDS","DB_TIME_S","SAMPLE_SQL_ID"
"SALES_REPORT",16003044468364106155,104,1040,"06jt2qgncxk11"
"LEGACY_APP",10459180577016774927,52,530,"01jgy4uuvjj1x"
```

## Answer shown in the video

> Because it is **104 different SQL statements**, not one.
>
> `SALES_REPORT` builds the query with the customer id glued into the text (literal SQL), so every call gets a **new SQL_ID**. AWR keeps only the top SQL per snapshot, and each copy is too small to make the list, even though together they used about **1,040 s of DB time**.
>
> `FORCE_MATCHING_SIGNATURE` groups statements that differ only in literals, which is how we find them anyway. `LEGACY_APP` has the same problem (52 copies).
>
> **Fix:** bind variables in the application code:
> ```sql
> -- now:  where customer_id = 48213
> -- fix:  where customer_id = :cid
> ```
> `CURSOR_SHARING = FORCE` is only a temporary workaround.

## Extra prompt (not one of the 15)

> which tables are hit hardest?

### MCP call 2: `sql_run` (1904 ms)

```sql
select o.owner, o.object_name,
       sum(s.row_lock_waits_delta)      row_lock_waits,
       sum(s.physical_reads_direct_delta) direct_reads,
       sum(s.table_scans_delta)         full_scans
  from awr_pdb_seg_stat s
  join awr_pdb_seg_stat_obj o
    on o.obj# = s.obj# and o.dataobj# = s.dataobj# and o.dbid = s.dbid
 where s.snap_id = 129
   and s.dbid = sys_context('USERENV', 'CON_DBID')
 group by o.owner, o.object_name
having sum(s.row_lock_waits_delta) > 0 or sum(s.physical_reads_direct_delta) > 0
 order by direct_reads desc
 fetch first 8 rows only
```

Result as returned:

```text
"OWNER","OBJECT_NAME","ROW_LOCK_WAITS","DIRECT_READS","FULL_SCANS"
"RUDEMO","SALES",0,7647514,157
"AWRDEMO","ORDERS",46,6487421,252
"RUDEMO","ACCOUNTS",483,0,0
```

## Answer shown in the video

> | Table | Problem | Evidence |
> |---|---|---|
> | `AWRDEMO.ORDERS` | **252 full scans**, 6.5 M direct reads, + row locks | `SALES_REPORT` filters by `CUSTOMER_ID` and there is **no index** on that column |
> | `RUDEMO.SALES` | 157 full scans, 7.6 M direct reads | a reporting job scanning the whole table |
> | `RUDEMO.ACCOUNTS` | **483 row lock waits** | blocked rows from the batch session we saw live |
>
> 1 million rows scanned 252 times in 15 minutes is exactly what produces the `direct path read` wait. A selective index on `ORDERS(CUSTOMER_ID)` turns each scan into a few block reads.

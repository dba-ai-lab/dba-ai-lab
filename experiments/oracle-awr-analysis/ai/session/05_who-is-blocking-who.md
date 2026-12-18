# Chat 05: who is blocking who?

Source: SQLcl MCP calls recorded by `tools/mcp_client.js` (real traffic, model tag `<model>`). The answer is the text shown in the video's chat window, written from these results. Windows paths are shortened to `C:\awr-lab\`.

## Prompt

> who is blocking who?

### MCP call 1: `sql_run` (3294 ms)

```sql
select w.sid waiter, w.module waiter_module, w.event,
       w.seconds_in_wait secs,
       b.sid blocker, b.module blocker_module, b.status blocker_status,
       o.object_name locked_table
  from v$session w
  join v$session b on b.sid = w.blocking_session
  left join dba_objects o on o.object_id = w.row_wait_obj#
 where w.blocking_session is not null
```

Result as returned:

```text
"WAITER","WAITER_MODULE","EVENT","SECS","BLOCKER","BLOCKER_MODULE","BLOCKER_STATUS","LOCKED_TABLE"
18,"WEB_APP","enq: TX - row lock contention",10,219,"NIGHTLY_BATCH","ACTIVE","ACCOUNTS"
224,"MOBILE_APP","enq: TX - row lock contention",10,219,"NIGHTLY_BATCH","ACTIVE","ACCOUNTS"
45,"WEB_APP","enq: TX - row lock contention",11,54,"NIGHTLY_BATCH","ACTIVE","ORDERS"
```

## Answer shown in the video

> **Two blocking chains, same pattern:**
>
> ```
> SID 219  NIGHTLY_BATCH  (holds ACCOUNTS row)
>  ├─ SID 18   WEB_APP
>  └─ SID 224  MOBILE_APP
> SID 54   NIGHTLY_BATCH  (holds ORDERS row)
>  └─ SID 45   WEB_APP
> ```
>
> The batch sessions update a row, then **sleep while the transaction is still open**. Killing them would only hide the problem until the next run.
>
> **Short term:** if users are stuck, kill the blocker after the batch owner agrees:
> ```sql
> alter system kill session '219,<serial#>' immediate;
> ```
> **Real fix:** the batch must commit right after the update and do its slow work outside the transaction. I will confirm the total cost from AWR once the window closes.

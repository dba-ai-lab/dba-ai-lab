# Chat 03: users say the order app is slow right now, take a snapshot

Source: SQLcl MCP calls recorded by `tools/mcp_client.js` (real traffic, model tag `<model>`). The answer is the text shown in the video's chat window, written from these results. Windows paths are shortened to `C:\awr-lab\`.

## Prompt

> users say the order app is slow right now, take a snapshot

### MCP call 1: `sql_run` (99787 ms)

```sql
exec dbms_workload_repository.create_snapshot
```

Result as returned:

```text
PL/SQL procedure successfully completed.

Commit Failed
ORA-17273: Could not commit with auto-commit enabled.
https://docs.oracle.com/error-help/db/ora-17273/
```

### MCP call 2: `sql_run` (546 ms)

```sql
select snap_id,
       to_char(begin_interval_time, 'HH24:MI:SS') begin_time,
       to_char(end_interval_time,   'HH24:MI:SS') end_time
  from awr_pdb_snapshot
 order by snap_id desc
 fetch first 3 rows only
```

Result as returned:

```text
"SNAP_ID","BEGIN_TIME","END_TIME"
128,"23:00:09","23:45:22"
127,"22:06:40","23:00:09"
126,"21:56:31","22:06:40"
```

## Answer shown in the video

> Manual snapshot taken: **snap_id 128** at 23:45:22 (database time).
>
> This is the **begin** marker of the incident window. Let the problem run for 10-15 minutes, then ask me for the end snapshot and I will build the AWR report for **128 → next snapshot**.
>
> Meanwhile I can look at what is happening live (`V$SESSION`, ASH) without waiting for AWR.

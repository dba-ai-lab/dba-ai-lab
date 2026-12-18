# Chat 02: hourly is too coarse, make it 15 min and keep 30 days

Source: SQLcl MCP calls recorded by `tools/mcp_client.js` (real traffic, model tag `<model>`). The answer is the text shown in the video's chat window, written from these results. Windows paths are shortened to `C:\awr-lab\`.

## Prompt

> hourly is too coarse, make it 15 min and keep 30 days

### MCP call 1: `sql_run` (1796 ms)

```sql
begin
  dbms_workload_repository.modify_snapshot_settings(
    interval  => 15,          -- minutes
    retention => 30 * 24 * 60 -- 30 days, in minutes
  );
end;
```

Result as returned:

```text
PL/SQL procedure successfully completed.

Commit Failed
ORA-17273: Could not commit with auto-commit enabled.
https://docs.oracle.com/error-help/db/ora-17273/
```

### MCP call 2: `sql_run` (389 ms)

```sql
select snap_interval, retention from awr_pdb_wr_control
```

Result as returned:

```text
"SNAP_INTERVAL","RETENTION"
+00 00:15:00.000000,+30 00:00:00.000000
```

## Answer shown in the video

> Done. New AWR settings for `FREEPDB1`:
>
> - **Interval:** 15 minutes
> - **Retention:** 30 days
>
> The `Commit Failed / ORA-17273` line is only a SQLcl MCP notice (the MCP session runs with auto-commit). The PL/SQL block itself completed, as the second query confirms.
>
> Rough cost: 4x more snapshots, usually a few hundred MB more in `SYSAUX` for 30 days. Worth checking `SYSAUX` free space on a real system.

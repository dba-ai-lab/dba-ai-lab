# Chat 11: what should we fix first?

Source: SQLcl MCP calls recorded by `tools/mcp_client.js` (real traffic, model tag `<model>`). The answer is the text shown in the video's chat window, written from these results. Windows paths are shortened to `C:\awr-lab\`.

## Prompt

> what should we fix first?

_No database call for this prompt: the answer was written from the results of the earlier chats._

## Answer shown in the video

> ## Action plan, by impact and effort
>
> | # | Fix | Who | Effort | Expected gain |
> |---|---|---|---|---|
> | 1 | `NIGHTLY_BATCH`: commit right after the update, no sleep inside the transaction | Dev | Small code change | Removes ~2,200 s of `enq: TX` waits |
> | 2 | Index on `ORDERS(CUSTOMER_ID)` | **DBA, now** | 1 statement, `ONLINE` | Full scans and direct path reads on ORDERS disappear |
> | 3 | Bigger cache for the sequence used by `ORDER_API` inserts (`AUDIT_SEQ`, cache 20) | **DBA, now** | 1 statement | Fewer sequence refills for the commit-per-row inserts |
> | 4 | Bind variables in `SALES_REPORT` / `LEGACY_APP` | Dev | Code change | Fewer hard parses, shared pool stays clean |
> | 5 | Redo logs: bigger or more groups | DBA, change window | Medium | `checkpoint incomplete` waits gone |
> | 6 | CPU limit | Last | — | Only after the waste is removed |
>
> **Next steps**
> - I can do **#2 and #3** now (both are online and easy to undo).
> - After the deploy we run the same load, take snapshots, and compare AWR **before vs after** with the same queries.
>
> > Production rule: test the index on a copy first and check the plans of other queries that use `ORDERS`.

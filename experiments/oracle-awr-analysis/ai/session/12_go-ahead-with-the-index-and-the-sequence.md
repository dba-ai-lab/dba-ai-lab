# Chat 12: go ahead with the index and the sequence, i'll send the rest to the devs

Source: SQLcl MCP calls recorded by `tools/mcp_client.js` (real traffic, model tag `<model>`). The answer is the text shown in the video's chat window, written from these results. Windows paths are shortened to `C:\awr-lab\`.

## Prompt

> go ahead with the index and the sequence, i'll send the rest to the devs

### MCP call 1: `sql_run` (84135 ms)

```sql
create index awrdemo.orders_customer_ix on awrdemo.orders(customer_id) online
```

Result as returned:

```text
Index AWRDEMO.ORDERS_CUSTOMER_IX created.
```

### MCP call 2: `sql_run` (912 ms)

```sql
alter sequence awrdemo.audit_seq cache 1000
```

Result as returned:

```text
Sequence AWRDEMO.AUDIT_SEQ altered.
```

### MCP call 3: `sql_run` (1635 ms)

```sql
select 'INDEX' what, index_name name, status, to_char(num_rows) detail
  from dba_indexes
 where owner = 'AWRDEMO' and index_name = 'ORDERS_CUSTOMER_IX'
union all
select 'SEQUENCE', sequence_name, null, 'cache ' || cache_size
  from dba_sequences
 where sequence_owner = 'AWRDEMO' and sequence_name = 'AUDIT_SEQ'
```

Result as returned:

```text
"WHAT","NAME","STATUS","DETAIL"
"INDEX","ORDERS_CUSTOMER_IX","VALID","1000000"
"SEQUENCE","AUDIT_SEQ","","cache 1000"
```

## Answer shown in the video

> Both changes are in:
>
> - `ORDERS_CUSTOMER_IX` created **ONLINE** (no table lock for the running app), VALID, 1,000,000 rows.
> - `AUDIT_SEQ` cache **20 → 1000**.
>
> **Rollback if needed:**
> ```sql
> drop index awrdemo.orders_customer_ix;
> alter sequence awrdemo.audit_seq cache 20;
> ```
> **For the devs:** commit right after the update in `NIGHTLY_BATCH`, and use bind variables in `SALES_REPORT`.
>
> When they deploy, run the same load and ask me for the AWR of that time window. I will compare it with 128 → 129.

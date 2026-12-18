-- The DBA-side fixes: an index on the filter column (ONLINE) and a bigger sequence cache.
-- Both are quick to undo: lab/06_dba_fixes_rollback.sql.
-- Run as SYSDBA:  sqlplus -s / as sysdba @06_dba_fixes.sql
alter session set container = FREEPDB1;

-- Segments by direct physical reads showed full scans of ORDERS filtered by CUSTOMER_ID.
create index awrdemo.orders_customer_ix on awrdemo.orders(customer_id) online;

-- Commit-per-row inserts use AUDIT_SEQ (cache 20). Bigger cache = fewer sequence refills.
-- Note: in my run the AI's time-model query for "sequence%" statistics returned no rows,
-- so the benefit of this change was NOT shown by AWR here. It is a standard, cheap, reversible change.
alter sequence awrdemo.audit_seq cache 1000;

select 'INDEX' what, index_name name, status, to_char(num_rows) detail
  from dba_indexes
 where owner = 'AWRDEMO' and index_name = 'ORDERS_CUSTOMER_IX'
union all
select 'SEQUENCE', sequence_name, null, 'cache ' || cache_size
  from dba_sequences
 where sequence_owner = 'AWRDEMO' and sequence_name = 'AUDIT_SEQ';
exit

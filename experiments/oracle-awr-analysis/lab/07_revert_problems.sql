-- Put the planted problems back for another "before" run: no index, small sequence cache, problem procedures.
-- Run from this folder as SYSDBA:  sqlplus -s / as sysdba @07_revert_problems.sql
whenever sqlerror continue
alter session set container = FREEPDB1;
drop index awrdemo.orders_customer_ix;
alter sequence awrdemo.audit_seq cache 20;
@02_workload_procs.sql
exit

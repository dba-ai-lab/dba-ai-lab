-- Undo 06_dba_fixes.sql. Run as SYSDBA:  sqlplus -s / as sysdba @06_dba_fixes_rollback.sql
alter session set container = FREEPDB1;
drop index awrdemo.orders_customer_ix;
alter sequence awrdemo.audit_seq cache 20;
exit

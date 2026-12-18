-- The application-side fixes the developers deploy: bind variables + a short transaction.
-- Same procedure names and MODULE tags as the problem versions, so the "after" AWR compares like for like.
-- Run as SYSDBA:  sqlplus -s / as sysdba @05_dev_fixes.sql
alter session set container = FREEPDB1;
alter session set current_schema = awrdemo;

-- Hard parse due to literals: bind variables.
create or replace procedure awrdemo.w_report_literals(p_seconds number) as
  l_end  date := sysdate + p_seconds/86400;
  l_cnt  number; l_sum number;
begin
  dbms_application_info.set_module('SALES_REPORT', 'customer_totals');
  while sysdate < l_end loop
    execute immediate
      'select count(*), sum(amount) from orders where customer_id = :cid'
      into l_cnt, l_sum using trunc(dbms_random.value(1, 50001));
  end loop;
end;
/

-- Row lock waits, blocker = NIGHTLY_BATCH: keep the transaction short.
create or replace procedure awrdemo.w_lock_holder(p_seconds number) as
  l_end date := sysdate + p_seconds/86400;
begin
  dbms_application_info.set_module('NIGHTLY_BATCH', 'hold_order_1');
  while sysdate < l_end loop
    update orders set status = 'BATCH' where order_id = 1;
    commit;                      -- commit right away, do the slow work outside the transaction
    dbms_session.sleep(16);
  end loop;
end;
/
exit

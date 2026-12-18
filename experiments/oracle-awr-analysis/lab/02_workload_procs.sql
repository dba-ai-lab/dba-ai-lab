-- PROBLEM versions of the workload procedures (deliberate, well-known problems). Run as SYSDBA from lab/setup.sh.
-- Each procedure runs for p_seconds and tags itself with MODULE/ACTION so AWR shows who did what.
alter session set container = FREEPDB1;
alter session set current_schema = awrdemo;

-- Problem 1+2: literal SQL (hard parse, shared pool churn) + full scan (no index on CUSTOMER_ID).
create or replace procedure awrdemo.w_report_literals(p_seconds number) as
  l_end  date := sysdate + p_seconds/86400;
  l_cnt  number; l_sum number;
begin
  dbms_application_info.set_module('SALES_REPORT', 'customer_totals');
  while sysdate < l_end loop
    execute immediate
      'select count(*), sum(amount) from orders where customer_id = '
      || trunc(dbms_random.value(1, 50001))
      into l_cnt, l_sum;
  end loop;
end;
/

-- Problem 3: commit after every single row (log file sync).
create or replace procedure awrdemo.w_oltp_commit(p_seconds number) as
  l_end date := sysdate + p_seconds/86400;
begin
  dbms_application_info.set_module('ORDER_API', 'audit_insert');
  while sysdate < l_end loop
    insert into audit_log values (audit_seq.nextval, systimestamp, 'order event');
    commit;
  end loop;
end;
/

-- Problem 4: a "batch" holds a row lock for a long time ...
create or replace procedure awrdemo.w_lock_holder(p_seconds number) as
  l_end date := sysdate + p_seconds/86400;
begin
  dbms_application_info.set_module('NIGHTLY_BATCH', 'hold_order_1');
  while sysdate < l_end loop
    update orders set status = 'BATCH' where order_id = 1;
    dbms_session.sleep(15);
    commit;
    dbms_session.sleep(1);
  end loop;
end;
/

-- ... while the web app tries to update the same row (enq: TX - row lock contention).
create or replace procedure awrdemo.w_lock_waiter(p_seconds number) as
  l_end date := sysdate + p_seconds/86400;
begin
  dbms_application_info.set_module('WEB_APP', 'update_order_1');
  while sysdate < l_end loop
    update orders set status = 'PAID' where order_id = 1;
    commit;
  end loop;
end;
/

-- The healthy contrast: bind variables + primary key lookup.
create or replace procedure awrdemo.w_good_binds(p_seconds number) as
  l_end  date := sysdate + p_seconds/86400;
  l_name varchar2(100);
begin
  dbms_application_info.set_module('CUSTOMER_API', 'get_customer');
  while sysdate < l_end loop
    select name into l_name from customers where customer_id = trunc(dbms_random.value(1, 50001));
  end loop;
end;
/
show errors
select object_name, status from dba_objects where owner='AWRDEMO' and object_type='PROCEDURE' order by 1;

exit

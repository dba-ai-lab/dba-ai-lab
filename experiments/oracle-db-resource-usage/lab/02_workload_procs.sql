-- workload procedures, each tagged with MODULE/ACTION so every view shows who does what.
alter session set container = FREEPDB1;
alter session set current_schema = rudemo;

-- CPU 1: pure PL/SQL number crunching (ON CPU, no I/O).
create or replace procedure rudemo.w_cpu_plsql(p_seconds number) as
  l_end date := sysdate + p_seconds/86400; x number := 0;
begin
  dbms_application_info.set_module('RISK_ENGINE', 'monte_carlo');
  while sysdate < l_end loop
    for i in 1 .. 200000 loop x := x + sqrt(i) * ln(i + 1) / (i + 3); end loop;
    x := 0;
  end loop;
end;
/

-- CPU 2: CPU-heavy SQL on a cached table (logical reads, no disk).
create or replace procedure rudemo.w_cpu_sql(p_seconds number) as
  l_end date := sysdate + p_seconds/86400; l_cnt number;
begin
  dbms_application_info.set_module('BILLING', 'price_matrix');
  while sysdate < l_end loop
    select /* price_matrix */ count(*) into l_cnt
    from products a, products b
    where a.category_id = b.category_id and a.price > b.price;
  end loop;
end;
/

-- MEMORY 1: load 300k rows into a PL/SQL collection and keep it (PGA grows and stays).
create or replace procedure rudemo.w_pga_collection(p_seconds number) as
  l_end date := sysdate + p_seconds/86400;
  type t_tab is table of sales%rowtype;
  l_rows t_tab;
begin
  dbms_application_info.set_module('DATA_EXPORT', 'load_to_memory');
  while sysdate < l_end loop
    select /* load_to_memory */ * bulk collect into l_rows from sales where sale_id <= 300000;
    dbms_session.sleep(20);
    l_rows.delete;
  end loop;
end;
/

-- MEMORY 2 + I/O: big sort and analytic ranking (work areas, temp).
create or replace procedure rudemo.w_sort_rank(p_seconds number) as
  l_end date := sysdate + p_seconds/86400; l_cnt number;
begin
  dbms_application_info.set_module('ANALYTICS', 'rank_customers');
  while sysdate < l_end loop
    select /* rank_customers */ count(*) into l_cnt from (
      select customer_id, amount, pad,
             row_number() over (partition by region order by amount desc, pad) rn
      from sales) where rn <= 10;
  end loop;
end;
/

-- I/O: full table scans on the big table (direct path read).
create or replace procedure rudemo.w_io_scan(p_seconds number) as
  l_end date := sysdate + p_seconds/86400; l_sum number; l_region varchar2(10);
begin
  dbms_application_info.set_module('SALES_REPORT', 'region_totals');
  while sysdate < l_end loop
    l_region := case trunc(dbms_random.value(0,5)) when 0 then 'EMEA' when 1 then 'APAC'
                when 2 then 'AMER' when 3 then 'LATAM' else 'MEA' end;
    select /* region_totals */ sum(amount) into l_sum from sales where region = l_region;
  end loop;
end;
/

-- SGA: literal SQL, every statement is a new cursor in the shared pool (hard parses).
create or replace procedure rudemo.w_literals(p_seconds number) as
  l_end date := sysdate + p_seconds/86400; l_name varchar2(100);
begin
  dbms_application_info.set_module('LEGACY_APP', 'get_product');
  while sysdate < l_end loop
    execute immediate 'select name from products where product_id = '
      || trunc(dbms_random.value(1, 2001)) into l_name;
  end loop;
end;
/

-- WAIT: commit after every row (log file sync).
create or replace procedure rudemo.w_commit_row(p_seconds number) as
  l_end date := sysdate + p_seconds/86400;
begin
  dbms_application_info.set_module('ORDER_API', 'event_insert');
  while sysdate < l_end loop
    insert into order_events values (event_seq.nextval, systimestamp, 'order event');
    commit;
  end loop;
end;
/

-- LOCK: a batch holds account 1 for 25 seconds at a time ...
create or replace procedure rudemo.w_lock_holder(p_seconds number) as
  l_end date := sysdate + p_seconds/86400;
begin
  dbms_application_info.set_module('NIGHTLY_BATCH', 'hold_account_1');
  while sysdate < l_end loop
    update accounts set balance = balance - 1 where account_id = 1;
    dbms_session.sleep(25);
    commit;
    dbms_session.sleep(2);
  end loop;
end;
/

-- ... while apps keep trying to update the same row (enq: TX - row lock contention).
create or replace procedure rudemo.w_lock_waiter(p_seconds number, p_module varchar2) as
  l_end date := sysdate + p_seconds/86400;
begin
  dbms_application_info.set_module(p_module, 'update_account_1');
  while sysdate < l_end loop
    update accounts set balance = balance + 1 where account_id = 1;
    commit;
  end loop;
end;
/

-- DEADLOCK: two sessions lock accounts 10 and 11 in opposite order (ORA-00060).
create or replace procedure rudemo.w_deadlock(p_seconds number, p_first number, p_second number) as
  l_end date := sysdate + p_seconds/86400;
  e_deadlock exception; pragma exception_init(e_deadlock, -60);
begin
  dbms_application_info.set_module('PAYMENTS', 'transfer_'||p_first||'_to_'||p_second);
  while sysdate < l_end loop
    begin
      update accounts set balance = balance - 5 where account_id = p_first;
      dbms_session.sleep(3);
      update accounts set balance = balance + 5 where account_id = p_second;
      commit;
    exception when e_deadlock then
      rollback;
    end;
    rollback;
    dbms_session.sleep(90);
  end loop;
end;
/

-- Healthy contrast: bind variables + primary key lookup.
create or replace procedure rudemo.w_good_binds(p_seconds number) as
  l_end date := sysdate + p_seconds/86400; l_name varchar2(100);
begin
  dbms_application_info.set_module('CUSTOMER_API', 'get_product');
  while sysdate < l_end loop
    select name into l_name from products where product_id = trunc(dbms_random.value(1, 2001));
  end loop;
end;
/
show errors
select object_name, status from dba_objects where owner='RUDEMO' and object_type='PROCEDURE' order by 1;
exit

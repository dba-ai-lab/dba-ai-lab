-- One row by index: the trip from the "Crystal B-tree" Short, run for real.
-- Oracle 19c / 23ai / 26ai. Run in a scratch schema (it creates and drops its own table).
-- sqlplus or SQLcl:  @one-row-by-index.sql

set echo on feedback on lines 200 pages 100 serveroutput off

-- 1. A table big enough to need a 3-level index (root -> branch -> leaf)
create table qj_employees (
  employee_id number       constraint qj_employees_pk primary key,
  first_name  varchar2(20),
  last_name   varchar2(25),
  job_id      varchar2(10),
  salary      number(8,2)
);

insert /*+ append */ into qj_employees
select level, 'First' || level, 'Last' || level,
       case mod(level, 4) when 0 then 'IT_PROG' when 1 then 'SA_REP' when 2 then 'ST_CLERK' else 'AD_VP' end,
       round(dbms_random.value(3000, 24000), 2)
from   dual connect by level <= 1000000;
commit;

exec dbms_stats.gather_table_stats(user, 'QJ_EMPLOYEES', cascade => true)

-- 2. BLEVEL = branch levels above the leaves; 2 means root -> branch -> leaf
select index_name, blevel, leaf_blocks, num_rows
from   user_indexes where index_name = 'QJ_EMPLOYEES_PK';

-- 3. The query, with row source statistics on
select /*+ gather_plan_statistics */ employee_id, first_name, last_name, salary
from   qj_employees where employee_id = 100;

-- 4. Plan + buffers actually read: expect INDEX UNIQUE SCAN, then TABLE ACCESS BY INDEX ROWID
select * from table(dbms_xplan.display_cursor(format => 'ALLSTATS LAST'));

-- 5. The ROWID is the address: object, file, block, row
select rowid,
       dbms_rowid.rowid_object(rowid)       as data_object,
       dbms_rowid.rowid_relative_fno(rowid) as rel_file,
       dbms_rowid.rowid_block_number(rowid) as block_no,
       dbms_rowid.rowid_row_number(rowid)   as row_no
from   qj_employees where employee_id = 100;

-- 6. Clean up
drop table qj_employees purge;

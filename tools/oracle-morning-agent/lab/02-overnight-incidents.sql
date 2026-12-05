-- What "happened overnight": a developer drops a column, two nightly jobs fail,
-- the import hits a full tablespace, and stats go stale.
whenever sqlerror continue
alter session set container = FREEPDB1;
alter session set current_schema = parksys;

-- 1) "cleanup" release drops a column the billing package still reads -> package body INVALID
alter table payments set unused column card_ref;
alter table payments drop unused columns;

-- 2) scheduler jobs (owned by PARKSYS)
begin
  dbms_scheduler.create_job(job_name => 'PARKSYS.NIGHTLY_SETTLEMENT', job_type => 'PLSQL_BLOCK',
    job_action => 'begin parksys.park_billing.settle_day(trunc(sysdate)-1); end;',
    enabled => false, auto_drop => false, comments => 'Daily card settlement for the city finance team');
  dbms_scheduler.create_job(job_name => 'PARKSYS.PAYMENT_IMPORT', job_type => 'PLSQL_BLOCK',
    job_action => q'[begin
      insert into parksys.payments
      select 900000 + level, mod(level, 640)+1, 'DE-'||level, sysdate - level/86400, 30, 1.20, 'APP'
      from dual connect by level <= 400000;
      commit; end;]',
    enabled => false, auto_drop => false, comments => 'Imports app payments from the mobile provider');
end;
/
exec dbms_scheduler.run_job('PARKSYS.PAYMENT_IMPORT', use_current_session => false)
exec dbms_scheduler.run_job('PARKSYS.NIGHTLY_SETTLEMENT', use_current_session => false)

-- 3) a "purge" deletes June payments: frees no tablespace space, but makes PAYMENTS stats stale
delete from payments where paid_at < date '2026-06-25';
commit;
exec dbms_stats.flush_database_monitoring_info
exit

-- One app session: runs hotelapp.run_app for 20 minutes. Start 3 of them in the background:
--   docker cp lab\04_run_app.sql oracle-free:/tmp/run_app.sql
--   1..3 | ForEach-Object { docker exec -d oracle-free bash -c "sqlplus -s / as sysdba @/tmp/run_app.sql" }
-- (Scheduler jobs would queue one after the other: the Free image runs with job_queue_processes = 1.)
alter session set container = FREEPDB1;
exec hotelapp.run_app(20)
exit

-- Removes everything this lab created. Make sure run_workload.sh has finished (or wait for it).
alter session set container = FREEPDB1;
drop user awrdemo cascade;

-- Only needed if you ran the "15 min / 30 days" prompt: put the AWR settings back to the defaults
-- (60 minutes interval, 8 days retention = 11520 minutes).
begin
  dbms_workload_repository.modify_snapshot_settings(interval => 60, retention => 8 * 24 * 60);
end;
/
exit

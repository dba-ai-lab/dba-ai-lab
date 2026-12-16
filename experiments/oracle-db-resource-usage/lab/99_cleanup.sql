-- Removes everything this lab created: stop the workload first (04_stop_workload.sql).
alter session set container = FREEPDB1;
drop user rudemo cascade;
exit

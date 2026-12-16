#!/bin/bash
# Starts the background workload inside the oracle-free container (13 busy RUDEMO sessions, 3 idle ones).
# Usage: bash run_workload.sh <seconds>      (default 3600 = 60 min)
# Stop early: sqlplus -s / as sysdba @04_stop_workload.sql
SECS=${1:-3600}
CONN="rudemo/\"$(cat /tmp/rudemo_lab/.rudemo_pwd)\"@//localhost:1521/FREEPDB1"   # password made by setup.sh
cd /tmp/rudemo_lab

snap() {
sqlplus -s / as sysdba <<SQL
set heading off feedback off
var id number
exec :id := dbms_workload_repository.create_snapshot();
select 'SNAP_ID='||:id||' at '||to_char(systimestamp,'YYYY-MM-DD HH24:MI:SS') from dual;
SQL
}
run() { echo "exec $1" | sqlplus -s "$CONN" > /tmp/rudemo_lab/log_$2.txt 2>&1 & }

snap | tee begin_snap.txt
run "rudemo.w_cpu_plsql($SECS)"                 cpu1
run "rudemo.w_cpu_sql($SECS)"                   cpu2
run "rudemo.w_pga_collection($SECS)"            pga1
run "rudemo.w_sort_rank($SECS)"                 sort1
run "rudemo.w_io_scan($SECS)"                   io1
run "rudemo.w_literals($SECS)"                  lit1
run "rudemo.w_commit_row($SECS)"                com1
run "rudemo.w_lock_holder($SECS)"               lh
run "rudemo.w_lock_waiter($SECS,'WEB_APP')"     lw1
run "rudemo.w_lock_waiter($SECS,'MOBILE_APP')"  lw2
run "rudemo.w_deadlock($SECS,10,11)"            dl1
sleep 1
run "rudemo.w_deadlock($SECS,11,10)"            dl2
run "rudemo.w_good_binds($SECS)"                good
# Idle connections (status INACTIVE): sqlplus waits on an open stdin.
for i in 1 2 3; do (sleep $SECS | sqlplus -s "$CONN" > /dev/null 2>&1 &); done
# AWR snapshot every 15 minutes while the workload runs.
( n=$((SECS/900)); for i in $(seq 1 $n); do sleep 900; snap >> mid_snaps.txt; done ) &
wait
snap | tee end_snap.txt
echo DONE

#!/bin/bash
# Runs the planted AWRDEMO workload for N seconds (7 sessions). Runs inside the oracle-free container.
# Usage: bash run_workload.sh <seconds>      (default 600 = 10 min)
# AWR snapshots are NOT taken here: you (or the AI) take them around the run, see README.
SECS=${1:-600}
cd /tmp/awrdemo_lab
CONN="awrdemo/\"$(cat /tmp/awrdemo_lab/.awrdemo_pwd)\"@//localhost:1521/FREEPDB1"   # password made by setup.sh
run() { echo "exec $1($SECS)" | sqlplus -s "$CONN" > /tmp/awrdemo_lab/log_$2.txt 2>&1 & }
run awrdemo.w_report_literals r1
run awrdemo.w_report_literals r2
run awrdemo.w_oltp_commit     o1
run awrdemo.w_oltp_commit     o2
run awrdemo.w_lock_holder     l1
run awrdemo.w_lock_waiter     l2
run awrdemo.w_good_binds      g1
wait
echo "DONE $(date '+%F %T')"

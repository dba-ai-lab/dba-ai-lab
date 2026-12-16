#!/bin/bash
# Creates the lab user RUDEMO (random password), its tables and the workload procedures.
# Runs inside the oracle-free container as the oracle OS user; connects "/ as sysdba", so you type no password.
# Usage (from this folder, see README):  docker cp . oracle-free:/tmp/rudemo_lab
#                                        docker exec oracle-free bash /tmp/rudemo_lab/setup.sh
set -e
cd /tmp/rudemo_lab
umask 077
# Random password, letters and digits only. It never leaves the container.
PW="R$(head -c 512 /dev/urandom | tr -dc 'A-Za-z0-9' | head -c 20)"
printf '%s' "$PW" > .rudemo_pwd
sqlplus -s / as sysdba @01_setup_rudemo.sql "$PW"
sqlplus -s / as sysdba @02_workload_procs.sql
echo "SETUP DONE"

#!/bin/bash
# Creates the lab user AWRDEMO (random password), its tables and the workload procedures.
# Runs inside the oracle-free container as the oracle OS user; connects "/ as sysdba", so you type no password.
# Usage (from this folder, see README):  docker cp . oracle-free:/tmp/awrdemo_lab
#                                        docker exec oracle-free bash /tmp/awrdemo_lab/setup.sh
set -e
cd /tmp/awrdemo_lab
umask 077
# Random password, letters and digits only. It never leaves the container.
PW="A$(head -c 512 /dev/urandom | tr -dc 'A-Za-z0-9' | head -c 20)"
printf '%s' "$PW" > .awrdemo_pwd
chmod 600 .awrdemo_pwd
sqlplus -s / as sysdba @01_setup_awrdemo.sql "$PW"
sqlplus -s / as sysdba @02_workload_procs.sql
echo "SETUP DONE"

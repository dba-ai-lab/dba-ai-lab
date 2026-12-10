#!/bin/bash
# sqlcmd as sa inside the container; the password comes from the container env, never from the host.
SQLCMDPASSWORD="$MSSQL_SA_PASSWORD" exec /opt/mssql-tools18/bin/sqlcmd -C -S localhost -U sa "$@"

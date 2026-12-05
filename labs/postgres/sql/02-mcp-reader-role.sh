#!/bin/bash
# Creates the read-only role the MCP server logs in with.
# The password comes from the container environment (.env), never from a file in git.
set -euo pipefail
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname labdb -v pw="$MCP_READER_PASSWORD" <<'SQL'
CREATE ROLE mcp_reader LOGIN PASSWORD :'pw' CONNECTION LIMIT 5;
GRANT CONNECT ON DATABASE labdb TO mcp_reader;
GRANT pg_read_all_data TO mcp_reader;   -- read every table, write nothing
GRANT pg_monitor TO mcp_reader;         -- pg_stat_* views and pg_stat_statements
ALTER ROLE mcp_reader SET default_transaction_read_only = on;
ALTER ROLE mcp_reader SET statement_timeout = '30s';
ALTER ROLE mcp_reader SET search_path = library, public;
SQL

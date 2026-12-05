-- Quick health check of the lab database.
SELECT relname AS table, n_live_tup AS rows,
       pg_size_pretty(pg_total_relation_size(relid)) AS size
FROM pg_stat_user_tables ORDER BY n_live_tup DESC;
SELECT extname, extversion FROM pg_extension ORDER BY 1;
SELECT rolname, rolconfig FROM pg_roles WHERE rolname = 'mcp_reader';

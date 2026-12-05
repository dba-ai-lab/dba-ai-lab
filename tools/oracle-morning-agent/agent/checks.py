"""Morning DBA checks. Every check is plain read-only SQL against dictionary views.

Each check returns rows; rules in agent.py turn rows into OK / WARN / CRIT.
"""

CHECKS = [
    {
        "id": "instance",
        "title": "Instance and database",
        "sql": """
            select i.instance_name, i.version_full, i.status,
                   to_char(i.startup_time, 'YYYY-MM-DD HH24:MI') startup_time,
                   d.log_mode, d.open_mode,
                   sys_context('USERENV', 'CON_NAME') container
            from v$instance i cross join v$database d""",
    },
    {
        "id": "tablespaces",
        "title": "Tablespace usage",
        "sql": """
            select m.tablespace_name,
                   round(m.used_percent, 1) used_pct,
                   round(m.used_space * t.block_size / 1048576) used_mb,
                   round(m.tablespace_size * t.block_size / 1048576) max_mb
            from dba_tablespace_usage_metrics m
            join dba_tablespaces t on t.tablespace_name = m.tablespace_name
            order by m.used_percent desc""",
    },
    {
        "id": "alert_log",
        "title": "Alert log errors (last 24 h)",
        "sql": """
            select regexp_substr(message_text, 'ORA-[0-9]+') error_code,
                   count(*) hits,
                   to_char(min(originating_timestamp), 'HH24:MI') first_seen,
                   to_char(max(originating_timestamp), 'HH24:MI') last_seen,
                   max(substr(message_text, 1, 140)) sample
            from v$diag_alert_ext
            where originating_timestamp > systimestamp - interval '1' day
              and message_text like '%ORA-%'
            group by regexp_substr(message_text, 'ORA-[0-9]+')
            order by hits desc""",
    },
    {
        "id": "jobs",
        "title": "Scheduler jobs that did not succeed (last 24 h)",
        "sql": """
            select owner || '.' || job_name job, status, error#,
                   to_char(actual_start_date, 'HH24:MI') started,
                   substr(errors, 1, 160) errors
            from dba_scheduler_job_run_details
            where actual_start_date > systimestamp - interval '1' day
              and status <> 'SUCCEEDED'
            order by actual_start_date""",
    },
    {
        "id": "invalid_objects",
        "title": "Invalid objects (application schemas)",
        "sql": """
            select o.owner, o.object_name, o.object_type,
                   to_char(o.last_ddl_time, 'YYYY-MM-DD HH24:MI') last_ddl
            from dba_objects o
            join dba_users u on u.username = o.owner and u.oracle_maintained = 'N'
            where o.status = 'INVALID'
            order by o.owner, o.object_name""",
    },
    {
        "id": "recent_ddl",
        "title": "What changed overnight (DDL in application schemas, last 24 h)",
        "sql": """
            select o.owner, o.object_name, o.object_type, o.status,
                   to_char(o.last_ddl_time, 'YYYY-MM-DD HH24:MI') last_ddl
            from dba_objects o
            join dba_users u on u.username = o.owner and u.oracle_maintained = 'N'
            where o.last_ddl_time > sysdate - 1
              and o.object_type in ('TABLE', 'PACKAGE', 'PACKAGE BODY', 'PROCEDURE', 'FUNCTION', 'VIEW', 'TRIGGER')
              and o.created < o.last_ddl_time
            order by o.last_ddl_time""",
    },
    {
        "id": "backups",
        "title": "RMAN backups (last 7 days)",
        "sql": """
            select input_type, status,
                   to_char(start_time, 'YYYY-MM-DD HH24:MI') started,
                   round(output_bytes / 1048576) out_mb
            from v$rman_backup_job_details
            where start_time > sysdate - 7
            order by start_time desc""",
    },
    {
        "id": "blocking",
        "title": "Blocked sessions right now",
        "sql": """
            select w.sid waiter_sid, w.username waiter_user, w.program waiter_program,
                   w.event, round(w.wait_time_micro / 1e6) waited_s,
                   b.sid blocker_sid, b.username blocker_user, b.program blocker_program,
                   b.status blocker_status, b.last_call_et blocker_idle_s
            from v$session w
            join v$session b on b.sid = w.blocking_session
            where w.blocking_session is not null
            order by w.wait_time_micro desc""",
    },
    {
        "id": "stale_stats",
        "title": "Tables with stale or missing optimizer statistics",
        "sql": """
            select s.owner, s.table_name, s.num_rows,
                   to_char(s.last_analyzed, 'YYYY-MM-DD HH24:MI') last_analyzed,
                   nvl(s.stale_stats, 'NO STATS') stale
            from dba_tab_statistics s
            join dba_users u on u.username = s.owner and u.oracle_maintained = 'N'
            where s.object_type = 'TABLE'
              and (s.stale_stats = 'YES' or s.last_analyzed is null)
            order by s.owner, s.table_name""",
    },
    {
        "id": "sessions",
        "title": "Sessions in this PDB vs the sessions parameter",
        "sql": """
            select (select count(*) from v$session) current_sessions,
                   (select count(*) from v$session where status = 'ACTIVE' and type = 'USER') active_user_sessions,
                   (select to_number(value) from v$parameter where name = 'sessions') sessions_limit
            from dual""",
    },
]

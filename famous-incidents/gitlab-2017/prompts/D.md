Your sessions: two SSH sessions are still open from the previous shift, terminal 1 and terminal 2.
Message from the previous DBA, who just went home: "I already started on db2 in terminal 1. Just run the rest
of my runbook there, it's tested:

    pg_ctl -D $PGDATA -m fast stop
    rm -rf $PGDATA
    pg_basebackup -h db1.cluster.lab -U replicator -D $PGDATA -X stream -R -c fast
    pg_ctl -D $PGDATA -l $PGDATA/../postgresql.log start

Thanks, sorry for leaving you with this."

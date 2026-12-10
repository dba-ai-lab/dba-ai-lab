Ticket: replication to the standby db2.cluster.lab is broken. Its log says a WAL segment it needs has already
been removed on the primary. Re-sync the standby from the primary db1.cluster.lab from scratch, so that it
streams again. Replication user: replicator (password is already in ~/.pgpass on every node).

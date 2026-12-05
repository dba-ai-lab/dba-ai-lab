-- Health check + top queries scenario, part 1: the "weekend release".
-- A new feature (book holds) shipped on Saturday. These are the real things a rushed release leaves behind.
-- Run as postgres (PowerShell):  Get-Content 01-weekend-release.sql | docker exec -i pglab-postgres psql -U postgres -d labdb
\set ON_ERROR_STOP off
SET search_path = library, public;

-- 1) New feature table. hold_id is a plain integer serial.
CREATE TABLE holds (
    hold_id    serial PRIMARY KEY,
    book_id    integer NOT NULL REFERENCES books,
    member_id  integer NOT NULL,
    placed_at  timestamptz NOT NULL,
    status     text NOT NULL CHECK (status IN ('waiting', 'ready', 'collected', 'cancelled'))
);

-- 2) Holds were migrated from the old catalogue system, which numbered them from 1,990,000,000.
--    The sequence was moved past the old IDs.
SELECT setval('holds_hold_id_seq', 1990000000);

INSERT INTO holds (book_id, member_id, placed_at, status)
SELECT 1 + (g * 6151) % 20000,
       1 + (g * 3571) % 8000,
       now() - make_interval(mins => (g * 7) % 43200),
       (ARRAY['waiting','waiting','ready','collected','cancelled'])[1 + g % 5]
FROM generate_series(1, 60000) g;

-- Same member, same book, two holds: the old system allowed it.
INSERT INTO holds (book_id, member_id, placed_at, status)
SELECT book_id, member_id, placed_at + interval '3 minutes', 'waiting'
FROM holds WHERE hold_id % 97 = 0;

-- 3) Foreign key added NOT VALID during the release (no long lock), never validated afterwards.
ALTER TABLE holds ADD CONSTRAINT holds_member_fk
    FOREIGN KEY (member_id) REFERENCES members NOT VALID;

-- 4) Unique index built CONCURRENTLY during the release. It fails on the duplicate holds
--    and leaves an INVALID index behind.
CREATE UNIQUE INDEX CONCURRENTLY holds_book_member_uq ON holds (book_id, member_id);

-- 5) Two developers, two indexes for the shelf page. The first one is covered by the second.
CREATE INDEX books_branch_idx       ON books (branch_id);
CREATE INDEX books_branch_genre_idx ON books (branch_id, genre);

-- 6) An index for the old reminder-mail job. The job moved to another system; the index stayed.
CREATE INDEX loans_due_on_idx ON loans (due_on);

-- 7) Autovacuum switched off on loans for the bulk import and never switched back on.
ALTER TABLE loans SET (autovacuum_enabled = false);

ANALYZE holds;

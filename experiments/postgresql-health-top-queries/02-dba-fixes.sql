-- Health check + top queries scenario, part 2: what the DBA changed after reading the AI's findings.
-- The AI only read (mcp_reader, restricted mode). Every line here was run by the DBA.
\set ON_ERROR_STOP on
\timing on
SET search_path = library, public;

-- Leftovers from the release: invalid index, covered duplicate, unused index that blocks HOT updates.
DROP INDEX CONCURRENTLY holds_book_member_uq;
DROP INDEX CONCURRENTLY books_branch_idx;
DROP INDEX CONCURRENTLY loans_due_on_idx;

-- No orphan rows (checked by the AI), so the foreign key can be validated.
ALTER TABLE holds VALIDATE CONSTRAINT holds_member_fk;

-- 92.7 % of the integer range used: move hold_id and its sequence to bigint.
ALTER TABLE holds ALTER COLUMN hold_id TYPE bigint;
ALTER SEQUENCE holds_hold_id_seq AS bigint;

-- Top queries: partial indexes, smaller than the advisor's suggestions and an exact match.
CREATE INDEX CONCURRENTLY loans_open_member_idx ON loans (member_id) WHERE returned_on IS NULL;
CREATE INDEX CONCURRENTLY holds_waiting_book_idx ON holds (book_id, placed_at) WHERE status = 'waiting';

-- Autovacuum back on, then clean up what piled up.
ALTER TABLE loans RESET (autovacuum_enabled);
VACUUM (ANALYZE) loans;
ANALYZE holds;

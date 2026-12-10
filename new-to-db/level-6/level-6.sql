-- New to DB? level-6: the practice incident from the blog post.
-- Run start.sql first: it loads the level 4 data and the index.

-- Make it slow again.
DROP INDEX loans_member_id_idx;

-- 1. Measure and save this output for the Explainer.
EXPLAIN ANALYZE SELECT * FROM loans WHERE member_id = 4242;

-- 3. The fix you write yourself (ask the Reviewer first).
CREATE INDEX loans_member_id_idx ON loans(member_id);

-- 4. Measure again.
EXPLAIN ANALYZE SELECT * FROM loans WHERE member_id = 4242;

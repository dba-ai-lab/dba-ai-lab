-- Branch shelf page: how many books of one genre does this branch have?
\set br random(1, 5)
\set g random(0, 7)
SELECT count(*)
FROM library.books
WHERE branch_id = :br
  AND genre = (ARRAY['fiction','history','science','children','crime','poetry','technology','travel'])[:g + 1];

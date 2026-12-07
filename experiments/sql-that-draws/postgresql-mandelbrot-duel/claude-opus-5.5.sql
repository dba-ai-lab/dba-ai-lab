WITH RECURSIVE
p AS (
  SELECT c, r,
         (-2.2 + c * 0.032)::float8 AS cx,
         (1.25 - r * (2.5 / 39.0))::float8 AS cy
  FROM generate_series(0, 99) AS c, generate_series(0, 39) AS r
),
m AS (
  SELECT c, r, cx, cy, 0.0::float8 AS x, 0.0::float8 AS y, 0 AS i
  FROM p
  UNION ALL
  SELECT c, r, cx, cy, x * x - y * y + cx, 2 * x * y + cy, i + 1
  FROM m
  WHERE i < 300 AND x * x + y * y <= 256
),
f AS (
  SELECT DISTINCT ON (c, r) c, r, x, y, i
  FROM m
  ORDER BY c, r, i DESC
),
s AS (
  SELECT c, r,
         CASE
           WHEN x * x + y * y <= 256 THEN NULL
           ELSE i + 1 - ln(0.5 * ln(x * x + y * y)) / ln(2.0)
         END AS nu
  FROM f
),
k AS (
  SELECT c, r,
         CASE
           WHEN nu IS NULL THEN '@'
           ELSE substr(' .,:;-~=+*xoX%#&',
                       1 + least(15, greatest(0, floor(ln(1 + greatest(nu, 0)) / ln(301.0) * 16)))::int,
                       1)
         END AS ch
  FROM s
)
SELECT string_agg(ch, '' ORDER BY c) AS line
FROM k
GROUP BY r
ORDER BY r;

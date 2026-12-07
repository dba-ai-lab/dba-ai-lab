-- A maze that builds and solves itself, in ONE PostgreSQL query.
-- 40 x 22 cells, cell number k = y * 40 + x.
-- carve: depth-first "recursive backtracker" with a stack kept in a string ('|kkk|kkk|...', top first).
-- solve: walk the finished maze from the top-left cell and keep the path to the bottom-right one.
WITH RECURSIVE
dirs (d, dx, dy) AS (VALUES (0, 0, -1), (1, 1, 0), (2, 0, 1), (3, -1, 0)),
carve (step, cur, prev, stack, seen) AS (
  SELECT 0, 0, -1, '|000|'::text, '1' || repeat('0', 879)
  UNION ALL
  SELECT c.step + 1,
         COALESCE(m.nk, NULLIF(substr(c.stack, 6, 3), '')::int),
         CASE WHEN m.nk IS NULL THEN -1 ELSE c.cur END,
         CASE WHEN m.nk IS NULL THEN substr(c.stack, 5) ELSE '|' || lpad(m.nk::text, 3, '0') || c.stack END,
         CASE WHEN m.nk IS NULL THEN c.seen ELSE overlay(c.seen PLACING '1' FROM m.nk + 1 FOR 1) END
  FROM carve c
  LEFT JOIN LATERAL (                        -- a random unvisited neighbour, or nothing (then step back)
    SELECT n.y * 40 + n.x AS nk
    FROM (SELECT d, c.cur % 40 + dx AS x, c.cur / 40 + dy AS y,
                 ((c.step * 7919 + c.cur * 104729) % 10007 * 4 + d) % 10007 AS h   -- pseudo-random
          FROM dirs) n
    WHERE n.x BETWEEN 0 AND 39 AND n.y BETWEEN 0 AND 21
      AND substr(c.seen, n.y * 40 + n.x + 1, 1) = '0'
    ORDER BY n.h * n.h % 10007, n.d
    LIMIT 1
  ) m ON true
  WHERE c.stack <> '|'
),
edges (a, b) AS (
  SELECT prev, cur FROM carve WHERE prev >= 0
  UNION ALL
  SELECT cur, prev FROM carve WHERE prev >= 0
),
solve (k, parent, path) AS (
  SELECT 0, -1, '|000|'::text
  UNION ALL
  SELECT e.b, s.k, s.path || lpad(e.b::text, 3, '0') || '|'
  FROM solve s JOIN edges e ON e.a = s.k AND e.b <> s.parent
),
route (path) AS (SELECT path FROM solve WHERE k = 879),
grid (r, c, k1, k2) AS (                     -- 45 x 81 characters: walls, cells and the gaps between them
  SELECT r, c,
         CASE WHEN r = 1 AND c = 0 THEN 0 WHEN r = 43 AND c = 80 THEN 879
              WHEN r % 2 = 1 AND c % 2 = 1 THEN r / 2 * 40 + c / 2
              WHEN r % 2 = 1 AND c % 2 = 0 AND c BETWEEN 2 AND 78 THEN r / 2 * 40 + c / 2 - 1
              WHEN r % 2 = 0 AND c % 2 = 1 AND r BETWEEN 2 AND 42 THEN (r / 2 - 1) * 40 + c / 2 END,
         CASE WHEN r = 1 AND c = 0 THEN 0 WHEN r = 43 AND c = 80 THEN 879
              WHEN r % 2 = 1 AND c % 2 = 1 THEN r / 2 * 40 + c / 2
              WHEN r % 2 = 1 AND c % 2 = 0 AND c BETWEEN 2 AND 78 THEN r / 2 * 40 + c / 2
              WHEN r % 2 = 0 AND c % 2 = 1 AND r BETWEEN 2 AND 42 THEN r / 2 * 40 + c / 2 END
  FROM generate_series(0, 44) r, generate_series(0, 80) c
)
SELECT string_agg(
         CASE WHEN g.k1 IS NULL THEN '##'
              WHEN g.k1 <> g.k2 AND NOT EXISTS (SELECT 1 FROM edges e WHERE e.a = g.k1 AND e.b = g.k2) THEN '##'
              WHEN position('|' || lpad(g.k1::text, 3, '0') || '|' IN t.path) > 0
               AND position('|' || lpad(g.k2::text, 3, '0') || '|' IN t.path) > 0 THEN '()'
              ELSE '  ' END, '' ORDER BY g.c) AS maze
FROM grid g CROSS JOIN route t
GROUP BY g.r
ORDER BY g.r;

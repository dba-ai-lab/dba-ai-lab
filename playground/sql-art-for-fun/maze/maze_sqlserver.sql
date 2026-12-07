-- A maze that builds and solves itself, in ONE SQL Server query.
-- 40 x 22 cells, cell number k = y * 40 + x.
-- No TOP in a recursive CTE (Msg 461): ROW_NUMBER() inside the OUTER APPLY, rn = 1 outside it.
-- No subquery inside STRING_AGG (Msg 130): the characters are picked in their own CTE first.
WITH dirs (d, dx, dy) AS (SELECT * FROM (VALUES (0, 0, -1), (1, 1, 0), (2, 0, 1), (3, -1, 0)) v (d, dx, dy)),
carve (step, cur, prev, stack, seen) AS (
  SELECT 0, 0, -1, CAST('|000|' AS varchar(4000)), CAST('1' + REPLICATE('0', 879) AS varchar(880))
  UNION ALL
  SELECT c.step + 1,
         COALESCE(m.nk, CAST(NULLIF(SUBSTRING(c.stack, 6, 3), '') AS int)),
         CASE WHEN m.nk IS NULL THEN -1 ELSE c.cur END,
         CAST(CASE WHEN m.nk IS NULL THEN SUBSTRING(c.stack, 5, 4000)
                   ELSE '|' + RIGHT('00' + CAST(m.nk AS varchar(3)), 3) + c.stack END AS varchar(4000)),
         CAST(CASE WHEN m.nk IS NULL THEN c.seen ELSE STUFF(c.seen, m.nk + 1, 1, '1') END AS varchar(880))
  FROM carve c
  OUTER APPLY (                              -- a random unvisited neighbour, or nothing (then step back)
    SELECT n.y * 40 + n.x AS nk, ROW_NUMBER() OVER (ORDER BY n.h * n.h % 10007, n.d) AS rn
    FROM (SELECT d, c.cur % 40 + dx AS x, c.cur / 40 + dy AS y,
                 ((c.step * 7919 + c.cur * 104729) % 10007 * 4 + d) % 10007 AS h   -- pseudo-random
          FROM dirs) n
    WHERE n.x BETWEEN 0 AND 39 AND n.y BETWEEN 0 AND 21
      AND SUBSTRING(c.seen, n.y * 40 + n.x + 1, 1) = '0'
  ) m
  WHERE c.stack <> '|' AND (m.rn = 1 OR m.rn IS NULL)
),
edges (a, b) AS (
  SELECT prev, cur FROM carve WHERE prev >= 0
  UNION ALL
  SELECT cur, prev FROM carve WHERE prev >= 0
),
solve (k, parent, path) AS (
  SELECT 0, -1, CAST('|000|' AS varchar(4000))
  UNION ALL
  SELECT e.b, s.k, CAST(s.path + RIGHT('00' + CAST(e.b AS varchar(3)), 3) + '|' AS varchar(4000))
  FROM solve s JOIN edges e ON e.a = s.k AND e.b <> s.parent
),
route (path) AS (SELECT path FROM solve WHERE k = 879),
grid (r, c, k1, k2) AS (                     -- 45 x 81 characters: walls, cells and the gaps between them
  SELECT r.value, c.value,
         CASE WHEN r.value = 1 AND c.value = 0 THEN 0 WHEN r.value = 43 AND c.value = 80 THEN 879
              WHEN r.value % 2 = 1 AND c.value % 2 = 1 THEN r.value / 2 * 40 + c.value / 2
              WHEN r.value % 2 = 1 AND c.value % 2 = 0 AND c.value BETWEEN 2 AND 78 THEN r.value / 2 * 40 + c.value / 2 - 1
              WHEN r.value % 2 = 0 AND c.value % 2 = 1 AND r.value BETWEEN 2 AND 42 THEN (r.value / 2 - 1) * 40 + c.value / 2 END,
         CASE WHEN r.value = 1 AND c.value = 0 THEN 0 WHEN r.value = 43 AND c.value = 80 THEN 879
              WHEN r.value % 2 = 1 AND c.value % 2 = 1 THEN r.value / 2 * 40 + c.value / 2
              WHEN r.value % 2 = 1 AND c.value % 2 = 0 AND c.value BETWEEN 2 AND 78 THEN r.value / 2 * 40 + c.value / 2
              WHEN r.value % 2 = 0 AND c.value % 2 = 1 AND r.value BETWEEN 2 AND 42 THEN r.value / 2 * 40 + c.value / 2 END
  FROM GENERATE_SERIES(0, 44) r CROSS JOIN GENERATE_SERIES(0, 80) c
),
pic (r, c, ch) AS (                         -- Msg 130: no subquery inside STRING_AGG, so pick each character first
  SELECT g.r, g.c,
         CASE WHEN g.k1 IS NULL THEN '##'
              WHEN g.k1 <> g.k2 AND NOT EXISTS (SELECT 1 FROM edges e WHERE e.a = g.k1 AND e.b = g.k2) THEN '##'
              WHEN CHARINDEX('|' + RIGHT('00' + CAST(g.k1 AS varchar(3)), 3) + '|', t.path) > 0
               AND CHARINDEX('|' + RIGHT('00' + CAST(g.k2 AS varchar(3)), 3) + '|', t.path) > 0 THEN '()'
              ELSE '  ' END
  FROM grid g CROSS JOIN route t
)
SELECT STRING_AGG(ch, '') WITHIN GROUP (ORDER BY c) AS maze
FROM pic
GROUP BY r
ORDER BY r
OPTION (MAXRECURSION 0);

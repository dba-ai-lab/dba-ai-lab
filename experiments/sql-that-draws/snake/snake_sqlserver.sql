-- Snake that plays itself, in ONE SQL Server query.
-- No TOP (Msg 461) and no COUNT (Msg 467) in a recursive CTE: ROW_NUMBER() + CASE sums instead.
WITH dirs (d, dx, dy) AS (SELECT * FROM (VALUES (0, 0, -1), (1, 1, 0), (2, 0, 1), (3, -1, 0)) v (d, dx, dy)),
game (step, hx, hy, body, ax, ay, score) AS (
  SELECT 0, 4, 8, CAST('|0408|0308|0208|' AS varchar(2000)), 17, 0, 0
  UNION ALL
  SELECT g.step + 1, m.nx, m.ny,
         CAST('|' + m.code + CASE WHEN m.eat = 1 THEN g.body ELSE LEFT(g.body, LEN(g.body) - 5) END AS varchar(2000)),
         CASE WHEN m.eat = 1 THEN a.x ELSE g.ax END,
         CASE WHEN m.eat = 1 THEN a.y ELSE g.ay END,
         g.score + m.eat
  FROM game g
  CROSS APPLY (                              -- pick the move: safe, not a dead end, closest to the apple
    SELECT n.nx, n.ny, n.code,
           CASE WHEN n.nx = g.ax AND n.ny = g.ay THEN 1 ELSE 0 END AS eat,
           ROW_NUMBER() OVER (ORDER BY
             CASE WHEN (CASE WHEN n.ny > 0  AND CHARINDEX('|' + RIGHT('0' + CAST(n.nx AS varchar(2)), 2) + RIGHT('0' + CAST(n.ny - 1 AS varchar(2)), 2) + '|', n.nb) = 0 THEN 1 ELSE 0 END
                      + CASE WHEN n.nx < 23 AND CHARINDEX('|' + RIGHT('0' + CAST(n.nx + 1 AS varchar(2)), 2) + RIGHT('0' + CAST(n.ny AS varchar(2)), 2) + '|', n.nb) = 0 THEN 1 ELSE 0 END
                      + CASE WHEN n.ny < 15 AND CHARINDEX('|' + RIGHT('0' + CAST(n.nx AS varchar(2)), 2) + RIGHT('0' + CAST(n.ny + 1 AS varchar(2)), 2) + '|', n.nb) = 0 THEN 1 ELSE 0 END
                      + CASE WHEN n.nx > 0  AND CHARINDEX('|' + RIGHT('0' + CAST(n.nx - 1 AS varchar(2)), 2) + RIGHT('0' + CAST(n.ny AS varchar(2)), 2) + '|', n.nb) = 0 THEN 1 ELSE 0 END) = 0
                  THEN 1000 ELSE 0 END
             + ABS(n.nx - g.ax) + ABS(n.ny - g.ay), n.d) AS rn
    FROM (SELECT d, nx, ny, code, '|' + code + LEFT(g.body, LEN(g.body) - 5) AS nb
          FROM (SELECT d, g.hx + dx AS nx, g.hy + dy AS ny,
                       RIGHT('0' + CAST(g.hx + dx AS varchar(2)), 2) + RIGHT('0' + CAST(g.hy + dy AS varchar(2)), 2) AS code
                FROM dirs) c) n
    WHERE n.nx BETWEEN 0 AND 23 AND n.ny BETWEEN 0 AND 15
      AND CHARINDEX('|' + n.code + '|', LEFT(g.body, LEN(g.body) - 5)) = 0
  ) m
  CROSS APPLY (                              -- next apple: first free cell after a pseudo-random start
    SELECT k.value % 24 AS x, k.value / 24 AS y,
           ROW_NUMBER() OVER (ORDER BY (k.value - ((g.score + 1) * 131 + 17) % 384 + 384) % 384) AS rn
    FROM GENERATE_SERIES(0, 383) k
    WHERE CHARINDEX('|' + RIGHT('0' + CAST(k.value % 24 AS varchar(2)), 2) + RIGHT('0' + CAST(k.value / 24 AS varchar(2)), 2) + '|',
                    '|' + m.code + g.body) = 0
  ) a
  WHERE m.rn = 1 AND a.rn = 1 AND g.step < 3000
)
SELECT step, score, ax, ay, body FROM game ORDER BY step
OPTION (MAXRECURSION 0);

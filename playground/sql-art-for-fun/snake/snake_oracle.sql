-- Snake that plays itself, in ONE Oracle query (direct port of the PostgreSQL version).
WITH dirs (d, dx, dy) AS (SELECT * FROM (VALUES (0, 0, -1), (1, 1, 0), (2, 0, 1), (3, -1, 0)) v (d, dx, dy)),
cells (k) AS (SELECT LEVEL - 1 FROM dual CONNECT BY LEVEL <= 384),
game (step, hx, hy, body, ax, ay, score) AS (
  SELECT 0, 4, 8, CAST('|0408|0308|0208|' AS varchar2(2000)), 17, 0, 0
  UNION ALL
  SELECT g.step + 1, m.nx, m.ny,
         '|' || m.code || CASE WHEN m.eat = 1 THEN g.body ELSE SUBSTR(g.body, 1, LENGTH(g.body) - 5) END,
         CASE WHEN m.eat = 1 THEN a.x ELSE g.ax END,
         CASE WHEN m.eat = 1 THEN a.y ELSE g.ay END,
         g.score + m.eat
  FROM game g
  CROSS JOIN LATERAL (                       -- pick the move: safe, not a dead end, closest to the apple
    SELECT n.nx, n.ny, n.code, CASE WHEN n.nx = g.ax AND n.ny = g.ay THEN 1 ELSE 0 END AS eat
    FROM (SELECT d, g.hx + dx AS nx, g.hy + dy AS ny,
                 LPAD(g.hx + dx, 2, '0') || LPAD(g.hy + dy, 2, '0') AS code
          FROM dirs) n
    WHERE n.nx BETWEEN 0 AND 23 AND n.ny BETWEEN 0 AND 15
      AND INSTR(SUBSTR(g.body, 1, LENGTH(g.body) - 5), '|' || n.code || '|') = 0
    ORDER BY CASE WHEN (SELECT COUNT(*) FROM dirs e
                        WHERE n.nx + e.dx BETWEEN 0 AND 23 AND n.ny + e.dy BETWEEN 0 AND 15
                          AND INSTR('|' || n.code || SUBSTR(g.body, 1, LENGTH(g.body) - 5),
                                    '|' || LPAD(n.nx + e.dx, 2, '0') || LPAD(n.ny + e.dy, 2, '0') || '|') = 0) = 0
                  THEN 1000 ELSE 0 END
             + ABS(n.nx - g.ax) + ABS(n.ny - g.ay), n.d
    FETCH FIRST 1 ROW ONLY
  ) m
  CROSS JOIN LATERAL (                       -- next apple: first free cell after a pseudo-random start
    SELECT MOD(c.k, 24) AS x, TRUNC(c.k / 24) AS y
    FROM cells c
    WHERE INSTR('|' || m.code || g.body, '|' || LPAD(MOD(c.k, 24), 2, '0') || LPAD(TRUNC(c.k / 24), 2, '0') || '|') = 0
    ORDER BY MOD(c.k - MOD((g.score + 1) * 131 + 17, 384) + 384, 384)
    FETCH FIRST 1 ROW ONLY
  ) a
  WHERE g.step < 3000
) CYCLE step SET is_cycle TO 'Y' DEFAULT 'N'
SELECT step || '|' || score || '|' || ax || '|' || ay || '|' || body FROM game ORDER BY step;

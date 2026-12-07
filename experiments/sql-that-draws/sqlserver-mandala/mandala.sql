-- A mandala drawn by SQL Server: one SELECT, geometry type, no graphics library.
-- Open it in SSMS and click the "Spatial results" tab.
WITH ring AS (            -- petal ring: count, distance from centre, petal length/width, layer
    SELECT * FROM (VALUES (1, 24, 3.2, 3.0, 0.9), (2, 12, 2.0, 2.2, 1.1),
                          (3, 36, 6.6, 1.6, 0.5), (4,  8, 0.9, 1.0, 0.6)) r(layer, petals, dist, len, wid)
),
pt AS (SELECT 0 AS t UNION ALL SELECT t + 1 FROM pt WHERE t < 60),   -- 61 points per petal
petal AS (
    SELECT r.layer, k.value AS k,
           2 * PI() * k.value / r.petals + r.layer * 0.13  AS a,     -- petal angle
           2 * PI() * p.t / 60                              AS s,     -- point on the ellipse
           r.dist, r.len, r.wid, p.t
    FROM ring r
    CROSS APPLY GENERATE_SERIES(0, r.petals - 1) k
    CROSS JOIN pt p
)
SELECT layer, k AS petal,
       geometry::STGeomFromText('POLYGON((' + STRING_AGG(
           CONCAT(CAST(ROUND((dist + len * COS(s)) * COS(a) - wid * SIN(s) * SIN(a), 4) AS decimal(9,4)), ' ',
                  CAST(ROUND((dist + len * COS(s)) * SIN(a) + wid * SIN(s) * COS(a), 4) AS decimal(9,4))),
           ',') WITHIN GROUP (ORDER BY t) + '))', 0) AS shape
FROM petal
GROUP BY layer, k
UNION ALL                  -- the centre and two thin circles
SELECT 0, 0, geometry::Point(0, 0, 0).STBuffer(0.55)
UNION ALL
SELECT 5, 0, geometry::Point(0, 0, 0).STBuffer(8.6).STDifference(geometry::Point(0, 0, 0).STBuffer(8.45))
UNION ALL
SELECT 6, 0, geometry::Point(0, 0, 0).STBuffer(4.85).STDifference(geometry::Point(0, 0, 0).STBuffer(4.75))
ORDER BY layer, petal;

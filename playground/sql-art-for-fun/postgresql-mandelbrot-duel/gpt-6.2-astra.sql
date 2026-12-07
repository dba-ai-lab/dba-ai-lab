WITH RECURSIVE
pixels AS (
    SELECT col, row_no,
           -2.18::double precision + col * (2.96::double precision / 99) AS cx,
            (19.5::double precision - row_no) * (2.24::double precision / 39) AS cy
    FROM generate_series(0, 99) AS x(col)
    CROSS JOIN generate_series(0, 39) AS y(row_no)
),
orbit (col, row_no, cx, cy, zr, zi, n) AS (
    SELECT col, row_no, cx, cy, 0::double precision, 0::double precision, 0
    FROM pixels
    UNION ALL
    SELECT col, row_no, cx, cy,
           zr * zr - zi * zi + cx,
           2 * zr * zi + cy,
           n + 1
    FROM orbit
    WHERE n < 96 AND zr * zr + zi * zi <= 4
),
shades AS (
    SELECT col, row_no,
           CASE WHEN zr * zr + zi * zi <= 4 THEN '@'
                ELSE substr(
                    ' .,:;~-+!=*ox%#',
                    greatest(1, least(15, floor(
                        5 * ln(greatest(1.0, n + 1 - ln(ln(sqrt(zr * zr + zi * zi))) / ln(2.0::double precision)))
                    )::integer - 2)),
                    1
                )
           END AS glyph
    FROM orbit
    WHERE n = 96 OR zr * zr + zi * zi > 4
)
SELECT string_agg(glyph, '' ORDER BY col) AS line
FROM shades
GROUP BY row_no
ORDER BY row_no;

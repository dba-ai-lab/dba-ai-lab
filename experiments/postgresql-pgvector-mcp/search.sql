SELECT id, title, round((embedding <=> '[1,0,0]')::numeric, 3) AS distance
FROM runbooks
ORDER BY embedding <=> '[1,0,0]'
LIMIT 2;

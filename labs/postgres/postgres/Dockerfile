# PostgreSQL 17 + pgvector (official pgvector image) + hypopg (from the PGDG apt repo already set up in the image).
# hypopg lets the MCP server test "what if" indexes without building them.
FROM pgvector/pgvector:pg17
RUN apt-get update \
 && apt-get install -y --no-install-recommends postgresql-17-hypopg \
 && rm -rf /var/lib/apt/lists/*

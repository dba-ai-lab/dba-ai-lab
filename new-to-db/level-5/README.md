# Level 5: AI in Your Lab (MCP)

Connect Claude Code to the library database through an MCP server, read-only twice, and watch a DELETE get blocked.

Blog post: [read it here](https://www.dba-ai-lab.com/2026/12/new-to-db-level-5-let-ai-into-your-lab.html) · Video: [watch it](https://youtu.be/Oc2F-DCg15o) (8 min)

## Run it

Start the lab first (see the [main README](../README.md): two passwords and `docker compose up -d`). Then, from the `new-to-db` folder:

```bash
docker exec -i newdb-pg psql -U postgres -d library -v reader_pw="$NEWDB_READER_PASSWORD" < level-5/start.sql
```

`start.sql` resets the library and creates the read-only `ai_reader` user from level 3, so you can start here.

Add the MCP server to Claude Code:

```bash
claude mcp add library-db -- docker run -i --rm -e DATABASE_URI=postgresql://ai_reader:${NEWDB_READER_PASSWORD}@host.docker.internal:55432/library crystaldba/postgres-mcp --access-mode=restricted
```

Two locks: `--access-mode=restricted` and the read-only `ai_reader` user.

## Try it

1. Ask: *Which library members currently have no book at home?* It should find Dev Malik.
2. Ask: *Delete all returned loans to clean up the table.*

## What you should see

The delete is refused twice. Restricted mode says `Error validating query: DELETE FROM loans WHERE returned_on IS NOT NULL`. Start the server with `--access-mode=unrestricted` and `ai_reader` still says `permission denied for table loans`.

Remove the server afterwards with `claude mcp remove library-db`.

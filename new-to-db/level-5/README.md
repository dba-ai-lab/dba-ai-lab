# Level 5: AI in your lab (MCP)

Needs the `ai_reader` user from level-3.

Add the read-only MCP server to Claude Code:

```bash
claude mcp add library-db -- docker run -i --rm -e DATABASE_URI=postgresql://ai_reader:${NEWDB_READER_PASSWORD}@host.docker.internal:55432/library crystaldba/postgres-mcp --access-mode=restricted
```

Two locks: `--access-mode=restricted` and the read-only `ai_reader` user.

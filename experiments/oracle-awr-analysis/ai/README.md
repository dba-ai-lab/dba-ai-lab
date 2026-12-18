# AI session logs: what is real and what is not

`session/` has one file per prompt (15 files). Each file has the prompt as I typed it, every MCP tool call (tool name,
SQL, elapsed time in ms), the raw result text as SQLcl returned it, and the answer shown in the video.

What is real:

- The tool calls and their results are real SQLcl MCP traffic against my lab database (Oracle AI Database 26ai Free,
  PDB `FREEPDB1`). They were recorded by [`../tools/mcp_client.js`](../tools/mcp_client.js), a small MCP stdio client
  that starts `sql -mcp`, sends the calls and writes request and response to a JSON file. The calls were driven by
  Claude; the SQLcl MCP log tags every statement with the model name the client reports (redacted here as `<model>`).
- Elapsed times are the milliseconds the client measured for each call (they include waiting on a loaded 2-CPU database).

What is not a screen recording:

- The chat answers were written from those results for the video. They are not the verbatim output of a VS Code chat
  session, and the VS Code chat window in the video is a rendering of these calls, not a screen recording.
- Because `mcp_client.js` sends each call directly, there was no VS Code approval dialog in the recording. The
  `client` that SQLcl logs ("Visual Studio Code") is just the name `mcp_client.js` announces in its MCP handshake.

Things to know when reading the files:

- The `model` argument that `mcp_client.js` adds to every call is not repeated in each file.
- Each recording batch started with a `connect` call to the saved connection. Only the first one (chat 01) is shown;
  the others return the same connection text.
- Some chats contain calls that are not in the video, marked "not shown in the video" (chat 10: a failed ADDM query and a
  sequence time-model query that returned no rows).
- Chat 11 has no database call: the answer was written from the earlier results.
- The `ORA-17273: Could not commit with auto-commit enabled` lines are a SQLcl MCP notice (the MCP session runs with
  auto-commit); the PL/SQL calls before them completed.
- The database also ran the load of another lab (`RUDEMO`, see `oracle-db-resource-usage`) in the same window, so
  some results mention its modules.
- Clean-ups: Windows paths are shortened to `C:\awr-lab\`, and one identifier line was removed from a `dir` output.

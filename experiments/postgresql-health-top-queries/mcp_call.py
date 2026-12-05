r"""Call Postgres MCP Pro tools from a list and keep every request and answer. No AI model involved.

Usage (from labs\postgres, with the venv from its README: pip install mcp):
  .venv\Scripts\python ..\..\experiments\postgresql-health-top-queries\mcp_call.py calls\1-health-check.json out.json

calls\*.json = [{"tool": "analyze_db_health", "args": {"health_type": "index"}}, ...]
The server is the lab's pglab-mcp container: SSE on 127.0.0.1:8000, restricted mode, role mcp_reader.
"""
import asyncio
import os
import json
import sys
import time
from datetime import datetime, timezone

from mcp import ClientSession
from mcp.client.sse import sse_client

URL = os.environ.get("MCP_URL", "http://127.0.0.1:8000/sse")   # the lab default


def _get(obj, *names, default=None):
    """The MCP SDK renamed some fields between versions (serverInfo / server_info ...)."""
    for n in names:
        if hasattr(obj, n):
            return getattr(obj, n)
    return default


async def main(calls_file: str, out_file: str) -> None:
    calls = json.load(open(calls_file, encoding="utf-8-sig"))
    log = []
    async with sse_client(URL, timeout=30, sse_read_timeout=600) as (read, write):
        async with ClientSession(read, write) as s:
            info = await s.initialize()
            srv = _get(info, "server_info", "serverInfo")
            for c in calls:
                t0 = time.time()
                r = await s.call_tool(c["tool"], c.get("args", {}))
                text = "\n".join(x.text for x in r.content if hasattr(x, "text"))
                ms = int((time.time() - t0) * 1000)
                log.append({"at": datetime.now(timezone.utc).isoformat(), "server": f"{srv.name} {srv.version}",
                            "tool": c["tool"], "args": c.get("args", {}), "ms": ms,
                            "isError": bool(_get(r, "is_error", "isError", default=False)), "result": text})
                print(f"> {c['tool']} {json.dumps(c.get('args', {}))} -> {ms} ms\n{text}\n")
    json.dump(log, open(out_file, "w", encoding="utf-8"), indent=2, ensure_ascii=False)


if __name__ == "__main__":
    asyncio.run(main(sys.argv[1], sys.argv[2]))

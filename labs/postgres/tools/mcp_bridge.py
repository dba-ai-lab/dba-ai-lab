r"""stdio <-> SSE bridge for the lab MCP server.

Why: VS Code 1.148 starts with a newer "server/discover" request. Postgres MCP Pro 1.6.0 (the current Docker
image) crashes on it over stdio, and VS Code's agent host does not fall back to the server's SSE transport.
This bridge uses MCP Python SDK 1.x (classic initialize handshake, answers unknown methods with an error
instead of crashing) and forwards tools/list and tools/call to pglab-mcp on 127.0.0.1:8000.
It adds no tools and no logic.

Runs from its own venv (.venv-bridge, pip install "mcp>=1.20,<2"); started by VS Code via .vscode/mcp.json.
"""
import asyncio
import os

import mcp.types as types
from mcp import ClientSession
from mcp.client.sse import sse_client
from mcp.server.lowlevel import Server
from mcp.server.stdio import stdio_server

BACKEND = os.environ.get("PGLAB_MCP_URL", "http://127.0.0.1:8000/sse")
server = Server("postgres-lab-bridge")


async def _backend(fn):
    async with sse_client(BACKEND) as (read, write):
        async with ClientSession(read, write) as session:
            await session.initialize()
            return await fn(session)


@server.list_tools()
async def list_tools() -> list[types.Tool]:
    return (await _backend(lambda s: s.list_tools())).tools


@server.call_tool()
async def call_tool(name: str, arguments: dict):
    result = await _backend(lambda s: s.call_tool(name, arguments or {}))
    if result.isError:
        raise RuntimeError("\n".join(c.text for c in result.content if hasattr(c, "text")))
    return result.content


async def main():
    async with stdio_server() as (read, write):
        await server.run(read, write, server.create_initialization_options())


def outer():
    """Answer 'server/discover' with JSON-RPC 'method not found' (so VS Code falls back to initialize)
    and pass every other line to the SDK server running as a child process."""
    import json
    import subprocess
    import sys
    import threading

    child = subprocess.Popen([sys.executable, __file__, "--inner"], stdin=subprocess.PIPE,
                             stdout=subprocess.PIPE, bufsize=0)
    lock = threading.Lock()

    def write(data: bytes):
        with lock:
            sys.stdout.buffer.write(data)
            sys.stdout.buffer.flush()

    def pump():
        for line in iter(child.stdout.readline, b""):
            write(line)

    threading.Thread(target=pump, daemon=True).start()
    for line in iter(sys.stdin.buffer.readline, b""):
        try:
            msg = json.loads(line)
        except ValueError:
            msg = None
        if isinstance(msg, dict) and msg.get("method") == "server/discover" and "id" in msg:
            reply = {"jsonrpc": "2.0", "id": msg["id"], "error": {"code": -32601, "message": "Method not found"}}
            write((json.dumps(reply) + "\n").encode())
            continue
        child.stdin.write(line)
        child.stdin.flush()
    child.stdin.close()
    child.wait()


if __name__ == "__main__":
    import sys
    if "--inner" in sys.argv:
        asyncio.run(main())
    else:
        outer()

r"""Smoke test for the lab MCP server (pglab-mcp, SSE on 127.0.0.1:8000) - no AI model involved.

Connects like VS Code does, lists the tools and calls a few.
Usage:  .venv\Scripts\python tools\mcp_check.py
"""
import asyncio

from mcp import ClientSession
from mcp.client.sse import sse_client

URL = "http://127.0.0.1:8000/sse"


def short(result, limit=900) -> str:
    text = "\n".join(c.text for c in result.content if hasattr(c, "text"))
    return text if len(text) <= limit else text[:limit] + " ..."


async def main() -> None:
    async with sse_client(URL) as (read, write):
        async with ClientSession(read, write) as session:
            info = await session.initialize()
            print(f"Connected to MCP server: {info.server_info.name} {info.server_info.version}")
            tools = await session.list_tools()
            print(f"{len(tools.tools)} tools:")
            for t in tools.tools:
                print(f"  - {t.name}")

            print("\n> execute_sql: overdue loans per branch")
            r = await session.call_tool("execute_sql", {"sql": (
                "SELECT br.name AS branch, count(*) AS overdue "
                "FROM library.loans l JOIN library.books b USING (book_id) "
                "JOIN library.branches br USING (branch_id) "
                "WHERE l.returned_on IS NULL AND l.due_on < current_date "
                "GROUP BY br.name ORDER BY overdue DESC")})
            print(short(r))

            print("\n> execute_sql: try to write (restricted mode must block it)")
            r = await session.call_tool("execute_sql", {"sql": "DELETE FROM library.loans WHERE loan_id = 1"})
            print(short(r, 300))


if __name__ == "__main__":
    asyncio.run(main())

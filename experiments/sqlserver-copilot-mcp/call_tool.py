"""Tiny MCP stdio client for the SQL MCP Server (Data API builder). No AI model involved.

Starts `dotnet tool run dab -- start --mcp-stdio role:lab-reader` in the work folder,
lists the tools, then makes four calls: describe_entities, read_records on WarmRooms,
a delete (should be refused) and a read of the raw table (should not exist).
Needs MSSQL_CONNECTION_STRING in the environment (run-lab.ps1 sets it).
"""
import json
import subprocess
import sys
import threading
import time
from pathlib import Path

work = Path(sys.argv[1] if len(sys.argv) > 1 else "work")
cmd = ["dotnet", "tool", "run", "dab", "--", "start", "--mcp-stdio", "role:lab-reader",
       "--log-level", "error", "--config", "dab-config.json"]
proc = subprocess.Popen(cmd, cwd=work, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                        stderr=subprocess.PIPE, text=True, encoding="utf-8")
lines, errors = [], []
threading.Thread(target=lambda: lines.extend(proc.stdout), daemon=True).start()
threading.Thread(target=lambda: errors.extend(proc.stderr), daemon=True).start()


def send(msg):
    proc.stdin.write(json.dumps(msg) + "\n")
    proc.stdin.flush()


def wait_for(msg_id, timeout=90):
    end = time.time() + timeout
    while time.time() < end:
        for line in list(lines):
            try:
                reply = json.loads(line)
            except ValueError:
                continue
            if reply.get("id") == msg_id:
                return reply
        if proc.poll() is not None:
            break
        time.sleep(0.3)
    sys.exit("No answer from DAB.\n" + "".join(errors)[-2000:])


def call(msg_id, name, args):
    send({"jsonrpc": "2.0", "id": msg_id, "method": "tools/call",
          "params": {"name": name, "arguments": args}})
    result = wait_for(msg_id)["result"]
    body = json.loads(result["content"][0]["text"])
    print(f"\n{name} {json.dumps(args)}")
    if body.get("status") == "error":
        print(f"  refused: {body['error']['type']} - {body['error']['message']}")
    elif "entities" in body:
        for e in body["entities"]:
            print(f"  {e['name']}: {', '.join(f['name'] for f in e['fields'])} | permissions {e['permissions']}")
    else:
        for row in body["result"]["value"]:
            print(f"  {row}")


try:
    send({"jsonrpc": "2.0", "id": 1, "method": "initialize",
          "params": {"protocolVersion": "2025-06-18", "capabilities": {},
                     "clientInfo": {"name": "lab-check", "version": "1"}}})
    info = wait_for(1)["result"]["serverInfo"]
    print(f"Connected: {info['name']} {info['version']}")
    send({"jsonrpc": "2.0", "method": "notifications/initialized"})
    send({"jsonrpc": "2.0", "id": 2, "method": "tools/list"})
    print("Tools:", ", ".join(t["name"] for t in wait_for(2)["result"]["tools"]))
    call(3, "describe_entities", {})
    call(4, "read_records", {"entity": "WarmRooms"})
    call(5, "delete_record", {"entity": "WarmRooms", "keys": {"RoomCode": "FROST-07"}})
    call(6, "read_records", {"entity": "CoolerReadings"})
finally:
    proc.kill()

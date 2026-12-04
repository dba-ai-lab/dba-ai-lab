from pathlib import Path
import json
import os
import subprocess

root = Path(__file__).parent
process = subprocess.Popen(
    [str(root / "toolbox.exe"), "--config", os.getenv("DBA_TOOLBOX_CONFIG", str(root / "tools.yaml")), "--stdio", "--disable-version-check", "--log-level", "error"],
    stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, encoding="utf-8",
)

def send(method, params, request_id=None):
    message = {"jsonrpc":"2.0", "method":method, "params":params}
    if request_id is not None:
        message["id"] = request_id
    process.stdin.write(json.dumps(message) + "\n")
    process.stdin.flush()
    if request_id is not None:
        for line in process.stdout:
            try:
                item = json.loads(line)
            except json.JSONDecodeError:
                print(line.rstrip(), file=__import__("sys").stderr)
                continue
            if item.get("id") == request_id:
                if "error" in item:
                    raise RuntimeError(item["error"])
                return item["result"]
        raise RuntimeError("Toolbox closed its output before replying")

try:
    send("initialize", {"protocolVersion":"2024-11-05", "capabilities":{}, "clientInfo":{"name":"dba-ai-lab","version":"1.0"}}, 1)
    send("notifications/initialized", {})
    tools = send("tools/list", {}, 2)
    assert any(tool["name"] == "ticket-counts-by-queue" for tool in tools["tools"])
    response = send("tools/call", {"name":"ticket-counts-by-queue", "arguments":{"status":"open"}}, 3)
    assert not response.get("isError"), response
    (root / "mcp-result.json").write_text(json.dumps(response, indent=2), encoding="utf-8")
    print(json.dumps(response, indent=2))
finally:
    process.terminate()
    process.wait()

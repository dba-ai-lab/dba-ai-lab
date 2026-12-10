// Run a list of SQL MCP Server tool calls (Data API builder, MCP over stdio) and log each request + response.
// Usage: node ai/mcp_call.mjs <dab-config.json> <calls.json> <out.json>
// Needs MSSQL_CONNECTION_STRING in the environment (the read-only mcp_lab login) and `dab` on PATH.
import { spawn } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';
const [config, callsFile, outFile] = process.argv.slice(2);
const calls = JSON.parse(readFileSync(callsFile, 'utf8'));
const args = ['start', '--mcp-stdio', 'role:anonymous', '--log-level', 'error', '--config', config];
// dab is a .cmd shim on Windows, so it runs through cmd.exe there
const srv = process.platform === 'win32'
  ? spawn('cmd.exe', ['/d', '/c', 'dab', ...args], { stdio: ['pipe', 'pipe', 'inherit'] })
  : spawn('dab', args, { stdio: ['pipe', 'pipe', 'inherit'] });
let buf = '', nextId = 1; const waiting = new Map();
srv.stdout.on('data', (d) => { buf += d; let i;
  while ((i = buf.indexOf('\n')) >= 0) { const line = buf.slice(0, i).trim(); buf = buf.slice(i + 1);
    if (!line.startsWith('{')) continue; const m = JSON.parse(line);
    if (m.id && waiting.has(m.id)) { waiting.get(m.id)(m); waiting.delete(m.id); } } });
const rpc = (method, params) => new Promise((res) => { const id = nextId++; waiting.set(id, res);
  srv.stdin.write(JSON.stringify({ jsonrpc: '2.0', id, method, params }) + '\n'); });
await rpc('initialize', { protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'dba-ai-agent', version: '1.0' } });
srv.stdin.write(JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }) + '\n');
const log = [];
for (const c of calls) {
  const t0 = Date.now();
  const r = await rpc('tools/call', { name: c.tool, arguments: c.args ?? {} });
  const text = (r.result?.content ?? []).map((x) => x.text).join('\n');
  let parsed = text; try { parsed = JSON.parse(text); } catch {}
  log.push({ tool: c.tool, args: c.args ?? {}, ms: Date.now() - t0, isError: !!r.result?.isError || !!r.error, error: r.error ?? null, result: parsed });
  console.log(`${c.tool} ${JSON.stringify(c.args ?? {})} -> ${Date.now() - t0} ms`);
}
writeFileSync(outFile, JSON.stringify(log, null, 2) + '\n');
srv.kill(); process.exit(0);

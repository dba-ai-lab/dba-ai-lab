// Minimal MCP stdio client for SQLcl MCP server (sql -mcp).
// Usage: node mcp_client.js <steps.json> <out.json>
// Set SQLCL to the full path of the SQLcl launcher if "sql" is not on your PATH.
//   steps.json: [{ "tool": "list-connections", "args": {} }, { "tool": "connect", "args": {"connection_name":"system"} }, ...]
// Writes every request/response pair to out.json so screenshots use real MCP traffic.
const { spawn } = require('child_process');
const fs = require('fs');

const SQL = process.env.SQLCL || 'sql';
const [, , stepsFile, outFile] = process.argv;
const steps = stepsFile === '-' ? [] : JSON.parse(fs.readFileSync(stepsFile, 'utf8').replace(/^﻿/, ''));
for (const s of steps) { s.args = s.args || {}; if (!s.args.model) s.args.model = process.env.MCP_MODEL || 'unknown-llm'; }

const proc = spawn(SQL, ['-mcp'], { stdio: ['pipe', 'pipe', 'pipe'] });
let buf = '';
const pending = new Map();
let id = 0;
proc.stderr.on('data', d => process.stderr.write(d));
proc.stdout.on('data', d => {
  buf += d.toString();
  let i;
  while ((i = buf.indexOf('\n')) >= 0) {
    const line = buf.slice(0, i).trim(); buf = buf.slice(i + 1);
    if (!line.startsWith('{')) continue;
    let msg; try { msg = JSON.parse(line); } catch { continue; }
    if (msg.id !== undefined && pending.has(msg.id)) { pending.get(msg.id)(msg); pending.delete(msg.id); }
  }
});
const send = (method, params) => new Promise(res => {
  const mid = ++id; pending.set(mid, res);
  proc.stdin.write(JSON.stringify({ jsonrpc: '2.0', id: mid, method, params }) + '\n');
});
const notify = (method, params) => proc.stdin.write(JSON.stringify({ jsonrpc: '2.0', method, params }) + '\n');

(async () => {
  const log = [];
  const init = await send('initialize', { protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'Visual Studio Code', version: '1.106.0' } });
  log.push({ initialize: init.result });
  notify('notifications/initialized', {});
  const tools = await send('tools/list', {});
  log.push({ tools: tools.result });
  for (const s of steps) {
    const t0 = Date.now();
    const r = await send('tools/call', { name: s.tool, arguments: s.args || {} });
    const text = (r.result?.content || []).map(c => c.text).join('\n');
    log.push({ tool: s.tool, args: s.args, ms: Date.now() - t0, isError: !!(r.result?.isError || r.error), text: text || JSON.stringify(r.error) });
    console.error(`[${s.tool}] ${Date.now() - t0} ms`);
  }
  fs.writeFileSync(outFile, JSON.stringify(log, null, 2));
  proc.kill();
  process.exit(0);
})();

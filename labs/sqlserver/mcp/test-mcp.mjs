// Minimal MCP stdio client (no dependencies) to smoke-test SQL MCP Server.
// Usage: node mcp/test-mcp.mjs   (run from the repo root; lab.env (outside the repo) must be loaded into the environment)
import { spawn } from 'node:child_process';

const srv = spawn('dab', ['start', '--mcp-stdio', 'role:anonymous', '--log-level', 'error', '--config', 'dab-config.json'],
  { shell: process.platform === 'win32', stdio: ['pipe', 'pipe', 'inherit'] });

let buf = '', nextId = 1;
const waiting = new Map();
srv.stdout.on('data', (d) => {
  buf += d;
  let i;
  while ((i = buf.indexOf('\n')) >= 0) {
    const line = buf.slice(0, i).trim(); buf = buf.slice(i + 1);
    if (!line.startsWith('{')) continue;
    const msg = JSON.parse(line);
    if (msg.id && waiting.has(msg.id)) { waiting.get(msg.id)(msg); waiting.delete(msg.id); }
  }
});
const rpc = (method, params) => new Promise((res) => {
  const id = nextId++; waiting.set(id, res);
  srv.stdin.write(JSON.stringify({ jsonrpc: '2.0', id, method, params }) + '\n');
});
const text = (r) => (r.result?.content ?? []).map((c) => c.text).join('\n');

const init = await rpc('initialize', { protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'lab-smoke-test', version: '1.0' } });
console.log(`server : ${init.result.serverInfo.name} ${init.result.serverInfo.version}`);
srv.stdin.write(JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }) + '\n');

const tools = await rpc('tools/list', {});
console.log(`tools  : ${tools.result.tools.map((t) => t.name).join(', ')}`);

const desc = await rpc('tools/call', { name: 'describe_entities', arguments: {} });
const ents = JSON.parse(text(desc));
console.log(`entities: ${(ents.entities ?? ents).map((e) => e.name).join(', ')}`);

const read = await rpc('tools/call', { name: 'read_records', arguments: { entity: 'Station', select: 'StationId,StationName,District,Docks', first: 5, orderby: ['Docks desc'] } });
console.log('read_records Station (top 5 by docks):');
for (const r of JSON.parse(text(read)).result.value) console.log(`  ${String(r.StationId).padStart(3)}  ${r.StationName.padEnd(18)} ${r.District.padEnd(11)} docks=${r.Docks}`);

srv.kill();
process.exit(0);




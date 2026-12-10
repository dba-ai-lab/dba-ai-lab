// Copy the lab's dab-config.json and add the three read-only entities of this experiment.
// Usage: node ai/add-entities.mjs ../../labs/sqlserver/dab-config.json ai/dab-config.json
import { readFileSync, writeFileSync } from 'node:fs';
const [src, out] = process.argv.slice(2);
const cfg = JSON.parse(readFileSync(src, 'utf8').replace(/^\uFEFF/, ''));
const extra = JSON.parse(readFileSync(new URL('./dab-entities.json', import.meta.url), 'utf8'));
Object.assign(cfg.entities, extra);
writeFileSync(out, JSON.stringify(cfg, null, 2) + '\n');
console.log(`wrote ${out}: ${Object.keys(cfg.entities).length} entities`);

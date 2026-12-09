// Throwaway bookkeeping check for pos-phase1-closeout (E0). No dependencies.
// Usage: node reports/check-bookkeeping.mjs [specsRoot]
// Exit code 0 when every rule passes, 1 otherwise.
import { readFileSync } from 'node:fs';
import { join } from 'node:path';

const root = process.argv[2] ?? join(import.meta.dirname, '..', '..', '..', '..');
const RECORDED_HEADING_COUNT = 36;
const read = (relativePath) => readFileSync(join(root, relativePath), 'utf8');

const doc4 = read('docs/pos-platform/03-phase1-product-master-data-model.md');
const costsTasks = read('openspec/changes/pos-master-costs/tasks.md');
const alignmentDesign = read('openspec/changes/pos-serverless-v3-alignment/design.md');
const walkThroughs = [
  ['pos-master-catalogue-web', '17.3'],
  ['pos-master-catalogue-web', '17.4'],
  ['pos-tenant-admin-console-web', '14.3'],
];

const results = [];
const rule = (name, passed, detail = '') => results.push({ name, passed, detail });

rule('task 11.4 of pos-master-costs is ticked', /^- \[x\] 11\.4 /m.test(costsTasks));
rule('OQ-SA10 present in pos-serverless-v3-alignment/design.md', /\| OQ-SA10 \|/.test(alignmentDesign));

for (const [change, id] of walkThroughs) {
  const lines = read(`openspec/changes/${change}/tasks.md`).split('\n');
  const start = lines.findIndex((line) => line.startsWith(`- [ ] ${id} `));
  if (start === -1) {
    rule(`${change} ${id} unticked with a Blocked: note`, false, 'task not found unticked');
    continue;
  }
  let end = start + 1;
  while (end < lines.length && !/^- \[.\] /.test(lines[end]) && !lines[end].startsWith('#')) end += 1;
  const block = lines.slice(start, end).join('\n');
  rule(`${change} ${id} unticked with a Blocked: note`, /Blocked:/.test(block));
}

// Column groups of design D2, read from section B3.8 only.
const b38Start = doc4.indexOf('### B3.8 Costs');
const b38End = doc4.indexOf('\n## B4.', b38Start);
const b38 = b38Start === -1 ? '' : doc4.slice(b38Start, b38End === -1 ? undefined : b38End);
const columnGroups = [
  ['cost_event.corrects_event_id', /corrects_event_id/],
  ['tenant_cost_setting table', /tenant_cost_setting/],
  ['retired_at on supplier_ref and variant_supplier', /retired_at/],
  ['append-only tenant-removal exception', /removal of a whole tenant|tenant (?:removal|deletion)/i],
];
for (const [label, pattern] of columnGroups) rule(`B3.8 names ${label}`, pattern.test(b38));

// No SQL keyword outside Mermaid fences (the document stays engine-neutral).
let inMermaid = false;
const sqlHits = [];
doc4.split('\n').forEach((line, index) => {
  if (/^```mermaid/.test(line)) inMermaid = true;
  else if (/^```/.test(line) && inMermaid) inMermaid = false;
  else if (!inMermaid && /\b(CREATE TABLE|ALTER TABLE|INSERT INTO|DROP TABLE|SELECT .+ FROM)\b/.test(line)) {
    sqlHits.push(index + 1);
  }
});
rule('no SQL keyword outside Mermaid fences', sqlHits.length === 0, sqlHits.length ? `lines ${sqlHits.join(',')}` : '');

const headingCount = doc4.split('\n').filter((line) => line.startsWith('## ')).length;
rule(`## heading count equals the recorded ${RECORDED_HEADING_COUNT}`, headingCount === RECORDED_HEADING_COUNT, `found ${headingCount}`);

for (const { name, passed, detail } of results) {
  console.log(`${passed ? 'PASS' : 'FAIL'}  ${name}${detail ? ` (${detail})` : ''}`);
}
process.exit(results.every((r) => r.passed) ? 0 : 1);

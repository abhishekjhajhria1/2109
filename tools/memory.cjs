#!/usr/bin/env node
// The project's memory: a small graph of everything decided, built, planned,
// asked and refused, so a session starts from one short answer instead of
// re-reading two thousand lines of plan, and nothing the owner asked for is
// forgotten between sessions.
//
// Two files, merged when read:
//   docs/memory/graph.json      written by hand: features, decisions, the
//                               owner's words, open questions, signals...
//   docs/memory/generated.json  written by `sync` from docs/adr/README.md and
//                               docs/plans/2026-10-19-the-plan.md. Never edit.
//
// Usage (from the repo root):
//   node tools/memory.cjs brief            what a session needs first (~60 lines)
//   node tools/memory.cjs find <words>     nodes whose id, title, summary or words match
//   node tools/memory.cjs show <id>        one node, everything linked to it, both ways
//   node tools/memory.cjs list <type|status> [more]   e.g. `list question open`
//   node tools/memory.cjs sync             regenerate ADR and plan-step nodes
//   node tools/memory.cjs check            dangling links, missing files, stale sync
//   node tools/memory.cjs tidy             rewrite graph.json one node / edge per line
//
// No dependency. See docs/memory/README.md for the schema and the rules.

'use strict';
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const HAND = path.join(ROOT, 'docs/memory/graph.json');
const GEN = path.join(ROOT, 'docs/memory/generated.json');
const ADR_INDEX = path.join(ROOT, 'docs/adr/README.md');
const PLAN = path.join(ROOT, 'docs/plans/2026-10-19-the-plan.md');

const TYPES = ['area', 'feature', 'decision', 'question', 'signal', 'connector', 'rule', 'person', 'adr', 'step'];
const STATUSES = ['built', 'partial', 'planned', 'decided', 'open', 'researching', 'refused', 'superseded', 'live'];

function readJson(file) {
  if (!fs.existsSync(file)) return { nodes: [], edges: [] };
  return JSON.parse(fs.readFileSync(file, 'utf8'));
}

function load() {
  const hand = readJson(HAND);
  const gen = readJson(GEN);
  const nodes = new Map();
  for (const n of gen.nodes) nodes.set(n.id, n);
  // A hand-written node with a generated id adds to it rather than replacing it:
  // the owner's words about ADR-0117 belong on ADR-0117.
  for (const n of hand.nodes) nodes.set(n.id, { ...(nodes.get(n.id) || {}), ...n });
  const edges = [...gen.edges, ...hand.edges];
  return { nodes, edges, hand, gen };
}

// ---------------------------------------------------------------- sync

function slug(text) {
  return text.toLowerCase().replace(/[`*_]/g, '').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
}

function plainStatus(text) {
  const t = text.replace(/\*\*/g, '');
  if (/^superseded/i.test(t) || /superseded by/i.test(t.slice(0, 60))) return 'superseded';
  if (/built/i.test(t.slice(0, 80))) return 'built';
  if (/^proposed/i.test(t)) return 'planned';
  return 'decided';
}

function sync() {
  const nodes = [];
  const edges = [];

  const index = fs.readFileSync(ADR_INDEX, 'utf8');
  for (const line of index.split('\n')) {
    const m = line.match(/^\| \[(\d{4})\]\(([^)]+)\) \| (.+?) \| (.+) \|$/);
    if (!m) continue;
    const [, num, file, title, status] = m;
    nodes.push({
      id: `adr-${num}`,
      type: 'adr',
      title: `ADR-${num}: ${title.replace(/\*/g, '')}`,
      status: plainStatus(status),
      summary: status.replace(/\*\*/g, '').slice(0, 400),
      refs: [`docs/adr/${file}`],
    });
    for (const s of status.matchAll(/[Ss]upersed(?:es|ed by) (?:ADR-)?(\d{4})/g)) {
      const other = `adr-${s[1]}`;
      if (/[Ss]uperseded by/.test(s[0])) edges.push([other, 'supersedes', `adr-${num}`]);
      else edges.push([`adr-${num}`, 'supersedes', other]);
    }
  }

  const plan = fs.readFileSync(PLAN, 'utf8').split('\n');
  for (let i = 0; i < plan.length; i++) {
    const m = plan[i].match(/^### (M\d\d) · (.+?)\s*$/);
    if (!m) continue;
    const [, id, title] = m;
    const meta = (plan[i + 1] || '').match(/\*Size (\w+) · after ([^*]+)\*/);
    const why = (plan.slice(i + 2, i + 8).join(' ').match(/\*\*Why\.\*\* (.+?)(?:\*\*|$)/) || [])[1] || '';
    const node = {
      id: id.toLowerCase(),
      type: 'step',
      title: `${id}: ${title}`,
      status: 'planned',
      summary: why.slice(0, 400),
      refs: ['docs/plans/2026-10-19-the-plan.md'],
    };
    if (meta) node.size = meta[1];
    nodes.push(node);
    if (meta) {
      for (const dep of meta[2].matchAll(/M\d\d/g)) edges.push([id.toLowerCase(), 'after', dep[0].toLowerCase()]);
    }
    for (const a of title.matchAll(/ADR-(\d{4})/g)) edges.push([id.toLowerCase(), 'records', `adr-${a[1]}`]);
  }

  // A step that will write an ADR names its number before the ADR exists: the
  // number is held by a planned node, so the link resolves and `list planned`
  // shows which records are still owed.
  const known = new Set(nodes.map((n) => n.id));
  for (const [from, kind, to] of edges) {
    if (kind !== 'records' || known.has(to)) continue;
    const step = nodes.find((n) => n.id === from);
    nodes.push({
      id: to,
      type: 'adr',
      title: `ADR-${to.slice(4)} (not written yet): ${step.title.replace(/^M\d\d: (ADR-\d{4}: )?/, '')}`,
      status: 'planned',
      summary: `Owed by plan step ${step.id.toUpperCase()}.`,
    });
    known.add(to);
  }

  const out = { note: 'Generated by `node tools/memory.cjs sync`. Do not edit; put additions in graph.json.', nodes, edges };
  const rows = (items) => items.map((x) => '  ' + JSON.stringify(x)).join(',\n');
  fs.writeFileSync(
    GEN,
    '{\n "note": ' + JSON.stringify(out.note) + ',\n "nodes": [\n' + rows(nodes) + '\n ],\n "edges": [\n' + rows(edges) + '\n ]\n}\n',
  );
  console.log(`synced ${nodes.filter((n) => n.type === 'adr').length} ADRs and ${nodes.filter((n) => n.type === 'step').length} plan steps`);
}

// ---------------------------------------------------------------- reading

function line(n) {
  return `${n.id.padEnd(28)} ${(n.status || '').padEnd(11)} ${n.title}`;
}

function neighbours(g, id) {
  const out = [];
  for (const [from, kind, to] of g.edges) {
    if (from === id) out.push(`  -> ${kind} ${to}${g.nodes.has(to) ? ': ' + g.nodes.get(to).title : ' (MISSING)'}`);
    if (to === id) out.push(`  <- ${kind} by ${from}${g.nodes.has(from) ? ': ' + g.nodes.get(from).title : ' (MISSING)'}`);
  }
  return out;
}

function show(g, id) {
  const n = g.nodes.get(id);
  if (!n) {
    console.log(`no node ${id}; try: node tools/memory.cjs find ${id}`);
    process.exitCode = 1;
    return;
  }
  console.log(`${n.title}\n  id ${n.id} · ${n.type} · ${n.status}${n.size ? ' · size ' + n.size : ''}`);
  if (n.summary) console.log(`\n${n.summary}`);
  for (const s of n.said || []) console.log(`\n  owner, ${s.date}: "${s.words}"`);
  if (n.options) console.log(`\n  options: ${n.options.join(' | ')}`);
  if (n.refs) console.log(`\n  refs: ${n.refs.join(', ')}`);
  const near = neighbours(g, id);
  if (near.length) console.log('\n' + near.join('\n'));
}

function find(g, words) {
  const want = words.map((w) => w.toLowerCase());
  const hits = [...g.nodes.values()].filter((n) => {
    const hay = [n.id, n.title, n.summary, ...(n.tags || []), ...(n.said || []).map((s) => s.words)]
      .join(' ')
      .toLowerCase();
    return want.every((w) => hay.includes(w));
  });
  for (const n of hits) console.log(line(n));
  if (!hits.length) console.log('nothing matches');
}

function list(g, filters) {
  const hits = [...g.nodes.values()].filter((n) => filters.every((f) => n.type === f || n.status === f || (n.tags || []).includes(f)));
  for (const n of hits) console.log(line(n));
  console.log(`(${hits.length})`);
}

function brief(g) {
  const all = [...g.nodes.values()];
  const head = g.hand.brief || [];
  for (const l of head) console.log(l);
  const section = (title, rows) => {
    if (!rows.length) return;
    console.log(`\n## ${title} (${rows.length})`);
    for (const n of rows) console.log(`- ${n.id}: ${n.title}${n.summary && n.type !== 'step' ? ' - ' + n.summary.slice(0, 140) : ''}`);
  };
  section('Decided by the owner, not built yet', all.filter((n) => n.type === 'decision' && n.status === 'decided'));
  section('Open questions for the owner', all.filter((n) => n.type === 'question' && n.status === 'open'));
  section('Being researched', all.filter((n) => n.status === 'researching'));
  const steps = all.filter((n) => n.type === 'step');
  const done = steps.filter((n) => n.status === 'built' || n.status === 'partial');
  console.log(`\n## Plan steps: ${done.length} of ${steps.length} built or partly built`);
  for (const n of done) console.log(`- ${n.id} (${n.status}): ${n.title}`);
  console.log(`\nMore: node tools/memory.cjs show <id> | find <words> | list <type|status>`);
}

// ---------------------------------------------------------------- checking

function check(g) {
  const problems = [];
  for (const n of g.hand.nodes) {
    if (!n.id) problems.push(`a hand node has no id: ${JSON.stringify(n).slice(0, 80)}`);
    else if (!g.nodes.get(n.id).title) problems.push(`${n.id}: no title, and no generated node to take one from`);
    if (n.type && !TYPES.includes(n.type)) problems.push(`${n.id}: unknown type ${n.type}`);
    if (n.status && !STATUSES.includes(n.status)) problems.push(`${n.id}: unknown status ${n.status}`);
  }
  for (const n of g.nodes.values()) {
    for (const r of n.refs || []) {
      const file = r.split('#')[0].split(':')[0];
      if (!fs.existsSync(path.join(ROOT, file))) problems.push(`${n.id}: ref ${r} does not exist`);
    }
  }
  for (const [from, , to] of g.edges) {
    if (!g.nodes.has(from)) problems.push(`edge from unknown node ${from}`);
    if (!g.nodes.has(to)) problems.push(`edge to unknown node ${to}`);
  }
  const ids = g.hand.nodes.map((n) => n.id);
  const dup = ids.filter((id, i) => ids.indexOf(id) !== i);
  for (const d of new Set(dup)) problems.push(`duplicate hand node ${d}`);
  // Stale sync: the generated file must list every ADR the index lists.
  const index = fs.readFileSync(ADR_INDEX, 'utf8');
  const listed = [...index.matchAll(/^\| \[(\d{4})\]/gm)].length;
  const synced = g.gen.nodes.filter((n) => n.type === 'adr' && n.refs).length;
  if (listed !== synced) problems.push(`generated.json has ${synced} ADRs, the index ${listed}: run sync`);
  const planned = (fs.readFileSync(PLAN, 'utf8').match(/^### M\d\d · /gm) || []).length;
  const steps = g.gen.nodes.filter((n) => n.type === 'step').length;
  if (planned !== steps) problems.push(`generated.json has ${steps} plan steps, the plan ${planned}: run sync`);
  for (const p of problems) console.log(`  FAIL  ${p}`);
  console.log(problems.length ? `\n${problems.length} problem(s)` : `ok: ${g.nodes.size} nodes, ${g.edges.length} edges`);
  if (problems.length) process.exitCode = 1;
}

// ---------------------------------------------------------------- tidy

// One node and one edge per line: a diff shows exactly what changed, and a
// reader pays for one line per fact rather than ten.
function tidy() {
  const g = readJson(HAND);
  const rows = (items) => items.map((x) => '  ' + JSON.stringify(x)).join(',\n');
  const text =
    '{\n "note": ' + JSON.stringify(g.note) + ',\n "brief": [\n' +
    g.brief.map((l) => '  ' + JSON.stringify(l)).join(',\n') + '\n ],\n "nodes": [\n' +
    rows(g.nodes) + '\n ],\n "edges": [\n' + rows(g.edges) + '\n ]\n}\n';
  JSON.parse(text);
  fs.writeFileSync(HAND, text);
  console.log(`tidied ${g.nodes.length} nodes and ${g.edges.length} edges`);
}

// ---------------------------------------------------------------- main

const [cmd = 'brief', ...rest] = process.argv.slice(2);
if (cmd === 'sync') {
  sync();
} else if (cmd === 'tidy') {
  tidy();
} else {
  const g = load();
  if (cmd === 'brief') brief(g);
  else if (cmd === 'show') show(g, rest[0]);
  else if (cmd === 'find') find(g, rest);
  else if (cmd === 'list') list(g, rest);
  else if (cmd === 'check') check(g);
  else {
    console.log('usage: node tools/memory.cjs brief | find <words> | show <id> | list <type|status> | sync | check | tidy');
    process.exitCode = 2;
  }
}

#!/usr/bin/env node
// Checks every bundle in content/ the way the core will read it, in about a
// second and with nothing built (ADR-0097).
//
//   node tools/check-content.cjs              # every bundle, together
//   node tools/check-content.cjs upsc-polity  # the same, and say more about one
//
// The Rust tests (`cargo test -p brain-wire --test bundles`) are the authority
// and still run in the sweep. This exists so somebody writing a bundle - a
// person, or a content worker - can check it hundreds of times while writing,
// without compiling the core and without waiting on anybody else's build. It
// refuses everything the core refuses at load, everything `bundles.rs`
// asserts, and the new fields ADR-0097 added:
//
//   - ids: `section/topic/concept`, lowercase, hyphens; unique across content/
//   - titles: unique across content/, ignoring case (a concept is global)
//   - edges: both ends declared somewhere; kind one of the four; `requires`
//     acyclic across the whole of content/. A `requires` edge that gives
//     another bundle's concept a prerequisite is listed when you name a bundle,
//     because every path that concept is on will download yours
//   - cards: unique ids across content/, a concept that exists, a prompt and
//     an answer, no markdown emphasis
//   - explanation / example / hook: never blank when present, no markdown
//     emphasis, and within the lengths below
//   - diagram: one of flow, cycle, tree or compare, with the shape rules below
//   - exams: unique ids, a known weight, known formats, concepts that exist
//
// Exit status is the number of problems, capped at 1, so a script can use it.

const fs = require("fs");
const path = require("path");

const root = path.join(__dirname, "..");
const dir = path.join(root, "content");
// A bundle's name, its file name, or a path to it - `upsc-polity`,
// `upsc-polity.json` and `content/upsc-polity.json` all mean one bundle.
const focus = process.argv[2] ? path.basename(process.argv[2]).replace(/\.json$/, "") : null;

const WEIGHTS = new Set(["rare", "occasional", "common", "core"]);
const FORMATS = new Set([
  "problem_solving",
  "data_sufficiency",
  "data_interpretation",
  "quant_comparison",
  "reading_comprehension",
  "critical_reasoning",
  "sentence_correction",
  "text_completion",
  "logical_reasoning",
]);
const KINDS = new Set(["requires", "part_of", "example_of", "contradicts"]);
const ID = /^[a-z0-9]+(?:-[a-z0-9]+)*(?:\/[a-z0-9]+(?:-[a-z0-9]+)*){1,4}$/;
const DIAGRAM_KINDS = new Set(["flow", "cycle", "tree", "compare"]);

/** Lengths, in words, a reader on a phone can take in. */
const LIMITS = { explanation: 260, example: 90, hook: 30 };
/** Characters a diagram's box can hold at 200% type on a 360pt phone. */
const LABEL = 32;
const EDGE_LABEL = 18;
const CELL = 44;

const problems = [];
const notes = [];
function problem(where, what) {
  problems.push(`${where}: ${what}`);
}

function emphasis(text) {
  const opens = /\*[A-Za-z]/.test(text);
  const closes = /[A-Za-z]\*/.test(text);
  return opens && closes;
}

function words(text) {
  return text.trim().split(/\s+/).filter(Boolean).length;
}

function prose(where, key, value) {
  if (value === undefined || value === null) return;
  if (typeof value !== "string") return problem(where, `${key} must be a string`);
  if (value.trim() === "") return problem(where, `${key} is blank - leave it out instead`);
  if (emphasis(value)) problem(where, `${key} has markdown emphasis (*like this*): plain prose only`);
  // Headings, bold and links. Not `__`: Python's __len__ is prose here.
  if (/^#|\n#|\*\*|\[[^\]]+\]\(/.test(value)) problem(where, `${key} has markdown: plain prose only`);
  const n = words(value);
  if (LIMITS[key] && n > LIMITS[key]) problem(where, `${key} is ${n} words; keep it under ${LIMITS[key]}`);
}

function diagram(where, d) {
  if (d === undefined || d === null) return;
  if (typeof d !== "object" || Array.isArray(d)) return problem(where, "diagram must be an object");
  if (!DIAGRAM_KINDS.has(d.kind)) return problem(where, `diagram.kind must be one of ${[...DIAGRAM_KINDS].join(", ")}`);
  if (d.caption !== undefined) prose(where, "caption", d.caption);
  if (d.kind === "compare") {
    const cols = d.columns;
    if (!Array.isArray(cols) || cols.length < 2 || cols.length > 4) {
      return problem(where, "a compare diagram has 2 to 4 columns (the first heads the row labels, and may be \"\")");
    }
    const rows = d.rows;
    if (!Array.isArray(rows) || rows.length < 2 || rows.length > 8) return problem(where, "a compare diagram has 2 to 8 rows");
    rows.forEach((row, i) => {
      if (!Array.isArray(row) || row.length !== cols.length) {
        return problem(where, `compare row ${i + 1} has ${Array.isArray(row) ? row.length : 0} cells; the columns say ${cols.length}`);
      }
      row.forEach((cell) => {
        if (typeof cell !== "string" || cell.trim() === "") problem(where, `compare row ${i + 1} has an empty cell`);
        else if (cell.length > CELL) problem(where, `compare cell "${cell.slice(0, 20)}…" is ${cell.length} characters; at most ${CELL}`);
      });
    });
    cols.forEach((c, i) => {
      if (typeof c !== "string" || (i > 0 && c.trim() === "")) problem(where, `compare column ${i + 1} needs a heading`);
      else if (c.length > CELL) problem(where, `compare heading "${c}" is too long`);
    });
    if (d.nodes || d.edges) problem(where, "a compare diagram has columns and rows, not nodes and edges");
    return;
  }
  const nodes = d.nodes;
  const [min, max] = d.kind === "tree" ? [2, 12] : d.kind === "cycle" ? [3, 8] : [2, 9];
  if (!Array.isArray(nodes) || nodes.length < min || nodes.length > max) {
    return problem(where, `a ${d.kind} diagram has ${min} to ${max} nodes`);
  }
  const ids = new Set();
  for (const n of nodes) {
    if (!n || typeof n.id !== "string" || !/^[a-z0-9-]{1,24}$/.test(n.id)) problem(where, `diagram node id ${JSON.stringify(n && n.id)} must be short, lowercase, hyphens`);
    else if (ids.has(n.id)) problem(where, `diagram node id ${n.id} appears twice`);
    else ids.add(n.id);
    if (!n || typeof n.label !== "string" || n.label.trim() === "") problem(where, `diagram node ${n && n.id} needs a label`);
    else if (n.label.length > LABEL) problem(where, `diagram label "${n.label}" is ${n.label.length} characters; at most ${LABEL}`);
  }
  const edges = Array.isArray(d.edges) ? d.edges : [];
  if (d.kind === "cycle") {
    if (edges.length) problem(where, "a cycle's order is its nodes' order; give no edges");
    return;
  }
  if (edges.length === 0) return problem(where, `a ${d.kind} diagram needs edges`);
  const into = new Map();
  const out = new Map();
  for (const e of edges) {
    if (!e || !ids.has(e.from) || !ids.has(e.to)) {
      problem(where, `diagram edge ${JSON.stringify(e)} names a node the diagram does not have`);
      continue;
    }
    if (e.from === e.to) problem(where, `diagram edge ${e.from} → itself`);
    if (e.label !== undefined && (typeof e.label !== "string" || e.label.length > EDGE_LABEL)) {
      problem(where, `diagram edge label "${e.label}" is longer than ${EDGE_LABEL} characters`);
    }
    into.set(e.to, (into.get(e.to) || 0) + 1);
    if (!out.has(e.from)) out.set(e.from, []);
    out.get(e.from).push(e.to);
  }
  // Acyclic, for flow and tree: a loop in a flowchart is a cycle diagram.
  const state = new Map();
  const visit = (n) => {
    if (state.get(n) === 1) return true;
    if (state.get(n) === 2) return false;
    state.set(n, 1);
    for (const m of out.get(n) || []) if (visit(m)) return true;
    state.set(n, 2);
    return false;
  };
  for (const n of ids) if (visit(n)) return problem(where, `the ${d.kind} diagram loops; draw a loop as kind "cycle"`);
  const roots = [...ids].filter((n) => !into.has(n));
  if (d.kind === "tree") {
    if (roots.length !== 1) problem(where, `a tree has exactly one root; this has ${roots.length}`);
    for (const [n, count] of into) if (count > 1) problem(where, `tree node ${n} has ${count} parents; a tree node has one`);
  }
  const touched = new Set(edges.flatMap((e) => [e.from, e.to]));
  for (const n of ids) if (!touched.has(n)) problem(where, `diagram node ${n} is not joined to anything`);
}

// ---- read every bundle -------------------------------------------------------------

const bundles = fs
  .readdirSync(dir)
  .filter((f) => f.endsWith(".json"))
  .sort()
  .map((f) => {
    const raw = fs.readFileSync(path.join(dir, f), "utf8");
    try {
      return { name: f.replace(/\.json$/, ""), doc: JSON.parse(raw) };
    } catch (e) {
      problem(f, `is not JSON: ${e.message}`);
      return null;
    }
  })
  .filter(Boolean);

const concepts = new Map(); // id -> bundle
const titles = new Map(); // lower title -> id
const cards = new Map(); // id -> bundle
const exams = new Map(); // id -> bundle
const requires = new Map(); // from -> [to]
const rewires = []; // requires edges into another bundle's concept
const counts = { concepts: 0, cards: 0, exams: 0, examples: 0, hooks: 0, diagrams: 0 };

for (const { name, doc } of bundles) {
  if (doc.format !== 1) problem(name, "format must be 1");
  for (const c of doc.concepts || []) {
    const where = `${name} ${c.id}`;
    counts.concepts++;
    if (!ID.test(c.id || "")) problem(where, "id must be section/topic/concept, lowercase, hyphens inside a segment");
    if (concepts.has(c.id)) problem(where, `is also declared in ${concepts.get(c.id)}`);
    concepts.set(c.id, name);
    const title = (c.title || "").trim();
    if (!title) problem(where, "needs a title");
    else {
      const key = title.toLowerCase();
      if (titles.has(key)) problem(where, `"${title}" is also the name of ${titles.get(key)}: a concept is global - weight the existing one in your exam instead`);
      else titles.set(key, c.id);
    }
    if (c.aliases !== undefined && !Array.isArray(c.aliases)) problem(where, "aliases must be a list");
    prose(where, "explanation", c.explanation);
    prose(where, "example", c.example);
    prose(where, "hook", c.hook);
    diagram(where, c.diagram);
    if (c.example) counts.examples++;
    if (c.hook) counts.hooks++;
    if (c.diagram) counts.diagrams++;
    if (!c.explanation) notes.push(`${where}: no explanation (legal, but every new concept should carry one)`);
  }
}

for (const { name, doc } of bundles) {
  for (const e of doc.edges || []) {
    const where = `${name} edge ${e.from} -> ${e.to}`;
    if (!KINDS.has(e.kind)) problem(where, `kind must be one of ${[...KINDS].join(", ")}`);
    if (!concepts.has(e.from)) problem(where, `${e.from} is declared nowhere`);
    if (!concepts.has(e.to)) problem(where, `${e.to} is declared nowhere`);
    if (e.kind === "requires") {
      if (!requires.has(e.from)) requires.set(e.from, []);
      requires.get(e.from).push(e.to);
      // An edge giving ANOTHER bundle's concept a new prerequisite is legal,
      // and it costs somebody else: every path that concept is on now
      // downloads this bundle too (`pathNeeds` in build-content-site.cjs). On
      // 28 Sep 2026 two such edges in roles.json made `diagnosis` and `gtm`
      // pull roles.json and study.json for concepts neither path names. Said
      // while writing a bundle, not refused: UPSC history -> polity is meant.
      const owner = concepts.get(e.to);
      if (owner && owner !== name) rewires.push({ name, from: e.from, to: e.to, owner });
    }
  }
  for (const k of doc.cards || []) {
    const where = `${name} card ${k.id}`;
    counts.cards++;
    if (!k.id) problem(where, "needs an id");
    if (cards.has(k.id)) problem(where, `is also in ${cards.get(k.id)}`);
    cards.set(k.id, name);
    if (!concepts.has(k.concept)) problem(where, `names ${k.concept}, which is declared nowhere`);
    for (const key of ["prompt", "answer"]) {
      if (typeof k[key] !== "string" || k[key].trim() === "") problem(where, `needs a ${key}`);
      else if (emphasis(k[key])) problem(where, `${key} has markdown emphasis`);
    }
  }
  for (const x of doc.exams || []) {
    const where = `${name} exam ${x.id}`;
    counts.exams++;
    if (!/^[a-z0-9]+(?:-[a-z0-9]+)*$/.test(x.id || "")) problem(where, "an exam id is lowercase with hyphens, and becomes a file name");
    if (exams.has(x.id)) problem(where, `is also in ${exams.get(x.id)}`);
    exams.set(x.id, name);
    if (!x.name) problem(where, "needs a name");
    const seen = new Set();
    for (const s of x.concepts || []) {
      if (!concepts.has(s.concept)) problem(where, `weights ${s.concept}, which is declared nowhere`);
      if (seen.has(s.concept)) problem(where, `weights ${s.concept} twice`);
      seen.add(s.concept);
      if (!WEIGHTS.has(s.weight)) problem(where, `weight ${JSON.stringify(s.weight)} on ${s.concept}; use rare, occasional, common or core`);
      for (const f of s.formats || []) if (!FORMATS.has(f)) problem(where, `format ${f} on ${s.concept} is not one the core knows; leave formats out`);
      if (s.papers_in_ten !== undefined && !(Number.isInteger(s.papers_in_ten) && s.papers_in_ten >= 0 && s.papers_in_ten <= 10)) {
        problem(where, `papers_in_ten on ${s.concept} is 0 to 10`);
      }
    }
    if ((x.concepts || []).length === 0) problem(where, "weights no concepts");
  }
}

// `requires` must be a DAG across everything, because the app joins bundles.
{
  const state = new Map();
  const stack = [];
  const visit = (n) => {
    if (state.get(n) === 1) {
      const loop = stack.slice(stack.indexOf(n)).concat(n);
      problem("requires", `loops: ${loop.join(" -> ")}`);
      return true;
    }
    if (state.get(n) === 2) return false;
    state.set(n, 1);
    stack.push(n);
    for (const m of requires.get(n) || []) if (visit(m)) return true;
    stack.pop();
    state.set(n, 2);
    return false;
  };
  for (const n of requires.keys()) if (visit(n)) break;
}

// ---- say so ------------------------------------------------------------------------

if (focus) {
  const one = bundles.find((b) => b.name === focus);
  if (!one) problem(focus, "no such bundle in content/");
  else {
    const c = one.doc.concepts || [];
    const k = one.doc.cards || [];
    const perConcept = new Map();
    for (const card of k) perConcept.set(card.concept, (perConcept.get(card.concept) || 0) + 1);
    const thin = c.filter((x) => (perConcept.get(x.id) || 0) < 2).map((x) => x.id);
    console.log(
      `${focus}: ${c.length} concepts, ${k.length} cards, ${(one.doc.edges || []).length} edges, ` +
        `${(one.doc.exams || []).length} roadmaps; ${c.filter((x) => x.example).length} examples, ` +
        `${c.filter((x) => x.hook).length} hooks, ${c.filter((x) => x.diagram).length} diagrams`,
    );
    if (thin.length) console.log(`  fewer than two cards: ${thin.slice(0, 12).join(", ")}${thin.length > 12 ? ", …" : ""}`);
    const own = new Set(c.map((x) => x.id));
    const orphans = c.filter((x) => !(one.doc.edges || []).some((e) => e.from === x.id || e.to === x.id)).map((x) => x.id);
    if (orphans.length) console.log(`  joined to nothing by an edge: ${orphans.slice(0, 12).join(", ")}`);
    const unweighted = c.filter((x) => ![...exams.keys()].some((id) => {
      const b = bundles.find((bb) => bb.name === exams.get(id));
      return (b.doc.exams || []).find((e) => e.id === id).concepts.some((s) => s.concept === x.id);
    })).map((x) => x.id);
    if (unweighted.length) console.log(`  on no roadmap yet: ${unweighted.slice(0, 12).join(", ")}`);
    const mine = rewires.filter((r) => r.name === focus);
    if (mine.length) {
      console.log(`  gives another bundle's concept a prerequisite - every path on it will download ${focus} too;`);
      console.log(`  reverse it or make it part_of / example_of unless that is meant:`);
      for (const r of mine.slice(0, 12)) console.log(`    ${r.from} -> ${r.to} (${r.owner})`);
    }
    void own;
  }
}

for (const p of problems.slice(0, 200)) console.log(`PROBLEM ${p}`);
if (problems.length > 200) console.log(`... and ${problems.length - 200} more`);
console.log(
  `${bundles.length} bundles, ${counts.concepts} concepts, ${counts.cards} cards, ${counts.exams} roadmaps, ` +
    `${counts.examples} examples, ${counts.hooks} hooks, ${counts.diagrams} diagrams: ` +
    (problems.length === 0 ? "no problems." : `${problems.length} problem(s).`),
);
process.exit(problems.length === 0 ? 0 : 1);

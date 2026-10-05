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
// And the keys ADR-0107 added, which today's loader ignores and the core
// checks once it reads them:
//
//   - `when` on a concept: whole years, negative before the common era, a
//     `to` never before its `from`
//   - `sources` on a concept: a title, and a kind the core knows
//   - `facet` on a concept: one of the eight
//   - `districts` in a bundle: a two-segment prefix named once across
//     content/, with a title of at most 40 characters
//   - `lineage` in a bundle: both ends declared, one of them in this bundle,
//     a `why` of one sentence, never backwards in time when both ends are
//     dated, and never a loop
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
// ADR-0107 §2. A surface may draw a work differently from a theorem; the core
// never schedules by it.
const FACETS = new Set(["idea", "theorem", "problem", "work", "discovery", "event", "practice", "place"]);
const SOURCE_KINDS = new Set(["book", "paper", "law", "standard", "talk", "site"]);
const DISTRICT_PREFIX = /^[a-z0-9]+(?:-[a-z0-9]+)*\/[a-z0-9]+(?:-[a-z0-9]+)*$/;
/** A district's name is a heading on a phone, at 200% type. */
const DISTRICT_TITLE = 40;
/** A lineage's `why` is one sentence (ADR-0107 §3). */
const WHY_WORDS = 40;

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

/** ADR-0107 §2: `when`, `sources` and `facet` on one concept. */
function dated(where, c) {
  if (c.when !== undefined) {
    const w = c.when;
    if (!w || typeof w !== "object" || Array.isArray(w)) problem(where, "when must be an object: { from, to, approx }");
    else {
      if (!Number.isInteger(w.from)) problem(where, "when.from must be a whole year (negative before the common era)");
      if (w.to !== undefined && !Number.isInteger(w.to)) problem(where, "when.to must be a whole year");
      if (Number.isInteger(w.from) && Number.isInteger(w.to) && w.to < w.from) problem(where, `when.to (${w.to}) is before when.from (${w.from})`);
      if (w.approx !== undefined && typeof w.approx !== "boolean") problem(where, "when.approx is true or false");
      for (const k of Object.keys(w)) if (!["from", "to", "approx"].includes(k)) problem(where, `when has an unknown key ${k}`);
    }
  }
  if (c.sources !== undefined) {
    if (!Array.isArray(c.sources) || c.sources.length === 0) problem(where, "sources must be a non-empty list, or left out");
    else
      for (const s of c.sources) {
        if (!s || typeof s.title !== "string" || s.title.trim() === "") problem(where, "every source needs a title");
        if (s && s.by !== undefined && (typeof s.by !== "string" || s.by.trim() === "")) problem(where, "a source's by is a name");
        if (s && s.year !== undefined && !Number.isInteger(s.year)) problem(where, "a source's year is a whole year");
        if (s && s.kind !== undefined && !SOURCE_KINDS.has(s.kind)) problem(where, `source kind ${JSON.stringify(s.kind)}; use ${[...SOURCE_KINDS].join(", ")}`);
      }
  }
  if (c.facet !== undefined && !FACETS.has(c.facet)) problem(where, `facet ${JSON.stringify(c.facet)}; use ${[...FACETS].join(", ")}`);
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
const counts = { concepts: 0, cards: 0, exams: 0, examples: 0, hooks: 0, diagrams: 0, lineage: 0 };
const whenOf = new Map(); // id -> when, for lineage's order in time
const districtNames = new Map(); // prefix -> bundle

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
    dated(where, c);
    if (c.when && Number.isInteger(c.when.from)) whenOf.set(c.id, c.when);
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

// ADR-0107 §1 and §3: the districts a bundle names, and what led to what.
const lineageOut = new Map(); // from -> [to]
const lineageSeen = new Set();
for (const { name, doc } of bundles) {
  if (doc.districts !== undefined && !Array.isArray(doc.districts)) problem(name, "districts must be a list");
  for (const d of Array.isArray(doc.districts) ? doc.districts : []) {
    const where = `${name} district ${d && d.prefix}`;
    if (!d || !DISTRICT_PREFIX.test(d.prefix || "")) {
      problem(where, "a district's prefix is the first two segments of an id, like math/number");
      continue;
    }
    if (districtNames.has(d.prefix)) problem(where, `is also named in ${districtNames.get(d.prefix)}: a district is named once`);
    districtNames.set(d.prefix, name);
    if (typeof d.title !== "string" || d.title.trim() === "") problem(where, "needs a title");
    else if (d.title.length > DISTRICT_TITLE) problem(where, `title is ${d.title.length} characters; at most ${DISTRICT_TITLE}`);
    if (d.curious !== undefined && typeof d.curious !== "boolean") problem(where, "curious is true or false");
    if (d.order !== undefined && !Number.isInteger(d.order)) problem(where, "order is a whole number");
    if (![...concepts.keys()].some((id) => id.startsWith(d.prefix + "/"))) notes.push(`${where}: no concept lives here yet`);
  }
  if (doc.lineage !== undefined && !Array.isArray(doc.lineage)) problem(name, "lineage must be a list");
  for (const l of Array.isArray(doc.lineage) ? doc.lineage : []) {
    const where = `${name} lineage ${l && l.from} -> ${l && l.to}`;
    counts.lineage++;
    if (!l || !concepts.has(l.from)) problem(where, `${l && l.from} is declared nowhere`);
    if (!l || !concepts.has(l.to)) problem(where, `${l && l.to} is declared nowhere`);
    if (!l) continue;
    if (l.from === l.to) problem(where, "leads to itself");
    if (concepts.get(l.from) !== name && concepts.get(l.to) !== name) problem(where, "neither end lives in this bundle; write it where one of them does");
    const key = `${l.from}\n${l.to}`;
    if (lineageSeen.has(key)) problem(where, "is written twice");
    lineageSeen.add(key);
    if (typeof l.why !== "string" || l.why.trim() === "") problem(where, "needs a why: a link nobody can explain is a guess");
    else {
      prose(where, "why", l.why);
      if (words(l.why) > WHY_WORDS) problem(where, `why is ${words(l.why)} words; one sentence, at most ${WHY_WORDS}`);
    }
    // An influence cannot run backwards in time: `from` may not begin after
    // `to` has ended, when both are dated.
    const a = whenOf.get(l.from);
    const b = whenOf.get(l.to);
    if (a && b && a.from > (Number.isInteger(b.to) ? b.to : b.from)) {
      problem(where, `runs backwards in time: ${l.from} begins in ${a.from}, after ${l.to} ended`);
    }
    if (!lineageOut.has(l.from)) lineageOut.set(l.from, []);
    lineageOut.get(l.from).push(l.to);
  }
}
{
  const state = new Map();
  const stack = [];
  const visit = (n) => {
    if (state.get(n) === 1) {
      problem("lineage", `loops: ${stack.slice(stack.indexOf(n)).concat(n).join(" -> ")}`);
      return true;
    }
    if (state.get(n) === 2) return false;
    state.set(n, 1);
    stack.push(n);
    for (const m of lineageOut.get(n) || []) if (visit(m)) return true;
    stack.pop();
    state.set(n, 2);
    return false;
  };
  for (const n of lineageOut.keys()) if (visit(n)) break;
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
    // ADR-0107 §7: a work or an event that led to nothing and came from
    // nothing is a date in a list, not a story.
    const inLineage = new Set();
    for (const b of bundles) for (const l of b.doc.lineage || []) if (l) inLineage.add(l.from), inLineage.add(l.to);
    const unstoried = c.filter((x) => (x.facet === "work" || x.facet === "event") && !inLineage.has(x.id)).map((x) => x.id);
    if (unstoried.length) console.log(`  a work or event with no lineage: ${unstoried.slice(0, 12).join(", ")}${unstoried.length > 12 ? ", …" : ""}`);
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
    `${counts.examples} examples, ${counts.hooks} hooks, ${counts.diagrams} diagrams` +
    (counts.lineage ? `, ${counts.lineage} lineage` : "") +
    ": " +
    (problems.length === 0 ? "no problems." : `${problems.length} problem(s).`),
);
process.exit(problems.length === 0 ? 0 : 1);

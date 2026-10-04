#!/usr/bin/env node
// How the roadmaps in content/ link to each other - a report, never a gate.
//
//   node tools/links.cjs                  # the whole library
//   node tools/links.cjs gmat ml          # two roadmaps, side by side
//
// Reads content/ with nothing built, in well under a second, and says where
// two roadmaps that care about the same thing are not yet joined:
//
//   - roadmaps that share no concept with any other roadmap
//   - **the same idea written twice**: a title or an alias that concepts in two
//     different bundles both answer to, and whether an edge already joins them
//   - districts over twenty concepts (ADR-0091 draws one district per
//     `prefix/topic/`, and past about twenty it draws as a knot), and districts
//     with no link to any other district, which the Atlas can only float
//   - for two named roadmaps: the concepts both weight, the edges between their
//     concepts, and the same-name pairs between them
//
// It suggests; it refuses nothing, and it always exits 0.
// `tools/check-content.cjs` is what refuses, and `cargo test -p brain-wire` is
// the authority over both. How to act on what this prints is in
// `docs/runbooks/update-the-roadmaps.md`.

const fs = require("fs");
const path = require("path");

const dir = path.join(__dirname, "..", "content");
const [left, right] = process.argv.slice(2);

/** About this many concepts make a district the Atlas can draw (ADR-0091). */
const DISTRICT = 20;

const bundles = fs
  .readdirSync(dir)
  .filter((f) => f.endsWith(".json"))
  .sort()
  .map((f) => ({ name: f, parsed: JSON.parse(fs.readFileSync(path.join(dir, f), "utf8")) }));

const home = new Map();
const titleOf = new Map();
for (const b of bundles) {
  for (const c of b.parsed.concepts || []) {
    home.set(c.id, b.name);
    titleOf.set(c.id, c.title || c.id);
  }
}
const district = (id) => id.split("/").slice(0, 2).join("/");

// Every edge whose ends both exist, and a quick way to ask whether two
// concepts are joined directly.
const edges = [];
const joined = new Set();
for (const b of bundles) {
  for (const e of b.parsed.edges || []) {
    if (!e || !home.has(e.from) || !home.has(e.to)) continue;
    edges.push(e);
    joined.add(`${e.from}\n${e.to}`);
    joined.add(`${e.to}\n${e.from}`);
  }
}

const roadmaps = [];
for (const b of bundles) {
  for (const x of b.parsed.exams || []) {
    roadmaps.push({
      id: x.id,
      name: x.name || x.id,
      bundle: b.name,
      group: x.group || "More",
      concepts: new Set((x.concepts || []).map((held) => held.concept)),
    });
  }
}
const roadmap = new Map(roadmaps.map((r) => [r.id, r]));

/** Names a concept answers to: its title and its aliases, folded. */
const fold = (s) => String(s).toLowerCase().replace(/\s+/g, " ").trim();
const answersTo = new Map();
for (const b of bundles) {
  for (const c of b.parsed.concepts || []) {
    for (const name of [c.title, ...(c.aliases || [])]) {
      if (!name) continue;
      const key = fold(name);
      if (!answersTo.has(key)) answersTo.set(key, new Set());
      answersTo.get(key).add(c.id);
    }
  }
}

/** Pairs of concepts in different bundles answering to one name. */
function twins(within) {
  const seen = new Set();
  const out = [];
  for (const [name, ids] of answersTo) {
    const list = [...ids].filter((id) => !within || within.has(id));
    for (let i = 0; i < list.length; i++) {
      for (let j = i + 1; j < list.length; j++) {
        const [a, b] = [list[i], list[j]].sort();
        if (home.get(a) === home.get(b)) continue;
        const key = `${a}\n${b}`;
        if (seen.has(key)) continue;
        seen.add(key);
        out.push({ name, a, b, linked: joined.has(key) });
      }
    }
  }
  return out.sort((x, y) => Number(x.linked) - Number(y.linked) || x.name.localeCompare(y.name));
}

const say = (line = "") => console.log(line);
const show = (id) => `${titleOf.get(id)} (${id}, ${home.get(id)})`;

if (left && right) {
  const a = roadmap.get(left);
  const b = roadmap.get(right);
  for (const [asked, found] of [[left, a], [right, b]]) {
    if (!found) {
      say(`No roadmap called ${JSON.stringify(asked)}. The ids are in content/*.json under exams[].id.`);
      process.exit(0);
    }
  }

  say(`${a.name} (${a.id}, ${a.concepts.size} concepts) and ${b.name} (${b.id}, ${b.concepts.size} concepts)`);
  say();

  const shared = [...a.concepts].filter((id) => b.concepts.has(id)).sort();
  say(`Weighted by both: ${shared.length}`);
  for (const id of shared) say(`  ${show(id)}`);
  say();

  const between = edges.filter(
    (e) => (a.concepts.has(e.from) && b.concepts.has(e.to)) || (b.concepts.has(e.from) && a.concepts.has(e.to))
  ).filter((e) => !(shared.includes(e.from) && shared.includes(e.to)));
  say(`Edges between them: ${between.length}`);
  for (const e of between) say(`  ${titleOf.get(e.from)} -${e.kind}-> ${titleOf.get(e.to)}`);
  say();

  const both = new Set([...a.concepts, ...b.concepts]);
  const pairs = twins(both).filter(
    (t) => (a.concepts.has(t.a) && b.concepts.has(t.b)) || (b.concepts.has(t.a) && a.concepts.has(t.b))
  );
  say(`One name, two concepts, across them: ${pairs.length}`);
  for (const t of pairs) {
    say(`  "${t.name}": ${show(t.a)}  /  ${show(t.b)}${t.linked ? "  - already joined" : ""}`);
  }
  process.exit(0);
}

// ---- the whole library ----

say(
  `${bundles.length} bundles, ${home.size} concepts, ${new Set([...home.keys()].map(district)).size} districts, ` +
    `${roadmaps.length} roadmaps, ${edges.length} edges`
);
say();

const alone = roadmaps.filter(
  (r) => !roadmaps.some((o) => o !== r && [...r.concepts].some((id) => o.concepts.has(id)))
);
say(`Roadmaps sharing no concept with any other: ${alone.length} of ${roadmaps.length}`);
for (const r of alone) say(`  ${r.id}  ${r.name}  [${r.group}, ${r.bundle}]`);
say();

const all = twins(null);
const loose = all.filter((t) => !t.linked);
say(`One name, two concepts in two bundles: ${all.length}, of which ${loose.length} not joined by any edge`);
for (const t of loose) say(`  "${t.name}": ${show(t.a)}  /  ${show(t.b)}`);
say();

const size = new Map();
for (const id of home.keys()) size.set(district(id), (size.get(district(id)) || 0) + 1);
const crowded = [...size].filter(([, n]) => n > DISTRICT).sort((x, y) => y[1] - x[1]);
say(`Districts over ${DISTRICT} concepts: ${crowded.length}`);
for (const [d, n] of crowded) say(`  ${d}/  ${n}`);
say();

const reaches = new Set();
for (const e of edges) {
  if (district(e.from) !== district(e.to)) {
    reaches.add(district(e.from));
    reaches.add(district(e.to));
  }
}
const islands = [...size.keys()].filter((d) => !reaches.has(d)).sort();
say(`Districts with no link to another district: ${islands.length}`);
for (const d of islands) say(`  ${d}/  (${size.get(d)} concepts, ${[...home].find(([id]) => district(id) === d)[1]})`);
say();
say("Two roadmaps side by side: node tools/links.cjs <roadmap> <roadmap>");

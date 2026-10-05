#!/usr/bin/env node
// Rebuilds the master roadmaps that are overlays over other roadmaps.
//
//   node tools/overlays.cjs           rewrite every overlay file
//   node tools/overlays.cjs --check   exit 1 if any overlay is out of date
//
// An overlay declares no concepts of its own. It weights every concept its
// parts weight, at the heaviest weight any part gives, in the parts' order -
// so a master path can never drift from the subject paths it is made of, and
// a concept added to a subject bundle reaches the master path by running this.
//
// Domain Expansion is the owner's name for the whole UPSC syllabus as one path
// (ADR-0097). The MBBS and engineering masters join this list when their
// bundles land.
//
// ## An overlay a bundle declares for itself (ADR-0107 §6)
//
// Polymath is twelve roadmaps and the doors into them, and it is not "the
// heaviest weight any part gives" - that would make all 1,600 concepts core and
// the path a year with no shape. So a bundle may carry its own recipe, under a
// key the loader ignores:
//
//   "overlay": { "of": [roadmap ids], "spine": [concept ids], "doors": [bundles] }
//
// - a concept on the **spine** is core where any part weights it core, and
//   common otherwise;
// - every other concept a part weights is occasional where a part weights it
//   core or common, and rare otherwise;
// - every concept in a **doors** bundle that is not already weighted is rare:
//   How things work is the on-ramp, and browsing it is already the path.
//
// The overlay is still written out in full, concept by concept, so a build
// that has never heard of this key reads an ordinary roadmap.

const fs = require("fs");
const path = require("path");

const dir = path.join(__dirname, "..", "content");

const OVERLAYS = [
  {
    file: "upsc.json",
    about:
      "Domain Expansion: the whole UPSC Civil Services syllabus as one roadmap, GS1 to GS4. " +
      "An overlay over the four UPSC bundles, built by tools/overlays.cjs - it declares no " +
      "concepts of its own and weights every concept the five UPSC roadmaps weight, at the " +
      "heaviest weight any of them gives.",
    exam: {
      id: "upsc-domain-expansion",
      name: "Domain Expansion",
      blurb: "The whole UPSC map: GS1 to GS4 in one path",
      group: "UPSC",
    },
    // The papers' order: GS1 history, GS1 and GS3 geography, GS2 polity, GS3
    // economy, GS4 ethics. The core decides the path from prerequisites; this
    // only decides which part a concept is listed under first.
    parts: ["upsc-history", "upsc-geography", "upsc-polity", "upsc-economy", "upsc-ethics"],
  },
];

const RANK = { rare: 0, occasional: 1, common: 2, core: 3 };

function exams() {
  const byId = new Map();
  for (const f of fs.readdirSync(dir).filter((f) => f.endsWith(".json")).sort()) {
    const doc = JSON.parse(fs.readFileSync(path.join(dir, f), "utf8"));
    for (const x of doc.exams || []) byId.set(x.id, x);
  }
  return byId;
}

function build(overlay, byId) {
  const weight = new Map();
  for (const part of overlay.parts) {
    const exam = byId.get(part);
    if (!exam) throw new Error(`${overlay.file}: no roadmap called ${part}`);
    for (const { concept, weight: w } of exam.concepts) {
      if (!weight.has(concept) || RANK[w] > RANK[weight.get(concept)]) weight.set(concept, w);
    }
  }
  const doc = {
    format: 1,
    about: overlay.about,
    concepts: [],
    edges: [],
    cards: [],
    exams: [
      {
        ...overlay.exam,
        concepts: [...weight].map(([concept, w]) => ({ concept, weight: w })),
      },
    ],
  };
  return JSON.stringify(doc, null, 2) + "\n";
}

/** A bundle's own overlay recipe, rebuilt into its `exams` (ADR-0107 §6). */
function declared(file, doc, byId) {
  const recipe = doc.overlay;
  const exam = (doc.exams || [])[0];
  if (!exam) throw new Error(`${file}: an overlay needs one exam to carry its name, blurb and group`);
  const spine = new Set(recipe.spine || []);
  const weight = new Map();
  for (const part of recipe.of || []) {
    const x = byId.get(part);
    if (!x) throw new Error(`${file}: no roadmap called ${part}`);
    for (const { concept, weight: w } of x.concepts) {
      const mine = spine.has(concept)
        ? w === "core" ? "core" : "common"
        : w === "core" || w === "common" ? "occasional" : "rare";
      if (!weight.has(concept) || RANK[mine] > RANK[weight.get(concept)]) weight.set(concept, mine);
    }
  }
  for (const id of spine) {
    if (!weight.has(id)) throw new Error(`${file}: ${id} is on the spine but no part weights it`);
  }
  for (const bundle of recipe.doors || []) {
    const door = JSON.parse(fs.readFileSync(path.join(dir, `${bundle}.json`), "utf8"));
    for (const c of door.concepts || []) if (!weight.has(c.id)) weight.set(c.id, "rare");
  }
  const out = {
    format: 1,
    about: doc.about,
    overlay: recipe,
    concepts: [],
    edges: [],
    cards: [],
    exams: [
      {
        id: exam.id,
        name: exam.name,
        blurb: exam.blurb,
        group: exam.group,
        concepts: [...weight].map(([concept, w]) => ({ concept, weight: w })),
      },
    ],
  };
  return JSON.stringify(out, null, 2) + "\n";
}

const check = process.argv.includes("--check");
const byId = exams();
let stale = 0;
const recipes = fs
  .readdirSync(dir)
  .filter((f) => f.endsWith(".json"))
  .sort()
  .map((f) => [f, JSON.parse(fs.readFileSync(path.join(dir, f), "utf8"))])
  .filter(([, doc]) => doc.overlay);
for (const [file, doc] of recipes) {
  const want = declared(file, doc, byId);
  const at = path.join(dir, file);
  const have = fs.readFileSync(at, "utf8").replace(/\r\n/g, "\n");
  const x = JSON.parse(want).exams[0];
  const by = { core: 0, common: 0, occasional: 0, rare: 0 };
  for (const held of x.concepts) by[held.weight]++;
  const tally = `${x.concepts.length} concepts (${by.core} core, ${by.common} common, ${by.occasional} occasional, ${by.rare} rare)`;
  if (have === want) console.log(`${file}: ${x.name}, ${tally}, up to date`);
  else if (check) {
    console.log(`${file}: out of date - run node tools/overlays.cjs`);
    stale++;
  } else {
    fs.writeFileSync(at, want);
    console.log(`${file}: ${x.name}, ${tally}, rewritten`);
  }
}
for (const overlay of OVERLAYS) {
  const want = build(overlay, byId);
  const file = path.join(dir, overlay.file);
  const have = fs.existsSync(file) ? fs.readFileSync(file, "utf8").replace(/\r\n/g, "\n") : "";
  const n = JSON.parse(want).exams[0].concepts.length;
  if (have === want) {
    console.log(`${overlay.file}: ${overlay.exam.name}, ${n} concepts, up to date`);
  } else if (check) {
    console.log(`${overlay.file}: out of date - run node tools/overlays.cjs`);
    stale++;
  } else {
    fs.writeFileSync(file, want);
    console.log(`${overlay.file}: ${overlay.exam.name}, ${n} concepts, rewritten`);
  }
}
process.exit(stale ? 1 : 0);

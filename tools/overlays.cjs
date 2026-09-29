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

const check = process.argv.includes("--check");
const byId = exams();
let stale = 0;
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

#!/usr/bin/env node
//! The content database, rendered as static files a page host can serve.
//!
//! ## Why this exists
//!
//! `app/lib/core/updates.dart` used to ask PostgREST four questions (ADR-0055).
//! Every one of them has an answer that changes only when `content/` changes,
//! and none of them is about the reader — so none of them needs a database at
//! request time. This computes all four answers once, at publish, and writes
//! them as files. See ADR-0082.
//!
//! The four shapes are deliberately the ones the Dart already parsed, so the
//! client change was a URL change and not a parser change:
//!
//! ```text
//!   index.json            [{name, version, bytes}]            was bundle_index
//!   catalog.json          [{id, name, blurb, group, …}]       was roadmap_catalog
//!   paths/<exam>.json     [{bundle, version}]                 was path_bundles
//!   bundles/<name>.json   the bundle, verbatim                was bundle_json
//! ```
//!
//! `bundles/<name>.json` is the one that got simpler: PostgREST had to wrap a
//! bundle as `[{"body": {…}}]` because a view returns rows. A file server can
//! just serve the file, and pretending otherwise would have been a lie about
//! what this is.
//!
//! ## `version` is the sha256 of the exact bytes
//!
//! Same rule the database used, and for the same reason: the phone compares it
//! against what it holds and downloads only what differs. A timestamp would
//! re-download every bundle on every publish.
//!
//! ## Usage
//!
//! ```bash
//! node tools/build-content-site.cjs            # write site/content/
//! node tools/build-content-site.cjs --check    # verify, write nothing
//! node tools/build-content-site.cjs --out <dir>
//! ```
//!
//! `--check` is what the sweep runs. It rebuilds into memory and compares, so
//! a hand-edited file under `site/content/` is a failure rather than a thing
//! that quietly ships.

'use strict';

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const ROOT = path.resolve(__dirname, '..');
const SOURCE = path.join(ROOT, 'content');

/** Every bundle in `content/`, read from the directory rather than a list. */
function read() {
  const names = fs
    .readdirSync(SOURCE)
    .filter((n) => n.endsWith('.json'))
    .sort();
  if (names.length === 0) {
    throw new Error('content/ holds no bundles; this would publish an empty site');
  }
  return names.map((name) => {
    const bytes = fs.readFileSync(path.join(SOURCE, name));
    let parsed;
    try {
      parsed = JSON.parse(bytes.toString('utf8'));
    } catch (error) {
      throw new Error(`${name} is not valid JSON: ${error.message}`);
    }
    return {
      name,
      bytes,
      parsed,
      version: crypto.createHash('sha256').update(bytes).digest('hex'),
    };
  });
}

/**
 * Which bundle each concept lives in.
 *
 * A concept id appearing in two bundles is the collision `bundles.rs` already
 * fails on; this refuses it too rather than silently picking one, because the
 * answer here decides what a phone downloads.
 */
function homes(bundles) {
  const home = new Map();
  for (const b of bundles) {
    for (const concept of b.parsed.concepts || []) {
      if (!concept || typeof concept.id !== 'string') continue;
      const already = home.get(concept.id);
      if (already && already !== b.name) {
        throw new Error(`concept ${concept.id} is in both ${already} and ${b.name}`);
      }
      home.set(concept.id, b.name);
    }
  }
  return home;
}

/**
 * Everything the graph says that is not true — checked here, once, rather than
 * on a phone that has already downloaded it.
 *
 * The generator refused four things before this: unparseable JSON, an empty
 * `content/`, a concept in two bundles, and a path id that is not a safe file
 * name. It never once checked that an **edge points at a concept that exists**,
 * and a dangling edge is silent all the way down — `Territory.from` looks the
 * endpoint up, gets null, and skips it. A road nobody can see is missing is a
 * road nobody fixes.
 *
 * The cycle check is **I-6**, which the core holds as an invariant and the
 * publisher had no opinion about. A `requires` cycle means no learning order
 * exists, so the core refuses the whole graph — on the phone, after the
 * download, as a screen that will not open.
 */
function audit(bundles, home) {
  const faults = [];
  for (const b of bundles) {
    for (const edge of b.parsed.edges || []) {
      if (!edge || typeof edge.from !== 'string' || typeof edge.to !== 'string') {
        faults.push(b.name + ': an edge is missing from/to');
        continue;
      }
      for (const end of [edge.from, edge.to]) {
        if (!home.has(end)) {
          faults.push(b.name + ': an edge names ' + end + ', which is in no bundle');
        }
      }
      if (edge.from === edge.to) {
        faults.push(b.name + ': ' + edge.from + ' is joined to itself');
      }
    }
    // ADR-0107 §3. A lineage orders nothing and pulls no download, but a
    // phone that draws "led to" toward a concept nobody declared would draw
    // a road to nowhere, so its ends are held to the same rule as an edge's.
    for (const line of Array.isArray(b.parsed.lineage) ? b.parsed.lineage : []) {
      if (!line || typeof line.from !== 'string' || typeof line.to !== 'string') {
        faults.push(b.name + ': a lineage is missing from/to');
        continue;
      }
      for (const end of [line.from, line.to]) {
        if (!home.has(end)) {
          faults.push(b.name + ': a lineage names ' + end + ', which is in no bundle');
        }
      }
      if (typeof line.why !== 'string' || line.why.trim() === '') {
        faults.push(b.name + ': the lineage ' + line.from + ' -> ' + line.to + ' has no why');
      }
    }
    for (const exam of b.parsed.exams || []) {
      for (const held of (exam && exam.concepts) || []) {
        if (!held || typeof held.concept !== 'string') {
          faults.push(b.name + ': path ' + (exam && exam.id) + ' holds an entry with no concept');
        } else if (!home.has(held.concept)) {
          faults.push(
            b.name + ': path ' + exam.id + ' names ' + held.concept + ', which is in no bundle',
          );
        }
      }
    }
  }

  // I-6, by Kahn's algorithm over `requires` alone. The other three kinds
  // cannot make a cycle that matters, which is the same reason
  // `graph.rs::non_requires_edges_never_create_a_cycle` exists.
  const outgoing = new Map();
  const indegree = new Map();
  for (const id of home.keys()) {
    outgoing.set(id, []);
    indegree.set(id, 0);
  }
  for (const b of bundles) {
    for (const edge of b.parsed.edges || []) {
      if (!edge || edge.kind !== 'requires') continue;
      if (!outgoing.has(edge.from) || !indegree.has(edge.to)) continue;
      outgoing.get(edge.from).push(edge.to);
      indegree.set(edge.to, indegree.get(edge.to) + 1);
    }
  }
  const ready = [...indegree].filter((row) => row[1] === 0).map((row) => row[0]);
  let settled = 0;
  while (ready.length > 0) {
    settled++;
    for (const next of outgoing.get(ready.pop())) {
      indegree.set(next, indegree.get(next) - 1);
      if (indegree.get(next) === 0) ready.push(next);
    }
  }
  if (settled !== home.size) {
    const inside = [...indegree].filter((row) => row[1] > 0).map((row) => row[0]);
    faults.push(
      'a requires cycle runs through ' +
        inside.length +
        ' concepts, beginning ' +
        inside.slice(0, 4).join(', ') +
        ' — no learning order exists (I-6)',
    );
  }

  if (faults.length > 0) {
    throw new Error('the content does not hold together:\n  - ' + faults.join('\n  - '));
  }
}

/**
 * Which bundles each bundle leans on — the `bundle_needs` view.
 *
 * A bundle whose **prerequisites** name a concept living elsewhere needs that
 * bundle too.
 *
 * ## What actually happens without it, which is not what this said
 *
 * This used to claim the core "refuses the lot". It does not, and that was
 * checked rather than believed (23 Sep 2026):
 * `ConceptGraph::builder().edge()` says in as many words that it registers
 * *either endpoint that is new*, so an edge naming an absent concept quietly
 * **invents** it — a graph node with no title, no explanation and no cards.
 * `build()` succeeds, `check_acyclic` passes, nothing anywhere fails.
 *
 * That is worse than a refusal, not better. The invented node is a real
 * prerequisite as far as the core is concerned, so it can be counted in a
 * depth, walked by `prerequisites_of`, and offered as the thing to learn next
 * — a row on Today with an id where its name should be. `territory.dart` drops
 * it, so the map does not show it, which means the one surface that would make
 * the mistake obvious is the one surface that hides it.
 *
 * ## Why only `requires` pulls, since 23 Sep 2026
 *
 * This used to note *both ends of every edge*, whatever kind it was, and the
 * cost of that was invisible because it is paid on somebody else's phone.
 * Measured before the change: **15 cross-bundle edges made 15 of the 51 paths
 * download more than their own bundle**, and three of them — `diagnosis`,
 * `information`, `sharp-edges` — pulled five bundles and 325 KB of a 676 KB
 * library in order to read 34 KB of it. Eleven of those fifteen edges were
 * `example_of`, `part_of` or `contradicts`.
 *
 * The difference between the kinds is not stylistic. **`requires` is the only
 * one the core cannot do without**: it orders learning, `depth` is computed
 * from it, and a missing prerequisite is a schedule that is wrong rather than a
 * picture that is thinner. The other three are associative — they say *this
 * resembles that*, and a reader who does not hold the far concept loses a
 * remark, not a plan.
 *
 * So the others become [borders] instead, and the far end travels as a name.
 * That is what makes cross-linking affordable at all: with every kind pulling,
 * the honest fix for eight disconnected islands — authoring edges between them
 * — collapses per-path delivery into *download everything*, and ADR-0082's
 * whole argument with it.
 */
function needs(bundles, home) {
  const out = new Map(bundles.map((b) => [b.name, new Set()]));
  const note = (from, conceptId) => {
    const lives = home.get(conceptId);
    if (lives && lives !== from) out.get(from).add(lives);
  };
  for (const b of bundles) {
    for (const edge of b.parsed.edges || []) {
      if (!edge || edge.kind !== 'requires') continue;
      note(b.name, edge.from);
      note(b.name, edge.to);
    }
  }
  return out;
}

/**
 * Every bundle **one path** needs — its own, the homes of the concepts it
 * names, and whatever those lean on.
 *
 * ## The bundle a path lives in is not the granularity of what it needs
 *
 * This used to be [closure] over the *bundle's* needs, which quietly made every
 * path in a bundle pay for every other path in it. Measured 23 Sep 2026: six
 * roadmaps of fifty-one name a concept outside their own bundle, usually **one
 * concept** — and that made all fourteen of `hard-won.json`'s paths pull
 * `roadmaps.json`, `tech-roles.json` and `curious.json`, because `sharp-edges`
 * wanted one concept from the first, `diagnosis` one from the second and
 * `information` four from the third. Three paths' worth of appetite, charged to
 * fourteen.
 *
 * A download is still a whole bundle, because the core folds whole bundles —
 * what changes is *which* bundles this path asks for.
 */
function pathNeeds(bundleName, exam, home, foundations, leansOn) {
  // Start from the concepts the path actually names.
  const wanted = [];
  for (const held of (exam && exam.concepts) || []) {
    if (held && typeof held.concept === 'string') wanted.push(held.concept);
  }

  // Then everything they stand on, at the **concept** level rather than the
  // bundle level. Walking bundles instead was the second version of this and
  // it was still far too generous: `study.json` has two `requires` edges into
  // `roadmaps.json` and one into `curious.json`, so every one of its paths
  // pulled both — and `roadmaps.json` leans on `hard-won.json`, so they pulled
  // that as well. Four bundles and 250 KB for a path whose own concepts may
  // stand on nothing outside their own file.
  const seenConcepts = new Set(wanted);
  const queue = [...wanted];
  while (queue.length > 0) {
    for (const under of foundations.get(queue.shift()) || []) {
      if (!seenConcepts.has(under)) {
        seenConcepts.add(under);
        queue.push(under);
      }
    }
  }

  // A download is still a whole bundle, because the core folds whole bundles.
  const seen = new Set([bundleName]);
  for (const id of seenConcepts) {
    const lives = home.get(id);
    if (lives) seen.add(lives);
  }

  // **And then close over the bundles, which is not the same thing and is not
  // optional.** The concept walk above says what this *path* stands on; it
  // says nothing about what the bundles carrying those concepts stand on, and
  // a bundle is folded whole. Arriving with a bundle whose own `requires`
  // edges name a concept that is not here is the half-graph the core refuses —
  // so the set is widened until it is closed, which is what [needs] is for.
  const widening = [...seen];
  while (widening.length > 0) {
    for (const next of leansOn.get(widening.shift()) || []) {
      if (!seen.has(next)) {
        seen.add(next);
        widening.push(next);
      }
    }
  }
  return [...seen].sort();
}

/**
 * What each concept stands on directly: the `from` end of every `requires`
 * edge pointing at it.
 *
 * **`from` is the foundation**, which is the opposite of how the word reads in
 * the JSON and is how both the core and `territory.dart` store it.
 */
function foundationsOf(bundles) {
  const under = new Map();
  for (const b of bundles) {
    for (const edge of b.parsed.edges || []) {
      if (!edge || edge.kind !== 'requires') continue;
      if (!under.has(edge.to)) under.set(edge.to, []);
      under.get(edge.to).push(edge.from);
    }
  }
  return under;
}

/**
 * The far side of every associative edge that leaves a bundle — a road running
 * off the edge of the sheet, with the name of where it goes.
 *
 * Every real map does this, and it is the honest drawing: the world continues,
 * this sheet does not. The alternative is the one the Atlas had until now —
 * eight bundles drawn as eight islands with nothing between them, which is a
 * picture of how the content is *filed* rather than of how it relates.
 *
 * Only the **title** and the **home** travel, which is the whole point: a name
 * to draw and a bundle to offer, not a concept. Nothing here enters the core's
 * graph, nothing is schedulable, and a border cannot be reviewed — it is a
 * place the reader has not got, said out loud instead of left out.
 */
function borders(bundles, home) {
  const titles = new Map();
  for (const b of bundles) {
    for (const concept of b.parsed.concepts || []) {
      if (concept && typeof concept.id === 'string') {
        titles.set(concept.id, concept.title || concept.id);
      }
    }
  }

  const out = new Map(bundles.map((b) => [b.name, []]));
  for (const b of bundles) {
    for (const edge of b.parsed.edges || []) {
      if (!edge || edge.kind === 'requires') continue;
      // **`from`, `kind` and `to` travel exactly as authored.** The first
      // version put the home end first and the far end second, which reads
      // tidier and is wrong: `example_of` means *`from` illustrates `to`* and
      // `part_of` means *`from` is a component of `to`*, so swapping the ends
      // to suit the sheet reverses the claim. `away` says which end is the one
      // that is not here; the drawing works that out rather than the file.
      const here = home.get(edge.from) === b.name ? edge.from : edge.to;
      const there = here === edge.from ? edge.to : edge.from;
      if (home.get(there) === b.name || !home.has(there)) continue;
      out.get(b.name).push({
        from: edge.from,
        kind: edge.kind,
        to: edge.to,
        away: there,
        title: titles.get(there),
        bundle: home.get(there),
      });
    }
    // **What led to what travels the same way** (ADR-0107 §3): a road off the
    // sheet with a name on it, never a download. `led_to` is not an edge kind
    // and never will be one - the loader refuses a bundle with an unknown kind
    // in `edges` - which is exactly why it lives here and in `lineage`.
    for (const line of Array.isArray(b.parsed.lineage) ? b.parsed.lineage : []) {
      if (!line || !home.has(line.from) || !home.has(line.to)) continue;
      const here = home.get(line.from) === b.name ? line.from : line.to;
      const there = here === line.from ? line.to : line.from;
      if (home.get(there) === b.name) continue;
      out.get(b.name).push({
        from: line.from,
        kind: 'led_to',
        to: line.to,
        away: there,
        title: titles.get(there),
        bundle: home.get(there),
        why: line.why,
      });
    }
    out.get(b.name).sort(
      (x, y) => (x.from + x.to + x.kind).localeCompare(y.from + y.to + y.kind),
    );
  }
  return out;
}

/**
 * Every bundle a path needs, its own first — the `path_bundles` view.
 *
 * The walk is transitive and a `Set` ends it, so two bundles that lean on each
 * other stop the walk instead of looping it.
 */
function closure(start, leansOn) {
  const seen = new Set([start]);
  const queue = [start];
  while (queue.length > 0) {
    for (const next of leansOn.get(queue.shift()) || []) {
      if (!seen.has(next)) {
        seen.add(next);
        queue.push(next);
      }
    }
  }
  return [...seen].sort();
}

/** The whole site, as a map of relative path to the exact bytes to write. */
function build() {
  const bundles = read();
  const home = homes(bundles);
  audit(bundles, home);
  const leansOn = needs(bundles, home);
  const foundations = foundationsOf(bundles);
  const abroad = borders(bundles, home);
  const version = new Map(bundles.map((b) => [b.name, b.version]));

  const files = new Map();
  const stable = (value) => Buffer.from(JSON.stringify(value, null, 2) + '\n', 'utf8');

  files.set(
    'index.json',
    stable(
      bundles.map((b) => ({ name: b.name, version: b.version, bytes: b.bytes.length })),
    ),
  );

  const catalog = [];
  for (const b of bundles) {
    // A bundle verbatim — the same bytes `content/` holds and the same bytes
    // `index.json` hashed, so what the phone verifies is what it was offered.
    files.set(`bundles/${b.name}`, b.bytes);

    for (const exam of b.parsed.exams || []) {
      if (!exam || typeof exam.id !== 'string' || exam.id.length === 0) continue;
      // A path id becomes a file name. Anything that could climb out of the
      // directory is a curation mistake and is worth stopping here, loudly,
      // rather than on somebody's phone.
      if (!/^[a-z0-9][a-z0-9-]*$/.test(exam.id)) {
        throw new Error(`path id ${JSON.stringify(exam.id)} is not a safe file name`);
      }
      const wants = pathNeeds(b.name, exam, home, foundations, leansOn);
      files.set(
        `paths/${exam.id}.json`,
        stable(wants.map((name) => ({ bundle: name, version: version.get(name) }))),
      );
      catalog.push({
        id: exam.id,
        name: exam.name || exam.id,
        blurb: exam.blurb || '',
        group: exam.group || '',
        bundle: b.name,
        concepts: ((exam.concepts || []).length),
      });
    }
  }

  catalog.sort((a, b) => a.id.localeCompare(b.id));
  files.set('catalog.json', stable(catalog));

  // **One file, not one per bundle.** A reader holding four bundles would
  // otherwise make four requests for a few dozen lines between them, and the
  // whole library's borders are smaller than the smallest bundle. The surface
  // keeps the rows whose key it holds and ignores the rest.
  files.set(
    'borders.json',
    stable(
      Object.fromEntries(
        [...abroad].filter((row) => row[1].length > 0).sort((x, y) => x[0].localeCompare(y[0])),
      ),
    ),
  );
  return files;
}

function main() {
  const argv = process.argv.slice(2);
  const check = argv.includes('--check');
  const at = argv.indexOf('--out');
  const out = at === -1 ? path.join(ROOT, 'site', 'content') : path.resolve(argv[at + 1]);

  let files;
  try {
    files = build();
  } catch (error) {
    console.error('content is not publishable: ' + error.message);
    process.exit(1);
  }

  if (check) {
    const wrong = [];
    for (const [rel, want] of files) {
      const where = path.join(out, rel);
      if (!fs.existsSync(where)) {
        wrong.push(`missing   ${rel}`);
      } else if (!fs.readFileSync(where).equals(want)) {
        wrong.push(`stale     ${rel}`);
      }
    }
    // A file the generator would not write is one somebody added by hand, or
    // one left behind by a bundle that has since been deleted. Both ship.
    const walk = (dir, base = '') => {
      if (!fs.existsSync(dir)) return [];
      return fs.readdirSync(dir, { withFileTypes: true }).flatMap((e) =>
        e.isDirectory()
          ? walk(path.join(dir, e.name), base + e.name + '/')
          : [base + e.name],
      );
    };
    for (const rel of walk(out)) {
      if (!files.has(rel)) wrong.push(`unexpected ${rel}`);
    }

    if (wrong.length > 0) {
      console.error(`site/content is not what content/ says it should be:\n  ${wrong.join('\n  ')}`);
      console.error('\nrun: node tools/build-content-site.cjs');
      process.exit(1);
    }
    console.log(`content site current  (${files.size} files from ${fs.readdirSync(SOURCE).filter((n) => n.endsWith('.json')).length} bundles)`);
    return;
  }

  fs.rmSync(out, { recursive: true, force: true });
  for (const [rel, bytes] of files) {
    const where = path.join(out, rel);
    fs.mkdirSync(path.dirname(where), { recursive: true });
    fs.writeFileSync(where, bytes);
  }

  const total = [...files.values()].reduce((sum, b) => sum + b.length, 0);
  console.log(`wrote ${files.size} files (${(total / 1024).toFixed(0)} KB) to ${path.relative(ROOT, out)}`);
}

main();

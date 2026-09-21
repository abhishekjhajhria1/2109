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
 * Which bundles each bundle leans on — the `bundle_needs` view.
 *
 * A bundle whose edges or exams name a concept living elsewhere needs that
 * bundle too, or the core is handed half a graph: the concept arrives with no
 * title and no prerequisites, and the core refuses the lot.
 */
function needs(bundles, home) {
  const out = new Map(bundles.map((b) => [b.name, new Set()]));
  const note = (from, conceptId) => {
    const lives = home.get(conceptId);
    if (lives && lives !== from) out.get(from).add(lives);
  };
  for (const b of bundles) {
    for (const edge of b.parsed.edges || []) {
      if (!edge) continue;
      note(b.name, edge.from);
      note(b.name, edge.to);
    }
    for (const exam of b.parsed.exams || []) {
      for (const held of (exam && exam.concepts) || []) {
        if (held && typeof held.concept === 'string') note(b.name, held.concept);
      }
    }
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
  const leansOn = needs(bundles, home);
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
      const wants = closure(b.name, leansOn);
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

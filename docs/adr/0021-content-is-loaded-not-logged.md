# ADR-0021: Content is loaded, not logged

- **Status:** Accepted
- **Date:** 2026-08-29
- **Builds on:** [ADR-0001](0001-append-only-op-log.md) (the op log),
  [ADR-0003](0003-shared-concept-dag-exam-overlays.md) (the concept DAG),
  [ADR-0013](0013-how-things-work.md) (workings pages),
  [ADR-0019](0019-one-wire-format-two-boundaries.md) (the boundaries)

## Context

`Session` has had `with_graph` and `with_syllabus` since the beginning, with a
comment on the first saying content "arrives with the app rather than through
the log". **Neither boundary exposed them.** Not the C ABI, not WASM.

So every surface ever built ran on an empty `ConceptGraph`. The map had nothing
but what the reader had personally touched, `next_to_learn` had nothing to
suggest, prerequisite diagnosis had no prerequisites, and the roadmap lenses
laid out nothing. There was no door, and the missing door was invisible because
each surface merely looked *new* rather than broken.

Worse, and only found while wiring it up: `Knowledge::workings` — the whole of
ADR-0013 — read edges **only from the projection**, which is folded from the
reader's own `EdgeAsserted` ops. Every reader has none of those on their first
day. So every explainer page was empty for exactly the readers it was written
for, and no test caught it because every test wrote its edges as ops first.

## Decision

### 1. Content is loaded through a boundary call, and writes nothing

`brain_load_content(handle, json)` and `Brain.load_content(json)` in WASM, both
over one `brain_wire::load_content`.

Loading replaces the graph. It appends no op, rebuilds no projection, and
changes no temperature. Concepts new to a bundle simply begin unlit, which is
the truth about them.

The alternative — shipping the syllabus as ops — was rejected. It would put a
copy of the curriculum in every reader's personal history, sync it to every
device, count it in their op totals, and make updating it a rewrite of the past.
A concept graph is a fact about a subject; a temperature is a fact about a
person. Only the second belongs in the log.

### 2. The content format versions separately from the op schema

`CONTENT_FORMAT`, currently 1, distinct from `SCHEMA_VERSION`. A syllabus is
republished far more often than a log format changes, and tying them would mean
a schema migration every time a concept was renamed. A bundle from the future is
refused rather than guessed at, for the same reason a newer log is.

### 3. A cycle is refused, not repaired

`requires` edges must form a DAG. Silently dropping one edge to break a loop
would produce a plausible graph that teaches the wrong order forever, and
nothing downstream would ever report it.

### 4. `workings` moved to `Session`, and unions both edge stores

There are two edge stores and there have to be: curated edges ship with the
content and are the same for everyone, asserted edges are ops and belong to one
person. A projection is a pure fold over that person's log (I-2) and cannot see
the first; the graph knows nothing about anybody and cannot see the second.

Only `Session` holds both, so the join lives there. Neither store wins — they
are unioned, so a syllabus update cannot erase an edge a reader drew, and an
edge a reader drew cannot hide the curated ones.

### 5. The surface draws the unlit remainder, and holds the titles

Two things stay out of the core deliberately.

`brain_map_nodes` still returns only touched concepts. Shipping thousands of
unlit nodes across the boundary on every render would be waste, since none of
them ever change. The surface has the same content file and completes the map
from it.

Titles are not in the graph. The core never renders anything, so a display name
in `ConceptId` would be a field it carries and never reads. The surface reads
the same file for names — one file, two readers, and no second source of truth
about which concepts exist.

## Consequences

**The product works now.** The map draws 49 concepts on first launch instead of
nothing; explainer pages have prerequisites, components, examples and
cross-references on them; opening one lights a star, and the map shows it.

**A new export means three more edits.** `crates/ffi/include/brain.h`,
`app/ios/brain/keep.c`, and a Dart binding. Two of those are enforced by
`cargo test -p brain-ffi`; both fired while this was written, which is the only
reason to trust them.

**`content/` is duplicated into `app/content/`** because Flutter can only bundle
assets from inside the package. `node app/tool/sync-content.cjs --check` fails a
build when they drift.

**Nothing is weighted by exam yet.** The format carries no syllabus block, so
`ExamChosen` still changes nothing and `SyllabusSet` is still empty on every
surface. `Session::set_syllabus` exists and nothing calls it.

**There is still no prose.** A workings page draws structure and temperature;
the words that explain the thing are not written and are not in this format.

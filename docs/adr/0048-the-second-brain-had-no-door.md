# ADR-0048: The second brain had no door

- **Status:** Accepted
- **Date:** 2026-09-06
- **Deciders:** the user, asking to take the best of Obsidian, Notion and
  RemNote — and noting that the app has no second-brain section at all
- **Builds on:** [ADR-0027](0027-perception-at-the-edge-meaning-in-the-core.md)

## Context

The plan was to build note-taking, highlight-to-card and user-drawn links,
copying what those three do well.

**Almost all of it already existed.** `crates/core/src/projection/notes.rs` is a
complete note system:

| It already answers | Which is |
|---|---|
| `backlinks(note)` | Obsidian's headline feature |
| `wanted()` — titles linked to that do not exist | Obsidian's unresolved links |
| `by_title`, `home(block)`, `in_order`, `tags`, `links` | the rest of it |

`markdown.rs` parses `[[wiki-links]]` and `#tags`. `OpKind` has `NoteCreated`,
`NoteTitled`, `BlockUpserted`, `BlockRemoved`, `HighlightAdded`,
`HighlightRemoved`, `EdgeAsserted`, `EdgeRetracted`. Block ids are stable across
edits to their neighbours (I-7), which is the hard part of anchoring a card to a
paragraph.

And **`Session` had no `notes()` accessor.** The projection was folded on every
op since the day it was written and was unreachable even from Rust — so no wire
function could exist, so no FFI export could exist, so no surface could show a
note. Nothing failed. There was simply no door.

This is the fourth time this pattern has been found in a week (ADR-0038 the
diagnosis, ADR-0039 `blockedBy`, ADR-0041 the blurbs, ADR-0045 the
explanations) and by a wide margin the largest.

## Decision

**Open the whole path**, and add nothing to the core that was not already there.

- `Session::notes()`.
- Wire queries: `notes`, `note_page`, `wanted_notes`.
- Wire op builders: `note_created_op`, `note_titled_op`, `block_upserted_op`,
  `block_removed_op`, `highlight_added_op`, `edge_asserted_op`,
  `edge_retracted_op`.
- The matching FFI exports and header entries.

**No schema change.** Every op used here already existed.

Two rules are enforced at the boundary rather than left to a surface:

- **An edge kind is refused when unrecognised**, never defaulted. Defaulting to
  `requires` would put a prerequisite in somebody's graph that they did not
  draw, and prerequisites decide what the app tells them they are not ready for.
- **A highlight colour is refused when unrecognised.** The colours are
  *important*, *confusing* and *known* — a vocabulary meant to drive scheduling
  later — so defaulting an unknown one would file a confusion as something the
  reader already knows.

A highlight anchors on **the marked text plus a little either side**, never a
character offset. An offset breaks the moment the extractor changes by a word,
and the extractor is a density heuristic that changes often.

## Consequences

- Ten tests in `wire/tests/the_second_brain.rs` hold the door open, including
  the two that matter most: writing `[[Bayes]]` in one note makes a backlink on
  Bayes without editing Bayes, and a link to a note nobody wrote appears as
  *wanted* until it is written.
- **What this is better at than the three it copies.** Obsidian's graph is
  untyped and therefore decorative; every edge here carries a kind, and only
  `requires` constrains learning order. A card cut from a block keeps pointing
  at the right paragraph after the one above it is rewritten, which is what
  block ids are for.
- `#[allow(clippy::too_many_arguments)]` must sit **above** `#[no_mangle]`:
  `tests/header.rs` arms on `#[no_mangle]` and reads the next line, so an
  attribute in between makes the export invisible to it and the header check
  reports a link error that is not real. It cost one debugging cycle.

## What is still owed

**The editor was built on 6 Sep 2026 — see
[ADR-0050](0050-a-note-is-stored-as-what-was-typed.md).** Building it
immediately found a defect nothing else could have: a note stored as its
marker-stripped text came back with every `#`, `- ` and `> ` gone, silently,
with every word still present. That is now invariant I-46.

Still owed from this ADR: **highlights have a boundary and no gesture** —
`brain_highlight_added_op` is exported and nothing calls it — and a note cannot
be deleted, because there is no `NoteRemoved` op, only `BlockRemoved`.

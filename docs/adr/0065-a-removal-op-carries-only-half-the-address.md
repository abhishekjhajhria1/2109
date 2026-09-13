# ADR-0065: A removal op carries only half the address

- **Status:** Accepted — built 12 Sep 2026
- **Date:** 2026-09-12
- **Deciders:** a sweep of every projection's `apply` for the bug class
  [ADR-0064](0064-a-note-save-paid-for-the-whole-library.md) had just found
- **Builds on:** [ADR-0064](0064-a-note-save-paid-for-the-whole-library.md)

## Context

ADR-0064 fixed one scan-the-whole-corpus in `search::Index`. The obvious next
question is whether there are others, so every projection's `apply` was read for
scans over whole collections. Seven turned up and five are bounded by
construction — a weekday map with at most seven entries, two windows trimmed to
a fixed number of days, a trace table with a constant cap.

**Two were the same bug.** `BlockRemoved` carries the block and not its note;
`HighlightRemoved` carries the highlight and not its capture. A `Where` needs
both halves, so the index found the document by scanning every document it held:

```rust
self.lengths.keys().filter(|at| matches!(at, Where::Block(_, held) if held == block))
```

Once per removed block. The comment above it said "a removal is rare", and that
is the part that was wrong: **deleting a note removes every block it holds, at
once**, and each removal is its own op.

| corpus | 200 blocks removed |
|---|---|
| 5,000 documents | 5.0 ms |
| 50,000 documents | **126.8 ms** |

Ten times the corpus, twenty-five times the cost.

## Decision

The index remembers the other half when the thing is written — `BlockId → NoteId`
and `HighlightId → CaptureId` — so a removal is a lookup.

This is ADR-0064's decision, applied to the two ops that address a document by
one half of its identity. The same sentence covers both: **remember it when you
have it, rather than search for it when you need it.**

`projection::notes` already holds a block-to-note map, and the old comment named
not duplicating it as the reason for the scan. Two projections may not read each
other — that is what keeps them independently rebuildable (I-2) — so the choice
was never between duplicating and not. It was between duplicating and scanning.

## Consequences

| corpus | before | after |
|---|---|---|
| 5,000 documents | 5.0 ms | 0.5 ms |
| 50,000 documents | 126.8 ms | 0.7 ms |

Flat, where it was superlinear. Deleting a note in a large library no longer
costs the library.

Both paths were already covered: planting a canary that never records the owner
fails `a_removed_block_leaves_the_index` and `a_removed_highlight_leaves_the_index`
respectively. One test is new, for the case neither covered — a block removed,
written again, and removed again, which is the sequence that breaks if a removal
forgets the owner permanently.

## What was considered and rejected

**Putting the note on the `BlockRemoved` op.** It would make the op
self-contained, which is rule 1 in `op.rs`. It is also a schema bump and a
migration for ops already written, to save a small map — and ops already in a
log would still lack it, so the map would have to exist anyway.

## Revisit condition

When a third op turns up addressing a document by half its identity — at which
point `Owners` should become the index's general answer rather than two fields.

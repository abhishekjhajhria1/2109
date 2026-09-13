# ADR-0064: A note save paid for the whole library

- **Status:** Accepted — built 12 Sep 2026
- **Date:** 2026-09-12
- **Deciders:** the measurement in [ADR-0063](0063-the-tree-was-half-the-replay-and-the-index-is-the-rest.md),
  which found the search index was the most expensive projection and left the
  question of why
- **Builds on:** [ADR-0063](0063-the-tree-was-half-the-replay-and-the-index-is-the-rest.md)

## Context

ADR-0063 measured `search::Index` as the single most expensive projection in a
cold replay. Two things came out of looking at why.

**First, that finding was checked and survives.** The benchmark's titles were
`Item 0` … `Item 99999`, which puts a unique token in the vocabulary for every
document — a corpus no real library has, and a plausible way to have measured an
artefact of the generator. Re-run with titles drawn from a twelve-word bag, the
index cost **went up**, not down: 275ms against 232ms per 100k ops. The result
holds in both directions.

**Second, the reason turned out to be a different and worse problem.**
`Index::write` erases the document before writing it, and `erase` found the
document's postings by walking **every word in the vocabulary**:

```rust
self.postings.retain(|_, docs| { docs.remove(at); !docs.is_empty() });
```

Correct, and quadratic in the corpus. Every re-save of a block paid for the
whole library. A hundred rewrites of one block, against a corpus of unique-token
documents:

| corpus | 100 edits |
|---|---|
| 1,000 docs | 1.6 ms |
| 5,000 docs | 12.7 ms |
| 20,000 docs | **418.1 ms** |

Twenty times the corpus, two hundred and sixty times the cost. **Nothing about
this is visible in a test**, every result stays correct, and it gets worse for
exactly the readers who use the product most.

## Decision

The index keeps a **forward map** — for each document, the distinct words it
contributed — so `erase` touches only that document's own posting lists.

**Held as one space-joined string per document, not a list of boxed words.**
`normalise` has already guaranteed a word contains no space, so splitting on one
is exact. The obvious shape, `Box<[Box<str>]>`, is a small allocation per word:
a hundred thousand of them to fix a path that runs on a save.

The cost is memory — roughly the words the postings already hold. Interning
words to integers would remove the duplication and is the right shape if this
ever matters; it is a larger change than the bug warrants today.

## Consequences

Measured back to back on the same machine, 50k documents:

| | build 50k | 100 edits after |
|---|---|---|
| scanning the vocabulary | 174.1 ms | **615.9 ms** |
| the forward map | 146.3 ms | **0.6 ms** |

The edit path is a thousand times faster and **no longer grows with the
library**: 0.4ms at 1k documents, 0.4ms at 5k, 0.5ms at 20k. Building the index
is unchanged within noise.

**A first attempt appeared to cost 27% on cold replay and did not.** That was
the machine, not the change — the decode phase, whose code had not been touched,
drifted from 149ms to 265ms across the same afternoon. Which is why the numbers
above come from `index_cost`, a focused example that measures one corpus and two
operations, so an A/B is two adjacent runs rather than two afternoons.

## What was considered and rejected

**Interning words to integers.** The right end state: it removes the forward
map's duplication and makes every `BTreeMap` comparison an integer rather than a
string. It also moves the prefix scan onto the interner and touches every part
of this file. Worth doing when memory or build time says so; not to fix a
quadratic that a hundred lines fixes.

**Leaving it, since a save is not a hot loop.** 4ms per edit at 20k documents is
invisible. The shape is the problem, not today's number: it is quadratic, the
corpus only grows, and the reader it punishes hardest is the one with the most
saved.

## Revisit condition

When the forward map's memory shows up in a WASM heap measurement — at which
point the answer is interning, and the prefix scan moves with it.

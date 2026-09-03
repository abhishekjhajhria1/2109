# ADR-0005: The op schema

- **Status:** Accepted
- **Date:** 2026-08-28

## Context

ADR-0001 made an append-only op log the source of truth. That is useless until
the ops themselves are specified. This schema is the hardest thing in the project
to change later - every projection, the sync protocol, and the on-disk format all
depend on it - so it gets designed once, deliberately.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Generic `{entity, field, value}` triples | Never needs extending | No type safety; every projection re-parses untyped data; impossible to review |
| One op per UI action (`ClickedSaveButton`) | Trivially faithful to intent | Couples the log to the UI; renaming a button becomes a schema migration |
| **Typed domain events, one per meaningful state change** | Type-safe, reviewable, UI-independent, self-describing | Adding a variant needs an ADR; more up-front design |

## Decision

A closed, versioned `OpKind` enum of typed domain events. Every op carries an
envelope:

```rust
struct Op {
    id:   OpId,        // client-generated ULID - idempotency key
    seq:  Seq,         // server/log assigned, monotonic per user
    at:   Timestamp,   // when the client says it happened
    kind: OpKind,
}
```

### Four rules that govern every variant

1. **Self-contained.** A projection must never need to look outside the log to
   apply an op. If applying an op requires fetching something, the op is
   under-specified.
2. **Past tense, domain language.** `HighlightAdded`, not `AddHighlight` and not
   `ClickedHighlightButton`. Ops record what happened, not what was requested,
   and never what was clicked.
3. **No identifiers minted inside the core.** Generating a ULID needs randomness;
   randomness breaks replay purity (I-4). IDs are minted at the edge and arrive
   inside ops.
4. **No wall-clock inside the core.** Ops carry their own `at`. Anything needing
   "now" is a Query, not a Projection - see below.

### The Projection / Query split

This distinction is load-bearing and is enforced by the type system:

- A **Projection** is a pure fold over ops. It cannot observe time. Replaying the
  same log always produces byte-identical output (I-2, I-4).
- A **Query** reads a projection *and* takes `Now` as an explicit parameter.
  "Which cards are due" is a Query. "What is this card's stability" is a
  Projection.

Time can only enter through a function argument, so it cannot leak in by
accident. This is what makes I-4 provable rather than aspirational.

### Determinism requirements

Projections use `BTreeMap` / `BTreeSet` exclusively. `HashMap` iteration order
varies per process, which would break I-2 in a way that only shows up as drifting
mastery scores weeks later. This is not a style preference; it is the invariant.

### The v1 variant set

Grouped by concern. Fields elided - see `crates/core/src/op.rs` for the types.

**Captures** - `CaptureSaved`, `CaptureTriaged`, `HighlightAdded`, `HighlightRemoved`

**Notes** - `NoteCreated`, `NoteTitled`, `BlockUpserted`, `BlockRemoved`

**Knowledge** - `ConceptTouched`, `EdgeAsserted`, `EdgeRetracted`

**Learning** - `CardCreated`, `CardReviewed`, `CardSuspended`

**Intent** - `ExamChosen`, `GoalSet`

**Disclosure** - `FeatureOffered`, `FeatureDismissed`, `FeatureEnabled`

**Session** - `SessionStarted`, `SessionEnded`

**Metering** - `AiCallMade`

### Concept identity

Curated Concepts use stable namespaced slugs (`quant/arithmetic/ratio-proportion`)
rather than UUIDs, because the syllabus DAG is authored content that lives in
files, gets reviewed in diffs, and must survive regeneration. User-created
concepts get a ULID. Both are `ConceptId` and both are opaque to the core.

Inside graph algorithms, string IDs are interned to dense `u32` indices. The
string form is the persistence and content identity; the index is an
implementation detail that never escapes the graph projection.

### Corrections

There is no edit and no delete. `HighlightRemoved` is a new op that supersedes
`HighlightAdded`; the original stays in the log forever. This is what makes undo,
history, and "what did you know last month" free rather than features.

## Consequences

**Easy:** every projection is a small, obviously-correct fold. Sync is a range
query on `seq`. New derived views need no migration - just replay. Idempotency is
free via `OpId`.

**Hard:** adding a variant requires an ADR and a schema version bump. Storage
grows monotonically; compaction is deferred but inevitable. Contributors must
internalise the Projection/Query split or they will reach for the clock.

**Forecloses:** partial writes and in-place edits, permanently. That is the point.

## Revisit when

A variant count past roughly 40 suggests the domain has grown past one log, or a
heavy user's log makes cold replay slow enough to notice (target: under 200ms for
100k ops).

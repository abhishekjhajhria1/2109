# ADR-0006: CaptureSaved carries the content's length

- **Status:** Accepted
- **Date:** 2026-08-28
- **Supersedes:** nothing. Amends the variant set in ADR-0005.

## Context

The interface promises reading time in two places - "12 cards due, about 6 min"
on Today, and a queue total on the library ("4h 20m waiting"). Neither is
computable from the op log as ADR-0005 defined it: `CaptureSaved` records a
title, a URL, a kind and a content hash, none of which imply length.

Reading time is not decoration here. A backlog whose size is invisible is the
main reason read-it-later queues become graveyards, and the triage rung of the
disclosure ladder fires on exactly that pain.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Compute length from stored content at read time | No schema change | The core does not hold content - storage does. Projections would need I/O, which breaks their purity |
| A separate `CaptureMeasured` op | Keeps `CaptureSaved` untouched | Two ops for one event; a capture without its measurement is a state nobody wants to handle |
| **Add `words: u32` to `CaptureSaved`** | Self-contained ops (ADR-0005 rule 1); one op per event | Schema change; the extension must count words at capture time |

## Decision

`CaptureSaved` gains `words: u32` - the word count of the extracted content at
the moment of saving. Zero is legitimate and means "not measured" (a bookmark
saved without its content), so the type needs no `Option`.

Reading time is derived, not stored: 220 words per minute, rounded up, with a
one-minute floor. Storing minutes would bake a constant into the log forever,
and that constant should be tunable - eventually per user, from their own
observed pace.

`SCHEMA_VERSION` goes to 2.

## Consequences

**Easy:** queue totals, per-item estimates, and honest triage prompts. All
derived, all recomputable, all adjustable later without touching stored data.

**Hard:** the extension must count words during extraction, which is trivial for
articles and awkward for video - a transcript's word count is not its runtime.
Video length is left at zero for now and will need its own treatment.

**Migration:** none. No client has shipped and no log exists outside tests. Had
one existed, this would have needed a defaulting decoder instead, which is the
reason to make schema changes before shipping rather than after.

## Revisit when

Per-user reading pace is worth fitting from observed behaviour, or video needs a
duration field of its own rather than borrowing a word count.

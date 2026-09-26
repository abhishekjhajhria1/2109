# ADR-0093: New questions come from the paths you follow

- **Status:** Accepted — **built 26 Sep 2026** and checked on the emulator: a
  Frontend reader's first question went from *"Is zero even, odd, or
  neither?"* to *"Why use a `<button>` instead of a styled `<div>`?"*
- **Date:** 2026-09-26
- **Deciders:** Claude, fixing a defect found on the phone while checking
  ADR-0092
- **Builds on:** [ADR-0055](0055-following-several-paths-and-paths-from-the-server.md)
  (following several paths), [ADR-0056](0056-curated-from-the-log.md) (pacing),
  [ADR-0090](0090-what-the-reader-adds-can-be-studied.md) (a reader's own cards
  first)

## Context

On the emulator, a reader following only Frontend pressed *Begin review* and
was asked *"Is zero even, odd, or neither?"* - GMAT arithmetic - ten times
over, while Today's own headline said *HTML and semantics next*.

`Session::fresh` chose new questions from **everything loaded**: every phone
carries the GMAT bundle as its seed, and each followed path adds its own. It
ranked candidates met-first, then by the whole graph's learning order, then by
id - and `quant/...` sorts ahead of `tech/...`. So **every reader on every one
of the fifty paths that is not GMAT was introduced to GMAT first**, and the
moon (ADR-0092), which counts only the paths followed, could never move for
them. The roadmap, the census and the sky had all been scoped to the paths
since ADR-0055; the queue was the one surface that was not.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Rank in-scope cards first, keep the rest behind them | Nothing is ever unavailable | Once the path's own cards are asked, GMAT arrives anyway |
| Only in-scope cards, ever | Simple | A question about something the reader already met off the path - read about it yesterday - is a review, and would be refused |
| **Never introduce a concept that is neither on a followed path nor already met** (chosen) | Introductions follow the paths; reviews follow the reader | One more condition in the intake |

## Decision

A deck card is a candidate for introduction when its concept is **on a
followed path, or already met** (any temperature above unlit). **Before any
path is chosen there is nothing to be off**, so the whole deck stays askable.
Cards the reader wrote (ADR-0090) are unaffected: they come first, from
wherever they are. Nothing about intervals, pacing or the backlog ration
changes.

## Consequences

**Easy:** the first question a reader is asked is about the path they chose,
and every answer moves the moon they are looking at.

**Hard:** a path whose content has not arrived yet has no cards to offer, so
its reader sees no *Begin review* until it does - honest, and the same answer
the roadmap already gives. A prerequisite outside the syllabus is not
introduced until the reader meets it, exactly as the roadmap does not list it.

**What it forecloses:** introducing material from a path nobody chose as
filler.

## Revisit when

- Paths start depending on prerequisites that live in other bundles and are
  not in their own syllabus. Then "on a followed path" should grow to include
  what those paths stand on, and the roadmap with it - the two must widen
  together.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

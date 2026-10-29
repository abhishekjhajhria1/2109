# ADR-0130: Your own things, back when they matter

- **Status:** Accepted - 25 Oct 2026 (plan step M26)
- **Date:** 2026-10-25
- **Deciders:** the owner, with Claude (on by default, the plan's
  recommendation: it adds no interruption).

## Context

Readers keep pages and write notes and rarely see them again. Readwise and
the like resurface at random. Nogging knows what the reader studies next and
what is fading, and which of their own things are about each (ADR-0090).

## Options considered

| Option | Pro | Con |
|---|---|---|
| **One thing a day, about the next concept or a fading one, with the reason** (chosen) | Arrives when it is useful; says why; no new interruption | Nothing comes back on a day neither has anything filed |
| A random daily resurfacing | Simple | Noise; why this, why now has no answer |
| A digest | Many at once | Another thing to read; refused |

## Decision

`Session::resurface(now)`: the next concept on the reader's path, then the
three closest to gone; for the first with something of theirs, the most
recent save not archived, else the most recently edited note not put away.
At most one, with the core's reason (*"About Ratios, next on your path"*).
Found each time, never kept (as ADR-0111 dates are). Shown as *Back to this*
on the Desk and in Ward's band on Today; no band of its own, no notification.

## Consequences

- `brain_resurface` / `resurface` on both boundaries, in the parity test.
- **It forecloses** resurfacing by chance and a daily list of old things.

## Revisit when

- Readers open it rarely: the reason, or the choice, is wrong.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

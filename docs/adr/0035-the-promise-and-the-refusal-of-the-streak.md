# ADR-0035: A promise is measured as a distribution, never as a chain

- **Status:** Accepted
- **Date:** 2026-09-04
- **Deciders:** the user, asking how to keep readers strict and disciplined on
  what they intend to do
- **Builds on:** [ADR-0015](0015-the-companion.md),
  [ADR-0016](0016-character-and-self-learning.md)

## Context

`RoutineSet { days, hour, minutes }` has been in the schema since the companion
was built. It is a statement of **intent** — the days somebody means to work,
the hour, and how long they can give it. The op log is a **record** of what they
actually did.

**The two had never been in the same function.** `Cue::KnownRhythm` learns the
rhythm somebody *has*, from observed activity. `Companion::routine` reads back
the one they *wanted*. Nothing compared them, so the app could show you your
wish, could show you your history, and could not tell you whether one had
anything to do with the other. That gap is the whole of the intention-execution
problem, sitting unexamined in a codebase that had all the evidence.

The ask that prompted this was for the mechanism most apps reach for: a reminder
whose tone starts soft and **becomes harsh** as somebody keeps avoiding it. It
is a reasonable instinct — external pressure is the only thing that reliably
beats a decision made by a tired person at 7pm about a promise made by a rested
one at 11pm the night before.

But this project has refused the family that idea belongs to, in writing and
more than once: no streak that can be broken, no badge count, no daily nag, and
ADR-0028 deleted an entire screen for manufacturing a desire the reader did not
arrive with. A countdown or a chain grows more frightening every morning
**whether or not anything about the reader changed**, which is what makes it a
dark pattern rather than a measurement.

So the question was not *pressure or no pressure*. It was: what is the version
of pressure that is a fact rather than a manufactured feeling?

## Options considered

| Option | Pro | Con |
|---|---|---|
| A streak: consecutive days kept, broken by a miss | Universally understood; genuinely motivating for the people it works on | Resets to zero, which punishes one bad week more than four mediocre ones, and the fear grows on days nothing happened. Already refused |
| Escalating tone: soft, then sharper, then harsh | Real external pressure, which is the thing that works | The app decides to be cruel to somebody having a bad month, on evidence it cannot interpret. The reliable outcome is that notifications get turned off, and then nothing works at all |
| Say nothing; leave discipline to the reader | Cannot be a dark pattern | It is also the status quo, and the status quo is the gap being complained about |
| **A distribution over a fixed window, split by weekday** | Reports the same fact on a good day as on a bad one; cannot be broken; and the split names an action instead of a failure | Less immediately gripping than a number that can be lost. Requires four weeks before it says much |

## Decision

**`Companion::kept` joins the promise to the record**, and reports a
distribution:

- `asked` / `kept` over a **28-day window**. Whole weeks, and that is not a
  detail: any other length gives some weekdays more chances than others, so
  "never once on a Wednesday" would sometimes mean "Wednesday came round twice
  and Monday four times".
- `by_day` — the same, split by weekday. **The split is the feature.** "9 of 15"
  is a scold. "9 of 15, and never once on a Wednesday" is a fact with an obvious
  next move.
- `never` — weekdays that came round at least three times and were never once
  kept. What a surface offers to **remove from the routine**.

Four rules fall out, each of which is the difference between a mirror and a
scoreboard:

1. **Nothing is consecutive and nothing resets.** There is no chain, so there is
   nothing a bad week can break.
2. **Today is never counted as missed**, because today is not over. Telling
   somebody at nine in the morning that they have failed at something they have
   all day to do is the exact behaviour this design exists to refuse.
3. **A promise is judged from the day *after* it was made.** The hour it names
   may already have passed when it was set.
4. **Nothing promised answers `null`, never zeroes.** "0 of 0" in front of
   somebody who never made a promise reads as an accusation.

### The escalation, and what replaces it

Escalation is of **specificity, not cruelty**. Soft first; then concrete about
what is being lost, which is true and lands harder than anger ("twelve things
you know will have faded by Friday" is evidence, and it moves only when the
reader does); and then the move nobody makes — **ask whether the promise was
wrong, and offer to make it smaller.** `never` exists for exactly that. A
routine with Wednesday removed is a promise that will be kept.

Genuine harshness remains available and remains **chosen**: `Tone::Roast` is
already in the schema, opt-in, selected by the reader in a calm moment. That is
a Ulysses contract. An app that decides on its own to speak harshly to somebody
who missed a week is guessing at why, and it is wrong often enough that the
guess is not defensible.

## Consequences

**What this makes easy.** The honest headline the product has wanted since
ADR-0015 — a companion that is *measured against the reader's own words* rather
than holding a counter over them. It also makes `active_half_hours` available,
which is the raw material for free-time detection later, at a granularity that
survives being moved into somebody's timezone.

**What it costs.** A new set on the `Companion` projection. Half-hour
granularity rather than day, because **a day number cannot be re-localised after
the fact**: a reader at −08:00 studying at seven in the evening is logged on the
following UTC day, so a routine checked against day numbers scores every kept
Monday as a missed one — silently, for everybody in the Americas. Somebody
active two hours a day for a decade costs fourteen thousand entries.

**What it forecloses.** Any surface that wants a chain. There is no consecutive
count to draw and adding one would mean overturning this.

**What it does not do.** It says nothing at all until four weeks have passed and
a weekday has come round three times. A product that needs to grip somebody in
week one cannot use this to do it — and should not try.

## Revisit when

Real readers keep routines they set and still do not turn up, in which case the
missing pressure is external rather than informational, and the answer is the
guardian — somebody they chose, seeing that they showed up — rather than the app
raising its voice. That is a different decision and deserves its own ADR.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

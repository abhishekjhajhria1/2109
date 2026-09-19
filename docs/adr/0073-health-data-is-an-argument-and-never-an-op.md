# ADR-0073: Health data is an argument, and never an op

- **Status:** Accepted — the core, the wire and both boundaries are built; no
  surface reads a health store yet
- **Date:** 2026-09-18
- **Deciders:** the user, asking whether the app can read a fitness app and act
  on it, and for the core to be "more of a brain"
- **Builds on:** [ADR-0001](0001-append-only-op-log.md) (what may be an op),
  [ADR-0027](0027-perception-at-the-edge-meaning-in-the-core.md),
  [ADR-0057](0057-observing-behind-a-first-start-ask.md) (consent, asked once)

## Context

Sleep is the one health signal with a mechanism that touches this product:
consolidation happens while you sleep, so a night is part of what a review the
next day is measuring. Steps and heart rate have no such link to recall.

The obvious implementation is a `SleptFor` op folded into a projection, like
every other fact this core reasons about. **It is the wrong design**, and the
rules that say so are already written:

- **Sleep is refetchable.** Health Connect and HealthKit hold the history and
  will answer again tomorrow. A thing that can be asked for again is a cache,
  not state — the same argument that keeps `Liveness` out of the log (ADR-0033).
- **The log is permanent and it travels.** Ops are append-only, exported in the
  archive (ADR-0018) and synced to every device. A reader's sleep history
  written there could never be corrected and never withdrawn, and would sit in
  every backup they ever made. It would be the most sensitive thing in the
  product and the least necessary.

## Decision

### 1. Nights arrive as a parameter, exactly as `Now` does

`Session::rested(&nights, utc_offset_minutes)`. The platform reads the health
store; the core decides what it means; **nothing is written**. Consent to read
at all is still an op, because consent must be auditable and withdrawable.

### 2. One comparison, and it is about recall

How much came back after a short night, against how much came back after a full
one, over the reader's own reviews. Not a readiness score, not a recommendation,
and nothing about tonight.

- Short is **under six hours** — a line, stated as a line, not medicine.
- **Twenty reviews on each side and five short nights**, or the answer is
  `None` (I-29). A gap computed from four reviews is a coincidence wearing a
  percentage.
- A gap under **ten points** is not worth a sentence.
- Days the health store knows nothing about are skipped, never guessed.
- A nap does not shorten the night it shares a morning with.

### 3. It may not touch the schedule

FSRS stays exactly as it is. Two devices must reach the identical curve from the
same log (I-24), and a scheduler conditioned on a signal one device can read and
the other cannot would break that **silently** — wrong intervals, discovered
weeks later, with nothing failing. Feeding sleep into the model is a measurement
project against held-out reviews, not a feature.

### 4. What it says when the finding goes the other way

Sleep loss hurts consolidation, but the literature also finds that **spaced**
items survive sleep restriction far better than massed ones. So a reader whose
short nights cost them nothing is not a failed query — the spacing protected
them, and saying so is more use than a warning. Both directions get a sentence;
neither gets advice.

## Consequences

- The feature is invisible to most readers, forever, and that is correct: a
  reader who sleeps seven hours a night has no short side to compare.
- Nothing about health data can leak through the archive, through sync, or
  through the phone link, because none of it is ever written down.
- A surface must hold the nights it read in memory for the length of one query.
  That is the cost of not storing them, and it is the right cost.
- **No surface reads a health store yet.** Health Connect on Android is the next
  step; HealthKit needs the Apple account that does not exist.

## Revisit when

- There is enough evidence, on held-out reviews, that a sleep-conditioned
  schedule beats the population default — then it is a `learner-model` decision
  with its own ADR, and I-24 has to be answered first.
- A second signal earns its place. Steps and heart rate do not have one today.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

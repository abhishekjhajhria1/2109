# ADR-0056: Curated from the log — which path leads, how much is new, how long a sitting is

- **Status:** Accepted — built 11 Sep 2026
- **Date:** 2026-09-11
- **Deciders:** the user — "improve rust core so that as per users behaviour
  user gets curated experince from our app" — which is the "can the core evolve
  with the user" question parked on 29 Aug 2026
- **Builds on:** [ADR-0016](0016-character-and-self-learning.md),
  [ADR-0029](0029-the-four-calibrations-and-the-exam-floor.md),
  [ADR-0055](0055-following-several-paths-and-paths-from-the-server.md)

## Context

The core has been learning about each reader for weeks and acting on almost none
of it. ADR-0029 computes four calibrations; **two of them — `weekly_intake` and
`session_length` — were read by nothing at all**. The companion knows each
reader's best hour and what they take up. And a reader following two paths got
one merged plan with no sense of which path the day should favour.

"Curated by behaviour" has an obvious bad form here: a feed tuned for time in
the app, opaque about why it shows what it shows. The product refuses that
(`taste`, ADR-0035). The question was what the honest form is.

## Decision

Three adaptations, each **a deterministic fold over the log the reader already
has**, each silent until it has evidence (I-29), and each carrying its own
sentence saying why. None touches a schedule.

### 1. The mix: which path leads today

`Session::mix` names one followed path to lead, for one of three reasons tried in
order, **each required to be clear-cut or the answer is silence**:

1. **A date** within 120 days and at least 14 days nearer than any other dated
   path — *"Mostly GRE Quant today: its exam is 38 days out, and GMAT Focus has
   no date."*
2. **Waiting**: untouched for 4 days while another path was worked in the last
   2 — *"it has waited 7 days while you worked on GMAT Focus."* A reader away
   from everything is not told one path waited; that is an absence, and the
   companion owns absences.
3. **More due**: at least 5 more cards due than the next path.

It reorders *Next* so the lead path's concepts come first, stably, never
reshuffling within the plan's own order. It never changes what is due.

The thresholds are written as named constants in `session.rs`, each with the
reason for its number.

### 2. Pacing: new concepts wait when this week's intake has reached yours

`Session::pacing` compares the new concepts taken in over the last seven days
(`Calibration::intake_this_week`) against `weekly_intake` — the point past which
**this reader's** recall starts paying for new material. Once reached, cards about
concepts never met wait; cards about concepts already met still arrive, and
reviews are never held back. The sentence: *"No new concepts today. You took in
12 this week, and past about 10 your recall starts to pay for it."*

This is the first consumer of `weekly_intake`. It changes which new cards appear
when, not any interval, so it does not need the evidence gate a schedule change
needs (`learner-model`) — but it does inherit ADR-0029's own gate of 200
reviews and a real cliff before it says anything.

### 3. Sitting: reviews offered in runs this reader can hold

`Session::sitting` exposes `session_length` — where accuracy falls away — and,
once the reader has allowed observing (ADR-0057), the smaller of that and where
they actually put reviews down. Today offers a review of that length and lets
the reader keep going; it is a size, not a wall.

### 4. The switch is in the log

"Adapt to how I study" is an op, `AdaptingAllowed { granted }`, decided by the
user on 11 Sep 2026 over a setting held on one phone. Pacing is decided inside
the core, so a phone-only setting would have needed an argument threaded
through the queue, and the extension and a second phone would have disagreed
about what is due. It rides the schema-8 widening with ADR-0057's ops, which had
not shipped.

**It defaults on, the other way from a consent.** With no op the adaptations
run, because each one is a fold over the log the reader already has, silent
until it has evidence, and explained in a sentence. `false` makes `mix`,
`pacing` and `sitting` all `None`: the plan a reader with no history would get.

## Consequences

- Two calibrations computed since ADR-0029 are finally consumed.
- A reader with one path and a short history sees exactly what they saw before:
  every adaptation is `None` for them. The tests assert that silence first.
- Every adaptation is explainable in the sentence that ships with it, and each
  can be switched off in You ("Adapt to how I study"), which returns the plain
  plan.
- The core writes path names into sentences, which is why `Syllabus` now carries
  one (ADR-0055).

## What was considered and rejected

**A learned ranking model** for what to show. Rejected for the reasons in
ADR-0017 and `learner-model`: every question here is a ratio of two counts, and
counting is explainable, deterministic and checkable by the person it describes.

**Optimising for engagement** — sessions, opens, minutes. Rejected outright. The
only thing any of this optimises for is what the reader still holds on the day.

**A daily quota of new cards.** Rejected in ADR-0029's spirit: it needs a local
midnight, and it is the wrong rule for someone back after a fortnight. Pacing is
relative to the reader's own measured intake instead.

## Revisit condition

When the mix's precedence (date, then waiting, then due) turns out to be wrong
for real readers — the one place in this ADR where the order is judgement rather
than evidence. `SuggestionFollowed` on the *Next* rows is the measurement that
would show it.

# ADR-0016: Character, and what self-learning is allowed to mean

- **Status:** Accepted
- **Date:** 2026-08-29
- **Builds on:** [ADR-0015](0015-the-companion.md) (the companion),
  [ADR-0009](0009-design-both-surfaces.md) (progressive disclosure),
  [ADR-0014](0014-widening-the-schema.md) (the schema bump this needed)

## Context

ADR-0015 shipped a companion that says true things in a chosen voice. The ask
after seeing it: give it **character that surfaces as it gets to know the user**,
and make it **self-learning** if possible.

Both phrases have a good reading and a bad one, and the gap between them is the
whole decision.

**Character.** The bad reading is a personality that unlocks: badges, a mascot
that levels up, a voice that gets chattier because time passed. That is a
costume, and users see through it in a week because nothing behind it changed.

The good reading is that the app *becomes able to say more specific true things*
about someone as evidence accumulates. Nobody has a best time of day after four
reviews. Nobody has a rhythm after one visit. Those observations are not
withheld from a new user for pacing reasons — **they are not yet true**, and
saying them anyway would be astrology with a percentage attached.

**Self-learning.** The bad reading is a model that "learns about you" by being
handed your history in a prompt. That is not learning, it is context, and it can
hallucinate. ADR-0015 already forecloses a generative layer that states facts.

The good reading is that the *rules calibrate to the person*. A threshold picked
by us is a guess about everyone; a threshold derived from this user's own log is
a measurement of them.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Voice that gets warmer/chattier with time | Cheap, immediately noticeable | Nothing behind it changed. It is a costume, and it makes the app feel *less* trustworthy once noticed |
| Unlock notices on a timer or usage count | Simple gate | Pacing dressed as insight. It would let a notice fire before its evidence exists, which is the one thing this tier must not do |
| Ask "was this helpful?" to learn what lands | Direct signal | Measures politeness as much as usefulness, and a survey is its own kind of nagging. Two failure modes, one prompt |
| Let a model infer preferences from history | Feels the most "AI" | Unfalsifiable, untestable, and reintroduces exactly the failure ADR-0015 exists to prevent |
| **Gate on evidence, and calibrate rules to the person** | Every claim stays provable; the app measurably gets better with use; no model, no survey | The catalogue and the calibrations are hand-written. Nothing emerges on its own |

## Decision

### 1. Character is an honesty gate, not a drip-feed

`Rapport` — `New`, `Familiar`, `Known` — counted in **days the user actually
showed up**, never days since install. Someone who installed in March and opened
it twice is a stranger in August.

Every `Beat` in `REPERTOIRE` declares the rapport it `needs`, and the rule is
strict: **a gated beat must be one whose evidence cannot exist for a stranger.**
That is asserted, not trusted — `every_beat_that_needs_rapport_is_one_a_stranger_could_not_prove`
runs every gated cue against a nearly-empty log and requires silence.

So the companion does acquire character, and it is the only kind worth having:
it starts out able to say what anyone could say about you, and ends up able to
say things only something that watched for months could.

Three observations arrive this way: `BestHour`, `KnownRhythm`, `NeverTakesThese`.

### 2. Self-learning is calibration, and it is deterministic

Three mechanisms, all pure folds over the log, all testable, no model:

- **What counts as "away" is learned.** `Companion::absence_after` derives it
  from the median gap between this person's visits. A daily user has vanished
  after three days; someone who studies every other Sunday has not. A constant
  would nag the second person and never notice the first one leaving.
- **What counts as "slow" was already learned** (ADR-0015) — against this user's
  own median, never a fixed number of seconds.
- **The plan learns from what is taken.** Of the things offered, which get
  opened. Someone who has taken nine reads and never a video stops being led
  with videos — moved down, never banned, since one taken video promotes them
  again immediately.

### 3. The feedback signal is a click, never a question

`SuggestionFollowed { kind }` is the only feedback in the system. It is free to
collect, it cannot be answered dishonestly, and it costs the user nothing.

A "was this helpful?" prompt was rejected: it measures politeness as much as
usefulness, and it is exactly the sort of interruption a companion should be
saving its one interruption a day for.

Notably there is **no record of what was offered** — only of what was taken.
`NeverTakesThese` gets its evidence from "plenty taken, never this kind, and
several of them waiting", which is enough. Recording every offer would write a
line to the log every time the popup opened, which is a high price for a tidier
denominator in one sentence.

### 4. Time of day enters as a parameter

`BestHour` needs local time and the core holds no timezone — deliberately, since
`Timestamp` is UTC and I-4 forbids reading a clock. So `utc_offset_minutes`
crosses the boundary the same way `Now` does: as an argument.

Review outcomes are folded into **48 half-hour slots** of the UTC day and
rotated into local time at query time. Half-hours because several of the
timezones this app is built for are offset by thirty minutes, and rotating whole
hours would smear an Indian evening across two buckets.

### 5. The bar for saying it

A pattern is only worth mentioning when it is a pattern:

- 40+ reviews before hour-of-day means anything, and a **15-point** gap between
  the best two-hour window and the rest of the day.
- The named hour is the *densest slot inside* the winning window, not the window
  start — a window can begin ninety minutes before anything happened, and "you
  are good at midnight" is a strange thing to tell someone who studies at 02:00.
- `NeverTakesThese` needs at least three of that kind actually waiting. "You
  never watch videos" to someone with no videos is noise.
- A rhythm longer than a fortnight is not a rhythm and is not reported.

## Consequences

**The app measurably improves with use, without a model.** Every mechanism here
is a fold plus arithmetic. It works offline, on a spent free tier, and it can be
unit-tested — which is not true of anything a model would infer.

**The log gains a behavioural signal.** `SuggestionFollowed` is the first op
recording a preference rather than an event. It is small, and it is the thing to
watch: if a second one of these appears, the pattern deserves its own review.

**Rapport is a global gate, not a per-notice one.** A user could in principle
have 300 reviews and 5 active days, and `BestHour` would stay silent because
`Known` is counted in days. Accepted: showing up is part of what makes a pattern
real, and the alternative is a per-notice sufficiency rule that nobody can read
in one screen.

**Forecloses** a timer-based or milestone-based unlock for anything the
companion says. If a future notice cannot justify its gate with "the evidence
does not exist yet", it does not get a gate.

## Revisit when

- Someone wants a notice gated for genuine pacing reasons rather than evidential
  ones. That is a real need and this ADR has no room for it — it would want a
  separate mechanism with a different name, not a widened `Rapport`.
- `SuggestionFollowed` accumulates enough that the plan's ordering could be
  learned properly rather than by a single counter per kind.
- Anyone proposes recording what was *offered*. §3 is the argument, and it is
  a cost/benefit call that more surfaces could legitimately change.

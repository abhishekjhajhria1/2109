# ADR-0029: The four calibrations, and an exam floor rather than a forecast

- **Status:** Accepted
- **Date:** 2026-09-01
- **Deciders:** the user, asking for models in Rust that are lightweight, fast
  and accurate for functionality not yet built
- **Builds on:** [ADR-0008](0008-fsrs-6.md) (FSRS-6),
  [ADR-0016](0016-character-and-self-learning.md) (self-learning is
  calibration), [ADR-0017](0017-the-fitted-model-and-where-it-runs.md) (the
  fitted model, and why grid search)

## Context

Three engines existed. FSRS-6 with one weight fitted per person (ADR-0017), a
companion that calibrates three thresholds to a person (ADR-0016), and a
readiness ladder. `docs/phone.md` §12 had named four more calibrations as
*designed and unimplemented*, and said each needed its own ADR because "going
past that means something that can be wrong about a person, which is the
failure ADR-0015 exists to prevent."

Meanwhile the product still shipped four constants that came from somewhere
else entirely:

- **A leech threshold of eight**, which is Anki's default and is a statement
  about Anki's users.
- **No opinion at all about session length.** The queue offers everything due,
  however far past useful that is.
- **A population `D0(grade)` for every new card**, including a new card in a
  concept this reader has failed eleven times.
- **New material rationed by backlog length**, which is a good rule (see
  `Session::fresh`) and is not the same as knowing how much new material this
  person can absorb.

There was also a question the product had never answered and every candidate
actually has: **am I going to be ready?** Nothing in the app said anything about
the exam date the user had already set with `GoalSet`.

## Options considered

| Option | Pro | Con |
|---|---|---|
| A small neural net per user | Sounds like "a model" | Worse than counting at all four of these, unexplainable, and a training loop breaks I-4 the moment it touches a clock. Already rejected by ADR-0017 for the same reasons |
| Keep the constants, tune them by hand from aggregate data | No new code paths | Tunes them to the population, which is the thing that was wrong. And there is no aggregate data, because nothing leaves the device |
| Ship the calibrations with sensible defaults when evidence is thin | Every reader gets a personalised-looking number | The number would be a guess wearing the word *personal*. A threshold from nine reviews is noise |
| **Four deterministic folds, each silent until it has earned its evidence** | Microseconds, explainable by hand, no dependencies, no new failure mode when wrong-because-absent | Most readers see `None` for most of their life with the app, and four surfaces have to draw an absence rather than a number |
| An exam readiness **score** | The number everybody wants | Requires assuming how much study happens between now and the date. That assumption is a horoscope: right for whoever it flattered, devastating for whoever it did not, unfalsifiable until it stops mattering |
| **An exam floor: decay on what is already there, no study assumed** | Honest, falsifiable, and every hour of work moves it up | Does not answer "will I pass". Nothing honest does |

## Decision

### 1. Four calibrations, as one projection

`projection::calibrate::Calibration`. A pure fold, registered in `Projections`
like every other. Four queries, each a ratio of two integers a person could
check by hand:

| | What it answers | Bucketed by |
|---|---|---|
| `session_length` | How many cards in before accuracy falls away | Position within a sitting, cut at a ten-minute gap |
| `leech_threshold` | When more attempts at a card stop paying | How many times that card had already been failed |
| `difficulty_prior` | How hard a new card in this concept should start | Concept |
| `weekly_intake` | How much new material this person absorbs without their recall paying for it | New concepts in the **preceding** week |

`weekly_intake` looks backwards deliberately. Intake is the cause and recall is
the effect, so the window runs from each review back over the week before it -
which is also the only version a streaming fold can compute without seeing the
future. Measured forwards it would report that studying hard improves recall,
which is true and is not what the number is for.

### 2. Silence is the default, and it is a feature

**A calibration that has not earned its evidence returns `None`, and the caller
uses the population default.** Two hundred reviews before anything is offered;
thirty in a bucket before its rate is evidence; ten points of drop before a
fall counts as one.

This is the honesty gate the companion already applies to sentences (I-23),
pointed at numbers. The tests assert the *silence* rather than the number, and
two of them assert a second thing that matters more: a reader who never
degrades has **no** session length, and a reader who eventually cracks every
card **never** loses one. A threshold is a licence to take something away.

### 3. The exam question is answered with a floor, never a forecast

`Session::outlook`. Every number is what the forgetting curve says about what is
already in there **if nothing further is done**. No study is assumed, no rate is
extrapolated, nothing is predicted about the person.

The field that matters is `at_risk`: concepts held **now** that will be cold on
the day. Hours already paid for that are about to be lost - which is a far
better reason to open the app than a streak, and the only kind of urgency in
this product that is true.

There is no `predicted_score` field and there will not be one.

### 4. The queue gains a second ordering, and keeps the first

`Session::worth_doing` ranks the due queue by what each card is worth **on exam
day**: exam weight, times the retrievability the review buys by then, times what
it unlocks. With no exam date it returns the queue untouched, because there is
no such thing as exam value without an exam and inventing a ninety-day horizon
would silently reorder somebody who never asked for one.

It is a **ranking, never a filter.** A card worth nothing by exam day stays in
the queue; whether it is due is the scheduler's call and not this function's.

## Consequences

**Makes easy:** four numbers that are about this reader rather than about
Anki's users, and the first honest answer to *am I going to be ready*. A
surface can now say "twelve things you know will have faded by the day" and
every word of it is checkable.

**Makes hard:** every consumer must handle `None`, and most readers will see
`None` for months. A screen that filled in a default would be claiming a
personalisation that has not happened, so the absence has to be drawn.

**What it forecloses:** a readiness percentage. Anything of that shape needs an
assumption about future behaviour, and this ADR is a decision not to make one.

**Not wired yet, deliberately:** `difficulty_prior` is computed and nothing
consumes it. Feeding it into `Params::initial_state` changes every new card's
schedule, which is a scheduling change and belongs with the evidence that it
helps - see below.

## Revisit when

- **`difficulty_prior` has a consumer.** Wiring it into initial difficulty needs
  a measurement that it beats the population `D0`, on a real log, before it
  ships. That is a second ADR, not a follow-up commit.
- **Any gate looks wrong on real data.** `MIN_REVIEWS = 200` and `DROP = 0.10`
  were chosen from the width of a binomial interval, not from this product's
  users, because this product has none yet. The first hundred real logs are the
  evidence that should move them.
- **A calibration fires for somebody it should not.** Especially
  `leech_threshold`: it is the only one that takes something away, and the day
  it suspends a card somebody wanted is the day to reopen this.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

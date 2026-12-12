# ADR-0214: Easy days for reviews

- **Status:** Accepted
- **Date:** 2026-12-12
- **Deciders:** The owner, Abhishek. They chose easy days for reviews as
  one of the core four on 11 Dec (`dec-core-four`). On 12 Dec they said
  *"Well build the core but we will soon be using AWS to host a small
  model..."* (`dec-build-core-four`). Claude built it.

## Context

Two things go wrong with a review queue that follows the model alone.

- **Piles.** A student adds sixty cards on Sunday and answers them all
  *Good*. FSRS gives each nearly the same interval, so sixty come back on
  the same Wednesday, and again together after that.
- **Holidays.** A reader who says *"I'm off on Friday"* (ADR-0203) gets no
  study planned that day, but the reviews due on Friday still fall there.
  They wait, and Saturday starts with Friday's pile on top of its own.

The plan (2026-12-11, *Easy days for reviews*) asked for both fixes as a
step after the model, with FSRS itself untouched so the reference vectors
(I-11) still pass.

In this core a card is due when its recall falls below the target: there
is no stored due date to move. And a day off is a day in the reader's own
calendar, while the review queue (`brain_due_cards`, `brain_today`) is
asked with no time zone, so nothing knew when a day off begins.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **A spread by each card's own id, and days off that carry their zone** (chosen) | One definition of *due* for every caller, no signature changes, no change on the phone but the schema number. A card's day never changes because another card was answered | A widening (schema 43 → 44). A day off said before it moves nothing |
| The plan's spread: the day in range with the fewest reviews due | Flattens piles more exactly | In a derived queue the choice changes whenever another card is answered, so a card in today's queue can vanish mid-session. Anki can do it because it stores the date at answer time |
| Pass the reader's zone to every query that counts the queue | No schema change | About fifty call sites, and three C exports and their Dart callers change at once, which cannot be checked here without the Flutter SDK |
| Record the zone on every `CardReviewed` | Every card knows its zone | A schema change and a change to the phone's review call; a day off still needs a zone to know when it begins |
| Include the weekly light day | Lighter days get fewer reviews | A light day still has a short session, and reviews are the cheapest thing in it. It also has no zone |

## Decision

1. **`easy::due_at` is a step after the model.** `Knowledge::due` asks it
   for every card. When it answers `None` the card is due as before, the
   moment its recall falls below the target.
2. **The spread.** A review moves whole days either way:
   - none under 3 days;
   - one day under 20;
   - then about 5% of the interval, at least two: two days at most under a
     month, three at 60 days, 18 at a year.

   The day comes from the card's id and the instant it was last reviewed
   (FNV-1a and splitmix64's finaliser). The same card reviewed again
   spreads afresh. Nothing about other cards is weighed.
3. **A day off.** A review that would fall on a day off is asked **from
   the start of the last day before** the days off. If the first day after
   them is nearer, or the day before is the day it was last reviewed, it
   is asked from the start of the first day after. A week off sends each
   review to its nearer edge.
4. **An interval under two days is never moved**, not even off a day off.
   A card still being learned is the one a day matters most to.
5. **`DayOffSet.utc_offset_minutes`** (schema 43 → 44, a widening). The
   core fills it when + Ask offers a day off, from the offset the reader's
   words were read in. `Knowledge` folds days off with their offsets, as
   `Life` already folds them to plan the day. A day off with no offset,
   said before this schema, moves no review: nobody can say when it begins.
6. **FSRS is untouched.** A review asked early or late is scored with the
   days that really passed. `fsrs.rs` has no change and the reference
   vectors pass.

## Consequences

- Every answer that counts the queue (Today's count, Review, paths, a
  concept's due cards, the drift nudge) uses the one rule, because it
  lives in `Knowledge::due`.
- The map and the queue can now disagree by the spread: a card can be due
  at 92% recall, or not yet due at 88%. `COOLING_BELOW`'s comment and
  `docs/known-traps.md` say so.
- On the phone the schema number moves to 44 and both cores are rebuilt.
  The spread applies at once. A day off moves reviews only once it is said
  again, or for the first time, after this build.
- `crates/core/tests/easy_days.rs` and `easy::tests` hold fourteen tests:
  no review on a day off over 11,200 cases, the day before from its start,
  the day after when the day before is gone, a long holiday's two edges,
  the spread's reach and its evenness, a short interval never moved, a day
  off with no offset or taken back, and the same queue on every rebuild.
- Not measured against real logs, as the `learner-model` skill asks of a
  change to a schedule. The spread is narrower than Anki's at every length,
  and no memory state changes; the first real logs should be checked for
  recall on moved reviews against unmoved ones.

## Revisit when

- Readers' logs show moved reviews recalled worse than unmoved ones.
- The queue is asked with the reader's zone everywhere: then the light day
  can be weighed too, and the plan's fewest-due day can be chosen at answer
  time and recorded.
- A day off grows a length (a week's holiday as one op).

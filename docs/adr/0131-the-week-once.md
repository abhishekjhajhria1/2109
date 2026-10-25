# ADR-0131: The week, once - a quiet look back at the week, off until taken

- **Status:** Accepted - 25 Oct 2026
- **Date:** 2026-10-25
- **Deciders:** the owner, with Claude. The owner's words:
  - 20 Oct 2026, the butler plan's group 4: a weekly look back as part of
    the ritual (`docs/memory/research/assistant-design.md`).
  - 25 Oct 2026: *"Complete the pending half baked and planned but
    priorities features first"*.
- **Plan step:** M27 (`docs/plans/2026-10-19-the-plan.md`). The plan
  reserved schema 21 for it; M22, M24 and M25 are not built, so it takes the
  next number, 20, as the plan's renumbering rule says.
- **Amends:** ADR-0138 (Ward gains one nudge kind, `week`).

## Context

Ward (ADR-0138) looks back at a day. The plan's last butler step is a look
back at a week, and it must fit what the product refuses: no streaks, no
"best week", no comparison with last week, no count as a score, and no more
interruptions than were asked for.

Three things had to be decided: how it is turned on, when it speaks, and
what it says.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **`Feature::WeeklyReview` through the ladder's own ops, and a `week` nudge kind** (chosen) | Off until taken, withdrawable, in the log; the nudge is counted and paused like Ward's others | Two widenings in one step |
| A setting in `settings.json` | No schema | Consent to be spoken to not in the log (ADR-0138 §1's reason) |
| Reuse the `evening` kind on the review day | No new kind | Ignoring five Sunday reviews would pause every evening, and the reverse |
| A daily digest | More often | ADR-0138 already has the day; a second daily voice is spam |
| A time the reader picks for it | Choice | A third time to set; the evening and the routine already say when the reader is free |

## Decision

1. **Off until taken.** `Feature::WeeklyReview`, turned on by
   `FeatureEnabled` and off by `FeatureDismissed`, the **latest of the two
   for this feature deciding** (`Readiness::is_on`). The older features keep
   their fold unchanged. It is a switch in Settings (*Your week*); whether
   the ladder ever offers it is left to the owner.
2. **Which day.** The day after the routine's last day of the week
   (Monday-first): a Monday-to-Friday routine reviews on Saturday, a
   Monday-to-Saturday one on Sunday. With no routine, or one whose last day
   is Sunday, it is **Sunday**: a week does not end on a Monday.
3. **When.** Ward's evening minute when set, else the routine's hour, else
   18:00 - never in quiet hours (ADR-0103 §5). When Ward was told to stay
   quiet (`speaks` false) nothing is sent; the week is still on the Desk.
4. **It spends the day's nudge.** On the review day the week stands in for
   the evening look-back and for the helpful nudges (study, fading). The
   morning brief and the times the reader chose stay. The kind is `week`;
   five unopened in a row pause it, as ADR-0138 §4 pauses any kind.
5. **What it says** is a core Query over the seven local days ending today,
   every item **by name**, at most a few of each with *and others* past
   that, and **no number anywhere** - not a count, not a percentage, not a
   comparison:
   - *Kept*: what was saved and the notes begun;
   - *Done*: tasks ticked;
   - *Still open*: tasks meant for the week that are not done;
   - *Practised*: the concepts reviewed.
   One sentence leads, in the reader's tone, and says nothing about last
   week.

## Consequences

- **Schema 19 to 20**, a widening: `Feature::WeeklyReview` and
  `NudgeKind::Week`. Old logs are untouched.
- `brain_week` / `week` across both boundaries, in the parity test.
- The phone opens the week from its notification (`week` opening) and from
  the Desk on the review day.
- **It forecloses** a week-over-week field, a weekly total, a "streak of
  weeks", and a review on any day the reader did not imply.

## Revisit when

- Readers turn it on and never open it: five unopened pauses it, and the
  sentence or the day is wrong.
- Readers ask for a different day: that is a time to choose, and a new ADR.
- The ladder should offer it: after a few weeks of use, by `ActiveDays`.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

# ADR-0124: A reminder you can answer - Done and Later on the notification

- **Status:** Accepted - 25 Oct 2026
- **Date:** 2026-10-25
- **Deciders:** the owner, with Claude (plan step M20; the words *Done* and
  *Later*, the plan's recommendation).

## Context

A reminder only opened the app. The butler *"does tasks"*: answering one
should not need the app.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **Done and Later on task reminders only; Later's time the core's** (chosen) | One tap answers; the day's other nudges stay one tap | Two buttons to explain |
| A fixed ten-minute snooze | Familiar | A snooze into quiet hours, or into the middle of a planned block |
| Inline reply, a third action | More | A notification is not a form |

## Decision

1. **Only a reminder the reader timed carries actions**; the app's own
   suggestions do not.
2. **Later is the core's** (`day::later_than`): an hour on, or an hour after
   quiet hours end when that would fall inside them (`LATER_MINUTES`).
3. A tap goes to the inbox (ADR-0123), the notification goes, and *Later*
   rings again at its time from Android itself, so it rings even if the app
   is never opened.

## Consequences

- `NudgeAction` receiver, not exported; strings `nudge_done`, `nudge_later`.
- **It forecloses** actions on study, brief, look-back and fading nudges.

## Revisit when

- Readers press Later again and again on one task: it wants a different time,
  not another hour.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

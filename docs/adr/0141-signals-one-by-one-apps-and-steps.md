# ADR-0141: Signals one by one - which apps, and steps - each its own consent

- **Status:** Accepted - 25 Oct 2026
- **Date:** 2026-10-25
- **Deciders:** the owner, with Claude. The owner's words:
  - 20 Oct 2026: *"Maybe we can use data from digital wellbeing ... smart
    solutions to better tracing users habit ..health and all other stuff and
    then our rust brain will decide how to help user with it"*.
  - 20 Oct 2026, asked which signals: every one, each off until turned on;
    screen time *"Everything per app"*.
- **Supersedes:** ADR-0103 §4's "only today's total is read - never which
  apps", for readers who turn *Which apps* on.
- **Numbering:** 0119-0137 are held by the plan's steps.

## Context

ADR-0103 read one number - today's screen time - under `WatchingAllowed`, and
promised in the copy that no app would ever be named. The owner asked for the
per-app picture and for health signals beyond sleep. Rule 4: nothing is read
without an explicit action, and consent is an op.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **One op for every new signal, `SignalAllowed { signal, allowed }`** (chosen) | Each signal off until turned on, withdrawable, auditable; a new signal is a widening of one enum | One more consent to explain per signal |
| Widen `WatchingAllowed` to mean per-app too | No new op | A reader who agreed to a total would find their apps read: consent changed under them |
| A new op per signal (`AppsAllowed`, `StepsAllowed`, ...) | Explicit | An op kind per signal forever |
| Keep per-app on the phone and never pass it to the core | Smaller | The core could not decide anything from it (rule 3) |

## Decision

1. **`SignalAllowed { signal, allowed }`**, `Signal` = `apps` | `steps` for
   now; absent is not allowed. `Shape::may_read(signal)`. *Which apps* also
   needs `WatchingAllowed` (it is the total, broken down).
2. **Read and never kept**, as sleep and the total are (ADR-0073, ADR-0103):
   the phone hands the core the top five apps of today (label and minutes)
   and today's steps as arguments, the way the clock is passed, and nothing
   about them reaches the log, an export or a sync. The core ignores either
   without its grant, whatever a surface sends.
3. **What the core does with them**, each a named constant:
   - after a long screen day, the rest's reason names the app that took a
     third or more of it: *"4 hours on screens, 2 of them in Instagram"*;
   - after `STEPS_BY` (15:00) with fewer than `STEPS_LOW` (2,000) steps, the
     day opens with *A walk*, ten minutes, saying the steps so far - unless a
     screen rest already leads.
4. The phone asks Android only once the op says yes: Usage access for apps,
   Health Connect's `READ_STEPS` for steps, each at the moment the reader
   turns the switch on.

## Consequences

- Schema 18 to 19, a widening.
- `brain_day_with` / `brain_ward_with` take the signals as one JSON object;
  the old calls stay for the browser, which has no such signals.
- The Play listing and the Health Connect declaration must name steps; the
  usage-access declaration must say per-app minutes are used on the phone and
  never leave it.
- **It forecloses** storing any of it, ranking a reader's apps over days, or
  naming an app anywhere but the day's own reason.

## Revisit when

- Exercise, heart rate, calendar or focus join: each is a new `Signal`
  variant, a new ADR row here, and its own switch.
- Readers turn *Which apps* on and off again quickly: the sentence naming the
  app reads as judgement.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

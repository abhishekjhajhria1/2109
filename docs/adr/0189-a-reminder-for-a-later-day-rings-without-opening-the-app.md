# ADR-0189: A reminder for a later day rings without the app being opened

- **Status:** Accepted - 5 Dec 2026. Extends the nudge list of ADR-0103
  section 5 past today; ADR-0122's exact ringing is unchanged.
- **Date:** 2026-12-05
- **Deciders:** Claude, at the owner's word. On 5 Dec 2026, shown that a
  reminder for a later day did not ring, the owner chose *"Make it real first
  (Recommended)"* - the reminder fix and the feel fixes before any new
  feature (`dec-make-real-first`).

## Context

The phone rings what it was last handed. `brain_day` answered the nudges for
**today only** (`day::plan`), and Android replaces its alarms with that list
each time the app is opened (`Nudges.kt`). So *"remind me to call Mum on
Wednesday at 6"*, said on Monday, rang only if the reader happened to open
Saekhi on Wednesday before six. Worse, after bedtime the planner returned
early with no nudges at all, so even tomorrow morning's time was missing from
a list handed over late in the evening. The intentions reader already turns
*"remind me Friday"* into a task planned for Friday morning
(`intentions.rs`), so the gap was reached by the most ordinary sentence.

Nothing in the log was wrong: the task carried its `planned` time. Only the
horizon of the answer was.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **The core hands over the times the reader gave tasks on the six days after today; the phone sets them all** (chosen) | Rings with the app closed for a week; the core still decides everything; no new op, no schema change | A longer list to set; times are worded on the day they are handed over, not the day they ring |
| A daily alarm that wakes the app and asks the core for the day's list | Each day's list is fresh | Needs the core running headless every morning (plan step not built); Doze may delay it, and a missed wake loses the whole day's reminders |
| WorkManager re-plans in the background | Survives reboots by itself | Same headless-core dependency; minutes of drift; a second scheduler beside AlarmManager |
| Ask the reader to open the app each day | Nothing to build | A reminder that needs remembering is not a reminder |

## Decision

1. **`day::plan` adds a nudge for every time the reader gave a task on the
   six days after today** (`AHEAD_DAYS`, the week ahead of ADR-0159), on both
   paths: a normal day and the quiet evening after bed.
2. **By the rule today's chosen times follow**: inside that day's waking
   hours (the reader's usual hours, since a short night cannot be known in
   advance), and not cut below five minutes by bed. Kind `Task`, exact
   (ADR-0122), with its own *Later*. A time in quiet hours rings on no day,
   as before.
3. **Nothing is planned into today from a later day**: these are nudges, not
   blocks. Today and the week ahead read exactly as they did.
4. **Android's cap rises from 8 to 56** (eight a day for seven days). It was
   never the limit on what rings - the core holds helpful nudges to a few a
   day (ADR-0138) and tasks are never limited - only a guard against a
   runaway list, and it must stay under 100 because each nudge's request
   codes are a hundred apart.

## Consequences

- A reminder set for any of the next six days rings with the phone untouched,
  through a reboot (`NudgesAfterBoot` restores the kept list).
- Ward told to stay quiet still lets these through: the reader asked for each
  time one by one, as for today's.
- **A time changed or ticked elsewhere** (the laptop app, later) reaches the
  phone's alarms only when the phone next plans. Today that cannot happen:
  every write is on the phone, and each write re-sets the list.
- **A reminder seven or more days out** is handed over by an open within six
  days of it. A phone unopened for a week misses it; that is the horizon.
- **It forecloses** wording a later reminder from that day's state (a brief
  line about Wednesday, said on Wednesday) until the core can run headless.

## Revisit when

- The core runs with the app closed (the plan's headless step): then a daily
  re-plan can replace the horizon.
- A device test shows the extra alarms dropped by an OEM battery saver.
- Readers set reminders weeks ahead often enough that six days is short.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

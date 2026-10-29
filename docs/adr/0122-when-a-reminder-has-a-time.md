# ADR-0122: When a reminder has a time, it rings at that time

- **Status:** Accepted - 25 Oct 2026
- **Date:** 2026-10-25
- **Deciders:** the owner, with Claude (plan step M18; the owner: *"Complete
  the pending half baked and planned but priorities features first"*, 25 Oct).

## Context

Every nudge was set with `setWindow` and a ten-minute window (ADR-0103):
*remind me to call Mum at 6* could ring at 6:10, and later under Doze. An
exact alarm needs a permission Android 14 withholds by default.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **`SCHEDULE_EXACT_ALARM` for reminders the reader timed, asked in context; the window otherwise** (chosen) | Rings when asked; the reader grants or refuses it in *Alarms & reminders*; a refusal is the old behaviour | One more ask |
| `setWindow` for everything | No permission | A reminder up to ten minutes late is not a reminder |
| `USE_EXACT_ALARM` | No ask | Play keeps it for clock and calendar apps |
| Hand reminders to the Clock app | Exact, no permission | A second app holds the reader's tasks, and Done or Later cannot come back |

## Decision

1. **The core says which nudges are exact** (`Nudge::exact`): a time the
   reader gave a task. Everything the app chose - the routine's start, Ward's
   brief and look-back, a fading nudge - keeps its window.
2. Android sets an exact nudge with `setExactAndAllowWhileIdle` when
   `canScheduleExactAlarms()`; otherwise the window. The list is set again
   when the grant changes (`ExactAlarmsChanged`) and after a reboot.
3. **Asked where it matters**: the tasks sheet offers *Ring reminders on
   time* once a task has a time and the grant is missing, with the reason.

## Consequences

- `SCHEDULE_EXACT_ALARM` in the manifest; no Play declaration needed.
- The store listing must not promise exact ringing: it depends on a grant.
- **It forecloses** exact alarms for anything the reader did not time.

## Revisit when

- A device test shows exact reminders late anyway (OEM battery savers).
- Play changes the exact-alarm policy again.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

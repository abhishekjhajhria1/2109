# ADR-0128: Study mode - a quiet phone for a block the reader planned

- **Status:** Accepted - 25 Oct 2026
- **Date:** 2026-10-25
- **Deciders:** the owner, with Claude. The owner's words, 25 Oct 2026:
  *"Complete the pending half baked and planned but priorities features
  first"*, then *"Do whatever is and will be good"*.
- **Plan step:** M24 (`docs/plans/2026-10-19-the-plan.md`).
- **Supersedes:** ADR-0108's schema numbering (14 to 15, long taken) and
  its `FocusAllowed` where they differ: ADR-0108 let Study mode turn itself
  on at a planned block's start; this starts it **only at the reader's tap**.
  ADR-0108's `CalendarAllowed` and `KindsAllowed` are not built here.

## Context

The day plan (ADR-0103) places study blocks; a phone that buzzes through
them undoes the plan. Android lets an app own a Do Not Disturb rule
(`AutomaticZenRule`), once the reader grants the app Do Not Disturb access
in Android's own screen. Since Android 15 an app cannot change the phone's
global Do Not Disturb at all, which is the right limit anyway.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **An app-owned rule, started only by the reader's tap** (chosen) | Never a surprise; ends on its own; shows in Settings > Modes by name | One tap a block |
| The rule turning on by itself at each block (ADR-0108) | No tap | A phone that goes silent unasked, on a plan the reader may not be following today |
| `setInterruptionFilter` (global DND) | Simple | No longer allowed from Android 15; takes over the reader's own setting |
| A reminder only | Nothing to grant | Not what was asked |

## Decision

1. **`FocusAllowed { granted }`**, the reader's half of the consent; absent
   is no; `Shape::may_focus`. Asked once, in the app's words (*Study mode*,
   in Settings > Your rhythm), before Android's Do Not Disturb access screen.
2. **The core says where it may be offered**: a day plan carries `focus`,
   and a block offers Study mode only when it is a block of study (review or
   learn) and the reader allowed it; the study nudge carries the end of the
   block it opens (`focus_until_ms`). **Nothing in the plan starts it.**
3. **Started only by a tap**: *Start Study mode* under Today's study block
   on now or next, or the same action on the study nudge. It ends at the
   block's end (an alarm), or from *End* on the ongoing notification it
   always shows, or from Today.
4. **The rule**: one `AutomaticZenRule` of the app's own, *Nogging Study
   mode*, priority only - alarms, starred contacts and repeat callers come
   through. No grayscale or dimming (the plan recommended off).
5. **Withdrawing** writes `granted: false`, ends it and removes the rule,
   and offers Android's screen to take the Do Not Disturb access back too,
   since removing the rule leaves the access granted.
6. **iOS**: a Focus filter in M28; iOS apps cannot turn Focus on.

## Consequences

- **Schema 21 to 22**, a widening: `FocusAllowed`.
- `ACCESS_NOTIFICATION_POLICY` in the manifest, explained in the listing and
  the privacy policy; Data safety unchanged (nothing leaves the phone).
- **It forecloses** turning the phone quiet without a tap, touching the
  reader's own Do Not Disturb, and quieting a block that is not study.

## Revisit when

- Readers start Study mode on most blocks: offer it to start with the
  block, as a new ADR, still asked for.
- Android 16's Live Updates suit the running block's countdown.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

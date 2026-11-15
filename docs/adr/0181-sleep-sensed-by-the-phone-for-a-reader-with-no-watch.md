# ADR-0181: Sleep sensed by the phone, for a reader with no watch

- **Status:** Accepted - 15 Nov 2026. Built the same day: the grant and the
  schema step tested in the core, the merge of nights in Dart. **Not on a
  device**: the Sleep API's deliveries have not been seen on a phone, and it
  needs a day of use before it reports a night.
- **Date:** 2026-11-15
- **Deciders:** the owner, with Claude. Plan step M55 (*"Most students have no
  watch. Google's Sleep API ... gives sleep and wake times from the phone's
  own sensors"*); chosen on 15 Nov 2026 among the four builds the owner took
  (`dec-next-four`: *"Sleep without a watch"*).
- **Builds on:** ADR-0073 (nights read, never stored), ADR-0103 (the day the
  core plans takes last night), ADR-0174 (`Signal::Sleep`: the core uses a
  night only with the reader's grant).
- **Schema 33**: `Signal::SleepSensed`, a widening.

## Context

Since ADR-0174 a short night lightens the next day - but only for a reader
whose watch or phone writes sleep into Health Connect. Most students have no
watch, and few phones record sleep there on their own. For them the feature
does not exist.

Google's Sleep API (Play services, Android 10 and up) tells an app once a day
when the phone thinks its owner slept, from motion and light, with no stages.
It is delivered to the app in the background, so unlike Health Connect there
is no store to read later: **the app has to keep what it is told**, which
Health Connect's nights never were.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **The Sleep API, behind its own grant, kept on the phone for 14 days** (chosen) | Works with no watch; Google's model; one delivery a day, little battery | Keeps something; needs Play services and the *Physical activity* permission |
| Under the existing `Sleep` grant | No schema change | The reader said yes to *reading* nights from Health Connect; sensing their night with the phone's sensors and keeping the result is a different act, and rule 4 asks for a different yes |
| Our own sensing (screen off and on, charging) | No Play services | A guess dressed as a fact; the Sleep API already does this better |
| Ask each morning "when did you sleep?" | Exact, nothing sensed | A question every day is the nagging the product refuses |

## Decision

1. **`Signal::SleepSensed`, its own grant** (`SignalAllowed { sleep_sensed }`),
   a widening at schema 33. The core answers `sleep_sensed: true` **only with
   `sleep` too**: sensing nights the core may not use would be reading for
   nothing. Taking either back stops it.
2. **Settings > Signals > Sleep > *No watch? Let the phone tell***, shown
   under Sleep when Sleep is on. The tap asks Android for *Physical
   activity* first; a no records nothing.
3. **`SleepSensing.kt`** subscribes to sleep segments (`SEGMENT_EVENTS_ONLY`)
   while both grants stand - again on every open, because a subscription does
   not survive a restart - and its receiver keeps each successful night as
   `{woke_ms, minutes}` in `noBackupFilesDir`: **never backed up, never sent,
   fourteen days at most**. Withdrawn, it unsubscribes and deletes the file.
4. **A watch's night wins its morning.** The app hands the core Health
   Connect's nights with the phone's added for any morning they have none
   (`SleepSensing.merged`). The core takes them as any night, under `Sleep`.

## Consequences

- A reader with no watch gets the lighter day after a short night.
- **Something is kept that was not before**: when the reader slept, for two
  weeks, on the phone. Said in the switch's note, and deleted with it.
- One more dependency (Play services' location library) and one more
  permission in the manifest, asked only at the switch.

## Not done, said plainly

- Not on a device, so not yet known how often the API reports a night for a
  student's irregular sleep, or how it reads a phone left charging.
- iOS has no such API; the switch is Android's only.

## Revisit when

- A phone shows the API missing most nights: a morning question, offered
  once, may be kinder than a guess.
- Health Connect starts recording phone-sensed sleep itself: then this is
  Health Connect's nights, and the grant can go.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

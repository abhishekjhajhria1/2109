# ADR-0204: The calendar widget redraws on a quiet alarm, never on a period

- **Status:** Accepted
- **Date:** 2026-12-08
- **Deciders:** Claude, under the owner's 8 Dec ask that Saekhi "only drain the power when it's needed" (`dec-frugal-first`)

## Context

ADR-0146 §6 had the calendar widget redraw **every half hour**, through
`android:updatePeriodMillis="1800000"`, so a class that ended at ten leaves
the widget by ten-thirty even if the app has not run since breakfast. The
redraw itself asks the core nothing; it drops rows whose time has passed.

The 8 Dec research on widgets (docs/memory/research/2026-12-08-how-the-rest-can-be-done.md §3)
read how Android delivers that period. `AppWidgetServiceImpl` on AOSP's main
branch arms it with `setInexactRepeating(ELAPSED_REALTIME_WAKEUP, ...)`, and
the widget guide says the same in words: if the device is asleep when an
update is due, it wakes to perform it. So a placed calendar widget **woke the
phone about 48 times a day**, looked at or not. That breaks I-92 (nothing
wakes the phone but what the reader asked for), and the power-budget test
did not see it, because it looked for wake-up alarms in Kotlin and never at
a widget's XML.

The other three widgets already use a period of 0 and are redrawn when the
app writes (ADR-0078).

## Options considered

| Option | Pro | Con |
|---|---|---|
| Keep the half-hour period | No code | Wakes the phone ~48 times a day for a widget nobody is looking at; breaks I-92 |
| Period 0, redraw only when the app writes | Simplest; what the other widgets do | A class that ended at ten stays on the widget until the app next runs - the thing ADR-0146 set out to avoid |
| **Period 0, plus one `RTC` alarm at the next row's end (or midnight), re-armed on every redraw** | Never wakes the phone: Android holds a non-waking alarm until the phone wakes for something else, which is the only time anyone can see the widget; rows still leave on time when seen | A few lines of Kotlin; one more alarm while a calendar widget is placed |
| A waking alarm at each row's end | Exact | Wakes the phone for a picture nobody sees |

## Decision

The calendar widget's `updatePeriodMillis` is **0**. After every redraw,
`CalendarGlance` sets **one `AlarmManager.RTC` alarm** with `set` (inexact, no
permission) at the end of the first of today's rows still to come, or at the
coming midnight, when today's copy stops being drawn; for a copy that is
already from another day it sets none. The alarm's broadcast is the widget's
own update, which redraws and re-arms. After a reboot the alarm is gone;
Android sends the widget its update on the first unlock, which draws and arms
it again. `onDisabled` cancels it when the last calendar widget is removed.

The power-budget test gains **"a widget that updates itself"**
(`updatePeriodMillis` above 0) as a way to wake the phone, so a period comes
back only listed, with an ADR.

## Consequences

- A phone with the calendar widget placed is no longer woken every half hour.
- A row still leaves on time from the reader's point of view: the moment the
  screen comes on, the held alarm runs and the widget redraws.
- On a phone that stays awake for other reasons (charging with the screen on,
  music), the redraw runs near the row's end, inexactly - Android batches
  inexact alarms, by minutes, not hours.
- ADR-0146 §6's "every half hour" no longer holds; everything else in it does.
- Forecloses: a widget refreshing on its own clock. Any future widget that
  needs time to move does it the same way (the eight widgets of M8/M9).

## Revisit when

A launcher is found that does not redraw a widget whose alarm ran while the
screen was off, or Android changes how `RTC` alarms are held.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

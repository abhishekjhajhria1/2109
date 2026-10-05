# ADR-0108: The second brain may act on the phone, each power asked for

- **Status:** Accepted — 5 Oct 2026, for the powers it proposes. The owner
  also overruled its refusals (*"for things that you think we shouldnt do we
  will do as everything stays on users device and its upto user to give
  permission"*); that is recorded in ADR-0109, which supersedes the
  *Refused* rows below. Each power is still its own consent op and its own
  device test
- **Date:** 2026-10-05
- **Deciders:** the owner (*"how more control of users mobile can be given
  to second brain so to suggest actions to users and also suggest things that
  might need users to learn"*, 5 Oct 2026), with Claude
- **Builds on:** [ADR-0015](0015-the-companion.md) (consent is an op),
  [ADR-0073](0073-health-data-is-an-argument-and-never-an-op.md) (a signal is
  an argument), [ADR-0080](0080-catching-what-is-made-elsewhere-on-the-phone.md)
  and [ADR-0083](0083-a-screenshot-arrives-by-share-like-a-message.md) (what
  was refused, and why), [ADR-0103](0103-tasks-and-a-day-the-core-plans.md)
  (the day the core plans)

## Context

Today the phone gives Nogging five things, each asked for at the moment it
is worth it: **sleep** from Health Connect (ADR-0073), **minutes on screen**
from usage access, behind `WatchingAllowed` (ADR-0103), **alarms** at the
reader's own minutes, **the microphone** while recording the room, and what
the reader **shares** or **copies** into it. From those the core plans a day
and nudges at most a few times.

The owner wants more: a second brain that can *suggest actions* and *suggest
what to learn*, with more of the phone in reach. The limits are not only
technical:

- **AGENTS.md rule 4**: nothing is captured without an explicit action, and
  consent to a signal is an op - off by default, withdrawable, auditable.
- **Play's policies** restrict exactly the powers that would make this
  easiest: an accessibility service is for accessibility tools only, the
  notification listener and the full photo library are for apps whose core
  function needs them, and ADR-0083 already took the screenshot watcher out
  for this reason.
- **The product's own rules**: no streaks, nothing that makes the app louder
  for its own sake, and Nogging never asks where anyone is.

## Options considered

| Power | What Nogging would do with it | How | Verdict |
|---|---|---|---|
| **Read the calendar** | Plan the day around real events; find the free hour for a study block; know the exam date without being told | `READ_CALENDAR`, a runtime permission asked when the reader first plans a day | **Propose** - `CalendarAllowed` |
| **Put a block on the calendar** | The reader taps *Block this time* | `ACTION_INSERT` into the calendar app: **no permission at all**, the reader saves it themselves | **Propose** - no op needed |
| **A Study mode** | During a planned block: Do Not Disturb, and on Android 15 grayscale and a dimmed wallpaper | Notification policy access, granted in Settings; an `AutomaticZenRule` with `ZenDeviceEffects` (API 35), Do Not Disturb alone on 13-14 | **Propose** - `FocusAllowed` |
| **Screen time by kind** | *"An hour and a half of video today - a six-minute review would fit"* | The usage access already granted; apps grouped by Android's own category (video, social, game) **inside the Kotlin layer**, so only category minutes reach the core, never an app's name | **Propose** - `KindsAllowed`, beside `WatchingAllowed` |
| **Exercise from Health Connect** | The Cave (ADR-0106): a hard training day lightens the evening | `READ_EXERCISE`; Play's health-app declaration | **Not now.** ADR-0073 reads sleep only because sleep is how memory consolidates; training has no such link to a schedule. Reopen if The Cave ships and its readers ask |
| **Actions on a notification** | *Done*, *Later*, *Start review* on the nudge itself | Notification actions: no new permission | **Do** |
| **A Quick Settings tile and a widget for the next action** | *Start a focus block*; *what's next* on the home screen | A tile service; the widgets already drawn (`Glance.kt`) | **Do** |
| **Let an assistant ask Nogging** | *"What should I study?"*, *"Add a task"*, *"Explain the Kalman filter"* from Gemini | AppFunctions (Android 16+), in private preview with trusted testers as of mid-2026 | **Prepare**: the core's answers are already functions; expose them when Google opens it |
| An accessibility service, reading other apps' screens or notifications | Would see everything | Play forbids it for this use | **Refused** |
| Location, contacts, the microphone in the background, the photo library | - | - | **Refused**: Nogging never asks where anyone is, and the rest is somebody else's life |

## Decision

**Four powers are proposed, each behind its own consent op**, and three
small things are simply done:

1. **`CalendarAllowed`** - the calendar is read when the day is planned,
   busy and free times only, handed to the core as an argument
   (ADR-0073's pattern) and never stored: no titles, no attendees, no op
   but the consent itself. An exam date the reader confirms from it becomes
   the ordinary `GoalSet`.
2. **`FocusAllowed`** - Nogging may turn its own Study mode on at the start
   of a block the reader planned and off at its end. **It never turns on
   unplanned**, and the reader can switch it off from the notification it
   always shows.
3. **`KindsAllowed`** - screen time by category, as minutes, for `suggest`
   (ADR-0107 §5). App names stay inside the phone's Kotlin layer.
4. **Block this time** - a calendar insert the reader saves themselves.

Done without new consent: **actions on every nudge**, **a Quick Settings
tile** for a focus block, and **a widget for the next suggested action**.

Prepared, not built: **AppFunctions** for an assistant.

**What it changes for the second brain.** With the calendar, kinds of screen
time and Study mode as arguments, `suggest` (ADR-0107 §5) can propose an
action the reader can take in one tap: *block 5-6 pm for Bayes' theorem,
with Study mode*; and `interests` can propose what to learn from what the
reader saves and reads inside Nogging - **never from what they do anywhere
else**.

**The schema**: three consent ops, one widening step (14 → 15), each
withdrawable, each checked by the core before the surface reads anything -
`Companion::may_read_calendar`, `may_focus`, `may_watch_kinds` beside
`may_watch` - per the `new-op` skill, with invariants and the permission
asked at the moment of value, never at launch.

## Consequences

- **The day gets real.** Planned around real events, a block lands where the
  reader is actually free; today it lands where the routine says.
- **More consent to explain**, and each explanation is a sentence on You
  saying what is read, when, and what is kept (nothing but the yes).
- **Study mode is the most powerful thing here**: it silences the phone. It
  is the only power that acts without a tap in the moment, and it does so
  only inside a block the reader chose.
- **Play declarations**: notification policy access and the calendar need
  none beyond the store listing's data-safety answers; Health Connect's
  would, which is one more reason it waits.

## Revisit when

- A power is used by fewer than one reader in ten who granted it - then it
  comes out rather than being louder.
- AppFunctions opens to every app.
- The Cave ships and its readers ask for training data.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

# ADR-0200: Coming back asks the phone once, and a timer stops when unseen

- **Status:** Accepted - 8 Dec 2026. Steps 3 and 4 of
  `docs/plans/2026-12-08-frugal-first-ask-as-a-chat.md`; **built, not run
  on a phone**. Narrows ADR-0103 §4 and ADR-0181 on when the phone is asked;
  what may be asked, and with which grant, is unchanged.
- **Date:** 2026-12-08
- **Deciders:** the owner, who asked that the app *"only drain the power
  when it's needed no extra processing"* and chose speed first
  (`dec-frugal-first`, 8 Dec 2026); the builder, for the cadence.

## Context

Measured in the code on 8 Dec:

- **Coming back to the app asked the phone everything, twice.** The
  lifecycle handler started `sense()`, and `_lendAgain` - the connectors'
  refresh, on the same event - awaited a second `sense()` that started
  beside it. Each pass read Health Connect (nights, workouts, steps), Usage
  access (minutes, apps), up to 300 calendar rows and the Sleep API.
  Glancing at a message and coming back does this many times an hour.
- **The Sleep API was told on every pass.** Subscribed again while both
  grants stood, and unsubscribed - a call into Play services, and a file
  deleted - on every return for every reader who never turned it on.
- **Today's minute timer never stopped.** A `Timer.periodic(1 min)`, started
  when Today was first opened, rebuilt it behind the other tabs and in the
  background, and fired up to 59 seconds after the minute changed.
  `TickerMode`, which the shell uses to quiet hidden tabs, stops animations
  and never a `Timer`.
- Three other per-second timers (a running practice clock, a recording, the
  model download's progress) kept firing in the background too.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **Share one pass; ask each source as often as it can change in a way the reader notices** | Removes the double pass outright; a quick glance away costs one calendar query | A step count can be five minutes old on a quick return |
| Skip the whole pass for five minutes (the plan's first wording) | Simplest | A meeting the reader just added in their calendar app would not show when they come straight back - the moment they look for it |
| Watch the sources (a ContentObserver, the Health Connect changes API) | Asks only when something changed | More Kotlin, a listener held while the app is away, and Health Connect's change tokens are their own state to keep |
| Keep asking on every return | No change | The waste the owner asked to remove |

## Decision

1. **One pass at a time, shared** (`OnePass`, `core/sensing.dart`). Every
   caller while a pass runs gets that pass. A screen that asks for a fresh
   pass meanwhile (it just changed a grant) gets exactly one fresh pass
   after it, however many asked.
2. **On coming back, only what is due** (`Freshness`):
   - **The calendar, every time.** The reader's own edits must show when
     they come straight back.
   - **Usage access and Health Connect, when five minutes have passed.**
     Sleep changes once a day and the plan is drawn to the quarter hour.
   - **Everything is due** when the grants in the log changed since the last
     pass (`signals` and `may_watch`), or when the pass was asked for by a
     screen (`sense()`): the first open, day one, a switch in Settings.
   - **Screen time with its grant but no answer is asked again next time**:
     that is a Usage access switch still off in Android's settings, and
     coming back from there is when it arrives.
3. **The Sleep API is told only when what it should do changes**, and once
   a run, because a subscription does not survive a restart of the phone. A
   subscription that fails (no permission yet, no Play services) is tried
   again on the next pass.
4. **A beat, not a periodic timer** (`Beat`, `core/beat.dart`) for anything
   that follows the clock on screen:
   - it fires on the boundary itself (the minute, the second);
   - it stops while the app is hidden or paused (not while the shade is
     pulled down, when the app is still drawn);
   - for Today, it also stops while another tab is showing (`TickerMode`);
   - on coming back it fires once at once, then on the next boundary.

   Today's minute, the practice clock's second, the recording's second and
   the model download's poll all use it.

## Consequences

- A quick glance away and back costs one calendar query and no Health
  Connect or Usage access read, where it cost two of each.
- No timer of this app fires while it is in the background, except what
  Android itself holds (reminder alarms, the Sleep API's own updates).
- **A step count, screen time or a workout can be up to five minutes old**
  on a quick return. Nothing the app shows is finer than that.
- `sensing_test.dart` and `beat_test.dart` hold the rules on their own; the
  host's `sense()` itself still needs a phone to see, because every source
  it asks is a platform channel.

## Not done, said plainly

- **Not run on a phone.**
- **Today still rebuilds whole on each minute.** The plan's *only the time
  text* is not done: the now row's place and which rows are past move with
  the minute too, so a narrower rebuild needs the screen split first.
- `_tellTheListener` (messages while busy) still configures the listener on
  every pass; it is cheap, and the digest is meant to be current on return.

## Revisit when

- A reader says Saekhi missed something they had just done in another app
  (a workout, a calendar change): shorten that source's interval, or watch
  it.
- Play vitals or *Speed on this phone* show resume costing more than a
  frame or two: measure each source and move the slow one behind its own
  interval.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

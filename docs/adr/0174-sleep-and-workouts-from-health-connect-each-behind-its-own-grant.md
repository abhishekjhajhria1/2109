# ADR-0174: Sleep and workouts from Health Connect, each behind its own grant

- **Status:** Accepted - 12 Nov 2026. Built the same day; tested in the
  core, at the wire and in the app's Settings. **Not yet on a device**:
  nothing here has read a real watch's data.
- **Date:** 2026-11-12
- **Deciders:** the owner, with Claude. The owner asked: *"Well can it get
  data from fitness devices? Just like in other ai apps like in claude we
  have connectord for health apps ... do we have built them"*; told sleep
  and steps were read and workouts were not, they said *"Pls make them
  work"*. The connector decision (`dec-connectors`, 20 Oct) and the 2 Nov
  research (`con-fitness`: Health Connect is the route for Fitbit, Samsung
  and Garmin) already pointed here.
- **Builds on:** ADR-0073 (health data is an argument, never an op),
  ADR-0141 (each signal its own consent), ADR-0145 (the exercise week),
  ADR-0156 (sleeping hours from the nights).
- **Schema 31 to 32**, a widening: `Signal::Sleep` and `Signal::Workouts`.

## Context

Android has one shared health store, Health Connect. A watch's own app -
Samsung Health, Garmin Connect, Google Health (formerly Fitbit) - writes
sleep, steps and workouts into it, and any app the reader allows reads
them. So Saekhi needs no connector per watch brand: one reader of Health
Connect reaches all of them.

It read two things: sleep (ADR-0073) and steps (ADR-0141). Two gaps:

1. **Workouts were not read.** A gym session the watch recorded did not
   count toward the reader's exercise plan; they had to tap *Done* as well.
2. **Sleep had no consent op.** It was read under Android's permission
   alone - the gap `sig-sleep` recorded. AGENTS.md rule 4: a manifest
   permission means the API *can* be called; only the op means the reader
   agreed it *should* be.

## Decision

### 1. Two signals, each off until turned on

`SignalAllowed { signal: sleep | workouts, allowed }`, as steps and the
calendar are. The core ignores nights without the sleep grant
(`Session::slept`, used by the four places nights enter: the day's plan,
the sleeping hours, life around the studying, and what short nights cost),
and workouts without theirs, **whatever a surface sends**. The phone reads
neither from Health Connect without the grant, and asks Android only when
the switch is turned on (`READ_SLEEP`, and the new `READ_EXERCISE`).

Day one's *learn my schedule from the phone* writes the sleep grant before
it asks, as it already did for the calendar.

**A reader who granted sleep before this change has to turn the switch on
once.** Old logs carry no sleep grant, and reading on would be the very gap
this closes.

### 2. Workouts are arguments, as nights are

The phone hands in this week's exercise sessions - each its end, its length,
and its kind in the plan's words (`gym`, `run`, `sport`, `yoga`, `walk`,
or none) - with the day's other signals. Nothing reaches the log, an export
or a sync. Kotlin only translates Health Connect's exercise type into those
words; whether one counts is the core's answer.

### 3. A workout counts when it is the plan's kind and long enough

In the exercise week (ADR-0145) a day is done when the reader logged a
session **or** the watch recorded a workout that:

- is the plan's kind (`life::counts_for`): gym for gym, a run for a run,
  a run or a walk for a walking plan, and strength, yoga or a kind Health
  Connect has no word for for a home workout. **Watches record walks on
  their own; a walk to class never ticks a gym plan.**
- lasted at least half a session, and never under fifteen minutes
  (`WORKOUT_LEAST_MINUTES`).

A done day is no longer planned, so Today stops offering that session and
the rest of the week re-places as before. It is a day, not a count, so
tapping *Done* as well never counts twice.

### 4. Settings

Under the signals: **Sleep** (beside it, the finding about what short
nights cost, shown once sleep is on) and **Workouts from your watch**, each
saying what is read and that nothing is kept.

## Options considered

| Option | Why not |
|---|---|
| Write `ExerciseLogged` for each watch workout | Health data would enter the permanent log (ADR-0073), and a backdated op would carry the time of the tap, not the workout |
| Offer each workout as a go-ahead to log | A tap for something the reader already did and the watch already saw; the plan counts it, and the log stays theirs |
| Count any workout | Auto-detected walks would tick every plan |
| A connector per brand (Fitbit, Garmin, Samsung APIs) | Health Connect already carries them; Google's Health API scopes are restricted (a yearly audit) and the Fit APIs end with 2026 |
| Keep sleep under Android's permission alone | Rule 4 |
| Read heart rate too | Nothing in the core would use it yet; reading what nothing uses is reading for its own sake |

## Not done, said plainly

- **Not on a device.** The Kotlin compiles in the release build; no real
  watch's data has been read.
- **Which watches reach Health Connect** (`con-fitness`): Garmin and Samsung
  write workouts, sleep and steps; Google Health shares when its *Partner
  apps* switch is on. **Noise and boAt** - many Indian students' watches -
  have no source saying they write to Health Connect; third parties say
  Google Fit, whose APIs end with 2026. To test on a phone before promising.
- The monthly letter and the Sunday week count only logged sessions.
- Heart rate is not read. Strava (its own API) is not built.
- The Play Console's Health Connect declaration must now name exercise and
  sleep's own switch (`docs/store/`).

## Revisit when

- A tester's watch records sessions that should count and do not (a kind
  missing from the map), or walks that should not and do.

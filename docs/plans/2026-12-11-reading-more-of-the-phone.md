# Read more of the phone after one yes, change the day itself, and more for office workers (11 Dec 2026)

A plan only. The owner said on 11 Dec 2026 *"We will start later just plan
now"*. Nothing here is built.

## What the owner said

- *"Well we can change consent anyday so don't worry about that we are in
  developing phase we better serve the best"* (`dec-consent-not-walls`).
- Asked which of four to build, the owner chose all four and added a fifth:
  *"Every notification (Recommended),New screenshots read,Places,Change the
  day itself,Do something for corporate guys"*.
- Asked when: *"We will start later just plan now"*.

## What stays the same in all five

These keep the work honest without slowing it down:

1. **The reader's yes is one tap, and it is an op.**
   - Android makes the reader switch on notification access, the screenshots
     folder and location in its own settings anyway, so the tap happens
     regardless.
   - Play's user data policy and India's DPDP Act ask for a recorded yes at
     launch, so it is built once, now.
   - Each power gets a new `Signal` variant (`crates/core/src/op.rs`), which is
     a schema step with an ADR.
2. **A message never makes Saekhi send anything to anyone.** A message is
   anyone's words. Text "send me your notes" and nothing happens. Catching a
   date into the reader's own day is fine (ADR-0182 §7 narrows to this).
3. **On the phone, not a cloud model.**
   - A student gets hundreds of notifications a day, which would use up
     Horizon's 1,000-a-day cap in minutes.
   - The core's rules do the catching (rule 3: the core owns logic). The
     phone's small model may word a line, never decide.
4. **The log stays append-only.** What is read is kept on the phone for a
   week, outside the log, to show the reader where something came from. Only
   what becomes part of the day is an op.
5. **A new surface is drawn for the owner's yes before it is built** (the
   owner's rule). Each section names its drawing.

## The order, and why

| # | What | Why here | Size |
|---|---|---|---|
| 1 | **Every notification** | Half of what Saekhi is for: catching what comes from every app. Feeds 2, 3 and 5 | L |
| 2 | **Change the day itself** | Turns what 1 catches into a day that keeps up | M |
| 3 | **New screenshots read** | Reuses 1's rules; adds only the reading of the picture | M |
| 4 | **For office workers** | Most of it comes free with 1; the rest is drawn first | M |
| 5 | **Places** | Play's background-location review is the heaviest; Leave by joins it | M |

Each schema step goes one at a time. Schema 43 is the + Ask chat's (the 8 Dec
plan, Phase 2), so these take 44 onwards.

## 1. Every notification (plan step M30, ADR-0134)

**What the reader sees:** *"CS group: Lab moved to Thursday 2 pm - move
it?"*, *"College mail: fee due 20 Dec - add?"*, *"Physics cancelled today
(Riya, class group) - your 9 am is cleared. Undo"*.

**How it works:**

- **Android:**
  - `MessageWatch.kt` already holds notification access (ADR-0182). It widens
    from messaging apps in busy stretches to every app the reader leaves on.
  - Most apps are on by default; banking and OTP apps are off.
  - Android 15 already hides login codes from the listener.
- **Core:** a new module, `catch.rs`, takes the app, title, text and time as
  arguments and returns what it found:
  - a **date** ("15 Dec", "tomorrow", "by Friday", "EOD");
  - a **change** ("cancelled", "postponed", "moved to", "rescheduled",
    "holiday");
  - an **ask** ("can you send", "please submit", "by 5").
  - Each find is matched against the reader's courses, tasks and calendar.
  - The core's existing pieces are reused: `dates::find`, the course names,
    and the Hinglish reading `hours.rs` already does.
- **What is written:**
  - A change to something already on the day (a matched class cancelled or
    moved) is applied, with Undo (this is section 2's yes).
  - A new date or ask is offered: one tap makes the task, with
    `TaskSource::Caught { app }`.
  - The raw text stays on the phone for 7 days, then goes.
- **Supersedes:**
  - ADR-0182's busy-stretch limit, and its one day (now seven);
  - ADR-0109's row 2 ("matched and dropped").
  - AGENTS.md rule 4's paragraph is rewritten in the same change, as it
    demands.

**New op:** `Signal::Notifications`, plus a per-app list in the same
`SignalAllowed` write (or its own op; the ADR decides).

**Drawing first:** where a caught item shows (*Needs you*, and the + Ask
chat's message from Saekhi), and the per-app list in *What Saekhi knows*
(`q-duet-three-look`'s second screen).

**Tests:**

- Fifty real-shaped notifications (English, Hinglish, a college ERP, Gmail,
  WhatsApp, Slack, Teams) with the expected finds.
- What must not be caught: OTPs, promotions ("50% off till Sunday"),
  forwards.
- A notification that says "send me your notes" sends nothing.

**Risk:** a wrong catch moves a real class. So a change applies alone only
when it names a course the reader has, from a group or person the reader has
let change their day. Every other change is offered.

## 2. Change the day itself (answers `q-auto-vs-ask`)

**What the reader sees, in the brief or as one line:**

- *"I moved Physics revision to 7 pm - the lab ran over. Undo"*
- *"You slept 5 hours: today's study is two short blocks, not one long one.
  Undo"*

Dropping or cutting a task still asks.

**Triggers:**

- a block missed;
- a class cancelled or moved (from 1);
- a new calendar event over a study block;
- a short night (`Signal::Sleep`);
- a task finished early.

**How it works:**

- The day is already derived from ops (`day.rs`), so a reorder inside today
  is derived state and needs no op.
- A move that must hold (study moved to another hour, or to tomorrow) is
  written as the reader's own move would be: the same op a *Later* tap writes
  today, with a source saying Saekhi made it. Undo is the ordinary correction
  op.
- The ADR decides whether that needs a new field.

**The owner's own limit** (2 Nov 2026, in `q-auto-vs-ask`): "we may also not
over do things trying to be perfect". So:

- at most three moves a day said aloud;
- never past the reader's quiet hours;
- never into the weekly light day (`q-wellbeing-floor`).

**Drawing first:** the "I moved it" line, and where Undo sits.

**Tests:** each trigger moves exactly what it should and nothing else. Undo
restores the day byte for byte. The fourth move of a day is not said aloud.

## 3. New screenshots read (supersedes "nothing read before Keep", ADR-0126 and ADR-0109 row 6)

**What the reader sees:** they screenshot a notice in the class group, and a
minute later get *"Exam 15 Dec, Physics - add?"*.

**How it works:**

- The reader already links their Screenshots folder through Android's own
  picker (ADR-0126). That needs no media permission, which Play's photo
  policy would question.
- **New:** a platform `JobScheduler` job notices new files in that folder
  while the app is closed. It is a platform API, not WorkManager, so it adds
  no dependency.
  - It tries a content-change trigger first, with a 15-minute periodic check
    as the fallback.
  - Which one works on a real phone is checked before building.
- ML Kit text recognition (already in `build.gradle.kts`) reads the text on
  the phone. The text goes through section 1's `catch.rs`.
- The picture is never copied. If the reader taps Keep, it is kept as today
  (`dec-keep-originals`).

**New op:** `Signal::Screenshots`, or a widening of `CatchingAllowed {
folder }` (the ADR decides).

**Drawing first:** none new. The offer is section 1's.

**Tests:** ten real notice screenshots (a date sheet, a timetable change, a
fee notice) with the expected finds, and a meme that finds nothing.

## 4. For office workers ("Do something for corporate guys")

Built on 8 Dec (`dec-goldmine`):

- work hours told to Ask;
- what came of a call;
- focus time;
- waiting on;
- who to get back to.

What this adds:

1. **Work apps' notifications, from section 1, at no extra cost.** Slack,
   Teams, Outlook and Gmail notifications:
   - *"Rohan: can you send the deck by 5?"* becomes *"Deck to Rohan by 5 pm -
     add?"*;
   - *People to get back to* fills itself instead of only from shares and
     busy stretches. This finishes `q-work-day-catch` item 3 without the
     narrow limit.
   - On a personal phone only. A work profile and Microsoft Graph stay out
     (`feat-how-the-rest`).
2. **The day's end** (goldmine item 2): when work hours end, *"Work's done. 2
   left: tomorrow?"*, then Saekhi's own work reminders wait for the morning.
   A drawing first.
3. **When a meeting ends** (goldmine item 3): one notification, *"What did you
   agree?"*, answered in a line and kept by `feat-ask-after-call`. Since
   section 1, it also catches the follow-up mail or chat that comes after. A
   drawing first.
4. **1:1 notes per person** (goldmine item 5): things to raise with each
   report, brought up before their weekly 1:1 on the calendar. A schema step,
   an ADR and a drawing.
5. **Leave by** joins section 5.

## 5. Places (ADR-0109 row 3, widened)

**What the reader sees:**

- At college: *"Physics at 9 in 204; you have 1 miss to spare"*.
- At the market: *"You said: notebook, charger"* (`dec-place-reminders`).
- Before the first in-person thing: *"Leave by 8:40"*, from a travel time told
  once ("college is 40 minutes away"), goldmine item 7.

**How it works:**

- The reader names a place by standing in it and tapping, or by picking it on
  their phone's map share.
- Geofences come from Play services' location library, which the app already
  ships for the Sleep API (`play-services-location` in
  `build.gradle.kts`), so there is no new dependency.
- Coordinates stay in the phone's storage; the log keeps only the place's
  name (ADR-0109).

**Staged:**

- **(a)** While the app is in use, needing only foreground location. This goes
  in every build.
- **(b)** Background geofences, needing `ACCESS_BACKGROUND_LOCATION` and
  Play's declaration with a video.
- If Play refuses (b), the store build strips it, as ADR-0109 already says,
  and (a) remains.

**New op:** `Signal::Places`, plus a place set with its name and travel time
(an ADR, a schema step).

**Drawing first:** naming a place, and the arrival card.

## Not in this plan, and why

Waiting on `q-features-next`, asked the same day:

- repeating tasks;
- a mistakes log;
- a clash caught.

They need no new reading, so they can go between any two sections above.

Still refused, by the store rather than by consent:

- **Reading other apps' screens to act** (Accessibility). Since January 2026,
  Play bars apps that "autonomously initiate, plan and execute actions"
  (`docs/memory/research/voice-and-acting.md` §3.7).
- **Reading SMS directly** (`READ_SMS`, the default SMS app only). The SMS's
  notification is caught by section 1 instead.
- **Gmail's own API** (Google's yearly security audit, `q-gmail-route`).
  Gmail's notifications are caught by section 1.

## What to check on a real phone before building

- Notification access on a sideloaded build still needs *Allow restricted
  settings*.
- Which manufacturers kill a notification listener (Xiaomi, Oppo, vivo).
- Whether a `JobScheduler` content trigger fires for a folder linked through
  the picker, or only the 15-minute check does.
- Geofence battery use over a day.

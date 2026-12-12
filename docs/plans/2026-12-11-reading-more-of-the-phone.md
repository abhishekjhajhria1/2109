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
- Later the same day: *"Leave website as of now just focus on app and core
  features we can develop"* (`dec-app-focus`).
- Asked which core features to build first, the owner chose four, still as a
  plan: *"Notification catch, core (Recommended),Repeating tasks,Clash
  caught,Easy days for reviews,Just plan now we will build it later let's
  just decide features we can add atp"* (`dec-core-four`). The first is
  section 1's core; the other three are section 6.
- Then twelve more (section 7). Later, *"What else can be added make an list
  so we assist students all in"* brought ten more (section 8).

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

**First, what needs no drawing**, in the order the owner picked:

1. section 1's core rules;
2. repeating tasks;
3. a clash caught;
4. easy days for reviews.

These can be built while the drawings for the rest wait for a yes.

| # | What | Why here | Size |
|---|---|---|---|
| 1 | **Every notification** (the core's rules first, the phone side after its drawing) | Half of what Saekhi is for: catching what comes from every app. Feeds 2, 3 and 5 | L |
| 6 | **Repeating tasks, a clash caught, easy days for reviews** | Core only and no new screen, so they never wait on a drawing | S-M each |
| 2 | **Change the day itself** | Turns what 1 catches into a day that keeps up | M |
| 3 | **New screenshots read** | Reuses 1's rules; adds only the reading of the picture | M |
| 4 | **For office workers** | Most of it comes free with 1; the rest is drawn first | M |
| 5 | **Places** | Play's background-location review is the heaviest; Leave by joins it | M |

Each schema step goes one at a time. Schema 43 went to repeating tasks on 12
Dec (ADR-0211), because the owner asked for the core first and the + Ask chat
still waits on its drawing; 44 went the same day to the offset a day off is
said in, for easy days (ADR-0214). The chat's history takes the next free
step, and these take the ones after it.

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

## 6. Three small core features (`dec-core-four`)

None needs a new screen or a model.

### Repeating tasks

**What the reader says to Ask:** *"Pay rent on the 1st every month"*,
*"Recharge every 28 days"*, *"Gym fees every 3 months"*, *"har mahine 5 ko
mess fee"*.

**How it works:**

- `TaskSet` (`crates/core/src/op.rs`) has no repeat today. It gains `repeat:
  Option<Repeat>`. This is a widening (absent means none), so it is a schema
  step and an ADR.
- The repeat kinds:
  - daily;
  - weekly, on named days;
  - monthly, on day N (the 31st falls on the month's last day);
  - every N days, counted from the due date or from when it was done.
  - Todoist's "every!" is the second kind: a 28-day recharge counts from
    the day it was done.
- **A repeat can end**, after a count or on a date, from the first version.
  The medicine course (section 8) needs it: *"three times a day for five
  days"*. Adding it later would be a second schema step.
- **The next due date is derived, not written.** It comes from the rule and
  the last `TaskDone`, so a rebuild gives the same answer (I-2). Marking it
  done once never ends the series; `TaskDropped` does.
- Ask reads the words, Hinglish included. The task's row says *every month*
  in its existing line.

**Tests:**

- The 31st in February.
- "Every 28 days" from a late payment.
- A rebuild gives identical next dates.
- Done on two devices at once is one occurrence, not two.

### A clash caught

**What the reader sees, in *Needs you*:** *"Team call at 9 is over Physics -
you have 1 miss to spare"*, or *"...you'd drop under 75%"*.

**How it works:**

- A core query over the busy windows `Signal::Calendar` already gives (start
  and end, no titles) and the timetable's classes, labs and exams for the
  week ahead.
- An overlap becomes one *Needs you* line, worded with `life::standing`, the
  same numbers as the line before a class (ADR-0210).
- A class already marked Missed, or a holiday, says nothing.
- No schema change. The line lives in an existing place.

**Tests:**

- An overlap of five minutes.
- An event that ends as the class starts says nothing.
- An exam clash names the exam.
- No calendar grant means nothing is said.

### Easy days for reviews

**What changes:** reviews that fall on a day the reader keeps free (a
`DayOff` rule, or the weekly light day of `q-wellbeing-floor`) move to the
nearest allowed day. Reviews also spread over a small range so they do not
pile onto one day, as Anki 24.11 does.

**How it works:**

- The FSRS formulas in `fsrs.rs` stay untouched, so the pinned reference
  vectors (I-11) still pass. The shift is a step after them in the
  scheduler.
- The range is about 5% of the interval: none under 3 days, at most 2 days
  for intervals under a month.
- The day inside the range is chosen by the fewest reviews already due,
  seeded by the card's id so replay gives the same day (the rust-core
  skill's purity rules).
- Read `docs/known-traps.md` on FSRS before touching it, and the
  `learner-model` skill.

**Tests:**

- The reference vectors are unchanged.
- No review lands on a day off.
- Two rebuilds give the same dates.
- A one-day interval is never moved.

## 7. Twelve more, chosen the same day (`dec-twelve-more`)

Asked in three groups (study, the day, focus and the phone), the owner chose
every one, still as a plan:

- *"Mistakes log (Recommended),Picture cards,Hints before answers,Study
  together now"*
- *"Steps inside a task (Recommended),Breathing room,Send my free
  times,Answers on a schedule"*
- *"Countdown in status bar (Recommended),Pause before an app,Brief read
  aloud,Snap a problem"*

Grouped by what each waits on, in build order inside each group.

### A. Core or Android only, no new screen

These can follow section 6 directly.

| Feature | What it is | How | Size |
|---|---|---|---|
| **Breathing room** | 10-15 minutes kept free after back-to-back classes or meetings, before study is placed | A rule in the day planner (`day.rs`), beside the study rules; the length is told to Ask | S |
| **Send my free times** | *"Send my free times this week"* gives the week's free stretches as text, shared from the share sheet | A core query over the timetable, work hours and calendar busy windows; Ask hands the text to Android's share sheet. No booking server | S |
| **Countdown in the status bar** | Study mode and the practice clock show a live countdown chip at the top of the phone | Android 16's promoted ongoing notifications. Only something the reader started qualifies, and these two do. `Focus.kt` and `PracticeTimer.kt` already hold the notification | S |
| **Answers on a schedule** | *"Every Friday 6 pm, tell me what's due next week"* arrives on its own | A repeating Ask question kept as an op (schema step, ADR), answered by the core when its alarm rings, through the nudge path. Built with Duet item 4 (what you hear), whose screen is drawn | M |

### B. Needs a drawing first (the owner's rule)

| Feature | What it is | How | Size |
|---|---|---|---|
| **Mistakes log** | A wrong mock question (shared, snapped or typed) gets a reason: concept, careless or time. Its concept is marked blocked and comes back in review | A new op (schema step, ADR) that touches the concept's state through the learner model (`learner-model` skill). Never a score trend. **Drawing:** the reason picker | M |
| **Snap a problem** | A photo of a problem goes to Google Lens for the steps, and the problem is kept in the mistakes log | Android's share or intent to Lens; the photo is kept by hash (`dec-keep-originals`). Lens does the solving, so Saekhi needs no model. Built after the mistakes log | S |
| **Steps inside a task** | *"Lab record"* split into 3-5 steps; Today shows the next one | Steps on `TaskSet` and a step-done op (schema step, ADR). Typed by the reader; a model drafting steps comes with Horizon. **Drawing:** the steps under a task | M |
| **Pause before an app** | In Study mode, opening a named app first shows *"You planned Physics till 9. Open anyway?"* and always lets the reader through | Builds on stop the scroll (`ScrollWatch.kt`, ADR-0157, usage access). It checks only during Study mode, which the reader started, so it watches the app in front every second or two. Saekhi's pause screen needs Android's *Display over other apps*. **Drawing:** the pause screen | M |
| **Picture cards** | Boxes drawn over a diagram (anatomy, a circuit, a DI chart); each box becomes a card | A card kind with an image hash and box rectangles (schema step, ADR); review hides one box at a time. **Drawing:** the box editor and the review face | M-L |
| **Study together now** | Hostel friends start the same block; each sees *"Riya: studying till 9"* | On the hinge (ADR-0190, same Wi-Fi, no server); a block start and end shared with paired peers. Never a ranking (taste rule). **Drawing:** the together row | M |

### C. Needs something switched on

| Feature | Waits on | Size |
|---|---|---|
| **Brief read aloud** | The owner's yes, now given. On 22 Nov text-to-speech was still parked (`dec-speech-later`); this reopens it. Android's own text-to-speech, no download, reads the morning brief and the line before a class | S |
| **Hints before answers** | Horizon deployed (the Cloudflare token, `q-hosts-live`) and Horizon's exam (`q-horizon-exam`). The core decides when to hint; the model only words it (`dec-core-decides-ai-words`) | M |

## 8. Ten more for students, chosen the same day (`dec-student-ten`)

The owner asked: *"What else can be added make an list so we assist students
all in"*. From a list of twenty
(`docs/memory/research/2026-12-11-student-life-all-in.md`), the owner chose
ten:

- *"Placement notices,Alarm from first class,Cards from your notes"*
- *"Medicine course,Exam-day kit,Where I kept it,Mess menu"*
- *"Applications tracker (Recommended),Split with friends,A hard week
  noticed"*

**Not chosen:**
- spends caught from payments (Claude's first pick);
- Saekhi in Hindi;
- the eight that were in the list but not in the questions.

They stay in the research note.

### A. Core or Android only, no new screen

| Feature | What it is | How | Size |
|---|---|---|---|
| **Placement notices, with eligibility** | A placement-cell notice gives the last date to register, and *"you're eligible: 7.4 against a 7.0 cutoff"* | **After section 1's catch.** A core rule reads the cutoff (*"CGPA 7.0 and above"*) and compares it with the grades Saekhi keeps (ADR-0145). It is offered as a task with a date | S |
| **Medicine course** | *"Antibiotic three times a day for five days"*, said to Ask, sets reminders that stop on their own | A repeating task with an end. Section 6 gives `Repeat` an end from the start, so there is no second schema step | S |
| **Tomorrow's alarm from the first class** | The evening before: *"Physics at 9, 20 minutes' walk: alarm at 7:50?"*, set in the phone's Clock with one tap | Android's `AlarmClock.ACTION_SET_ALARM`, under the normal `SET_ALARM` permission. The core picks the time from tomorrow's first class, the walk told to Ask once, and the sleep goal (`SleepSet`). The phone's Clock owns the alarm | S |
| **Cards from your notes** | A note's lines written *"term - meaning"*, *"term: meaning"* or *"question? answer"* are offered as cards under the note, one tap each or all | A core rule, offered the way tasks are offered from a note's lines (ADR-0116). `CardCreated` already has a block source, so there is no schema step | S |
| **Where I kept it** | *"Kept my passport in the blue bag"*, then *"where's my passport?"* answers with the latest place and its day | A core rule reads *kept / rakha … in / mein* into a note Ask can answer from. No new op | S |
| **Exam-day kit** | The evening before a paper (`CourseExamSet`): admit card, ID, pens and calculator to tick, the alarm above, and *Leave by* for the centre | A checklist note the reader edits once and is reused for every paper. *Leave by* comes with section 5, Places | S |

### B. Needs a drawing first

| Feature | What it is | How | Size |
|---|---|---|---|
| **Applications tracker** | Every internship and job: the stage (applied, test, interview, offer), the next date, and what to prepare from the role's roadmap | A new op for an application and its stage (schema step, ADR). Test and interview dates come from section 1's catch. On 28 Oct a deadline tracker for placements was not chosen (`dec-placements`); this pick replaces that answer. **Drawing:** the list and a row | M |
| **Split with friends** | A dinner split four ways: who owes what, and who pays whom in the fewest transfers | **This is the group splits already decided on 5 Dec** (`feat-splits`, `dec-splits-priority`, plan Part 6b), not a new feature. The owner's pick on 11 Dec confirms it. Settled by the receiver's live UPI QR with the amount, because NPCI's circular of 18 Sep 2026 bans person-to-person intent payments, so no `upi://pay` link. Only the receiver confirms *Got it*. Built on the group's own ledger, as planned. *(Corrected 12 Dec: the first version of this row proposed a new feature with a `upi://pay` link.)* | M |
| **A hard week noticed** | Short sleep three nights running in a crunch week: a light day is offered (`LightDaySet`) and the reason said once | A core rule over sleep, crunch weeks (M52) and `MoodNoted`, on top of the wellbeing floor that is already built (M53: the light day and the stop sign). It never names a condition. It is never shown to a guardian or a friend. **No helpline row, ever**: the owner refused Tele-MANAS on 2 Nov and 8 Dec (`q-wellbeing-floor`). *(Corrected 12 Dec: the first version added it again.)* **Drawing:** the words | S-M |
| **Mess menu** | The week's menu is photographed once; today's meals show on Today, and a skipped meal goes to the food log | Read on the phone (ML Kit). The reader confirms the grid once, and it is kept as a note the core reads. A skipped meal is `MealLogged`. **Drawing:** the confirm sheet and the meal row | S-M |

## The whole order, on one line

The core's catch rules → repeating tasks → clash → easy days → breathing
room → free times → countdown → answers on a schedule → then whatever
drawings have been approved:

- sections 1-5;
- mistakes log and snap a problem;
- steps;
- the pause;
- picture cards;
- study together.

Section 8's no-screen six slot in with their foundations:

- the medicine course ships with repeating tasks;
- placement notices come after the catch;
- the alarm, cards from notes, where I kept it and the exam-day kit fit
  anywhere after section 6.

Section 8's drawings follow section 7's, in this order:

1. the applications tracker;
2. a hard week noticed;
3. split with friends;
4. the mess menu.

Read aloud whenever it fits. Hints once Horizon is live.

## Not in this plan, and why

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

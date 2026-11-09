# ADR-0157: Ready for your go-ahead, jobs, replies and stop the scroll

- **Status:** Accepted - 9 Nov 2026. Built the same day, not yet on a
  device: `OfferDeclined` and `ScrollWatchSet` (schema 28); the go-ahead
  list (`crates/core/src/ready.rs`, `app/lib/screens/ready.dart`); each
  block of the day saying where it came from (`Plan::source`); jobs typed in
  Ask (`crates/core/src/jobs.rs`, `JobCard` in `app/lib/screens/chat.dart`);
  replies to a message shared in (`crates/core/src/replies.rs`, the shared
  sheet in `app/lib/sheets/caught.dart`); stop the scroll (`ScrollWatch.kt`,
  the *Stop the scroll* row in Settings). Builds on ADR-0156; supersedes
  nothing.
- **Date:** 2026-11-09
- **Deciders:** the owner, with Claude. Their words, 9 Nov 2026, after the
  comparison with Raven: *"Except build your own apps let's do other things
  and add features and apps and let's build all other things we may rival
  raven later so build accordingly I think you're not putting efforts and
  forgetting things"*.
- **Builds on:** ADR-0015 (consent is an op), ADR-0103 (the day's plan,
  screen time), ADR-0116 (intentions read from words), ADR-0145 (classes,
  what is in the way), ADR-0146 (the calendar's busy times), ADR-0151
  (handing to the phone's own apps), ADR-0153 (skills), ADR-0156 (sleeping
  hours)

## Context

Raven (YC Fall 2026; one founder, a $199 pre-order, $99-199 a month planned,
no ship date) shows on its site an agent phone that: takes a job - "Give it
the job." - and breaks it into steps across apps with a progress receipt;
holds what it prepared under **"Ready for your go-ahead"**, each with *Go
ahead*, drafts with *Send / Dismiss*; keeps "Plans, promises and commitments
in one daily schedule", each line saying where it came from (*Promised in
Slack*, *Follow-up from Gmail*); offers replies "right where you type";
turns conversations into action items; and stops the scroll - "That's 20
minutes on social media. Let's take a break." It also lets a person build
small apps, and names its agents (Liam, Kai). It publishes no documentation;
this is from ravenphone.com, RuntimeWire (4 Nov 2026), the May 2026
hackathon page and the founder's posts.

Saekhi already had most of the parts and none of the shape: actions found in
screenshots, clipboard offers, *Add* in Ask, re-plans and *What's in the
way?* were each in their own corner, and Today's blocks said what they were
but not who put them there. The owner asked for all of Raven except building
apps, built so Saekhi can rival it later.

## Options considered

| Option | For | Against |
|---|---|---|
| Copy Raven whole: agents acting inside Gmail, Slack, Drive | The full product | Needs deep account access (Gmail's yearly security audit is the owner's open decision), a hosted model on every task, and breaks "private, on your phone" |
| Only the go-ahead list | Smallest | Leaves the owner's other asks undone - the complaint was exactly that things were left |
| **Raven's shape on this phone**: one go-ahead list, a sourced schedule, jobs done as far as the phone can, replies to what is shared in, a scroll watch, helpers by role | All of it free and on the device; each piece writes only through ops the core already has; Gmail or a model can be added under the same shapes later | A job stops at the hand-off - the reader presses Send in their own app |

## Decision

1. **Ready for your go-ahead** (`ready.rs`). One list, the most pressing
   first and five at most, of everything prepared and waiting on one tap:
   a line in a note that says the reader means to do something (*Add to my
   list*), a class that ended within twelve hours and is not marked (*I was
   there* / *Missed it*), a task put off three times (*Tell Saekhi* opens
   the question; nothing is written), a skill that cannot catch its week
   without today (*Add to today*), and sleeping hours read from the nights
   (*Keep these hours*). A reading, not state: worked out again from the
   log, the notes and the clock on every reread. *Go ahead* writes the one
   op the offer stands for (`brain_ready_op`); *Not now* writes
   `OfferDeclined { offer }` and that key is never offered again. A task an
   offer made can be undone (*Undo* drops it); a class marked or hours kept
   are corrected the ordinary way, in the week and in Settings. Today does
   not draw a task or a course twice: what the list holds, the week leaves
   out.
2. **Helpers by role, never names.** Each offer is signed: the **Planner**
   (the day: classes, events, plans), the **Keeper** (what was written and
   recorded), the **Coach** (habits and hours), the **Writer** (a job's
   draft). The owner ruled out naming the assistant anything but Saekhi;
   roles say who prepared what without inventing people.
3. **The day says where each block came from** (`Plan::source`): *Your
   timetable*, *Your gym plan*, *Your calendar*, *Cards due*, *Your path*,
   *At the time you set*, *From a note*, *Your list* - in the core's words,
   on Today's rows beside the time and the length.
4. **A job, typed in Ask** (`jobs.rs`), is done as far as the phone can:
   *email/write to X that ...* and *message/text/tell X ...* come back as a
   draft framed by what it is for (an absence, an extension, a meeting,
   thanks, a follow-up); *schedule/book/arrange ... at ...* as an event of
   an hour; *plan my day/week/exams* as the plan with what it holds. Each
   lists **what Saekhi did**, after the fact. **Nothing leaves the phone
   from Saekhi**: *Open in email* opens the reader's mail app with the
   subject and words filled in, *Send* hands a message to the share sheet,
   *Add to calendar* opens the calendar's own new event (ADR-0111's insert
   intent), *Copy* copies. A job writes no op.
5. **Replies to a message shared in** (`replies.rs`). A message shared from
   any app offers two or three replies by kind (meeting, request, question,
   thanks, note); a tap copies it and opens the share sheet to send it back.
   A request also offers *Add to my list* with the line it asks for (*Send
   the lab report*, out of *Can you send me the lab report by Friday?*) and
   when by; a meeting at a time offers *Add to calendar*. The message is
   read to offer these and kept only on *Keep it*, as before (ADR-0080).
   What is copied is not a message: the clipboard's offer has no replies.
6. **Stop the scroll** (`ScrollWatch.kt`). Off until the reader picks how
   long - 15, 20 or 30 minutes - and which apps; that choice is
   `ScrollWatchSet { minutes, apps }` (rule 4), and 0 minutes is off. The
   core answers it with the reader's quiet hours (`brain_scroll_watch`),
   and the app hands that to the phone on every reread, so off anywhere is
   off on the phone. An inexact quarter-hour alarm reads the last three
   hours of the usage-event stream for which app is in front and since
   when; one notification - *25 minutes on Instagram* - once a stretch,
   never in the quiet hours. Only the start of the stretch already spoken
   about is kept. It needs Usage access, the same switch as screen time.
   Turning it on with no apps picked starts with Instagram and YouTube
   chosen, shown at once to change.
7. **Not built: making apps**, by the owner's word, and agents inside
   Gmail, Slack or Drive, which wait on the Gmail decision and on a model.
   The shapes here - a job with steps, an offer with a go-ahead - are where
   those would arrive.

## Consequences

- Schema 28: `OfferDeclined` and `ScrollWatchSet` widen the log; the step
  from 27 is `Change::Widens` (`migrate.rs`). An older build skips both.
- `brain_ready_with`, `brain_ready_op`, `brain_job_with`, `brain_replies`
  and `brain_scroll_watch` are new exports in both `libbrain.so`.
- A list answer that is not a list now reads as no rows in Dart rather than
  throwing (`_rows`); the go-ahead list's test found it.
- The notification texts for stop the scroll are Android string resources,
  as the nudges' buttons are - not the core's words.
- A meeting added to the calendar from a reply is titled *Meeting*; the
  calendar's editor is where it is renamed.
- Battery: one inexact alarm every fifteen minutes while it is on, batched
  by Android with others. Not measured on a device.

## Verification

Rust 1,280 tests, clippy and fmt clean. Flutter: analyze clean, every test
passes (`test/ready_test.dart` adds ten); the camera redrew 16 goldens (Today
with two offers, Ask's new try), with the same four drives failing as before
this change (destinations, path horizon, dusk, following). Not yet run on a
device.

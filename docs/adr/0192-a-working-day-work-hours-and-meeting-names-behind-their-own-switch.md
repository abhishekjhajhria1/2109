# ADR-0192: A working day - work hours, and meeting names behind their own switch

- **Status:** Accepted - 6 Dec 2026. The core is being built first. The
  screens wait for the owner's yes on the drawing
  (https://claude.ai/artifact/VrPPNoJZQFkK1VsC2iF4q8,
  `docs/prototypes/work-day.html`, `q-work-day-look`). **Nothing in it has
  run on a phone.**
- **Date:** 2026-12-06
- **Deciders:** the owner. On 6 Dec, while living with the redo slice
  (ADR-0191), the owner chose what to build next: *"Meetings on Today
  (Recommended)"* (`dec-next-work-day`). Asked whether a meeting's name may
  show, they answered *"Own switch, off (Recommended)"*
  (`q-meeting-titles`). Their earlier answer to what a working day should
  catch first was *"Everything...that an ai Buttler must do anyhow"*
  (`q-work-day-catch`). Built by Claude.
- **Supersedes in part:**
  [ADR-0146](0146-the-week-built-around-the-timetable-and-the-calendar.md)
  decision 2: *"no title ... is ever read into the process"*, and its *"the
  calendar's titles (never, by this ADR)"*. **Now** a title may be read, but
  only with a second switch of its own. Everything else in decision 2 stands:
  busy times are an argument and never an op, and the calendar is read only
  with `SignalAllowed { calendar }`.
- **Builds on:** `docs/plans/2026-12-05-the-redo-and-sharing.md` Part 6c,
  item 1, which is also [ADR-0185](0185-what-fills-your-days.md)'s step 3;
  [ADR-0182](0182-messages-while-you-are-busy.md),
  which names the busy stretches messages may be read in; AGENTS.md rule 4.

## Context

A working person's day has two things Saekhi does not know: when they are at
work, and what their meetings are. Today a calendar event is a row that says
*Busy*, and events that touch are merged into one. Nothing records work hours,
so study and the gym can be placed at 11 in the morning on a Tuesday.

Four constraints were real:

- **Rule 4 and ADR-0182.** Messages may be read only during the busy stretches
  the core names. If work hours became one of those stretches, Saekhi would
  read notifications for nine hours a day without anyone deciding it. That
  needs its own ADR said out loud, and it is not this one.
- **Promises already made.** The privacy policy, saekhi.com, the Settings note,
  the manifest comment and `Appointments.kt` all say a calendar event's name is
  never read. The connector's copy of the day promises *"never a calendar
  event's name"*.
- **Titles are written by other people.** Anyone can send an invite, so a
  title is text an outsider chose.
- **Night shifts and split shifts are common** among the young professionals
  Saekhi is for (`dec-beyond-students`), in India above all.

Things that turned out not to matter: the week ahead needs no new placement,
because each day already goes through the same planner. And `moved()` already
keys every calendar block as `busy`.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Work hours as a block of kind Work | Shows on Today like a class | Becomes a busy window for messages (a rule-4 widening). The `covered` check would drop every meeting inside it. The now row would show *Work* over the meeting actually on. Six exhaustive matches would need arms |
| **Work hours as a stretch on the plan** | Meetings stay visible inside it; it is never a busy stretch; the planner only adds spans to what study flows around | One more field on the plan, and the app draws a line rather than a row |
| Work hours as a `CourseSet` of kind `weekly` | No new op | Cannot cross midnight (`timetable()` drops it); called a course in every surface; placed as a class block, with the same problems as a block |
| Titles under the calendar switch alone | One switch | Breaks a promise people already turned the switch on under |
| **Titles behind their own switch, off** | The owner's answer; nobody who said yes to times gets names without asking | Two switches; the second means nothing without the first |
| A new fill for calendar events now | The spoken colour word stops saying *Personal* for a client call | A look change, so it goes on the drawing for the owner to choose |

## Decision

1. **Schema 37, a widening.**
   - `OpKind::WorkHoursSet { slots: Vec<WorkSlot { day, start, minutes }> }`:
     - The whole answer replaces the last one. **An empty list is an answer**:
       "no fixed hours". A log with no `WorkHoursSet` was never asked.
     - A slot starts at a local minute (0-1439) and runs 1 to 960 minutes, so
       it may cross midnight: a night shift is one slot. A day may hold
       several slots, which covers split shifts. At most 14 slots are kept.
     - It **syncs** to the reader's other devices, as `CourseSet` and
       `SleepSet` do. It is a fact about their week, and the laptop (Part 7)
       plans around it.
   - `Signal::MeetingTitles`: the reader may let the core read each calendar
     event's title.
     - It means nothing without `Signal::Calendar`; the wire's read-back says
       `calendar && meeting_titles`.
     - Like every `SignalAllowed`, it **stays on the device** (ADR-0190).
2. **Work hours are a stretch, never a block.**
   - The plan carries `work_hours: Vec<WorkStretch { starts, ends }>`, built
     from the slots of yesterday, today and tomorrow that fall in the day.
   - Work hours keep out only **what Saekhi picks the time of**: review, learn
     and practice go after work, and so does the gym.
   - A task due today or overdue may be placed inside work hours, because a
     working person's tasks are mostly work.
   - **A time the reader chose stands**: a chosen task, the study routine's
     hour, or an exercise window that lies inside work hours (the lunchtime
     gym).
   - *Free until* is never said inside work hours.
   - With no block on, the day's sentence says *"At work until 6:00"*.
   - *Am I free at 11?*, what-if and the week ahead all know work hours.
   - **Work hours are never a busy stretch for messages** (ADR-0182 is
     unchanged).
3. **Each calendar event is its own row when it has a name.**
   - `busy` in the phone object may carry a `title`.
     - The core trims it, keeps at most 80 characters and drops control and
       direction-changing characters.
     - It keeps the title only with both `SignalAllowed { calendar }` and
       `SignalAllowed { meeting_titles }`; otherwise the title is dropped,
       whatever the phone sent.
   - A titled event is its own `Busy` block, carrying its title.
     - Only a class or the gym covers it.
     - The same event found in two calendars (same start, end and title) is
       drawn once.
   - **Untitled times take exactly the path they took before**, merged as
     before, so a reader with the switch off sees the same day, byte for byte.
   - The kind stays `Busy`, because not every calendar event is a meeting.
4. **A title is display-only, and it never leaves or stays.**
   - It is never parsed for a date or a task, and never sent to a model.
   - It is never written to the log.
   - It is dropped before the day is planned for:
     - **the connector's copy**, which is byte-identical with the switch on or
       off;
     - **the home-screen widget**, whose copy is kept on disk and seen
       without choosing to, so the widget says *Busy*. That is recommended to
       the owner in `q-work-day-look`.
   - It is never in a busy window, a busy reply or a nudge, which Android
     keeps through a reboot and shows on the lock screen.
5. **Two fixes found while planning, made in the same change:**
   - **Calendar windows that touch or overlap are one busy stretch for
     replies**, so un-merging titled events neither shortens *"busy till"* nor
     sends a second reply.
   - **Overlapping fixed spans are merged before they are counted against the
     day**, so two meetings booked at the same time do not push tasks into
     *can wait*.
6. **The phone reads a title only when asked.**
   - `Appointments.busy(from, to, titles)` adds `TITLE` to the query only
     when `titles` is true. Dart sets it only when the core's
     `signals()['meeting_titles']` is true.
   - Only calendars the reader shows (`VISIBLE = 1`) are read.
   - Every promise that said *never its name* is rewritten in the change that
     adds the switch: the privacy policy, saekhi.com, the Settings note, the
     manifest comment and `Appointments.kt`.
7. **Work hours are set** from a Settings row, and from a first step on Today
   (*Add your work hours*). The first step shows only for a reader whose days
   include work, who has no answer yet, while the first-steps card is still
   up. A finished card never comes back.

## Consequences

- **Planning for a working person changes:** study and the gym move after
  work; a split shift is two stretches; at 2 am a night-shift worker still
  reads *"At work until 6:00"*.
- **A reader with no work hours and names off is planned exactly as before.**
  Tests hold both halves.
- **Two switches:** the second is drawn nested under the first, and turning
  the calendar off takes the names with it.
- **Forecloses:**
  - reading work hours as a busy stretch for messages without another ADR;
  - storing a title anywhere;
  - sending a title through a connector, a widget, a link or a model.
- **Recorded, not done:**
  - Days off and holidays: all-day events are dropped, so work hours still
    apply on a day off.
  - *"I work 9 to 6"* in + Ask.
  - *Open in calendar* from a meeting's sheet, which needs the event's id.
  - Declined events: Android's `SELF_ATTENDEE_STATUS` is the reader's own
    answer and could drop them.
  - Deadlines from meetings, and people owed a reply (Part 6c, items 2 and 3).
- **Schema 37:** both phone cores and the WASM are rebuilt, and the app's
  `expectedSchema` is 37.

## Revisit when

- Readers turn on meeting names and then find them in a place this ADR says
  they never reach. That is a bug against I-87, not a reason to widen.
- Working readers ask to be told about messages during work hours. That is a
  new ADR, because it widens what is read before a tap.
- A reader's employer calendar marks leave as all-day events, and work hours
  on those days are wrong often enough to be noticed.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

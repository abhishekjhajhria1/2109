# ADR-0146: The week built around the timetable and the calendar

- **Status:** Accepted - 2 Nov 2026. Built the same day as iteration 2 of the
  plan's Part 6 (M35, M38, M46, M47 in part), with the tests iteration 1 owed. **Superseded in part by
  [ADR-0192](0192-a-working-day-work-hours-and-meeting-names-behind-their-own-switch.md)**
  (6 Dec 2026): decision 2's *no title is ever read* - a title may now be
  read behind its own switch, off until turned on.
- **Date:** 2026-11-02
- **Deciders:** the owner (*"create an plan and start building so most of the
  features can be quickly build ... on next iterations we can do test"*;
  M46 chosen 30 Oct: *"Build it in the app next"*; and, while it was being
  built, *"change the name of semester .rs file to quaterly file so app gets
  more versatile and we can target much larger population and do also change
  its functionality as quaterly file"*), with Claude
- **Builds on:** [ADR-0145](0145-life-around-the-studying-exercise-classes-marks-and-whats-in-the-way.md)
  (courses, exercise), [ADR-0141](0141-signals-one-by-one-apps-and-steps.md)
  (one consent per signal), [ADR-0108](0108-the-second-brain-may-act-on-the-phone-each-power-asked-for.md)
  (`CalendarAllowed` proposed), [ADR-0073](0073-health-data-is-an-argument-and-never-an-op.md)
  (what the phone reads is an argument), [ADR-0123](0123-taps-outside-the-app.md)
  (taps outside the app), [ADR-0103](0103-tasks-and-a-day-the-core-plans.md)
  (the day the core plans)

## Context

After iteration 1 the core knew a student's courses and gym plan but not
*when* anything happened: the day planner could put a review on top of a
lecture, the gym session landed in the plan's window whether or not the
student was in a lab, and nothing on the home screen showed the day. Plan
Part 6 put four steps into iteration 2: read the phone's calendar (M47), a
calendar widget (M46), re-plan when one thing moves (M35), and the semester
arriving by itself (M38), plus a notification for the session and for
marking a class. Midway the owner asked for the import to be quarterly
rather than a semester's, so that it serves more than students: a quarter is
the planning unit of schools, quarter-system colleges and workplaces alike.

## Options considered

| Option | For | Against |
|---|---|---|
| A new `CalendarAllowed` op, as ADR-0108 proposed | Matches the name the ADR used | A second consent op of the same shape as `SignalAllowed`, which ADR-0141 made exactly for "a signal from the phone the core may read" |
| **`Signal::Calendar` in `SignalAllowed`** | One consent path, one Settings row pattern, `Shape::may_read` already checked | The ADR-0108 name is not used; this ADR says so |
| Store each class as its own op (`ClassScheduled`) | Each class editable alone | Another op family; a course already supersedes whole, and a timetable is part of what a course is |
| **`CourseSet.slots`, optional** | A widening: old ops mean what they meant; the course editor already writes the whole course | An edit that forgets to send the slots clears them - the surface must carry them through (it does, and a test pins the fold's side) |
| A new op for weekly things that are not classes (`WeeklySet`) | Clean names | A second op family with the same shape and the same placement rules |
| A weekly thing as a course with no attendance rule | No new field | A work standup would still ask *were you there?* and show attendance buttons |
| **`CourseSet.kind`: `class` (the default) or `weekly`** | One timetable, one placement path; only a class keeps attendance and asks to be marked | "Course" in the op now also names a shift or a standup; the glossary says so |
| Keep the plan a surface shows, to compare later, in the log | The core could say what moved with no help | A plan is derived state (rule 2) |
| **The surface keeps the core's last answer and hands it back** | The plan stays a query; the surface decides nothing - it stores the `kept` the core returned | Lost on a cold start, so the first plan after one starts a fresh comparison |
| Scrape Moodle, Classroom or a portal | No setup | Breaks, may break their terms, needs the student's password: refused |
| **Read what the student already has: an iCal file or link, a WhatsApp export, a photo, typed text** | No password, no scraping, works offline | English and the common forms only; the reader reviews every row |

## Decision

1. **Schema 25, a widening.** `Signal::Calendar`; `CourseSet.slots:
   Vec<ClassSlot { day, start, minutes }>` (optional, empty for every course
   written before) and `CourseSet.kind: CourseKind` (`class` by default, so
   every course written before is a class; or `weekly` - a shift, a standup,
   coaching, practice - planned around, with no attendance, no marks and no
   *were you there?*); `NudgeKind::Exercise` and `NudgeKind::Class`.
2. **Busy times are an argument, never an op** (ADR-0073's pattern). The
   phone reads `CalendarContract.Instances` for a day back to a week ahead
   with a projection of **begin, end, all-day and availability only** - no
   title, place or attendee is ever read into the process - drops all-day and
   *free* events, and hands `busy: [{from_ms, to_ms}]` in the phone object.
   `Session::busy` uses it only with `SignalAllowed { calendar }` in the log;
   otherwise it is ignored whatever was sent (rule 4). `READ_CALENDAR` is asked
   only when the reader turns the Settings row on.
3. **The day is built around the reader's week.** The planner places three new
   fixed block kinds as they are - `Class` (from the timetable), `Exercise`
   (today's session) and `Busy` (titled only *Busy*) - and flows every
   suggestion around them. None of them counts as work the day was sized for.
   Exercise placement looks for the first quarter hour from the preferred time
   that is clear of every class and busy time, else from the window's start;
   a day with no room is a day that does not fit, and the week says so.
4. **Two reminders the reader's own week asks for**, never limited, never in
   quiet hours: today's session ten minutes before it starts, with *Done* and
   *Skip today*; and five minutes after each class, *I was there* or *Missed
   it*. Each tap goes to the inbox (ADR-0123) and the core writes
   `ExerciseLogged`, `ExerciseSkipped` or `ClassMarked` on the next open.
5. **What moved** (M35). The day has three parts - before noon, noon to five,
   after five. `moved_with` returns `{said, kept}`: in a new part, `kept` is the
   plan as it is now and nothing is said; in the same part, the core compares
   the plan with what was kept and says one line when something the reader's
   life put there moved - a time they chose, a class, the session, the
   calendar filling - and what it pushed by half an hour or more: *"Essay moved
   to 10:00 am, so Review goes to 8:05 am."* Suggestions sliding because time
   passed are not news. Quiet on Today only; no notification yet.
6. **The calendar widget** (M46) is a query, `Session::calendar`: what is left
   of today's plan (classes and the session in bold) and up to five dated
   things in the week ahead (tasks due and dates found in notes). The app hands
   the answer to the widget whole; the widget redraws every half hour **asking
   the core nothing**, only dropping rows whose time has passed, and shows only
   its name for a copy from another day. It needs no permission.
7. **The next three months arrive by themselves** (M38) through
   `quarterly::read`, a pure function of text that looks **92 days ahead - a
   quarter** - and answers what happens every week and the dated things in
   that quarter. Each weekly thing is guessed a class or not: a class word
   (*lecture, lab, tutorial*) or a course code (*CS101*) makes it a class
   anywhere; *standup, meeting, shift, practice* make it not; otherwise a
   timetable typed or photographed is a class's and a calendar's weekly event
   is not. The reader changes any guess before keeping. It reads an iCal file
   (weekly `RRULE`s, or the same event three weeks running, become weekly
   times; one-off events in the quarter become dates), a
   WhatsApp export (Android and iPhone forms; dates found with the notes'
   date finder against each message's own day; **senders dropped as the
   lines are read**), or a timetable typed, pasted or photographed (a photo's
   recognised lines are put back into rows by position and read as a day ×
   time grid either way round, else line by line). The result is a draft;
   only *Keep* writes `CourseSet` with its kind (merged into one of the same
   name, its record kept) and `TaskSet`. A calendar link is fetched once, on
   the tap.
   A shared `.ics`, `.txt` or `.zip` opens the same review.

## Consequences

- Three C exports (`brain_calendar_with`, `brain_moved_with`,
  `brain_quarterly`) with header lines; **no WASM twins yet**, so none is in the
  C/WASM parity test - the same gap ADR-0145 left for `life_with`.
- `Nudge` carries `course` and `minutes`; Android keeps them through a reboot.
- `phone_from` had refused a phone object with no `nights` (it parsed the JSON
  string `"[]"`); fixed here, because this change's tests send one.
- The morning brief now names classes and the session among its lines.
- Not built: a re-plan notification (the owner's call, M35's question); the
  calendar's titles (never, by this ADR); Google Classroom (needs sign-in,
  M43); a widget tap that opens Your week rather than Today.
- Nothing here has run on a phone. The widget, the calendar permission, the
  notification buttons and the share of a WhatsApp export need a device.

## Revisit when

- Students say the timetable photo misreads: the grid reader takes the
  nearest column, nothing smarter.
- A college exports times in UTC that are meant as local (the reader would see
  every class shifted by the offset).
- The owner decides how loud a re-plan is (M35).
- Horizon drafts plans (M58): a timetable is one of the blueprints it reads.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

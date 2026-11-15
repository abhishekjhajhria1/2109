# ADR-0125: The widget says what is next, and ticks a task

- **Status:** Accepted - 15 Nov 2026. Built the same day; the payload tested
  in `glance_test.dart`. **Not on a device**: the widget's row and its *Done*
  have not been seen on a launcher.
- **Date:** 2026-11-15 (the number was reserved by the plan for M21)
- **Deciders:** the owner, with Claude. On 15 Nov 2026, offered four of the
  owner's own decisions to build next, the owner chose all four, the first
  being *"Widget + nudges: the home-screen widget shows what's next by name
  and ticks it off without opening the app (M21), and a notification when the
  day re-plans itself (M35)"* (`dec-next-four`). Builds on ADR-0078 (the
  widget), ADR-0123 (taps outside the app wait in an inbox), ADR-0146 (the
  calendar widget) and ADR-0177 (Today's Next card).
- **No schema change.**

## Context

The Today widget said the core's sentence for the day and the size of the
work, and every tap opened the app. An assistant on the home screen that
cannot say *what* is next, or take *done* for an answer, sends the reader
into the app for the one thing they glanced at it for.

ADR-0078's table kept *"the name of what is due"* off the widget, because a
lock screen is read over shoulders. The calendar widget (ADR-0146) has drawn
today's plan by name since 2 Nov, at the owner's word; the reasoning has
moved, and this records it.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **The next thing to press, by name, with *Done* for a task** (chosen) | One line, the same block Today's Next card leads with; a task done from the home screen | A title on a home screen |
| The whole day on the Today widget | More at a glance | That is the calendar widget, already built: two widgets saying one thing |
| *Done* for every kind - a topic learned, a practice logged | One gesture for all | Learning a topic or practising is not one tap; ticking it from a widget would record work that did not happen |
| Record the op from the widget at once (JNI into the core) | No wait | ADR-0123 rejected it until M29's native path; nothing has changed |

## Decision

1. **The payload gains three keys**, argued for in `glance_test.dart` as
   that file requires: `next_title`, `next_at` and `next_task`. The next
   thing is the first block of today's plan, still on or ahead, that has
   something to press - **the same rule Today's Now and Next cards use**,
   now one getter (`DayBlock.acts`) read by both.
2. **The widget draws one row**: *Next · 2:00 pm · Hand in the essay*, or
   *Now* when it has begun. Tapping the words opens the app.
3. **A task gets *Done*.** The tap goes to the inbox exactly as a
   reminder's *Done* does (ADR-0123): one `task_done` line with the tap's own
   time, recorded by the core at the next open. The widget at once says
   *Done: Hand in the essay* and offers nothing more until the app hands it a
   new copy. A tap on a copy that has since moved on ticks nothing.
4. **A topic or a practice gets no button**: the words open the app, where
   the work happens.
5. **Not drawn from a stale copy** (older than a day, ADR-0078), and the
   sentence gives up its third line when the row is shown, so two cells
   still hold the sentence, the row and the three keys.
6. **Settings > Ways in > *Today on your home screen*** asks the launcher to
   place the widget (`requestPinAppWidget`), and says so once it is placed.

## What is not built, said plainly

- **The re-plan notification** (M35's other half). The day re-plans when
  the core runs, and the core runs only while the app is open; a
  notification that the day moved would need the core to run in the
  background - M29's native path, or a headless engine - which does not
  exist. Told on Today, as since ADR-0146, it stays.
- Not on a device; not on iOS.

## Consequences

- A task can be done from the home screen without opening Saekhi.
- **A title is on the home screen**, as on the calendar widget. The reader
  chose to place the widget; the Today widget shows one title, never what
  is due by name in a list.
- The tap reaches the log at the next open, not at the tap.

## Revisit when

- M29 lands: the tick may record at once, and the re-plan notification
  becomes possible.
- A reader asks for the widget without names: a setting, not a second
  widget.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

# ADR-0116: What you said you would do becomes a task

- **Status:** Accepted - 18 Oct 2026
- **Date:** 2026-10-18
- **Deciders:** the owner (18 Oct 2026: *"Keep turns into done"* - actions
  found in notes and *remind me to...* - the second of the four groups of the
  butler plan), with Claude
- **Builds on:** [ADR-0103](0103-tasks-and-a-day-the-core-plans.md)
  (tasks, the day plan and its nudges),
  [ADR-0104](0104-words-to-listen-for.md) (a task's
  source is a note and a line), [ADR-0111](0111-dates-found-in-what-you-keep-offered-to-your-calendar.md)
  (dates found in notes)

## Context

The reader writes what they mean to do in three places, and none of them
becomes a thing the phone will remind them of:

- **In a note**: *remember to email Prof. Rao by Friday*, *- [ ] submit the
  form by 24 Oct*. ADR-0111 finds the date and offers it, but as a date: the
  line is not a task, and a line with no date is not offered at all.
- **Out loud**: *Say it instead* turns *remind me to call Mum tomorrow at
  6* into a note, where it waits to be read rather than ringing at six.
- **On the task list itself**: *call Mum tomorrow 6 pm* typed into the field
  is a task titled with its own date and due whenever the chip below said.

A task with a planned time already rings: `brain_day` turns it into a nudge
and the phone sets the alarm (ADR-0103). What is missing is reading the words
into that task.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **Rules over the words, in the core, beside the date reader** | The same answer on every surface (I-9); nothing leaves the phone; the date reader's care about false dates is reused | English, and only the forms it knows |
| Ask the reader's AI to pull out the tasks | Reads anything | Spends their key on every note; off the phone; a different answer each time |
| Every line that begins with a verb is a task | Finds more | *Read the chapter on Bayes* in study notes is a sentence, not an errand - a list of false tasks is a nag |
| A new op for *this is not a task* | A dismissal of its own | Taking the task off the list already says it; a second way would be a second way |

## Decision

1. **An intention** is words that say the reader means to do something: what
   they type on the task list, what they say to *Say it instead*, and in a note
   **a line that opens with a marker** - *remind me (to)*, *remember to*,
   *don't forget to*, *need to*, *have to*, *must*, *todo*, *to do* - or **an
   open box that says a date or a time**. An open box without one is a list
   item, and its box is how it is done (ADR-0110).
2. **The core reads it** (`intentions.rs`), with the date reader's rules and
   three more that hold only here, because the reader is telling the app when:
   a time alone is today, or tomorrow once it has gone; a bare weekday is a
   date; a bare hour after *at* is in the afternoon from 1 to 7, in the
   morning from 8 to 11, and noon at 12; and *tonight* without a time is
   eight in the evening.
3. **What becomes of the time.** A time said is when it is **planned** - and
   so when the phone rings. A deadline (*by*, *before*, *due*) is when it is
   **due**, the end of its day if no time was said. A day alone is due at the
   end of that day. Either kind with a day is also planned for 9 am that day,
   if that is still ahead and before it is due, so the reminder comes in the
   morning. A planned time already gone is not set: a reminder for the past
   is no reminder.
4. **The title is the words with the marker and the time taken out**, and
   the small words that joined them (*at*, *on*, *by*, *this*), with its first
   letter capitalised: *remind me to call Mum tomorrow at 6* is *Call Mum*,
   planned tomorrow at 18:00. A place said stays in the title.
5. **Nothing found is stored**, as with dates (ADR-0111): an intention is
   read from the note's words and is wrong the moment they change. Making one a
   task is the `TaskSet` that exists, its source the note and the line
   (ADR-0104). **No new op and no schema change.**
6. **A line already on the list says so**, and **a line whose task was taken
   off the list is not offered again**: the tasks projection keeps the note
   lines of dropped tasks - derived from the log, so rebuilt with it. Editing
   the line's words offers it again, as editing a date does.
7. **Where it is offered.** The task list reads its own line as it is typed
   and says the time it found (a chip the reader picks wins); *Say it instead*
   offers *Make it a reminder* when what was said opens with a marker; a note
   shows *To do in this note*; and the task list shows *In your notes* - what
   was written in the last fourteen days and is not yet on the list, three at a
   time. Nothing is added to Today, and nothing found ever rings by itself.

## Consequences

- **A note, a sentence said aloud and a typed line all end in the same
  reminder**, worded and timed by one function.
- **The phone rings for what the reader wrote**, through the alarms ADR-0103
  already sets; nothing new runs in the background.
- **English only**, like the date reader. A reader writing in Hindi gets no
  intentions and no wrong ones.
- **Not here, and not refused:** an intention in a kept page (it is the
  world's words, not the reader's), the browser offering them, recurring
  reminders (*every Monday*), and ticking a note's box when its task is done.

## Revisit when

- Readers drop many tasks made from found intentions: the markers are wrong.
- A language other than English is supported by the date reader.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

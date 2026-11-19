# ADR-0173: What if - a commitment weighed against the week

- **Status:** Accepted - 12 Nov 2026. Built the same day; tested in the
  core and at the wire, end to end through the real core as a student
  with a class and a gym plan. **Not yet on a device.**
- **Date:** 2026-11-12
- **Deciders:** the owner, with Claude. The step is the owner's: plan step
  M52, in the stage they set on 2 Nov 2026 (`dec-core-before-horizon`),
  whose iteration 3 lists *what-if (rest of M52)*. The plan's words: *"if
  I take this internship, does CAT still fit?" answered by simulating the
  plan*. Built at *"go through previous chats and continue building"*.
- **Builds on:** ADR-0103 (the day the core plans), ADR-0145 (the day's
  size, the exercise week, the crunch radar), ADR-0146 (classes and busy
  times as fixed blocks; a weekly thing is a class or not), ADR-0163 (Ask
  answers about the day).
- **No schema change, no new op.** Weighing writes nothing.

## Context

The crunch radar says when a week ahead holds more than the reader can.
Nothing answered the question a student asks *before* a commitment: an
internship, a part-time job, coaching - does it still fit? The plan said
how: run the planner on the proposed change without writing it.

## Decision

### 1. Asked in Ask, in the reader's words

`whatif::read` turns *"what if I take the internship, Mon-Fri 10 to 6, from
1 Dec until 31 Jan?"* into a `Proposal`: what (*"the internship"*), which
weekdays, a start and minutes a day, and optional dates (*from 1 Dec*,
*until 31 Jan*, *for 8 weeks*, *for 2 months*).

- It is asked only with a commitment verb: *what if I take / join / start
  / do...*, *if I join...*, or *should / can I take...* with hours or
  *fit*. *"What if I miss Physics?"* is not a what-if.
- Hours without a time (*"20 hours a week"*) are spread over the days and
  **assumed to start at 10 am, and the answer says so**. Words with no
  hours at all get an answer asking for them.
- Without am or pm, *"9 to 5"* is 9:00 to 17:00 and a start from 1 to 6 is
  the afternoon (*"6 to 9"* is 18:00 to 21:00): nobody weighs a commitment
  at 2 am.
- Read before the day's other questions, since *"what if I join a class"*
  names a class without asking about one. A new topic, `what_if`, with the
  door to the week.

### 2. The week planned twice

`Session::what_if` plans the seven days from when it starts (from tomorrow
at the earliest), each from its own early morning, **with the same
planner as Today**, twice: as things are, and with the commitment's time
taken like a busy time. The time goes in `Phone::weighing`, which
`Session::busy` adds to the calendar's busy times. **It takes no grant**:
these are words the reader typed, not a signal read. No phone sends it;
only `what_if` fills it.

From each pair of days (`whatif::read_plan`):

- **Room to study**: the smaller of the day's size (the routine, the
  record, the light day, the exam - `Plan::minutes`) and its free time
  between waking and bed once classes, busy times, the gym and the
  commitment are placed, less a break every fifty minutes.
- **Free time after study**. Under an hour on a day it runs is **tight**,
  because meals, travel and rest come from somewhere (`TIGHT_MINUTES`).

The gym is read once, from the exercise week of the Monday it begins, as
things are and with the commitment on each of that week's days. A future
day planned alone believes nothing was done earlier in its week, so every
day of it would carry a session. That miscount was found in the first run
(*"the gym keeps its 7 sessions"*, for a plan of three a week). Practice
(ADR-0172) has the same trouble and is **left out of the weighing** rather
than said wrong.

### 3. Classes, and what attendance can absorb

A class overlapped on a weekday is counted over the commitment's dates
when it has an end, or a week at a time when it does not. That is set
against the classes the course can still miss and stay at its line
(ADR-0145's standing):

- over its dates, more than it can miss: **"Not as things are: Physics
  would fall under 75%."**
- open-ended: **"Only for about 3 weeks: then Physics would fall under
  75%."** A weekly loss with no end always runs out.
- a weekly thing that is not a class is only *overlapped*; a class with no
  marks asks for them.

### 4. The exam

With an exam date ahead, the study room before it is summed day by day,
using the typical week's room per weekday, with and without the
commitment on the days it runs: *"Before CAT on 29 Nov: about 40 h of
study as things are, about 28 h with the internship."* The exam is the one
the words name, else the only one chosen, else *your exam*.

### 5. The answer

A verdict (clash, then less study, then the gym, then tight, then *fits*)
and at most five lines. The first line says what was understood - *"The
internship: weekdays, 10:00 am to 6:00 pm, 1 Dec to 31 Jan."* - so a wrong
reading is visible at once. Walked through the real core as a student with
Physics on Tuesdays (four of four attended) and the gym three evenings a
week:

| Asked | Said |
|---|---|
| internship, Mon-Fri 9 to 5, 9 Nov to 18 Dec | Not as things are: Physics would fall under 75%. (6 Tuesdays lost, 1 can be missed) |
| the job, weekdays 7 am to 10 pm | Only for about 1 week: then Physics would fall under 75%. Weekdays leave 30 min free: tight. 2 of the gym's 3 sessions fit. |
| coaching, Mon, Wed, Fri 6 to 9 | It fits around everything you have planned. (the gym keeps its hour from five) |

Ask's *Try* list gained *"What if I take an internship, weekdays 10 to 6?"*.

## Options considered

| Option | Why not |
|---|---|
| Room as the crunch radar counts it (the day's size times its days) | Never changes with a commitment: the size does not know the day's free time. The planner does |
| Count study the planner actually placed | It places only what is due (cards, the next concept), so a light queue reads as no room, with or without the commitment |
| Plan every day of every week until the commitment ends | Up to months of plans on each question; one typical week, with classes counted over the real dates, says the same |
| A form with fields | Ask already reads the day's questions; a sentence is what a student would say, and the first line shows how it was read |
| A model to read the words | The words are a few numbers and days; the core reads them offline, the same on every phone |

## Not done, said plainly

- **Not on a device.** The app shows the answer through Ask's existing
  answer card; nothing new was drawn.
- Practice is not weighed (see 2). Travel time to the commitment is not
  known; the tight line says *before travel*.
- Crunch weeks ahead are not re-run with the commitment; the study a week
  and the exam are.
- No form for it, and no way to keep a what-if: once taken, the reader adds
  it as a weekly thing (ADR-0146) and the plan flows around it.

## Revisit when

- Testers ask what-ifs: read which words fail to parse, and whether an
  hour of slack is the right line for tight.

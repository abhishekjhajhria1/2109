# ADR-0103: Tasks, and a day the core plans

- **Status:** Accepted — begun 29 Sep 2026, **built 4 Oct 2026**: `TaskSet`,
  `TaskDone` and `TaskDropped` (schema 13 → 14, a widening, with `KeywordsSet`
  from ADR-0104), the `Tasks` projection, tasks on the list of what is
  waiting, `day::plan`, `brain_day`/`day` on both boundaries (byte-compared),
  `Band::Day` on Today, the tasks sheet, screen time behind `WatchingAllowed`
  and Usage access, and the day's nudges as Android alarms. Run on the
  emulator: a task added, planned, placed at its time, and both alarms set at
  the reader's minutes. **Not yet seen firing**, and not on a physical phone.
  The browser draws tasks on its list of what is waiting and marks them done;
  it does not draw the day
- **Date:** 2026-09-29
- **Deciders:** the owner (*"add features of todo and time management ... all
  that connected and managed by the rust core ... let the core decide what to
  suggest user and how and at what time as per screen time of user and sleep
  and all other factors"*, 29 Sep 2026), with Claude
- **Builds on:** [ADR-0068](0068-what-is-waiting-on-you-is-one-list-both-devices-compute.md)
  (what is waiting), [ADR-0073](0073-health-data-is-an-argument-and-never-an-op.md)
  (health data is an argument), [ADR-0015](0015-the-companion.md) (the
  companion and `WatchingAllowed`), [ADR-0035](0035-the-promise-and-the-refusal-of-the-streak.md)

## Context

11x knew what the reader should study and nothing about the rest of their day:
the assignment due on Friday, the chapter they promised themselves, the
lecture line they wanted to come back to. The owner asked for to-dos and time
management inside the app, decided by the core, and for the core to choose
*what* to suggest and *when* from how the reader actually lives - their
screen time, their sleep, and everything else it already knows.

Three constraints were already settled. Rule 3: logic lives in the core, so a
planner written in Dart is a planner the browser disagrees with. ADR-0073:
health data is an argument, never an op, because an append-only log is the
wrong home for somebody's nights. And the product's refusals: no streaks, no
completion percentages, nothing that turns a person's day into a score.

## Options considered

| Option | Pro | Con |
|---|---|---|
| A to-do list in each surface's own storage | Quick | Two devices, two lists; the core cannot plan with what it cannot see |
| Tasks as ops, and a fixed schedule the reader fills in by hand | Honest, simple | Not what was asked: the core deciding |
| **Tasks as ops; a day plan the core composes on request from the log plus sleep and screen time handed in as arguments** (chosen) | One list on every device; the plan changes as the day does; nothing about sleep or screen time is stored | The plan's rules are this ADR's judgement and will need tuning against real days |

## Decision

### 1. A task is three ops

`TaskSet { task, title, due, minutes, concept, planned, source }` - the whole
task, superseding the last `TaskSet` for that id, as `RoutineSet` supersedes
a routine. `due` is when it must be done; `planned` is when the reader means
to do it; `minutes` is their estimate; `concept` ties it to the syllabus;
`source` points at what it came from - a line of a note, such as a lecture
transcript (ADR-0104). `TaskDone { task, done }` marks it done or not done.
`TaskDropped { task }` takes it off the list, a retraction; the history stays.

### 2. Tasks are on the list of what is waiting

Overdue tasks and tasks due today join ADR-0068's list after what the reader
asked to come back to and before the cards, in due order - the same list on
the phone and in the browser, because both compute it from the same ops.

### 3. The day is planned by the core, on request

`day::plan` takes the moment, the reader's offset, and what is known - the
routine, open tasks, cards due and their minutes, what is slipping, the next
thing to learn, days to the exam, and, **as arguments only**, last night's
sleep and today's screen time - and answers blocks of time: when, how long,
what, and a reason in the reader's tone; one sentence for the day; and the
instant a nudge should come, or none. The rules, all in `day.rs`:

- **Capacity** is the routine's minutes (30 with no routine), cut to 60% after
  a night under six hours, up 30% inside the last fortnight before an exam.
- **Order**: what is overdue or due today; then reviews, capped at 25 minutes;
  then tasks planned for a time, at that time; then the next concept, 15
  minutes, if there is room; then tasks due tomorrow.
- **A break** of ten minutes after fifty minutes of work.
- **Screen time over four hours today** puts a ten-minute rest away from the
  screen before the first block, and says why.
- **Quiet hours**: nothing is planned or nudged between 23:00 and 07:00 local,
  or from 22:30 after a short night.
- **The nudges** are the start of the day's study when the routine includes
  today, and every time the reader chose for a task - never in quiet hours,
  and **nobody is nudged who never said when**: no routine and no chosen time
  is no nudge, as the browser's companion never spoke without a routine.
- **A chosen time is kept exactly**, even where two overlap; everything else
  flows around the chosen blocks.

On Today the plan is a band, `Band::Day`, after what is fading and before what
was asked for (`DEFAULT_BANDS`); it widens `TodayComposed` in the same schema
step. The phone sets one alarm per nudge with a ten-minute window
(`AlarmManager.setWindow`): an exact alarm needs a permission Android 14
withholds from apps that are not clocks, and `setAndAllowWhileIdle` - tried
first - allowed a nudge an hour away to arrive 46 minutes late.

### 4. Screen time is read only with consent, and only as a total

On Android the phone reads the day's total foreground time from the system's
usage statistics, which needs the reader to grant *Usage access* in the
system's settings **and** `WatchingAllowed` in the log - the grant that has
always meant "signals from outside the app, screen time, other apps". Only
the total minutes today are read, per call, and handed to the core; which apps
were used is never read into the app, and nothing about it is kept. iOS gives
third parties no such number and passes none.

### 5. Refused, on record

A count of tasks done, a streak of days planned, a percentage of the day
completed, a productivity score, and any nudge in quiet hours.

## Consequences

**Easy:** one list of what a day holds, the syllabus and the rest of life
together, planned by the same core on both devices; a plan that gets lighter
after a bad night and sends the reader away from the screen after a long day
of it.

**Hard:**

- The planner's numbers are judgements (60%, 30%, four hours, fifty minutes).
  They are named constants with this ADR as their reason, to be measured
  against real days rather than defended.
- **Play policy on usage access** is strict: an app must declare why it needs
  it. That declaration is the owner's to make at submission; if Play refuses
  it, the delivery changes (the plan without screen time), not the feature.
- Tasks are the first ops about the reader's life outside study. They export
  and sync like every op, which is intended - and a task title is whatever the
  reader typed.

## Revisit when

- Readers drop the plan's first block more often than they do it - then the
  order or the capacity is wrong.
- Play refuses the usage-access declaration.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

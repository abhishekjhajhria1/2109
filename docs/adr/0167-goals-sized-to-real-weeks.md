# ADR-0167: Goals, sized to the reader's real weeks

- **Status:** Accepted - 11 Nov 2026. Built the same day; tested in the
  core, at the wire and on Path, and walked through the real app with the
  real core on a host. **Not yet on a device.** Schema 29.
- **Date:** 2026-11-11
- **Deciders:** the owner, with Claude. Their words: 30 Oct 2026, *"guides
  user for maximum output and help users achieve there goal"*; 11 Nov
  2026, *"features i wanted to add do them also let's just deliver
  everything in perfect state and make the core big enough so most of
  things can be handled on users phone hardware"*. The owner was asked
  which goals come first and did not answer before saying *"Continue"*, so
  all four kinds below were built.
- **Builds on:** plan step M37, ADR-0145 and ADR-0146 (the exercise week),
  ADR-0153 (practice), ADR-0163 (Ask answers about the day), ADR-0165
  (deeds)

## Context

Path carried a card reading *Goals, with a weekly check-in - Coming* since
ADR-0159. The only goal the app knew was an exam's date (`GoalSet`). The
plan's step M37 asked for a goal in the reader's words, a weekly size
suggested from what they actually did, and a check-in.

## Decision

### 1. Two ops, a widening (schema 28 to 29)

- **`WeeklyGoalSet { goal, title, toward, per_week, by?, dropped }`** -
  written whole each time, as `SkillSet` is. `toward` is one of:
  - `Skill { skill }` - counted in minutes of `Practised` for that skill;
  - `Exercise` - counted in `ExerciseLogged` sessions;
  - `Study` - counted in days with a `CardReviewed` in them;
  - `Own` - counted in the reader's own taps, below.
- **`WeeklyGoalLogged { goal }`** - the reader did a goal of their own once.
  Only `Own` goals need it; the others are read from what the log already
  holds.
- Named `Weekly…` because `GoalSet` already means an exam's date.

### 2. The week, read on the phone (`crates/core/src/goals.rs`)

- Weeks are Monday to Sunday on the reader's clock.
- **This week**: *"Guitar: 1 h 30 min of 3 h this week."*, *"Gym: 2 of 3
  sessions this week."*, *"Read 20 pages: nothing yet this week, of 3
  times."*, and *"Done for the week."* once met. A dated goal adds the
  weeks left.
- **The check-in** looks at the last four full weeks since the goal was
  set, and suggests next week's size as a step about 15% above the real
  average, rounded as a person would say it (minutes to a quarter hour).
  A goal far above the reader's weeks is offered a size they will meet; a
  goal they keep beating is offered a stretch. Nothing is suggested from
  an empty past, or when the set size already fits within 10%.
- **No streak.** Nothing counts across weeks to be broken; a quiet week
  says so plainly and the next starts fresh (the `taste` rule).

### 3. Where it shows

- **Path**: *Your goals*, where the Coming card stood - each goal's
  sentence, a bar for the week, the check-in, and *Done once* on a goal of
  the reader's own. *+ Set a goal* opens a sheet: a name, what it is
  counted by, how much a week. Nothing is written until *Set the goal*.
- **The check-in's size in one tap**: *Use 1 h 15 min a week* writes the
  goal again, whole, with the new size.
- **Change** on each goal opens the same sheet filled in, with *Save* and
  *Stop this goal*; stopping keeps what was done in the history.
- **Ask**: *"how are my goals"* is answered (ADR-0163's reader gained a
  topic), and *"done with my reading"* offers to count an own goal once
  when no task matches (ADR-0165's deed, still one tap).

## Options considered

| Option | Why not |
|---|---|
| A daily streak per goal | Refused by the project's taste rule: a broken streak is a reason to stop opening the app |
| Store progress in the goal op | Derived state is never authoritative (rule 2): everything but an own goal's taps is already in the log |
| Let a model size the goal | A weekly size is arithmetic over the reader's own weeks; it belongs in the core, offline, and the same on every phone |
| One new op with a free-text measure | Unreadable by the core; the four measures are what Saekhi can count |

## Not done, said plainly

- **Not on a device.**
- The Sunday review and the morning brief do not mention goals yet; Ask
  and Path do.
- The browser extension does not show goals.
- The research the check-in leans on was read in a university news
  release, not the paper (as plan step M37 already says).

## Revisit when

- Testers set goals: watch whether suggested sizes are taken, and whether
  the 15% step is felt as too little or too much.

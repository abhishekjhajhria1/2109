# ADR-0145: Life around the studying - exercise, classes, marks, and what's in the way

- **Status:** Accepted - 2 Nov 2026. Built the same day as iteration 1 of the
  plan's Part 6 (M48-M53 in part). The owner asked for the build to come
  first and tests in a later iteration, so this ADR ships without new tests;
  the existing suite still runs.
- **Date:** 2026-11-02
- **Deciders:** the owner (*"add exercise plans option in it so student can
  do gym or exercise and if they miss then best optimum time can be decided
  or setted up"*; *"create an plan and start building so most of the features
  can be quickly build and please avoid tests as of now"*, 2 Nov 2026), with
  Claude
- **Builds on:** [ADR-0103](0103-tasks-and-a-day-the-core-plans.md) (the day
  the core plans), [ADR-0138](0138-ward-the-butler.md) (mood sizes the day),
  [ADR-0073](0073-health-data-is-an-argument-and-never-an-op.md) (nights are
  an argument)

## Context

The research behind plan Part 6 (NBER w26059: nudges did not move grades;
students study five to eight hours a week less than they plan) says the core
has to change the plan itself. The owner decided exercise plans
(`dec-exercise-plans`), a plan that adapts but never exhausts
(`dec-adapt-not-exhaust`), and the core before Horizon
(`dec-core-before-horizon`). The things a student does around their study -
the gym, classes attended, marks got - were nowhere in the log, and the day
was sized by the routine the reader *set*, not what they do.

## Options considered

| Option | For | Against |
|---|---|---|
| One op per fact, a builder per op across every boundary | The house style; each builder typed | Eight ops times four layers before a student sees anything; the owner asked for speed |
| **Eight ops, one wire builder taking a kind and a JSON object of primitives, one answer for all of it** | Two C exports instead of sixteen; the core still validates every field and the surface never writes a tagged op | One builder with a string kind, so a typo is a runtime refusal, not a compile error |
| Keep exercise and classes as tasks | No schema change | A weekly target, re-placement and attendance arithmetic do not fit a to-do |
| Store where each session goes | Simple to read | A stored placement is stale the moment one is missed; placement is a query |

## Decision

1. **Schema 24, a widening.** `ExercisePlanSet`, `ExerciseLogged`,
   `ExerciseSkipped`, `CourseSet`, `ClassMarked`, `MarkRecorded`,
   `ObstacleNoted`, `LightDaySet`, with `ExerciseKind`, `Obstacle` and a
   typed `CourseId`. Each is the reader's own statement or tap; nothing is
   inferred into the log.
2. **One fold** (`projection::life`) and **one query** (`life::today`):
   this week's exercise placed by the rules in `dec-exercise-plans` (a
   weekly target; the plan's window; a hard session ends an hour before
   quiet hours; a day between hard sessions; a missed day re-placed on the
   next that fits; never two in one day; the week says when it cannot fit
   them; a walk offered after a short night; two 30-minute sessions near an
   exam; the reader's own best time once three sessions are logged), each
   course's attendance with safe misses or classes to recover, marks with
   what the rest needs for a target, the SGPA, a can't-miss list (fixed
   dates in seven days and anything overdue), tasks put off three times
   with no answer this week, the fix for each answer, crunch weeks ahead,
   today's size and a stop sign.
3. **The day is sized to the record.** With five or more tasks done in 14
   days, the planner's capacity is the smaller of the routine and the
   record plus 15%; the light day halves it; the near-exam push (130%) is
   withheld after two short nights in three.
4. **A "Later" is counted, not written.** A task's planned time moving later
   in `TaskSet` is a Later; the fold counts it from the op every edit is.
5. **Every sentence is the core's** (I-9). The surface draws.

## Consequences

- Two new C exports (`brain_life_with`, `brain_life_op`) and their header
  lines; no WASM twin yet, so they are not in the C/WASM parity test.
- `day::Known` gains `sizing`; existing plans are unchanged until a reader
  has five tasks done in two weeks, a light day, or a run of short nights.
- No new tests in this change, at the owner's request; the next iteration
  owes the fold a rebuild-twice test, the placement rules a test each, and
  the builders their refusals.
- The helpline row (`q-wellbeing-floor`) is not built: it waits on the
  owner's explicit yes.

## Revisit when

- Students say the placement picks bad times: the best-time rule is the
  middle of past starts, nothing smarter.
- The calendar is read (M47): busy hours should block sessions.
- Horizon drafts plans (M58): exercise plans are one of the blueprints.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

# ADR-0138: Ward, the butler - a morning brief, an evening look-back, a one-tap mood, and nudges whose limit learns

- **Status:** Accepted - 25 Oct 2026. **Amended by ADR-0144:** the default name is Saekhi, and a stored `Ward` reads as no name chosen
- **Date:** 2026-10-25
- **Deciders:** the owner, with Claude. The owner's words:
  - 20 Oct 2026: *"create an new plan for this app to work like more of an
    assistant like alfred or Jarvis"*; and, asked how it should speak first,
    a morning brief as a notification and a home-screen widget, an evening
    notification that opens a look-back, and nudges *"whenever it helps"* under
    a limit that learns.
  - 25 Oct 2026, asked for the butler's default name: *"Jeeves-style: 'Ward'"*;
    and *"Complete the pending half baked and planned but priorities features
    first"*, choosing *MVP first*.
- **Numbering:** 0119-0137 are held by the plan's steps
  (`docs/plans/2026-10-19-the-plan.md`) and are not taken here.
- **Amends:** ADR-0103 (the day plan gains the brief, the look-back and the
  helpful nudges; its refusals stand).

## Context

The day plan (ADR-0103) already decides *what* and *when* from the routine,
the tasks, the queue, the exam, last night's sleep and today's screen time,
and hands Android alarms that are already worded. What it does not do is
what the owner asked for: speak first in the morning, look back in the
evening, and offer help at the moments it would help, without becoming the
notification spam every habit app turns into.

Four things had to be decided:

1. **Who speaks.** A named persona, renameable, that can be told to stay
   quiet. The name is the reader's choice once made, so it travels with the
   log rather than living in one phone's settings.
2. **What the brief and the look-back say, and who words them.** Rule 3 and
   I-9: the core. The AI model (later, ADR-0137) may only reword.
3. **The mood.** A one-tap answer in the evening. It is the reader telling
   the app something, so it is recorded - but it is the most personal thing
   the log will hold.
4. **The limit.** *"Whenever it helps"* with no limit is spam. A fixed limit
   ignores the reader. The owner chose a limit that learns: start low, more
   only when nudges are acted on, and a kind that is ignored stops.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **Four ops: `ButlerSet`, `MoodNoted`, `NudgeHeard`, and the times inside `ButlerSet`** (chosen) | Consent to be spoken to is auditable (rule 4's spirit); the name and the times travel to a new phone; the limit is a fold, rebuilt with the log | A schema step (17 to 18); `NudgeHeard` is a fact about the app's own output that needs justifying |
| Name and times in `settings.json` (prefs) | No schema change | Lost on a phone move (ADR-0113 backs up the log, not prefs); consent to be spoken to not in the log |
| A fixed daily limit (say 2) | Simple | Ignores the reader; the owner refused it |
| The limit learned by a model | Sounds clever | Not explainable, not deterministic, needs data nobody has (`learner-model`: counting first) |
| Mood on five levels or as free text | Richer | Five faces is a survey; free text is a journal. One tap, three words, is what was asked |
| Mood read from the phone (typing speed, screen time) | No tap | Inference about a person's state from signals - refused (rule 4, `taste`) |

## Decision

1. **Ward.** The butler is called *Ward* until the reader renames it. Its
   name, whether it speaks first at all, the minute of the morning brief and
   the minute of the evening look-back are one setting,
   **`ButlerSet { name, speaks, morning, evening }`**, the whole setting
   superseding the last as `RoutineSet` does. `morning` and `evening` are
   local minutes past midnight, or `None` for off. **Until the first
   `ButlerSet`, Ward does not speak first**: a reader who never said when
   hears nothing (ADR-0103 §5's rule, kept). Day one offers it.

2. **The brief and the look-back are core queries** (`butler.rs`, `Now` and
   the offset as arguments, nothing kept):
   - **Greeting**: *Good morning* (05:00-11:59), *Good afternoon*
     (12:00-16:59), *Good evening* otherwise, and the date in words,
     *Saturday 25 October*. Used by You's header (ADR-0139) as well.
   - **Morning brief**: up to four lines, each with its reason, built from the
     day plan (ADR-0103) - the review and how long, the next concept, the
     soonest dated thing, and the day's shape after a short night or a long
     screen day or a low evening. A line with nothing behind it is absent;
     there is never a zero.
   - **Look-back**: what was done today **by name** (tasks ticked today, the
     concepts reviewed today), what moves to tomorrow (open tasks that were
     due or planned today), and the mood question unless it was answered
     today. **No tally**: ADR-0103 §5 refuses a count of things done, and a
     list of names is a memory, not a score.
   - Both are handed to the phone as nudges the same way ADR-0103's are, so
     Android sets one alarm list.

3. **`MoodNoted { mood }`**, one tap, three words: *Low*, *Okay*, *Good*.
   It is the reader's own answer, given by a tap (rule 4: an explicit
   action). The core uses it for exactly one thing now: **after a low
   evening the next day keeps 80% of itself** (`AFTER_LOW_EVENING`), said in
   the brief - *"Yesterday felt low, so today is lighter."* Nothing else
   reads it until an evidence-gated finding is written for it (I-29), and it
   is never shown as a chart, an average or a streak.

4. **The limit learns, by counting.** Every nudge Ward sends has a kind:
   `morning`, `evening`, `study` (the routine's start), `fading` (a concept
   closest to gone, at a free moment, only on a day nothing was reviewed),
   and `task` (a time the reader chose). When a nudge has been and gone, the
   phone reports it once, **`NudgeHeard { kind, sent, opened }`**: when it
   fired and whether the reader opened the app from it.
   - **Task nudges are never limited**: the reader chose the time.
   - **Helpful nudges** (`study`, `fading`) are limited per day: **1** to
     start; **2** once 3 of the last 5 heard were opened; **3** once 4 of the
     last 5 were. It falls back the same way.
   - **A kind that is ignored stops**: 5 in a row unopened pauses that kind
     (the brief and the look-back included), and Settings says so in those
     words, with *Resume*. Resuming is a new `ButlerSet`; a pause counts only
     what was heard after the last one.
   - Every number is a named constant here, to be measured against real
     readers rather than defended.

5. **`NudgeHeard` is about the app, not the person, and that is why it may be
   an op.** It records what Ward did and whether the reader came, which is
   what the limit must count. It is not a signal from the phone (nothing is
   read), it is written only for nudges the reader turned on, and it carries
   no content. It is the one op Ward writes without a tap, and the reason is
   written here.

6. **Words.** Ward speaks in the reader's tone (`ToneChosen`) through the
   same sentences the day plan already has. The notification's title is
   Ward's name; the body is the core's sentence. When `speaks` is false the
   brief still draws on Today, and nothing is sent.

## Consequences

- **Schema 17 to 18**, a widening (`Change::Widens`): two new kinds,
  `ButlerSet`, `MoodNoted`, `NudgeHeard`, folded by a new projection,
  `Butler`. Old logs are untouched.
- `Task` gains when it was ticked (`done_at`), from `TaskDone`'s own `at` - a
  projection field, no schema change - so the look-back can name today's.
- The phone records which nudges fired (Android, in its own preferences) and
  which one opened the app, and writes `NudgeHeard` on the next open. A nudge
  that fired while the app was never opened again is reported late, not lost.
- **It forecloses**: a streak of mornings, a mood graph, a mood score, a
  "you've been low 4 days" line, and any nudge kind that is not in the list
  above without a new ADR.
- A brief needs the app to have planned the day; with the app unopened for
  days, the brief Android shows is the one planned at the last open. The
  engine-less op (M19) and the widget (M21) are where that improves.

## Revisit when

- Readers turn Ward off in the first week: the brief is the wrong length or
  the wrong hour.
- The limit sits at 1 for nearly everybody: the helpful kinds are not
  helpful, not the limit too low.
- A reader asks why Ward stopped: the pause sentence did not reach them.
- The AI step (ADR-0137) lands: it may reword these sentences, never decide
  them.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

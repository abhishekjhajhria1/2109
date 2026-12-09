# ADR-0201: A course carries its exam date, and revision is spread back from it

- **Status:** Accepted - 8 Dec 2026. Step 3 of
  `docs/plans/2026-12-08-goldmine.md`; **built, not run on a phone**.
  Schema 39 to 40 (a widening).
- **Date:** 2026-12-08
- **Deciders:** the owner, who asked to *"make college students super
  excellent and highly performative and let them do everything"*
  (`dec-goldmine`, 8 Dec 2026); the builder, for the shape below.

## Context

Students in India are judged by semester exams, and most cram for them.
The evidence is in `docs/memory/research/2026-12-08-goldmine-needs.md`
§S3:

- Practice tests and spaced practice are *"of high utility"*, and rereading
  and underlining *"of surprisingly low utility"* (Dunlosky et al., 2013).
- NCRB's 2024 report names exam failure as the main cause in 1,071 deaths
  under 18.
- The Supreme Court's 2025 guidelines ask for *"structured academic
  planning"*.

Saekhi already spreads study back from one competitive exam (GMAT, GRE,
CAT) through its concept library. A college course has none of that. Before
this ADR, `CourseSet` held a course's name, credits, attendance line, target
and grade points, but no exam date. So the planner had nothing to plan
back from.

Four places write `CourseSet` today, and each rewrites the whole course:

1. the course sheet;
2. a timetable kept from a photo (ADR-0146);
3. a quarterly import (`quarterly.rs`);
4. the offers in `ready.rs`.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **Widen `CourseSet` with `exam_at`** (the plan's and the research's first wording) | One op per course; the sheet edits it with the rest | Every one of the four writers must carry a field it does not know. One that forgets, such as a timetable kept again, quietly clears the date, and the revision plan vanishes with nothing in the diff to blame |
| **A new op, `CourseExamSet { course, at }`** | No writer of `CourseSet` can clear it. It follows the precedent of `MarkRecorded` and `ClassMarked`, which are their own ops for the same reason. Clearing it is the same op with `at: None` | One more op kind |
| A task named "Physics exam" with a due date, read by its title | No schema change | Parsing a title for meaning is the trap ADR-0192 refused for meetings. A renamed task would silently stop the plan |
| Ask the reader for a revision plan by hand | No inference | That is the planning work the reader came to be spared |

## Decision

1. **`OpKind::CourseExamSet { course, at: Option<Timestamp> }`**, a widening
   at schema 40.
   - `at` is when the course's next exam begins, at local midnight when no
     time was said.
   - `None` clears it.
   - It is folded into `Course::exam` in the life projection.
   - It is ignored for a course the log does not know, as `MarkRecorded`
     is.
   - A dropped course keeps the date, which is still there if the course
     comes back.
2. **Revision is spread back from the date** (`crates/core/src/revision.rs`),
   for every course kept as a class with an exam ahead.
   - It starts **14 days** before the exam, or **21 days** for a course of
     4 credits or more. A target further off adds 7 days: the rest needs
     more than 75%, as `life::standing` already says.
   - Each day has one session: 30 minutes up to 2 credits, 45 minutes for
     3, and 60 minutes for 4 or more. A far-off target adds 15.
   - **In the last 7 days the session is practice questions, not
     rereading**, as Dunlosky's review says, and the block's line says so.
   - The exam day itself and anything after it have no revision.
   - **At most 3 sessions a day**, nearest exam first. Past three, the day
     is nothing but revision, and later sessions would be cut at bed
     anyway.
3. **A new `BlockKind::Revise`** (wire `"revise"`) carries the course.
   - It is study: `studies()` is true, so Study mode offers itself as it
     does for review and learning (ADR-0128).
   - It is placed after the path's learning and before practice, with the
     same limits as study (the reader's rules, work hours, bed).
   - It has no tick and no *Start*, exactly like a Learn row with no
     concept. Knowing a session was done is not part of this ADR.
4. **Ask takes the date** from words such as *"Physics exam on 12 Jan"*,
   *"my maths end sem is on the 15th"* or *"DBMS paper on Monday"*.
   - The words need a course the reader already has, named whole, an exam
     word, and a date.
   - The date is offered as a deed is. Nothing is written until the tap.
   - *"How many days to my exam?"* also answers with each course's exam
     ahead.
   - The wire carries the date as `exam_ms` on each course, and
     `life_op("course_exam", {course, at_ms})` builds the op, for the
     course sheet once its date row is drawn.
5. **No readiness score**, and no prediction. The plan says what is next
   and why (research rule).

## Consequences

- A student who has said their date sheet sees revision on Today from two
  or three weeks out. Nothing else needs setting up.
- Each course's date is one op, so it travels to paired devices and comes
  back on a restore.
- The course sheet does not yet show or edit the date. Ask sets and moves
  it. A date row on the sheet is drawn for the owner first.
- **What it forecloses:** a course has one exam date at a time. A midsem
  and an end sem are set one after the other: after the midsem, the reader
  says the end sem's date. Two exams of one course at once would need a
  list, so a new op.
- The plan does not adapt to a session skipped, because a session done is
  not recorded. The same amount is placed every day of the window.
- Revision blocks count against the room the day has before bed, like any
  study. Three exams in one week can crowd a day. `place` cuts at quiet
  hours, so the last session may not fit; the plan never goes past bed.

## Revisit when

- Students in the closed test say the window is wrong (too early, too
  late, too much).
- A reader asks to tick a revision session: record it, and let the window
  adapt.
- Date sheets arrive as photos often enough to read them: one sheet sets
  every course.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

# ADR-0209: Day one in four pages

- **Status:** Accepted
- **Date:** 2026-12-09
- **Deciders:** The owner, Abhishek. Day one was drawn first (`q-day-one-drawing`, https://claude.ai/artifact/2zxrFShr6xSGXs3wsEs4fi). On 9 Dec they answered the drawing's three questions: *"Yes, four pages (Recommended)"*, *"Keep it in day one (Recommended)"* and *"Keep them as written (Recommended)"*. Claude built it.

## Context

Day one was the last screen in the old look (M7 of the simple-first plan).
It still used `Skin.of`, `Palette`, `Typo.`, `AppRow`, `Ledger` and
`Capsule`, and the shell turned its paper band off while it was up, so the
first screen a reader met looked different from every screen after it.

It also asked one question to a page (ADR-0156): what fills your days, what
are you studying, what would you like to learn, the gym, sleep, and then
whether the phone may fill in the rest. That is up to six pages for someone
new, and the count changed with the answers (ADR-0185 made it 4 or 5). At
the end it dropped the reader on Today without saying what Saekhi would do
with what they had said.

The owner asked for the drawing before a build, as they do for any new look.
The drawing put day one on four pages, kept the setup choice inside it, and
gave the last page three lines in plain words of what Saekhi will do. The
owner said yes to all three.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Restyle the six pages in paper and change nothing else | Least change | Six pages, a count that moves, and still no word on what happens next |
| **Four pages: days; what you study and would get better at; sleep and the gym; your Today with three lines** (chosen, as drawn) | A fixed *N of 4*; related questions together; the last page shows the setup and says what Saekhi will do | Page 2 and 3 are longer; with the gym kept, page 3 scrolls a little at normal text size |
| Three pages, Today's setup left to Edit Today | Shorter | The owner chose to keep the setup in day one |
| The three lines worded on the phone | No core change | Wording from data belongs in the core (rule 3); the phone would hold a second copy of what the core knows |

## Decision

1. **Four pages, always counted *N of 4*.**
   - **1, What fills your days?** Studying, Working, Both, Something else, as
     full-width tiles. It is the one required answer: a tap writes `days` at
     once (as ADR-0185), and Continue waits for it. There is no Skip.
   - **2, What are you studying?** Courses, as rows with a field (commas
     split them into one `CourseSet` each), and *An exam or roadmap*, which
     opens the roadmaps. Under them, *Anything you want to get better at?*:
     skills, from their own field. **For Working or Something else the
     sentence is that second question alone**, with a *A roadmap* pill, so a
     working person keeps the roadmap they could pick before. Each added
     thing has a × that writes the existing take-back: `CourseSet` or
     `SkillSet` with `dropped: true`, or `Brain.dropExam`. Continue adds
     whatever is still typed in a field, so nothing typed is lost.
   - **3, When do you sleep, and train?** Sleep is *Around the same time* (with
     bed and waking times) or *It varies*; the gym is days a week, then a part
     of the day. Both are written on Continue (`SleepSet`, `ExercisePlanSet`,
     the same fields and windows as before); Skip writes nothing. **While sleep
     is not *Around the same time*, a block offers to let the phone learn it**:
     *Your sleep* from Health Connect and *Your calendar*, only when each event
     starts and ends, each with its own *Allow*. Each Allow writes its own
     consent op and then shows the phone's own prompt (rule 4); one never
     triggers the other.
   - **4, Here's your Today.** The four setups as tiles, the selected one the
     core's (`setup_for(days)` until the reader chooses). A tap on another
     writes `TodayComposed` through `writeToday`, the same function Edit Today
     now uses, so there is one way to write a setup. Then *What Saekhi will do*
     and three lines. *Open Today* ends day one; it is the only thing that
     does.
2. **The core words the three lines** (`start::lines`, served as
   `StartDto.lines`). They are always three, and each clause appears only if
   its answer was given:
   - *Plan each day around {up to two courses, then "and N more" / your
     roadmap / what you add}*, plus *and keep {bed} to {wake} quiet* with a
     fixed night.
   - *Remind you at the right moment*, plus *and move a {gym} {morning /
     afternoon / evening} you miss* with an exercise plan.
   - *Keep {your study, and up to two skills} going, a little at a time*, or
     *Keep what you add going, a little at a time*.

   The exam's display name lives in content, not in the core, so the line says
   *your roadmap*. Times are 24-hour, as the pills show (`ready::clock`, now
   `pub(crate)`); lists are joined by `about::listed`, now `pub(crate)`.
3. **Each setup's line is the core's too**: `SetupDto.said`, its first three
   sections by name (`today::setup_said`), e.g. *Due soon, Timetable, Get back
   to*.
4. **Day one is paper.** The shell's paper set includes `Dest.today` during
   day one, so the paper band draws under the clock. `begin.dart` left the
   old-look list in `one_look_test`.
5. **The *topic of my own* route is gone from day one.** It was not in the
   drawing. Topics are still added in Grow.

Supersedes ADR-0156's one question to a page and its closing *Let your phone
fill in the rest?* page, and ADR-0185's count of 4 or 5. Everything else in
both stands: the questions asked, `DaysSaid`, and that only the first answer
is required.

## Consequences

- One look from the first screen on. The old look's last screen is converted;
  deleting the old look is the next, separate step.
- The phone asks for sleep and calendar access only when the reader taps
  *Allow* for that one, on the page where the schedule is asked about, rather
  than both together on a page of their own.
- `StartDto` gained `lines` and the composition's setups gained `said`. Both
  are additive; there is no op change and no schema change (still 42). Both
  `libbrain.so` files, the host library and the extension's wasm were rebuilt
  and stamped.
- A `bell` glyph was added for the second line.
- The walks drive the new labels (*Skip*, *Open Today*), type into a field by
  its hint (`Walk.typeInto`), and read the real core's lines on page 4.
- 12 goldens re-recorded for page 1, and 9 new ones for pages 2 to 4.
- **Forecloses** a day one that asks the gym and sleep on separate pages,
  and a closing page that asks for both grants at once.

## Revisit when

- A reader on a phone misses that page 1 scrolls at 200% (the tiles start
  below the first screen there).
- The owner wants the exam's own name in the first line - then the core needs
  the exam names, which today come from content.
- Readers often take a thing back with × on page 2 - then adding may be too
  easy to do by accident.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

# ADR-0023: Choosing an exam, and taking one back

- **Status:** Accepted
- **Date:** 2026-08-30
- **Builds on:** [ADR-0003](0003-shared-concept-dag-exam-overlays.md) (shared DAG,
  per-exam overlays), [ADR-0014](0014-widening-the-schema.md) (how a variant is
  added), [ADR-0021](0021-content-is-loaded-not-logged.md) (content is loaded)

## Context

`ExamChosen` was in the op schema from the first version. Three things were
true about it at once:

- The picker that writes it did not exist on any surface.
- `Readiness` counted it, for one ladder rung, and exposed nothing.
- `Session::scope()` — the input to the roadmap, the census denominator, and
  the map's untouched remainder — read `self.studying`, a field only a builder
  could set and only tests ever did.

So the scope was empty for every real reader, and every screen built on it was
correct and permanently blank. The Path tab shipped as a working screen with no
data path into it, which is worse than an unbuilt screen: it looks finished.

The content bundle had the matching hole. `ContentDto` carried concepts, edges
and cards; `SyllabusSet` — the type ADR-0003 is about — was never constructed
from a file. The graph shipped with no opinion about any of it.

Two decisions were needed: where the weighting lives, and whether a choice can
be undone.

## Options considered

### Where the weighting lives

| Option | Pro | Con |
|---|---|---|
| A separate `syllabus-*.json` per exam | Small files; one exam can be republished alone | Two files that must agree about concept ids, and nothing checks that they do. The failure is silent: an exam weights a concept the graph does not have and it sits at the top of Path forever with nothing behind it |
| Weight on the concept itself | One place per concept | Collapses the two types ADR-0003 exists to keep apart. A concept is exam-agnostic; a weight is one exam's judgement, and there are three |
| **An `exams` block in the same bundle** | One file, one load, and `every_weighted_concept_is_one_the_graph_actually_has` can assert across both halves | The bundle grows, and republishing one exam republishes all of them |

### Undoing a choice

| Option | Pro | Con |
|---|---|---|
| Nothing — a choice is permanent | No schema change | Somebody who taps CAT by mistake carries 48 concepts of somebody else's syllabus forever. The only escape is deleting the log |
| `ExamChosen { exam, active: bool }` | One variant | Old builds decode `active` as missing and read a drop as a *choice* — the inversion of the intent. A field change also demands a rewriting migration for every op already written |
| **`ExamDropped { exam }`** | Old ops unchanged; the log reads as what happened; `Change::Widens` covers it exactly | One more variant, one more schema bump |

## Decision

1. The content bundle gains an optional `exams` block: an id, a display name
   the core ignores, and a weight (plus optional past-paper frequency and
   formats) per concept. `load_content` builds a `SyllabusSet` from it and sets
   it on the session, the same way it already sets the graph and the deck.
   Absent, a bundle loads exactly as before — every published bundle predates
   this, and none of them should be stranded on a version check.

2. `OpKind::ExamDropped { exam }` joins the schema. `SCHEMA_VERSION` goes to 6
   with a `Change::Widens` step, per ADR-0014.

3. `Session::exams()` reads the log first — every `ExamChosen` not since
   dropped — and unions in whatever `studying()` set. `scope()` is defined in
   terms of it. This is the whole fix: one accessor that did not exist.

4. **A dropped exam does not un-light anything.** The concepts it contributed
   keep their temperature, their cards and their history. Nothing about what
   somebody learned became untrue when the reason for learning it changed; only
   the scope narrows, and with it the plan and the census.

5. The picker reads exam **names** from the bundle directly, not through the
   core, exactly as the app already reads concept titles (`app/lib/content/syllabus.dart`).
   The core renders nothing and should not grow a display string it would only
   carry around.

### Why the census denominator moved too

`census_of` measured against `graph.len()`. A GMAT Focus reader would have had
eight geometry concepts counted as untouched syllabus permanently — an exam
they are not sitting, telling them they are further behind than they are. It
now measures against the scope when there is one, and the whole graph before an
exam is chosen, which is the honest reading in both cases.

## Consequences

- Path, the census bar and the map's remainder all become functions of a
  choice the reader can make and change.
- `shares` on the picker is a set intersection over syllabi, so
  *"you have already covered 40 of these"* is either true or the content is
  wrong. There is no similarity heuristic to drift.
- The bundle is now the single artefact a syllabus update ships: concepts,
  edges, cards and weights together. One fetch, one load, one version.
- A reader on an old build who receives an `ExamDropped` op over sync gets the
  loud refusal the version guard exists for, rather than silently keeping an
  exam they dropped on another device.

## Revisit when

- A fourth exam makes the single bundle large enough that the phone's first
  load is measurable. The split is then per-exam files with a manifest, and the
  cross-file assertion has to move into the build rather than the test.
- Somebody needs to sit one exam's *section* rather than the exam — a CAT
  candidate doing only DILR. Scope would then be a filter over the syllabus
  rather than a union of whole ones, and `ExamChosen` would need to name it.

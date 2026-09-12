# ADR-0055: Following several paths, and paths from the server

- **Status:** Accepted — core and surfaces built 11 Sep 2026; §4's per-path
  fetch built 12 Sep 2026 (`fetchCatalog`, `fetchPath`, `CoreHostState.follow`)
  and proved against a real HTTP server in `app/test/updates_test.dart`. **Not
  yet run against the real database**: no Supabase project is configured in
  this build, so every call returns before it starts
- **Date:** 2026-09-11
- **Deciders:** the user — "we will feed the roadmap from our server or db as
  per path user choose to follow either a single path or multiple" — and, on
  being asked, "ship them as the offline floor"
- **Builds on:** [ADR-0003](0003-shared-concept-dag-exam-overlays.md) (one DAG,
  exam overlays), [ADR-0021](0021-content-is-loaded-not-logged.md),
  [ADR-0023](0023-choosing-an-exam.md), and the content database in
  `db/schema.sql` (commit faf14f5)

## Context

Two things were true at once, and the product said neither.

**The core already followed several paths.** `ExamChosen` and `ExamDropped`
fold into `Readiness::exams_chosen`; `SyllabusSet::merged_scope` gives a reader
on two exams one plan, with the heavier weight winning where they disagree. A
reader could follow GMAT and GRE and get one spine and one queue. But nothing
on a screen said so. Path read "Toward GMAT Focus · 1 of 41 held" with no way to
see the second path's progress, no step said which path wanted it, and the
roadmap sheet's own comment claimed there was no way to drop a path — "un-
choosing an exam is a real op nobody has designed yet" — when `ExamDropped` had
existed since ADR-0023.

**The phone asked the server for everything.** `updates.dart` listed every
bundle and fetched any whose hash changed. That keeps corrections flowing, but it
is shaped wrong for a catalogue that grows: a roadmap written this morning is
only reachable if its bundle is fetched whether or not anybody on this phone
follows it, and there is no notion of "what does *this* path need".

## Decision

### 1. One plan, and each step knows which paths need it

`Roadmap::for_paths` annotates every step with the followed exams that test it
(`Step::paths`, from `SyllabusSet::covering`). It is a separate step from
`Roadmap::build` on purpose: **which paths want a concept changes what a step
says, never where it sits**, and a test holds the order identical with and
without it.

### 2. Each path reports its own standing

`Session::paths` returns one `PathStanding` per followed path whose syllabus is
loaded: total, lit, held, due, when it was last touched, and its own exam date.
A path whose content has not arrived yet has **no row** rather than an empty
one — it tests nothing until it is here.

Exam dates become per path: `Companion::goal_for` folds every `GoalSet` by exam.
`exam_date` keeps its meaning (the most recent date named for anything), so no
single-path behaviour moves.

The syllabus carries its display name (`Syllabus::named`), read from the same
`name` field the surface already reads, for the reason concept titles moved into
the core in ADR-0026: the core now writes sentences that name a path.

### 3. Following is a toggle, and dropping is offered

Every row in the picker toggles. `ExamDropped` has been in the schema since
ADR-0023 and no screen offered it; now it is the second tap on the same row.
Nothing learned is lost either way — only the scope narrows.

### 4. Fetch by bundle, choose by path

The database becomes the **catalogue** — `roadmap_catalog`, one row per roadmap
with its name, blurb, shelf, size and the version of the bundle it lives in —
and the phone fetches the content for the paths it follows.

The unit fetched is still **the bundle**, never a partial one. The core
validates a bundle as a graph (a cycle across two files is detectable only when
both are loaded), so a path's content is "the bundles its concepts and their
prerequisites live in", resolved by `path_bundles` in the database, not a subset
stitched together on the phone.

- **The shipped roadmaps stay in the app** as the offline floor (the user's
  answer). Day one needs no network.
- **A path the reader just asked for loads at once.** Corrections to bundles
  already held still wait for the next launch (the rule in `updates.dart`), so
  nothing reshuffles under a reader part-way through a review. The difference is
  consent: somebody who tapped *follow* asked for the change.
- **Offline, a server-only path is followed anyway** — the op is written — and
  its row says it downloads when the phone is online. Everything already held
  keeps working.
- **Nothing identifying is sent.** Fetching a syllabus names the bundle, never
  the reader or what else they follow.

## Consequences

- Path draws one track per followed path and one spine; every step can say
  "both", "GRE" or "GMAT".
- A roadmap added to the database is followable on a phone the same day, with no
  app update, and a phone downloads only what its reader follows beyond what it
  shipped with.
- The picker's "no remove" comment was wrong and is gone.
- `brain_roadmap` answers `paths` and each step's `paths`; old surfaces ignore
  both.

## What was considered and rejected

**Per-path queues** — a review session per path. Rejected: the forgetting curve
does not know about exams, and a card due is due whichever path wanted it.
Splitting the queue would make a shared concept due twice or never.

**Fetching concepts rather than bundles.** Smaller, and wrong: the core would be
asked to validate a graph whose other half it has never seen.

**Server-only content.** Rejected by the user in favour of the offline floor,
and it would have made day one depend on a network the rest of the design
never needs.

## Revisit condition

When the shipped bundles become large enough that the offline floor costs a
meaningful share of the install, ship a smaller floor (the exams) and fetch the
rest — the mechanism here already supports it.

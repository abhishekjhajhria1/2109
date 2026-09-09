# ADR-0052: The syllabus leaves software

- **Status:** Accepted
- **Date:** 2026-09-08
- **Deciders:** the user, pointing at eight open-source curricula and asking for
  the theory in them to be rewritten into new roadmaps
- **Builds on:** [ADR-0003](0003-shared-concept-dag-exam-overlays.md),
  [ADR-0034](0034-prose-in-the-content-bundle.md),
  [ADR-0045](0045-a-roadmap-concept-carries-prose.md)

## Context

Eight repositories were handed over as source material:

| Repository | What it is |
|---|---|
| `Kingston802/ElectricalEngineeringResources` | A topic map of electrical engineering |
| `Artoriuz/OSEE` | An open-source EE degree, ordered by semester |
| `nilbuild/developer-roadmap` | 93 role and technology roadmaps |
| `jwasham/coding-interview-university` | A CS interview curriculum |
| `yangshun/tech-interview-handbook` | Resume, behavioural, algorithms, negotiation |
| `yangshun/front-end-interview-handbook` | HTML, CSS, JavaScript, DOM |
| `mtdvio/every-programmer-should-know` | Falsehoods, numbers, strings, time, latency |
| `trimstray/the-book-of-secret-knowledge` | A catalogue of diagnostic tooling |

**Four of the eight are already covered.** The 18 concepts in `dsa` are
coding-interview-university's data-structures and algorithms sections; the
`interview` roadmap in `skills.json` is the tech-interview-handbook; the
front-end handbook is `frontend` plus `js-ts`; and most of
every-programmer-should-know is spread across `cs`, `net`, `hld`, `lld` and
`security`. Rewriting any of them would have produced a second concept with a
name a first one already had, which
`no_two_concepts_are_called_the_same_thing` refuses outright.

**Three territories were genuinely absent**, and one of them was a whole
discipline. There was not a single concept in this syllabus about a circuit.

## Decision

**Two bundles, thirteen roadmaps, 113 concepts, 226 cards.** Not copied — the
repositories supplied the *ordering* and the *scope*, and every sentence of
prose was written for this app, stating a finding rather than defining a term.

### `content/hardware.json` — ten roadmaps, 92 concepts, a new shelf

Circuit analysis, analog electronics, digital logic, signals and systems, DSP,
control systems, power and machines, radio and electromagnetics, PCB design,
embedded firmware. The ordering is OSEE's six-semester spine; the topic
selection is the union of that and the resources repository's areas.

They share one graph rather than being ten islands: `circuits` sits under
`analog`, `signals` sits under both `dsp` and `control`, and `pcb` and
`embedded` depend on nearly everything above them. That is ADR-0003 doing the
same work it does for GMAT, GRE and CAT — 92 concepts serve ten roadmaps that
would otherwise have needed far more.

**The shelf is `Hardware and electronics`**, the seventh, drawn below `Systems`
in `_shelfOrder`. Below rather than at the end: somebody who came for software
should not scroll past ten roadmaps about circuits, and somebody who came for
circuits is looking for a heading rather than scanning for a half-remembered
name.

### `content/hard-won.json` — three roadmaps, 21 concepts

- **Sharp edges** — floating point, money that is not a float, integer
  overflow, what a character is, time as a political quantity, endianness,
  randomness, collation. This is every-programmer-should-know's falsehoods,
  numbers, strings and time sections, none of which this syllabus had.
- **Diagnosing a live system** — bisection, the four signals, reading a
  process, flame graphs, packet capture, DNS, TLS, logs, postmortems. The book
  of secret knowledge is a catalogue of tools; this is the method those tools
  serve, which is the part that survives the tools.
- **Information theory** — entropy, source coding, channel capacity,
  redundancy.

### Weights are not uniform, on purpose

`known-traps.md` records that every concept in `skills.json` is `core` with
`papers_in_ten: 8`, and that this stops being honest the moment a roadmap grows
optional material. Ten-concept roadmaps do have optional material, so these
bundles band it: `core` (8), `common` (5), `occasional` (3). Root locus and
state space are `common` in `control`; DFM is `common` in `pcb`; propagation
and EMC are `common` in `rf`.

### `information` is mostly an overlay on `curious.json`

Four of its eight concepts are the `world/signal/…` set — Information,
Compression, Encryption, Error correction — already declared in `curious.json`.
They are **weighted, not duplicated**, because a concept is global and a second
concept called Compression would split one reader's history across two stars.

This makes an old claim false, and the claim was corrected rather than left
standing: the comment in `_bundledContent` said `curious.json` concepts were
"in every graph and in nobody's syllabus". Four of them are now in one. The
bundle still ships no `exams` block of its own, which is what actually made it
the curious half; the overlay lives in the file that wanted it.

## Consequences

- **51 roadmaps, 460 concepts, 701 edges, 920 cards.** Every concept in every
  bundle carries an `explanation`, which was the largest content gap in the
  project when ADR-0045 recorded it.
- Both files are registered in `_bundledContent` and copied to `app/content/`.
  `every_bundle_in_the_directory_is_one_the_app_actually_loads` and
  `the_content_the_app_ships_is_the_content_these_tests_read` require both.
- The `requires` graph is still a DAG across all eight bundles concatenated,
  which is what `everything_this_build_ships_loads_as_one_graph` checks. The new
  edges include ones that point *into* older bundles — `tech/net/dns` now
  requires `tech/diag/name-resolution`, `tech/cs/encoding` requires
  `tech/edges/unicode` — so the ordering of two existing roadmaps changed.
- `db/seed.py` and `db/push.py` glob the directory and need no edit. **Neither
  was run**: this machine has no Supabase credentials, so the database is now
  behind the files by two bundles.
- 722 Rust tests pass, clippy is silent at `-D warnings`, the three extension
  harnesses pass, and `flutter analyze` and 57 Flutter tests pass. **None of
  this was seen on a device** — no emulator was run for this change.

## What is still owed

**The database.** `bundle_json` does not have these two files, so a reader
taking content from the server gets six bundles and a reader on a fresh build
gets eight. That is the mechanism working as designed — the server supersedes
file by file and a bundle it lacks falls back to the shipped copy — but it
means `dumped_bundles` cannot be run against a database that matches until
`db/push.py` has been.

**Golden shots.** The picker has a seventh shelf and 51 rows; no golden was
regenerated, because none of the committed shots draw the shelf list at a length
where the new one changes the frame. If one does, it is a regeneration and not a
fix.

**The rest of the developer-roadmap list.** Java and the JVM, C and systems
programming, game development and engineering management are all absent and all
defensible. They were left out because they are role catalogues rather than
theory, and this change was scoped to material that could be rewritten into
findings rather than into lists of technologies.

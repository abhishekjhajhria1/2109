# ADR-0060: The camera had never seen day one

- **Status:** Accepted — built 12 Sep 2026
- **Date:** 2026-09-12
- **Deciders:** Part 14's claim that "no empty state has been designed", which
  was wrong about the design and right about the photographs
- **Builds on:** [ADR-0058](0058-the-sky-is-the-path.md),
  [ADR-0043](0043-next-means-not-yet-learned-and-is-said-once.md)

## Context

Every empty state in this app is designed and commented. `arrival.dart` is built
from what the core actually answers on an empty log; `you.dart` says an empty sky
on day one is an honest empty sky; Path draws an absent band rather than an empty
one. Part 14 was wrong about that.

What was true is that **no camera had ever pointed at day one**. `day-one.json`
was loaded by the camera and only its `exams` list was ever read — for the
arrival picker and the first-start question. Today, Path and You were shot
exclusively from `week-in.json`, a reader with three concepts lit.

Two things had gone stale behind that, and neither could fail a test:

- **The fixture was written when the content held 29 roadmaps. The app ships
  51.** So the one screen every reader sees first was photographed with
  twenty-two of its rows missing. The fixture is valid, the screen is correct,
  and the camera was pointed at a syllabus nobody has.
- **ADR-0058 added `headline_kind` to `brain_today` and nothing regenerated the
  fixture**, so its `today` block still led with `"10 cards due."` — a headline
  the core had stopped producing.

And a fixture with no generator is a fixture that is wrong and cannot be told so.

## Decision

### 1. The picker's rows are read off the shipped bundles

`_shippedStandings()`, beside the `_shippedWorld()` that has been read that way
since ADR-0036 and for the same stated reason: a fixture world is a picture of a
syllabus nobody has. There is no second copy left to drift from.

### 2. Day one has a generator

`cargo run -p brain-wire --example day_one` prints the whole fixture, in the
idiom `a_note` established. **Day one is not an empty log** — an empty log is
the arrival screen. It is the state one tap later: every shipped bundle loaded,
GMAT Focus followed, nothing done. The instant is fixed, so the file is the same
bytes every time it is generated.

### 3. Today, Path and You are photographed there

Three combinations each, the same three the first-start question uses.

### 4. A headline says which concept it is about

`Session::lead` returns `about: Option<ConceptId>`, carried to the surfaces as
`headline_concept`.

The day-one photograph is what found this. Today led with the gateway sentence
*"Integers next: 38 concepts stand on it."* and the first row of `Next`,
directly beneath it, was *"Integers — opens 38"*: the same fact, in the two most
expensive places on the screen, for every reader on the day they arrive. Today
already drops from `Next` whatever the diagnosis named, and this is that rule
with a second source.

**The core says which concept, rather than the surface inferring it.** Taking
`next_to_learn.first()` would have been right today and silently wrong the first
time `lead` chose differently, and reading the concept out of the sentence is
what ADR-0058 refused when it added `headline_kind` for exactly this reason.

## Consequences

- 22 goldens change and 9 are new. The arrival screen now photographs 51
  roadmaps, and Today photographs a reader on their first morning.
- `week-in.json` was already exposed to the same duplication and predates the
  generator. **One field was added to it by hand and the file says so**, along
  with why the value is not a guess and what to do instead when a generator for
  that state exists.
- The gateway headline built in ADR-0058 is now visible in the record, on the
  screen it was designed for.

## What was considered and rejected

**Filtering on `next_to_learn.first()` in Dart.** No core change, no fixture
regeneration, and wrong the moment the core's ordering and its headline choice
diverge — a defect that would present as a missing row and blame the wrong file.

**Regenerating `week-in.json` too.** Nobody recorded which seven cards were
reviewed to produce it, so it cannot be reproduced, and inventing a new week-in
reader would move dozens of goldens for no gain.

## Revisit condition

When a second fixture needs a generator — at which point `day_one.rs` should
become one example that emits every fixture, rather than a family of examples.

## What day one still shows, unfixed

Photographed and deliberately not changed here, because each is a design
decision rather than a defect:

- **Path leads with `00`** in the display face — the largest thing on the screen
  is a zero on the morning a reader is most likely to leave.
- **You's controls read as labels until something is chosen.** With no routine
  set, no word in *When, roughly* or *How long* carries the chosen rule, so on
  day one the row does not read as a control at all.
- **The sky runs behind the word "You"**, which ADR-0058 fixed on Today's date
  and not here, because until now nothing had drawn 41 rings under that title.

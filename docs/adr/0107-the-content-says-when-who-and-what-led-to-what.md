# ADR-0107: The content says when, who, and what led to what

- **Status:** Accepted — 5 Oct 2026, with ADR-0106. The content keys and the
  tools' checks of them (§1-§3, §6, §7) ship with the first wave; the core
  queries (§4, §5) follow it
- **Date:** 2026-10-05
- **Deciders:** the owner (*"how things evolved, what affected what, how
  things and development can be related to older things or line of any
  books ... also plan how to improve the rust core as per this"*, 5 Oct
  2026), with Claude
- **Builds on:** [ADR-0003](0003-shared-concept-dag-exam-overlays.md),
  [ADR-0034](0034-prose-in-the-content-bundle.md),
  [ADR-0073](0073-health-data-is-an-argument-and-never-an-op.md),
  [ADR-0091](0091-the-atlas-is-laid-out-by-what-stands-on-what.md),
  [ADR-0103](0103-tasks-and-a-day-the-core-plans.md)

## Context

ADR-0106 asks the syllabus to say things it has no words for:

- **When.** *How the World Got Here* and *The Library* are about order in
  time, and a concept carries no date.
- **Who.** A work has an author and a year; a discovery has a paper. A
  concept carries neither.
- **What led to what.** The printing press led to the Reformation; Euler's
  theorem led, two centuries later, to RSA. That is not `requires` - nobody
  must understand the press before the Reformation - and it is not
  `example_of`. The four edge kinds cannot say it.
- **What a district is called.** The Atlas and Curious name districts from
  their ids, and Curious's eight areas are a list in `curious.dart` (lines
  42-49) - so ten new areas of How things work would be invisible until an
  app update, and the surface owns a fact about the syllabus, which rule 3
  forbids.

And the owner wants the second brain to *suggest*: what to do now, and what
to learn next.

One fact about the loader decides how all of this can be added, and it was
read on 5 Oct 2026 rather than assumed: `ContentDto` and every struct under
it are plain `serde::Deserialize` **without `deny_unknown_fields`**, so a key
an old build has never heard of is ignored - but `load_content` **refuses the
whole bundle on an unknown edge kind** (`crates/wire/src/lib.rs`, the `match
edge.kind`). A new kind inside `edges` would take every bundle that used it
away from every phone not yet updated.

## Options considered

| Option | Pro | Con |
|---|---|---|
| A fifth edge kind, `led_to`, inside `edges`, and `format: 2` | One list of edges | Every phone on an older build refuses those bundles whole - the format bump the README says to spend only when an old build would be *wrong* |
| Influence written into `explanation` prose | No change at all | Nothing can query it, draw it, or ask the core how two things connect |
| **New keys the loader ignores today: `lineage` beside `edges`, optional fields on a concept, a `districts` block** (chosen) | An older build loads the same bundle and is merely poorer; nothing is bumped | Two lists of edges, which every tool has to know about |

## Decision

### 1. Districts are named by the content

```json
"districts": [
  { "prefix": "world/phone", "title": "Your phone", "curious": true, "order": 3 },
  { "prefix": "math/number", "title": "Number" }
]
```

The core keeps a district registry: its title, whether it is an area of
Curious, and the order Curious shows it. **Curious asks the core for its
areas** and `curious.dart` loses its list; the Atlas labels a district by
its title, falling back to the id as today. A prefix named twice across
`content/` is refused, like a title.

### 2. A concept may say when, who, and what kind of thing it is

```json
{ "id": "works/india/arthashastra", "title": "Arthashastra",
  "when": { "from": -300, "to": -150, "approx": true },
  "sources": [ { "title": "Arthashastra", "by": "Kautilya", "kind": "book" } ],
  "facet": "work" }
```

- **`when`**: years, negative before the common era, a range or a single
  year, `approx` when a historian would say *c.*
- **`sources`**: the work, paper, law or standard behind it: `title`, `by`,
  `year`, and `kind` (`book`, `paper`, `law`, `standard`, `talk`, `site`).
- **`facet`**: `idea`, `theorem`, `problem`, `work`, `discovery`, `event`,
  `practice` or `place`. A surface may draw a work differently from a
  theorem; the core never schedules by it.

All three are optional, checked at load when present (a `when.to` before its
`from`, an unknown facet: refused, naming the concept), and invisible to an
older build.

### 3. `lineage`: what led to what

```json
"lineage": [
  { "from": "story/knowledge-engines/printing-press",
    "to": "story/knowledge-engines/reformation",
    "why": "Cheap pamphlets let Luther's theses cross Germany in weeks." }
]
```

- It means **`from` led to `to`** - an influence in time, not a
  prerequisite. It orders nothing on the Path and never pulls a download:
  across bundles it travels as a border (`borders.json`), the far end as a
  name, exactly as `part_of` does today.
- **`why` is required**, one sentence: a link nobody can explain is a guess.
- When both ends have a `when`, `from` may not begin after `to` ends - an
  influence cannot run backwards in time - so a lineage cannot loop.
- A line from a book leading to a later idea is a lineage from the work
  (`facet: work`) to the idea, with the line in `why` only if the work is in
  the public domain (ADR-0106 §4).

### 4. What the core can now be asked

Each is a pure query over the graph and the reader's own ops, a wire DTO, a C
export and a WASM method compared byte for byte by the parity test:

| Query | Answers | Used by |
|---|---|---|
| `lineage(concept)` | What led to it and what it led to, nearest first, with each `why` and `when` | The concept page: *Came from* and *Led to* |
| `timeline(path)` | A roadmap's dated concepts in time order, undated ones left out | A time view of The Library and How the World Got Here |
| `bridge(a, b)` | The shortest explained chain between two concepts across every edge kind and lineage, six steps at most, each step its sentence: *Euler's theorem → RSA → TLS → a UPI payment* | *How is this connected to that?*, and the owner's "what affected what" |
| `common_ground(path, path)` | Concepts both weight, edges between them, same-name pairs - what `tools/links.cjs` measures, as an answer the app can draw | The roadmap sheet: *shares 12 with what you follow* |
| `doors(concept)` and `deeper(concept)` | The Curious pages that show a concept at work, and the deep concepts a page shows | ADR-0106 §3, both directions |
| `curious_areas()` | §1's areas, in order, with how many pages each has and how many the reader has seen | Curious, instead of its own list |

### 5. The second brain suggests, and says why

Two new queries, both pure, both taking every signal as an argument
(ADR-0073), neither writing an op:

- **`interests(now)`** - what the reader keeps coming back to, from their own
  doing inside Nogging only: captures and shares the core filed against
  concepts (ADR-0102), pages read in Curious, notes, highlights. It ranks
  the districts and roadmaps those concepts belong to and the reader does
  not yet follow: *"You've saved four things about blockchains. The Chain
  teaches it, and you've already met six of its concepts."* Silent until
  there is evidence (I-29), and never from another app's content.
- **`suggest(now, signals)`** - the day's next actions, extending
  `day::plan` (ADR-0103): a review that is slipping, a Curious page that
  opens onto the roadmap being followed, a rest after a long screen day, a
  task, a free hour on the calendar worth a block, a Study mode worth
  turning on (ADR-0108). Each with one sentence the log proves. **At most
  three a day, never a streak, never a count** (the product rule).

### 6. Overlays stay explicit

Polymath is written out as concepts and weights, generated by
`tools/overlays.cjs` from a small declaration under a key the loader
ignores (`"overlay": { "of": [...], "spine": [...] }`), as Domain Expansion
is today. An overlay the core assembled at load would show older builds an
empty roadmap; a written-out one works on every build there is.
`build-content-site.cjs` refuses an overlay that is stale.

### 7. The tools learn the new keys

`check-content.cjs` checks §1-§3 the way the core will; `links.cjs` counts
lineage and reports a work or event with no lineage at all;
`build-content-site.cjs` carries lineage into `borders.json`; the content
worker prompt says how to write all three.

### 8. Measured before it is trusted

The library goes from 1,005 concepts to about 2,600. Before wave 2:
`load_content` time and memory for all of it on a mid-range phone, the size
of Polymath's download (ADR-0106 §6), and `bridge` at its worst case. **No
optimisation before those numbers exist**; if prose dominates, prose loads
lazily per concept.

## Consequences

- **Nothing is bumped**: no `format`, no `SCHEMA_VERSION`. The op log is
  untouched; §1-§3 are content, and §4-§5 are queries over what is already
  logged. ADR-0108's consent ops are a schema change of their own.
- **An older phone is poorer, never wrong**: it loads every new bundle,
  without dates, sources, lineage or named districts, and shows Curious's
  old eight areas until it updates.
- **Two lists of edges.** Every tool that walks `edges` has to decide whether
  `lineage` matters to it; `requires` stays the only thing that orders
  learning.
- `suggest` and `interests` are where the product could start to feel like it
  is watching. Every sentence they write must be provable from the log, and
  ADR-0108 decides what they may read.

## Revisit when

- An older build turns out to read a new key after all (a test pins that it
  does not: §1-§3 added to a bundle loaded by today's loader, unchanged).
- `bridge` is slow on the full library.
- Readers ignore `suggest` - then it says less, not more.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

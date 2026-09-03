# ADR-0013: How Things Work

**Status:** accepted; built - core queries and the extension's workings surface
**Date:** 2026-08-29
**Builds on:** [ADR-0001](0001-append-only-op-log.md) (append-only log),
[ADR-0011](0011-the-server-and-what-we-keep.md) (the second life)

## Context

This feature was named before it was understood. It was first read as
"explainers built on concepts you already hold" — pedagogically correct, and
missing the point. The reference is **David Macaulay's *The Way Things Work***,
and the difference matters, because the book has a structure and the vague
reading did not.

What the book actually does:

1. **It is organised by principle, not by machine.** The lever, the inclined
   plane, friction, pressure, waves — and *then* the machines built from each.
2. **The cross-reference is the payload.** The same principle recurs across
   wildly unrelated objects, and the book points at that. Understanding the
   lever is partly understanding a dozen machines, and the book says so out
   loud. That is what makes learning a principle feel worth the effort.
3. **You see inside.** Cutaways, exploded parts.
4. **You open it anywhere.** Curiosity, not syllabus. There is no chapter one.
5. **The mammoth explains the unfamiliar with the familiar first**, absurdly,
   before the real mechanism arrives.

The thing worth noticing: **points 1 and 2 describe a prerequisite DAG**, and
this app already has one, already personalised by temperature.

## Decision

### 1. Build it on the concept graph, not beside it

No content silo. `EdgeKind` already carries exactly the book's vocabulary, which
is either a happy accident or evidence the model was right:

| Edge | The book |
|---|---|
| `Requires` | principle → machine |
| `PartOf` | the cutaway |
| `ExampleOf` | the worked illustration |
| `Contradicts` | (unused here; the second brain wants it, the book does not) |

### 2. The principles are drawn at *this reader's* temperature

This is the whole feature, and the one thing an encyclopaedia cannot do. Open
*the zipper* and its principles render in your own sky: the inclined plane warm
because you lit it three weeks ago on the screw, friction dark because you never
have. **The same page reads differently to two people**, and the test
`the_same_page_reads_differently_to_two_readers` is that claim, asserted.

So `workings()` returns temperatures rather than a list of concept ids the
surface would re-query one at a time. Any surface that has to make N follow-up
calls to colour a diagram will skip it and render grey.

### 3. Gaps are named, never a gate

A missing principle does not block the page. It annotates it: *this part will
not land yet, and here is where to go first.* Gating curiosity behind
prerequisites would destroy the one property the book has that the roadmap
does not — that you can open it anywhere.

`Workings::gaps` is asserted equal to `missing_prerequisites`, so the explainer
and the review diagnosis can never tell the user different stories about the
same hole.

### 4. Reading lights stars

A concept met here enters at `Seen` via the `ConceptTouched` op that already
exists. No new op, no new state. This is what makes the feature load-bearing
rather than decorative: **curiosity feeds the same second brain**, so an evening
spent reading about zippers leaves the map measurably different in the morning.

### 5. The mammoth is a prompt, not a mascot

The book explains an unfamiliar mechanism with a familiar absurdity first. Here,
the familiar thing is *the reader's own mastered concepts* — which `Knowledge`
can enumerate and a generic assistant cannot. That is the assistant brief for
this surface, and it is the sharpest instance of the rule in `DECISIONS.md`:
**feed it the projection, not the corpus.**

### 6. What was built

`Knowledge` gained, with 6 tests:

| | |
|---|---|
| `components_of` | incoming `PartOf` — the cutaway |
| `examples_of` | incoming `ExampleOf` — the illustrations |
| `dependents_of` | what lists this as a prerequisite |
| `shares_principles_with` | the cross-reference |
| `workings(concept, now)` | all of it, temperatures included, one pass |

**The gap this exposed:** `Graph::related` only ever walked *outgoing* edges. It
could answer "what is this a part of" but not "what is this made of" — and both
of the book's signature moves need the second. Asking for a zipper's parts
returned an empty list, silently. `Knowledge::incoming` is the fix and
`the_cutaway_and_the_examples_read_the_edge_the_other_way_round` is the guard.

Found the usual way: draw the screen, then make the core answer it.

## Alternatives

**A separate library of authored explainer articles.** Rejected: it makes the
feature a content-production treadmill, and it severs the link that makes
reading light stars. The graph *is* the content.

**Generating explanations on demand with no graph at all.** That is a chatbot.
It cannot say "you already know this one", which is the entire differentiator,
and it costs a model call per paragraph forever.

**Gating pages on prerequisites.** Rejected in §3. It would make the feature
obey the roadmap, and the roadmap is the thing this is a relief from.

## Consequences

- **The concept DAG has to carry non-syllabus concepts.** Zippers are not on the
  GMAT. The graph was never syllabus-shaped, but nothing has tested that yet.
- **`ExampleOf` and `PartOf` edges barely exist in the data.** Both are cheap
  for the one-time Opus pass that extends the DAG (`DECISIONS.md`, assistant
  build order item 4); neither has been generated at scale.
- **`shares_principles_with` is unbounded.** A principle under two hundred
  things returns two hundred siblings. Sorted most-recognisable-first, so the
  head is the good part, but a surface must take a slice.
- This is the surface that carries the app after the exam. It is also the only
  one a user can arrive at with no goal, which makes it the natural home for
  anything shared *to* someone (ADR-0012 §4).

## Revisit when

- A surface exists and the sections turn out to be the wrong four.
- Anyone proposes an "explainer content" table. §1 and the first alternative.

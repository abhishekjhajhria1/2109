# ADR-0085: The first session walks the graph, and a recalled concept vouches for what it stands on

- **Status:** Proposed — the owner asked for this ADR on 23 Sep 2026; the
  details below are the proposal, open to change before it is accepted
- **Date:** 2026-09-23
- **Deciders:** the owner, with Claude
- **Builds on:** [ADR-0003](0003-shared-concept-dag-exam-overlays.md) (one
  graph), [ADR-0043](0043-next-means-not-yet-learned-and-is-said-once.md)
  (what "next" means), [ADR-0056](0056-curated-from-the-log.md) (adaptations
  from the log, and the one switch that turns them off),
  [ADR-0058](0058-the-sky-is-the-path.md) (the headline is the most specific
  true thing)

## Context

This product's sentence is the diagnosis: *you keep missing Factors and
multiples, and it stands on something you never learned*. It is the thing no
flashcard app can say. **Nobody hears it on their first day.** It needs a card
failed `DIAGNOSE_AFTER = 3` times (`session.rs`), which takes a week of
reviews at the earliest.

Two things happen on day one instead, and both treat every reader as a
beginner:

1. **The first session starts at the root.** `Session::fresh` orders new cards
   *met-first, then learning order*. For a reader who has met nothing, that is
   the first concepts in topological order: Integers, then its neighbours. A
   candidate who already handles ratios spends the first week confirming
   arithmetic.
2. **Knowing something says nothing about what is under it.** `Step::is_unlearned`
   is *actionable and not Mastered*. A reader who answers a Fractions card
   correctly still has **Integers** as unlit, so Today's headline still reads
   *"Integers next: 38 concepts stand on it"*. It is correct about the graph and
   wrong about the person, and it is the first thing a strong reader sees after
   proving they are strong.

**The graph already knows the answer to both.** If you can do fractions, you
almost certainly can do integers, because the edge says fractions *require*
integers. This is knowledge-space theory, the idea behind adaptive placement
tests: a prerequisite graph turns one answer into evidence about many concepts,
so a handful of well-chosen questions locates a person on it. Only a product
with a prerequisite DAG can do this. This one has had the DAG since ADR-0003.

What was considered and did not matter: a separate placement screen or quiz
mode. The product already has a mode for answering cards, and a reader on day
one is about to press *Begin review* anyway.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Do nothing | No risk to any schedule | Day one is the same for a beginner and an expert, and the headline contradicts the reader after their first correct answer |
| A self-report: "tick what you already know" | Instant | Unverifiable, which is the one thing this product refuses to be. Everyone overrates what they know, and the map would draw a claim the log cannot prove |
| A separate placement quiz, then the real app | Clear framing | A second mode, a second screen, a second vocabulary for "answering a card", and an ask stacked right after the first-start observing ask (ADR-0057). Two questions before the product has done anything |
| **The first session walks the graph; a recalled concept vouches for what it stands on** (proposed) | No new screen and no new op. The reader answers real cards, which are real evidence. Day one ends with a headline about *them* | Changes which new cards arrive first, and adds one derived notion (*vouched*) every screen that draws readiness must respect |

## Decision

Two parts. The second is useful without the first; the first is only useful
with the second.

### 1. A recalled concept vouches for what it stands on

A concept **Y is vouched for at `now`** when:

- **Y has no review evidence of its own.** No card on Y has ever been
  reviewed. Its own evidence always wins over anything inferred. A captured page
  (`Seen`) is not review evidence.
- **Some concept X that requires Y**, directly or through a chain, **was
  recalled**: the most recent review of any card on X passed (Hard, Good or
  Easy), **and** X is not `Cooling` at `now`.

Not "X is `Mastered`". Mastered needs `MASTERY_REPS`, so a single correct answer
never gets there. And **not X's temperature at all**, because right after a
review the temperature is the same for every grade (`docs/known-traps.md`: a
card answered wrongly reads `Encoded` too). The grade is the evidence. The
temperature is not.

It is a **query**, computed from the log and `now`, never stored and never an
op (rule 2).

**What vouching may change**, and nothing else:

- `Roadmap::next` skips a vouched concept. It is not what you should learn next.
- A vouched prerequisite counts as satisfied for readiness, so a stop that
  *needs* it is ready rather than waiting. Path's *"Needs Integers"* disappears
  when Integers is vouched for.
- The headline's gateway (*"X next: N concepts stand on it"*, `Session::lead`)
  is chosen among concepts that are neither held nor vouched for.
- `fresh` introduces new cards on vouched concepts after unvouched ones of
  the same rank.
- Where it shows, it says why, in a sentence from the core: *"Assumed from
  Fractions."* (mobile-ux: anything curated can say why.)

**What vouching may never do:**

- **Light a star or change a temperature.** A vouched concept is still a ring
  on the map. The map draws evidence, and an inference is not evidence.
- **Count as held.** Not in the census, not in *1 of 48 held*, not in the exam
  outlook's floor (I-30). A floor built on a guess would be a forecast.
- **Schedule or unschedule a card.** Every card on a vouched concept stays in
  the deck and can be asked.
- **Silence a diagnosis.** `missing_under` still treats a prerequisite with no
  review evidence as missing. A concept that keeps being failed may be failing
  *because* the guess was wrong, and the diagnosis is how the reader finds out.

The first review of Y ends the vouching, whatever its grade. After that Y
speaks for itself.

### 2. The first session on a path walks the graph

While **no concept on a followed path has review evidence**, the day-one
session, the existing *Begin review* and nothing new, chooses its new cards by
walking the path's prerequisite graph instead of taking them in learning order:

- **Ask where the answer tells you most.** Among the concepts on the path that
  have a card and are still undetermined, pick the one whose answer splits them
  most evenly: a pass settles it and everything it stands on, a miss settles it
  and everything that stands on it. Ties go to learning rank, then to id, so
  every surface asks the same question (I-9).
- **At most ten questions.** The budget is counted in questions, never in time
  (I-24's rule for fits applies here for the same reason).
- **Every answer is an ordinary `CardReviewed`** with the grade the reader
  chose, after seeing the answer. It is a real recall event, scheduled by FSRS
  like any first review. **No new op and no schema change.**
- The walk's state is the reviews on the path since it was followed, so a walk
  interrupted by a phone call or process death picks up where it was. Nothing
  about it lives on the surface.
- **The next card is a query answered after each grade**, not a queue computed
  up front. While a walk is on, the review mode asks the core again after every
  grade. It must be taught to.
- The core reports `walk: { asked, at_most }` so the review header can say what
  is happening: *Finding where you stand · 3 of 10*. Otherwise a hard card
  followed by an easy one reads as a broken queue.
- When the walk ends, the rest of the session and every session after it use
  the ordinary order, and **vouching (part 1) does the rest.** The next Today
  headline is the first gateway past what the reader showed they hold.

Following a second path later walks only if that path has no evidence of its
own. Overlap with the first path is evidence already.

### 3. The one switch covers it

Both parts are adaptations from the reader's own log, so both sit under *Adapt
to how I study* (`AdaptingAllowed`, ADR-0056). Switched off: no vouching, and the
first session goes in learning order. A reader who wants to start from the
beginning can, and the plain plan is what they get.

## Consequences

**Easy:** day one ends with a sentence about this reader rather than about the
syllabus. An expert is not told to learn integers. A beginner who misses the
first card walks down to where they are within a few questions. And the change
lives almost entirely in the core, so the phone and the browser agree by
construction.

**Hard:**

- **Which cards arrive first changes, and that is a scheduling-adjacent
  change.** Intervals are untouched and FSRS is untouched. But which ten
  concepts a reader meets first decides what is due next week. Per the
  `learner-model` skill this ships only with tests that assert what it does
  *not* do: the census, the outlook floor and the diagnosis unchanged by a
  vouched concept, and a walk that never asks more than ten.
- **The walk counts as intake.** Ten concepts met on day one count towards
  ADR-0056's weekly limit, so a reader can meet *new concepts wait* earlier in
  their first week than before. That is honest (they did meet ten concepts),
  and it must be checked on the day-one fixture rather than assumed fine.
- **A walk warms stars it answered wrong.** A first review, failed or not,
  reads `Encoded` until time passes (the known trap above). The walk makes up to
  ten such reviews on day one. That is existing behaviour, not introduced here,
  and it will be *seen* more because of this.
- A new idea, *vouched*, that the glossary must define before any surface
  draws it, since it sits between two states the glossary is careful about.

**What it forecloses:** a self-reported placement. Anything that marks a concept
known without an answer is refused by this decision rather than left open.

## Revisit when

- The day-one fixture shows the walk settling in far fewer than ten questions
  for typical paths. Then the budget is too generous, and a shorter walk is
  kinder.
- Real readers' held-out reviews show vouched concepts failing on first
  contact at a rate near unvouched ones. Then the implication is not
  predictive for this syllabus, and part 1 is doing harm quietly.
- `DIAGNOSE_AFTER` is reconsidered. A walk makes a day-one diagnosis *possible
  in principle* (a missed concept above a missed foundation), but changing that
  threshold is a separate decision with its own evidence.

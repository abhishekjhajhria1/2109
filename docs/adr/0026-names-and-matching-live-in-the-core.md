# ADR-0026: Names, and matching prose against them, live in the core

- **Status:** Accepted
- **Date:** 2026-08-30
- **Deciders:** the user, asking how voice and OCR would work in Rust
- **Amends:** the comment in `crates/wire/src/lib.rs` that deliberately dropped
  `title` from `ConceptDto`. That reasoning is reversed here and the reason it
  is reversed is that a requirement arrived which it did not anticipate.

## Context

`ConceptDto` carried a `title` field and threw it away, with an explicit
justification in the source:

> Ignored here, deliberately. The core has no room for a display name and
> should not grow one: it never renders anything. The surface reads the same
> file for titles. One file, two readers, no second source of truth about which
> concepts exist.

That argument was sound when it was written. The core does not render, and one
file with two readers really is better than two files.

Two things changed it.

**First, it was already producing divergence.** `app/lib/content/syllabus.dart`
parses the content bundle and falls back to a title-cased id leaf
(`quant/arithmetic/gcd-lcm` → `Gcd lcm`). `extension/src/popup.js` does not
parse the bundle at all: it splits the id on `/` and shows the raw leaf
(`gcd-lcm`). So the same concept is called two different things on two
surfaces today, and neither is wrong by its own lights. "One file, two readers"
turned out to be one file, two *readers of different things*, and no test could
see it because neither surface knows the other exists.

**Second, the core acquired a reason to know the names.** Speech capture, OCR
and the extension's page capture all have to answer *which concepts does this
text name*. That is not rendering — it is a decision, and it is exactly the kind
that must not be made three times. Once the matcher lives in the core, the names
are in the core: the matcher cannot work without them. At that point a surface
reading titles from the bundle separately is not avoiding a second source of
truth, it is being one.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Leave it: matching in the core, names on the surfaces | The original reasoning stands; no ADR needed | The core would hold the names anyway to match against them, and the surface would hold a second copy to display. Two copies is the thing the original decision was trying to prevent |
| Put names in `ConceptGraph` | One fewer type; the graph already holds every concept | Gives the graph two jobs. A rename would then look like a topology change, and `build()` — which exists to refuse cycles — would start carrying display strings |
| Matching on the surfaces, names on the surfaces | No core change at all | Three matchers. A phone and a browser would light different stars for the same sentence, which is I-9 broken in the most visible possible way |
| **A `lexicon` module in the core, and titles over the wire** | One answer to what a concept is called and one to what a sentence names; the fallback is in one place; a content defect (a phrase naming two concepts) becomes reportable | The core now holds strings it never displays, which reads as a layering violation until you notice it is holding them to *match*, not to show |

## Decision

**`brain_core::lexicon` owns what a concept is called and what a stretch of
text names.** `Session` holds a `Lexicon` beside the graph, the deck and the
syllabus; `wire::load_content` builds it; `wire::titles` hands it to every
surface.

Consequences that follow from the module being for matching rather than for
display:

- **`title` is a fallback, never a blank.** An untitled concept answers with a
  readable form of its own id. A concept can legitimately arrive from outside
  the syllabus — an asserted edge, a page about something the exam never
  mentions — and those still need a heading.
- **Content bundles gain optional `aliases`.** The escape hatch for every name
  the folds cannot reach: `bayes rule`, `hcf`, `nCr`.
- **A phrase naming two concepts names neither**, and `load_content` reports the
  count. Lighting two stars from one word does not teach a reader that a word
  was ambiguous; it teaches them the map guesses.
- **Nothing here stems, scores or embeds.** Every rule is a fold that could be
  done on paper — lowercase, drop apostrophes, longest phrase wins, one
  trailing-`s` fold at index time. Somebody watching concepts light up while
  they speak is being shown a claim about what they said, and a claim that
  cannot be explained cannot be trusted. A miss is recoverable; a confident
  wrong match is not.

## Consequences

Makes easy: one matcher for voice, OCR and web capture, so a photograph of a
page lights the same stars a captured article would. One name per concept on
every surface. A content check that can fail on an ambiguous phrase.

Makes hard: a surface that wants a *different* name for a concept — a shortened
form for a narrow column, say. It would have to come from the core too, as
another field, rather than being derived locally.

Forecloses: deriving a display name from an id at a call site. Both surfaces
must stop doing this, and the fallback in `Lexicon::title` is the only place
that rule may live.

Does not foreclose: fuzzier matching later. `scan` is the seam; a better
implementation behind it changes no caller. What it forecloses is a *second*
matcher somewhere else.

## Revisit when

- A phrase genuinely needs to name two concepts and the honest answer is to
  offer both rather than neither — a disambiguation affordance, which is a
  design problem this decision deliberately dodges.
- Content grows past the point where a `BTreeMap` scan per partial transcript is
  free. It is nowhere near that: the map is thousands of entries and a sentence
  is a dozen words.
- A language arrives whose plurals the single trailing-`s` fold insults. The
  fold is the first thing that should be replaced, and aliases are the stopgap
  until it is.

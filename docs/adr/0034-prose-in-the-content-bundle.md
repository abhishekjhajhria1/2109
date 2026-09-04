# ADR-0034: An explanation is a field on the concept, and does not bump the format

- **Status:** Accepted
- **Date:** 2026-09-04
- **Deciders:** the user, choosing to pay down what the Curious commit flagged
- **Builds on:** [ADR-0021](0021-content-is-loaded-not-logged.md),
  [ADR-0026](0026-names-and-matching-live-in-the-core.md)

## Context

Curious shipped on 4 Sep 2026 with thirty-three explanations — *why the sky is
blue*, *how a fridge works* — in `content/curious-pages.json`, a file beside the
bundle that `curious.dart` read for itself through `rootBundle`. The screen's own
doc comment said what it was:

> The core's content format has no field for an explanation — concepts carry a
> title, cards carry a prompt and an answer, and that is all. Adding prose is a
> content-format bump and an ADR. **This is a stand-in and should not spread.**

It was right to ship that way and right to say so. It is wrong to leave it,
because the failure mode is not the file — it is the second surface. The
extension has a workings page about exactly these concepts and cannot see this
prose; the app's own concept sheet cannot either. The first copy of a content
reader is a shortcut, the second is two answers to *what does this idea mean*,
and ADR-0026 was written after two surfaces had already disagreed about what a
concept was **called**.

Two questions had to be answered together, because the second is why nobody had
done the first: where prose lives, and whether adding a field to the content
format is a format bump.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Leave it beside the bundle | No core change; already works | A second source of truth, and one no other surface can reach. Every future surface either copies the reader or shows nothing |
| A second bundle of prose the core loads | Keeps the concept file small and browsable | Two files keyed by the same ids, kept in step by hand — the same defect one level up, and the ids are the part that silently drifts |
| A `explanation` field on the concept, **format 1** | One file, one loader, one answer. An installed build reading a newer bundle simply has no prose, which is the state it is in today | Nothing announces the change to an old build; you find out by looking |
| The same field, **format 2** | The version number visibly moves when the format grows | `load_content` refuses a bundle from the future **whole**. A reader on an old build would lose their entire syllabus in order to not-gain a paragraph |

## Decision

**`explanation` is an optional string on a concept in the content bundle**, plain
prose with blank lines between paragraphs and no other syntax. It is held by
`brain_core::prose::Prose`, a content store beside the graph, the deck, the
syllabus and the lexicon, and it reaches surfaces on `brain_concept` as
`explanation` — null when nobody has written one, which is the ordinary case for
a syllabus of thousands of concepts.

Three rules fall out of it:

1. **A blank explanation is refused at load**, naming the concept. Absent and
   blank must not arrive as the same thing: `None` has to mean *nobody has
   written this* so a surface can say so, and a whitespace string is a
   half-finished edit that would otherwise be an empty page under a name
   somebody pressed.
2. **`load_content` reports `explained`**, beside `named` and `ambiguous`, so a
   bundle that loses its prose to a typo'd key says so at load rather than at
   the first blank page.
3. **The core stores and returns; it never renders.** It already carries a
   card's prompt and answer, which is display text by any measure. What keeps
   the line meaningful is that no markup is interpreted anywhere — see
   `brain_core::markdown` for where markup is genuinely wanted, which is notes
   the reader wrote.

### And the rule for the format number, stated so the next field need not re-derive it

**Bump the format only when an old build reading the new bundle would be
*wrong*, not merely *poorer*.**

`CONTENT_FORMAT` is not a changelog. It is a refusal: `load_content` rejects any
bundle numbered above the build, on the reasoning that guessing at a format you
do not know is how a syllabus silently loses half its edges. That makes a bump
expensive in exactly one direction — the reader who has not updated loses
everything rather than the new thing — so it is worth spending only when the
alternative is a build that reads the file and gets it *wrong*.

- **Poorer:** an additive optional field. `cards` and `exams` were both added
  this way and both stayed at format 1, for the reason written in their own
  doc comments: a build that predates them reads such a file and simply has no
  deck, which is the state it was already in. An explanation is the same shape.
- **Wrong:** the meaning of an existing field changing, or a new field that
  constrains something an old build would otherwise do incorrectly — a new edge
  kind that restricts learning order, a weight scale that means something else.
  A build that ignores one of those does not degrade, it misleads.

## Consequences

**What this makes easy.** Any surface can show an explanation without shipping a
reader of its own — the app's concept sheet does now, above the figures, because
a recall percentage read before the definition is a percentage about a word you
did not know. The extension's workings page can, with no format change. And a
corrected explanation reaches readers through the content route (ADR-0022)
rather than through an app store review, which for the part of the product most
likely to be wrong is a two-day fix instead of a two-week one.

**What this makes hard.** Prose is a paragraph and nothing else. A formula, a
diagram, a link or an image needs a further decision, and the temptation will be
to smuggle markdown into the string rather than make it. The answer to that
temptation is that the moment prose needs structure, it needs a format decision,
not a convention.

**What it costs.** `curious.json` went from 23KB to 34KB. Explanations for a
whole syllabus would become the largest thing in the app's assets — which is a
reason to serve them from the content route when it happens, not a reason to
keep them in a second file now.

**What checks it.** `crates/wire/tests/bundles.rs` loads every bundle in
`content/` the way the app concatenates them, and asserts that every explanation
the files carry comes back out of `brain_concept` — the path a surface walks,
rather than the file read a second way. It also covers what nothing covered
before: three of the four shipped bundles had no test at all.

## Revisit when

An explanation needs something a paragraph cannot carry — a formula, an image, a
link to the passage it came from — or when the prose for a full syllabus
outgrows what belongs in an APK. Both are content pressures rather than code
ones, and either is a real reason to reopen this.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

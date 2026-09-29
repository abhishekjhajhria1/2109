# ADR-0097: Every concept can teach - a daily-life example, a hook, a diagram, and questions on the page

- **Status:** Accepted — **built 27 Sep 2026**: the three fields read and
  checked at load, the diagram laid out by the core, the concept sheet
  redesigned around them, `tools/check-content.cjs`, the content worker prompt,
  and camera frames of a flow, a cycle and a table. Content written to it on
  28 Sep 2026: UPSC (five bundles and the *Domain Expansion* overlay), MBBS
  pre-clinical, engineering and eight careers - 545 concepts with an example
  and a hook, 230 with a diagram. The 460 older concepts have none yet. **Not
  yet run on a device** (the emulator would not start on 29 Sep)
- **Date:** 2026-09-27
- **Deciders:** the owner (*"with all the content to study also add diagrams
  and flow charts to make things easy to understand ... redesign how user
  receives and views content and interact with content ... add more and more
  information so user have to rarely use ai agent ... keep the wording simple
  and easy to understand and add examples from daily life"*), with Claude
- **Builds on:** [ADR-0034](0034-prose-in-the-content-bundle.md) (prose in the
  bundle), [ADR-0088](0088-one-sheet-however-deep.md) (one sheet however deep)

## Context

A concept's page said what the idea is, in one paragraph, and then how the
reader stands with it. The owner asked for more: pages a student can learn
from without asking an AI, in simple words, with an example from ordinary life
and a picture where a picture helps - and for a way to *interact* with what
they read.

Three things a page could carry were missing, and one thing it could do:

- **An example from daily life** - the single most effective thing a teacher
  adds to a definition (concrete examples, in the learning-science literature).
- **A line to remember it by** - a mnemonic or rule of thumb, which is what
  students actually carry into an exam hall.
- **A diagram** - dual coding: a process, a cycle, a hierarchy or a comparison
  is learned faster as a picture than as a paragraph.
- **Practice on the page** - retrieval, the thing that makes reading stick,
  was only ever in the review queue.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Markdown in `explanation`, with images | Anything expressible | Every surface parses differently (ADR-0034 refused markup for this); images are bytes to ship and cannot be read aloud or scaled |
| A general graph format for diagrams, drawn by each surface | Flexible | A general drawer makes tangles on a phone, and two surfaces would lay one diagram out two ways |
| **Three optional plain fields, four diagram kinds, laid out by the core; questions from the deck on the page** (chosen) | Plain, checkable, identical on every surface; an old build is poorer, not wrong | Only four shapes; a picture that is none of them is not drawn |

## Decision

### 1. Three optional fields on a concept, format still 1

`example` (a daily-life example, plain prose), `hook` (one line to remember
it by) and `diagram`. Optional and additive, so a bundle stays format 1: an
older build ignores them and is poorer rather than wrong (ADR-0034's rule).
Blank text is refused at load, naming the concept, exactly as a blank
explanation is.

### 2. Four kinds of diagram, and the core lays them out

`flow` (steps, layered top to bottom by longest path), `cycle` (round a circle
clockwise from the top, the last step returning to the first), `tree` (one
root, one parent each) and `compare` (a table of two to four columns). A
diagram that cannot be drawn - a loop in a flow, a box joined to nothing, a
tree with two roots, a label too long for a phone - is **refused at load**,
naming the concept (`brain_core::diagram::Diagram::check`). A good one is laid
out by the core (`Diagram::laid`): each box's centre from 0 to 1 each way, so
the phone and the browser draw one picture and the surface only draws boxes
where it is told. Diagrams carry no colour: they are about the syllabus, not
the reader (ADR-0053).

### 3. The page is a lesson, in a teacher's order

What it is, then **In daily life**, then the diagram, then **Remember it**,
then **Test yourself** - each absent where the bundle has none. The sheet's
own labels, in the sheet's own voice.

### 4. A question answered on the page is a review

`brain_concept` answers up to six questions - the reader's own first, then the
syllabus's. Each hides its answer until asked; *I knew it* records Good and
*Not yet* records Again, through the same `brain_review` the queue uses,
because recalling it is exactly what a review is, and practice that did not
count would teach the reader to skip it.

### 5. Content is checked in a second, and written to a brief

`tools/check-content.cjs` refuses everything the core refuses at load and
everything `bundles.rs` asserts, across all of `content/`, with nothing built -
so a person or an AI worker can check a bundle hundreds of times while writing
it. `docs/content-worker-prompt.md` is the brief: the voice (plain words,
define every term, daily-life examples), right-sized concepts, three cards
each, accuracy before coverage (no invented numbers, no doses, time-sensitive
facts with their year), and the boundaries.

## Consequences

**Easy:** a reader learns from the page itself - the idea, the same idea in
their own life, the picture, the line to keep, and a question to try - and
rarely needs to ask an AI.

**Hard:**

- 460 existing concepts have none of the three yet; the new bundles are
  written with them, and back-filling the old is content work still to do.
- Four diagram kinds will not fit every idea (a map, a circuit, a molecule).
  Those need their own ADR, not a fifth kind squeezed in.
- A question answered on the page moves the schedule like any review. That is
  intended, and a reader who taps *I knew it* without trying is lying to their
  own queue, as they could in review.

**Forecloses:** markup and images in bundle prose; diagrams laid out by a
surface.

## Revisit when

- A subject needs a picture none of the four can draw.
- Readers answer on the page far more than in review - then the page may be
  the better review and the queue should learn from it.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

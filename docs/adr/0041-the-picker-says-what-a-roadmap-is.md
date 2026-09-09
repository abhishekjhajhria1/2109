# ADR-0041: The picker says what a roadmap is, not how big its file is

- **Status:** Accepted
- **Date:** 2026-09-06
- **Deciders:** the user, continuing the screen-by-screen pass onto the roadmaps
- **Builds on:** [ADR-0039](0039-the-path-has-a-horizon.md) — the same fault, the
  same fix, one screen along

## Context

Arrival is the screen **every single reader sees**, and the widest choice the
product ever asks anybody to make: twenty-nine roadmaps across six shelves.

Every row said `48 concepts`, `8 concepts`, `7 concepts`.

That is a fact about the size of a JSON file. It is not a fact anybody chooses
on, and twenty-nine of them in a column is the same wall Path had just been
rebuilt to stop being — one number, repeated, that reads as texture rather than
as information.

Meanwhile **every one of the twenty-nine roadmaps ships a `blurb`**, written by
the curator for precisely this moment:

| | |
|---|---|
| `frontend` | *the browser, and what it makes you responsible for* |
| `android` | *one phone, many states, and a process that can be killed* |
| `ios` | *the other phone, and the review queue in front of it* |
| `cat` | *arithmetic-heavy, no data sufficiency* |

`crates/wire` **deserializes** the field — it is right there in the ingest DTO —
and no surface had ever read one. Twenty-nine authored sentences, sitting in the
content, invisible.

This is the third instance of one pattern in three days: `Session::diagnose` had
no FFI door (ADR-0038), `blockedBy` was parsed and thrown at a generic label
(ADR-0039), and now this. **The content and the core keep knowing more than the
screens ask for.**

## Decision

### The blurb is the subline

The row is now the curator's sentence. It reads as a description of a thing
rather than as a measurement of a file, which is what the screen's own question —
*what are you preparing for?* — actually asks.

Blurbs are read on the surface from the bundle, exactly as `examNames` and
`examGroups` already are, and for the stated reason: **the core renders
nothing**, so a sentence about a roadmap is a fact about the content rather than
about the code. No FFI change, no `libbrain.so` rebuild.

`examBlurb` returns **empty rather than falling back to the id.** Every other
lookup falls back, because an id on screen is obviously a missing name. A
missing *sentence* is different: there is nothing an id could stand in for, and
a row is better with one line than with `quiet` under it.

### The size keeps a place, at the trailing edge

A 48-concept roadmap is a term and a seven-concept one is a weekend, and that is
worth knowing. So the count survives as a monospaced figure at the trailing edge
— scannable down the column, without taking the line that describes the thing.

### The subline may take two lines here, and only here

`AppRow` gains `subtitleLines`, defaulting to 1 so nothing else in the app moves.

At one line a third of the blurbs ended in an ellipsis — *"a process that can
b…"* — which is the screen truncating the only thing on it that answers the
question it asked. A subline is normally a secondary fact and even rows scan
better; the exception is a row whose subline **is** the content.

### Search reaches into the blurb

Somebody looking for *algorithms* wants **Theory of DSA**, and no roadmap has
that word in its name. Verified on a device: typing `algorithms` into a
twenty-nine-roadmap list returns exactly one row.

Matching an authored line is still an exact substring match on text a person
wrote, so this does not become the fuzzy search ADR-0031 argues against — a
search that returns something surprising teaches people not to trust it.

## Consequences

- The widest choice in the product is now made on sentences a curator wrote
  instead of on file sizes.
- **A blurb is now load-bearing.** It was authored, unread, and therefore
  unchecked; from here a roadmap without one draws a bare row, and one with a
  bad line has it read by every new user on day one. Content review matters more
  than it did yesterday.
- `AppRow.subtitleLines` exists with exactly one non-default caller. That is
  deliberate and recorded in `known-traps.md`, so it is not "simplified" away.
- A stale comment was corrected: the header said the search appears "above three
  roadmaps" and `_searchAbove` has been **12** for some time. The comment was
  the only place that number was wrong, which is exactly how a doc becomes worse
  than no doc.
- The camera now reads the real blurbs off disk rather than standing them in.
  Their *lengths* are what decide whether a row wraps, so a photograph with
  invented text would be a photograph of a different screen.

## Amendment, same day: You's exam list too

The roadmap list at the bottom of **You** is the same twenty-nine roadmaps, and
it was still drawing `N concepts`. Two screens describing one set of things two
different ways is how a reader learns that one of them is lying, so it now reads
the same blurbs.

One line there is kept ahead of the blurb, and deliberately: when a roadmap
overlaps the reader's existing syllabus it says **`5 shared with your syllabus`**
— the only line on either screen that is about *this reader* rather than about
the roadmap, and the number that makes "an overlay, not a restart" (ADR-0003)
true rather than a promise. The blurb is what it falls back to, where `N
concepts` used to be.

## What is still owed

`blurb` reaching a screen via the bundle rather than the boundary is the same
shape as the edges debt ADR-0036 recorded and ADR-0038 paid. It is defensible —
names and groups already travel this way, and none of it is a claim about a
reader — but if a fourth such field appears, the right move is one
`brain_content_meta` answer carrying name, group and blurb together, rather than
a fourth map parsed on the surface.

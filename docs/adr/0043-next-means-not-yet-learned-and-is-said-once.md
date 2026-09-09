# ADR-0043: "Next" means not-yet-learned, and each thing is said once

- **Status:** Accepted
- **Date:** 2026-09-06
- **Deciders:** the user, asking for the interface to be thought about as human
  behaviour rather than as layout
- **Builds on:** [ADR-0038](0038-the-diagnosis-reaches-a-screen.md) — which
  created half of this problem

## Context

Read as a person who opens the app at 7pm, Today said this:

> **You keep missing Factors and multiples.** It stands on something you have
> not learned yet. → **Integers**
>
> **Next**
> Factors and multiples · Cooling
> Integers · Unlit
> Fractions · **Mastered**

Two faults, one in each layer, and both are about *claims* rather than layout.

### `Next` offered to teach what was already held

`Agenda::next_to_learn` is `Roadmap::next(3)`, which filtered on
`Step::is_actionable` — *not blocked*. `Priority::Ready` is assigned to anything
neither cooling nor blocked, which is as true of a concept somebody has held for
a month as of one they have never opened. So a **Mastered** concept appeared
under a heading that says *Next*.

That is a false claim about a person, on the screen they open first, and it is
the kind this product cannot afford anywhere — the whole credibility argument is
that when the app says something is slipping, it is.

### The same two concepts were named twice, in adjacent blocks

ADR-0038 put the diagnosis above the actions. The diagnosis names the concept
being failed and the foundation under it — and `Next`, two hundred points below,
listed both again. One screen said *Factors and multiples* twice and *Integers*
twice.

It reads as a bug. Worse, it spends the most valuable space on the screen
repeating what the reader has just been told, which is the behaviour that
teaches people to stop reading a screen.

## Decision

### `Step::is_unlearned`, and `next()` uses it

```rust
pub fn is_unlearned(&self) -> bool {
    self.is_actionable() && self.temperature != Temperature::Mastered
}
```

**Actionable and unlearned are different questions** and conflating them was the
bug. `is_actionable` stays exactly as it was — Path's *Ready now* band is right
to show held concepts, because that band is the route and you have walked part
of it. Only "what should I do next" excludes them.

`Mastered` is the only temperature excluded, deliberately. `Encoded` is
learned-once and genuinely still being learned; `Cooling` is the most urgent
thing on the list. Only `Mastered` means *held*.

### Today's `Next` drops anything the diagnosis already named

Filtered **on the surface, not in the core**, and that is the interesting part:
the core cannot know what else this particular screen is showing. Two answers to
two different questions have to be reconciled by whoever asked both, and no
other surface draws these two lists together.

The diagnosis wins the collision because it is the more specific claim — it says
*why*. `Next` is a plain list and can afford to move down its own queue.

## Consequences

- On the seeded reader, `Next` went from three rows — two of them repeats and
  one of them mastered — to a single honest row: *Ratio and proportion · Unlit*.
- `libbrain.so` rebuilt for all three ABIs. **Anything running an older `.so`
  will still offer mastered concepts as next**, and the symptom is subtle enough
  to be mistaken for a content problem.
- Two new core tests pin both halves of the line: mastered is excluded, and
  encoded is **not** — the fix must not empty the list.
- The de-duplication is a surface rule with a surface test. If a third block on
  Today ever names concepts, it joins the same reconciliation rather than adding
  a second one.

## What this did not change, and why

The screen still leads with a three-line headline in the display face, and
*Review* — the thing most readers open the app to do — is the fifth block down.
That was examined and left alone: measured on a 412×915 device the Review row
sits at 48% of the viewport, comfortably reachable, and the blocks above it are
each answering a question a person actually arrives with. Moving the primary
action above the reason for it would be optimising a number rather than the
reading.

The one genuine cost is that the headline is the same shape every day and will
go unread by week two. That is a **core** concern — the sentence is
`session.headline`, and I-9 puts its wording there — so it is recorded here
rather than worked around on the surface.

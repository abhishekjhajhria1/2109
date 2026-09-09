# ADR-0044: Every control on You says what it sets

- **Status:** Accepted
- **Date:** 2026-09-06
- **Deciders:** the user, who did not like the You section
- **Builds on:** [ADR-0040](0040-you-is-a-portrait-and-the-sky-owns-its-ground.md)

## Context

ADR-0040 gave You a portrait and four groups instead of seven. It did not fix
the thing that actually made the screen unpleasant to use, which was underneath
the grouping the whole time.

**Six segmented pickers, none of them labelled.** Under one heading reading
*Look and voice* sat three anonymous rows:

| The control | What a reader can tell |
|---|---|
| `Automatic · Light · Dark` | Guessable — theme |
| `Constellation · Stellar stream` | **Nothing.** No word on the screen says this is about a sky, or that there is one |
| `Plain · Warm · Roast` | **Nothing.** Tone of what? Changing what? |

And under *Your rhythm*, three more: a row of day letters, `Morning · Midday ·
Evening · Night`, and `10 · 25 · 45 min` — minutes of what, used for what.

That is mystery meat, which `taste` names as a failure mode, and this screen had
six instances of it. A settings screen whose controls are a puzzle is worse than
one that is merely plain: the reader has to change something and watch what
happens to find out what they changed.

## Decision

**A caption above every control**, naming what it sets — including the guessable
one. Labelling five of six is worse than labelling all six, because the reader
then has to work out which controls explain themselves and which do not.

**A second line where naming is not enough**, for the two whose *consequence* a
reader would otherwise have to discover by trying:

- The sky — *"Stellar stream drifts slowly. Constellation holds still."*
- Tone — *"Only ever changes the wording, never what gets said."* This one also
  does real work: it is the product's promise about tone (ADR-0015) said at the
  moment somebody is deciding whether to pick `Roast`.
- How long — *"The plan on Today is sized to this."* The one control here whose
  number the app visibly uses somewhere else.

**The portrait became a door.** The sky filled 30% of the window and did
nothing; Today's much smaller band has always opened the Atlas. It is now 22%
and tappable, and it is null-safe — before the map arrives it is simply a
picture, because an affordance that goes nowhere is worse than none.

## Consequences

- The screen explains itself without anybody changing a setting to find out what
  it did.
- `_Field` is a local widget, not a kit component. One screen has labelled
  controls because one screen has controls; a shared component with a single
  caller is a guess about the second one.
- The captions are `Typo.caption` in `inkFaint` with the same letter-spacing as
  Path's band headings, so the two screens' small-caps labels are one voice
  rather than two.

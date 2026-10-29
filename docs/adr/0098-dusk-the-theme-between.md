# ADR-0098: Dusk, the theme between light and dark

- **Status:** Accepted — **built 29 Sep 2026**: `Palette.dusk`, *Dusk* in the Amended by [ADR-0118](0118-the-calm-look.md) (21 Oct 2026): Dusk warmed, and a tinted ground is no longer foreclosed.
  theme picker, a picker that stacks when its words do not fit, a contrast test
  over all three themes, and four camera frames. Not on a device (the emulator
  would not start that day)
- **Date:** 2026-09-29
- **Deciders:** the owner (asked 1 Sep 2026 for *"a third theme in between"*
  light and dark; *"complete all the tasks"*, 29 Sep), with Claude
- **Builds on:** [ADR-0054](0054-the-instrument-pass.md) (graphite neutrals),
  [ADR-0053](0053-one-voice-per-screen-and-colour-that-only-means-heat.md)
  (colour only means a temperature)

## Context

The owner asked for a third theme between light and dark on 1 Sep 2026, and it
was never built. The design book already answers what it should be - its
Colour section is titled *Day, Dusk, Night*:

> Dusk is the new one, and it is not "dark turned down". Pure black is harsh at
> night and paper is punishing in a dim room; the honest in-between is **a
> lifted slate ground with a narrowed contrast range**, where the stars have
> begun to glow but have not taken over.

Its swatches were drawn before ADR-0054, which took the blue out of every
neutral at the owner's request (*slate grey and black*), so they cannot be
copied as they stand: a blue-slate Dusk beside two graphite themes would be the
one theme with a tint in its ground.

Two smaller facts shaped it. `Automatic` follows the phone, and a phone only
ever says light or dark, so nobody reaches this theme by accident. And the
picker was a single row of words that cut themselves off with an ellipsis -
already *Auto…*, *Constellat…* and *Stellar str…* at 200% on a 360pt phone,
photographed that way in `you-small-light-200.png` - so a fourth word would
make a bad control worse.

## Options considered

| Option | Pro | Con |
|---|---|---|
| A dimmed dark (dark with a lighter ground) | One number to change | The book refuses it by name; black-on-grey panels lose their separation, and ink stays as bright as night's |
| Sepia / paper-at-night | Readers know it from e-readers | A warm ground tints every temperature beside it, which ADR-0053 exists to stop |
| **Dusk as the book draws it, in graphite** (chosen) | The book's argument intact; the neutrals agree with ADR-0054; colour still only means heat | A third set of tokens to keep honest, on the phone only |

## Decision

1. **`Palette.dusk`**: a graphite ground lifted well off black (`#1C1D20`,
   panels `#26282C`), ink that is never pure white (`#E0E1E4`, 12.9:1 on its
   ground against night's 17.4:1), temperatures between light's ink and dark's
   light, and `glow` 0.5 - the stars have started. It is the sky, not paper:
   `isDark` is true, so status-bar icons are light and panels keep their rule.
2. **`Dusk` sits between `Light` and `Dark`** in the theme picker and is stored
   as `dusk` in `settings.json`. `Automatic` never chooses it. An older build
   reading `dusk` falls back to Automatic.
3. **A segmented control stacks, one word a line, when any of its words does
   not fit its share of the row** at the reader's own text scale. That fixes
   the theme picker and the sky picker at 200% together.
4. **The phone only.** The extension's popup follows `prefers-color-scheme`
   and has no toggle by design (`extension/src/popup.css`), so there is
   nothing for Dusk to be chosen from there.

## Consequences

**Easy:** a reader studying in a dim room has a theme made for it, and every
screen draws it from the same tokens - there are no per-screen overrides.

**Hard:**

- Three palettes to keep honest. `app/test/theme_test.dart` holds the floor
  for all three (ink 7:1, sublines 4.5:1, temperatures 3:1, on the ground and
  on a panel) and that Dusk stays narrower than night.
- The camera shoots Dusk in four frames (landscape, Atlas, the picker at 200%,
  a lesson), not across every screen. A screen that looks wrong only at dusk
  can hide there.
- The landscape on Today is painted in the hour's light (ADR-0095), not in the
  theme, so at dusk the sky above it is still the reader's clock. That is
  intended: the theme is the page, the scene is the day.

**Forecloses:** a fourth theme without changing the picker again; a tinted
ground in any theme.

## Revisit when

- Readers who choose Dusk also turn the phone to dark at night - then
  `Automatic` might mean *dusk in the evening*, which is a different decision.
- The extension gains a theme toggle.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

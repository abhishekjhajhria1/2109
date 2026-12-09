# ADR-0179: Themes you can see, Dusk in the cool family, and a change that eases

- **Status:** Accepted - 13 Nov 2026; **superseded in part by [ADR-0191](0191-one-look-at-launch-ask-as-a-key-tokens-in-the-core.md)** (6 Dec 2026: the new screens draw with the `Paper` palette; the theme choice stays). Built the same day; tested in widget
  tests and the camera. **Not yet on a device.**
- **Date:** 2026-11-13
- **Deciders:** the owner, with Claude. Asked on 13 Nov 2026: *"Please update
  the themes again make them more easy to use and classy and minimal yet
  interactive and super pleasing to eyes"*.
- **Builds on:** ADR-0098 (Dusk), ADR-0118 (the calm look), ADR-0152 and
  ADR-0154 (Dawn and Night; *Dusk retinted* listed as not done in both),
  ADR-0161 (the four backdrops).
- **No schema change.** Theme and backdrop live in `settings.json`, as before.

## Context

- **Choosing a theme meant reading words.** *Automatic, Light, Dusk, Dark*
  and *Calm, Soft light, Moving light, Paper* were underlined words in a row,
  with a paragraph explaining the four backdrops. A theme is a look; the
  reader had to imagine each one.
- **Dusk was still the warm brown of the paper look** (ADR-0118), while Dawn
  and Night had moved to the cool family of saekhi.com (ADR-0152). The action
  blue sat on brown like a sticker. ADR-0152 and ADR-0154 both listed *Dusk
  retinted* as not done.
- **A change of theme snapped** in one frame, the whole screen at once.

## Decision

1. **Each choice is a small picture of itself** (`Swatches`): a theme drawn
   as its ground, a card with two lines of its ink and its action blue;
   *Automatic* half Light, half Dark; a backdrop drawn in the reader's own
   theme - flat, a still wash, a wash with a mark of motion, a solid card.
   The chosen one is ringed in the action blue, 3pt outside the picture so
   choosing never shrinks it, and the others sit a step back (96%). A light
   selection click on a change. Four across while the longest name fits its
   quarter at the reader's text size, two by two when it does not - no name
   is ever cut. The backdrops' paragraph shrinks to the one thing a picture
   cannot say: Moving light holds still when the phone asks for less motion.
2. **Dusk is a slate**, `#1E2231`, of the same cool family as Dawn and Night:
   still well above Night's ground, ink never white, the stars half glowing,
   the temperatures unchanged. Its washes move from amber and rose to the
   cool family's colours.
3. **The app changes light over 420ms** (`AnimatedChrome`, `Palette.lerp`):
   every colour eases from the old palette to the new on the app's one curve;
   whether the page counts as dark flips at the middle. It is a cross-fade of
   colour, not travel, so it stays under Reduce Motion, shortened to 160ms.
   The camera and the tests draw a fixed palette and nothing turns.

## Options considered

| Option | Why not |
|---|---|
| More themes (sepia, true black, colour accents) | The owner asked for easier and more minimal; four looks and four backdrops are already eight choices. A pure-black option stays listed, not built |
| Keep Dusk warm and retint the accent amber for it | Then one theme would have a different action colour, and the blue's one meaning (ADR-0118) would have an exception |
| Animate the theme change with a circular reveal | A toy at the fourth use (`taste`); the colours easing says the same thing quietly |
| Pictures of whole screens | Too small to read at 64pt; a card, its ink and its blue are what a reader sees most |

## Consequences

- `theme_test.dart`: the pictures share one row at ordinary size and go two by
  two at 200% on a narrow phone with every name whole; the blend runs through
  the colours between and flips dark at the middle; Dusk is blue over red.
  The existing contrast floors still hold for the new Dusk.
- The camera's four Dusk shots were re-recorded.

## Revisit when

- A tester cannot tell which theme is chosen, or wants a theme the four do not
  give (a true black for an OLED phone is the likeliest).

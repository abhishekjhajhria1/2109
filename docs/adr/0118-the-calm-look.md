# ADR-0118: The calm look - warm grounds, readable greys, plain-word labels, and one colour for what can be acted on

- **Status:** Accepted - 21 Oct 2026; **superseded in part by [ADR-0152](0152-glass-over-your-sky.md)** (5 Nov 2026: Night replaces the warm charcoal, and colour may also mark a kind of block in the day, beside its word); **and in part by [ADR-0191](0191-one-look-at-launch-ask-as-a-key-tokens-in-the-core.md)** (6 Dec 2026: the one action colour - the new look's buttons are ink - screen by screen)
- **Date:** 2026-10-21
- **Deciders:** the owner, with Claude. The owner's words:
  - 20 Oct 2026, relaying a tester: *"the tones and colour we are using looks
    nice but it makes everything hard and not simple he said people would
    like to use an super eye and mind friendly app"*; and *"we have to make
    every thing look appealing"*.
  - 20 Oct 2026, choosing between three looks: *"Calm and soft"*.
  - 21 Oct 2026, asked whether one colour may mean "you can tap this", among
    three directions (Soft daylight with one blue, Clear graphite, Hyperlegible):
    *"1,2,3"* - all three together.
- **Supersedes:**
  - ADR-0053's rule that colour means a learning temperature **and nothing
    else**: colour now means a temperature, or that something can be acted on;
  - ADR-0054 §5, the monospaced capitals of the instrument voice, for labels
    (Plex Mono stays for figures that line up);
  - ADR-0054's graphite neutrals and ADR-0098's foreclosure of a tinted ground.
- **Amends:** ADR-0098 (Dusk stays, warmed with the rest).
- **Research:** `docs/memory/research/look-and-colour.md` (the contrast audit
  and the three directions).

## Context

The tester was right, and it was measurable. It was not the hues; it was that
everything below the headline sat at the edge of visibility, in an
instrument's voice rather than a person's:

- The faint grey (`inkFaint`) measured **2.85-4.47:1** in every theme and was
  used about 114 times, including whole sentences, headings and the Atlas's
  area names.
- "Not started" (`unlit`) measured **1.5-2.0:1**. On day one it is most of
  the screen.
- In light mode the four learning colours had almost the same lightness, so
  in greyscale or to a deuteranope Mastered and Cooling were nearly one
  colour.
- Section labels were Plex Mono capitals at 11pt, tracked wide: `NOTES`,
  `237 UNLIT  ONE TICK = 2`. Capitals are slower to read, and the words were
  the model's, not the reader's.
- Every neutral was grey on grey; on a day with nothing learned there was no
  colour on the screen at all, and nothing marked what could be pressed
  except an arrow in the failing grey.
- Night was pure black (`#050506`), which smears light text for readers with
  astigmatism.

What did not turn out to matter: the headline face (Fraunces) and the
one-voice-per-screen rule were praised, not blamed, and stay.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **All three together** (chosen) | Soft daylight's warmth and one action colour make it appealing; Clear graphite's fixes make every word readable; Hyperlegible's floors and shapes make it easy | The largest change; ends ADR-0053's purity |
| Clear graphite only | Smallest change; keeps colour-only-heat | Fixes legibility but not "appealing"; nothing still marks what can be pressed |
| Soft daylight only | Most appealing | Leaves the faint-grey and label problems half-fixed |
| Hyperlegible only | Easiest to read | Least appealing; a new typeface throughout |
| Colour per subject | Friendly | Collides with the temperature hues on the map; refused |

## Decision

1. **Palettes** (`app/lib/design/tokens.dart`), measured by `theme_test.dart`:

   | | Light (warm paper) | Dusk | Dark (warm charcoal) |
   |---|---|---|---|
   | ground | `#FAF8F4` | `#24221F` | `#1A1917` |
   | surface | `#FFFFFF` | `#2E2C28` | `#25231F` |
   | ink | `#1F2328` | `#E6E2DB` | `#EEEBE5` |
   | inkSoft | `#4A5059` | `#BDB7AD` | `#C0BBB2` |
   | inkFaint | `#646973` (5.2:1) | `#9F998F` | `#A29D94` |
   | unlit | `#8A8D94` (3.1:1) | `#7A746B` | `#77726A` |
   | seen / encoded / mastered / cooling | `#C8641F` `#896600` `#05542E` `#A24174` | `#C9784A` `#D2A955` `#7BD3A2` `#C98AAA` | `#C57444` `#DDB458` `#9DEFBA` `#D187AA` |
   | **accent** / on accent | `#3451C7` / `#FFFFFF` | `#A8B9F7` / `#14214F` | `#AFC0FF` / `#14214F` |

2. **Colour has two meanings, and only two.** A learning temperature, or
   [`accent`]: something the reader can act on - the primary button (the
   capsule), the chosen option of a switch or a picker, a link. One calm blue,
   chosen far from every temperature hue, so an action is never read as a
   state. Never a heading, a panel, a decoration or a brand.

3. **Floors, enforced by test in every theme, on ground and surface:** ink
   ≥7:1; inkSoft and inkFaint ≥4.5:1 (a caption is still read); unlit ≥3:1;
   every temperature ≥3:1; the accent ≥4.5:1, and its words ≥4.5:1 on it.
   **Temperatures are ordered by lightness to match their meaning** - on paper
   more known is deeper ink, at night more known is brighter light - so the
   order survives greyscale and colour-blindness.

4. **Labels are words.** `Typo.section` is Plex Sans 14 semibold in sentence
   case and the soft ink ("Notes", not `NOTES`); `Typo.instrument` is Plex
   Sans 13. Nothing in the interface is forced into capitals. Plex Mono stays
   only for figures that must line up. **13pt is the floor** for captions.

5. **Not in this step, and decided with it** (the owner's "1,2,3"):
   - shapes for every temperature on the map and the sky (unlit a ring, seen a
     small disc, encoded a disc, mastered a disc with a halo, cooling a disc
     with a broken ring), which settles the one greyscale collision left in
     each palette - with the Atlas redo;
   - plain sentences from the core instead of model words (*unlit*, *held*,
     *one tick = 2*) - with the new top of You;
   - rounded cards in place of hairline lists, hairlines at 1pt - screen by
     screen;
   - the browser extension's palette (`extension/src/popup.css`), which still
     carries ADR-0054's graphite - its own step.

## Consequences

- **Every word on every screen clears 4.5:1**, and the faint grey stops being
  a trap a later screen can fall into: the test fails first.
- **There is now a way to see what can be pressed**, and it means exactly
  that. A second meaning for the blue would need another ADR.
- **The phone and the browser disagree on colour** until the extension's step
  lands. ADR-0054 had kept them transcribed from one table; that is broken on
  purpose, for now, and written here so nobody "fixes" it the wrong way.
- **Every golden changes.** The camera was not run in this step; the frames
  are re-shot with the screen steps that follow.
- **Tests that looked for capitals were rewritten** to the words the screens
  now draw (fourteen test files).
- **It forecloses** colour per subject, district or category: the map would
  have two colour systems in one place.

## Revisit when

- A reader on a device cannot tell what is pressable, or reads the blue as a
  state: the accent is in the wrong places.
- A tester still finds a screen hard after its screen step: measure it against
  these floors before reaching for another colour.
- The extension's step lands: drop the divergence note from `tokens.dart`.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

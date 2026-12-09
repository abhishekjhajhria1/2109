# ADR-0191: One look at launch - the October look made better, Ask as a key, tokens in the core

- **Status:** Accepted - 6 Dec 2026. The slice (Today, + Ask, one item
  sheet) is being built; **nothing in it has run on a phone**.
- **Date:** 2026-12-06
- **Deciders:** the owner. On 5 Dec the owner asked for *"a complete redo"*,
  *"wayyy better and minimal"*, and chose the October minimal look made better
  (`dec-redo-october-base`): Bricolage for one sentence per screen, IBM Plex
  Sans for everything else, *"No colour, black buttons"*, and Calm and Pastel
  behind one Row colour switch. On 6 Dec, after tapping through the drawing
  (https://claude.ai/artifact/5WYyaaXfGqf1GNyKxQZQpY), the owner answered
  *"Yes, build the slice"* and *"+ Ask key, as drawn"* (`dec-ask-key`). Built
  by Claude.
- **Supersedes in part:**
  - the memory decision `dec-five-themes` - its *"at launch"* (never an ADR;
    `dec-one-new-look` moved the five themes after the Play test on 5 Dec);
  - [ADR-0159](0159-frost-over-moving-light-four-tabs-and-a-core-that-serves-them.md)
    §2, four tabs - **now**: Ask leaves the bar and becomes a key. Its type
    line (Newsreader and Geist) and Frost go screen by screen as each one
    converts;
  - [ADR-0154](0154-everything-and-the-liquid-bar.md) - the liquid bar's lens
    **now**; the coloured doors and glass sheets screen by screen;
  - [ADR-0118](0118-the-calm-look.md) - the one action colour: the new look's
    buttons are ink. It goes screen by screen;
  - [ADR-0179](0179-themes-you-can-see-dusk-in-the-cool-family-and-a-change-that-eases.md) -
    the palettes the new screens draw with. The theme choice itself stays.
- **Builds on:** `docs/plans/2026-12-05-the-redo-and-sharing.md` R2 and R3;
  rule 3 of `AGENTS.md` (the core owns logic); I-35 (colour is never the only
  signal).

## Context

The app reached the Play test with six looks layered on each other: a warm
calm look (0118), glass over a sky (0152), a liquid bar and coloured doors
(0154), Frost over moving light with four tabs (0159), three themes with
swatches (0179), and the memory's promise of five themes at launch. The owner
read the result as busy, not minimal, and asked for a complete redo.

The redo was researched, drawn and published as a tap-through page (one file,
Today, + Ask, Path, Review, You, Money, People and Settings, light and dark,
Calm and Pastel). It was checked by about 450 taps at 390 and 360 wide. The
owner said yes to it, and to Ask as a key, on 6 Dec.

Three things had to be decided before any Flutter:

1. **Where the look's numbers live.** `flutter-craft` says a palette entry or
   a duration in Dart belongs in `crates/core/src/design/`, and
   `app/lib/design/metrics.dart` calls that module "a stated debt" - it does
   not exist. But the palette is needed **before the core answers**:
   `WidgetsApp.color`, `AnimatedChrome`, the `CoreHost.loading` frame and the
   "core did not open" screen all paint before any Brain call can (`main.dart`).
2. **How the new look lives beside the old for two or three days.** The plan
   has the owner live with a slice before anything else converts, so Path and
   You must keep working in the old look under the new bar. About a dozen
   tests pin old colours (`theme_test`, `shell_test`, `feel_test`), and the
   extension holds its own copy of the old palette (`palette.cjs`).
3. **What Ask is.** It was a tab since 10 Nov. The drawing makes it a key that
   opens a sheet over the screen you are on.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Tokens read from the core over FFI at boot | One source, no copy | Cannot paint the frames before the core opens; the "core did not open" screen would have no colours at all |
| Tokens as Dart constants, moved to the core in R3 | Fastest | Leaves the debt in place and puts the fence and contrast rules - logic - in Dart, against rule 3 |
| **The core as the source, a Dart copy held to it by a test** | Rules in Rust; the app paints from its first frame; the extension's `palette.cjs` already works this way | Two copies, kept equal only by a test |
| Replace `Palette.light`/`dark` with the new values | One palette | Path and You would draw old widgets in new colours for days; every test pinning an old colour changes at once |
| **A separate `Paper` palette beside the old one** | The old screens are untouched until they convert; the old tests stay | Two palettes in the app until R3 ends |
| Ask stays a tab | No change to the bar | Moving to Ask leaves where you were; back went "home" to Ask |
| **Ask as a key on the bar** | Asking, bringing in a photo, a scan, a voice note, a PDF or a glass of water all happen over where you are | The bar changes shape; every golden through the shell is re-shot |

## Decision

1. **One look at launch: the October look made better.** Ink on warm white
   (`#FAF8F4`, `#1F2328`) and its dark pair (`#1A1917`, `#EEEBE5`); one
   Bricolage Grotesque sentence per screen (width 80, weight 700); IBM Plex
   Sans for everything else; plain hairline rows; **buttons are ink, with no
   accent colour**.
2. **Calm and Pastel** are one setting, *Row colour*, Calm by default. Pastel
   puts the day's rows and Needs you on a soft fill by kind (class, study,
   exercise, personal, deadline). It never colours anything else, and **the
   kind's word is always there too** (I-35).
3. **The tokens live in `crates/core/src/design/`.** That module holds the
   colours, the five fills, the type sizes, spacing, radii, durations and
   springs (response and damping), plus three functions: `oklch`,
   `contrast` and `fill_of`. Rust tests hold every token to the colour fence
   and the contrast floors. `app/lib/design/paper/tokens.dart` is a copy, and
   `paper_test.dart` parses the Rust file and fails if the copy differs.
   Exporting the tokens through wire and WASM waits for R3, when the
   extension takes the look.
4. **The colour fence is a test.** Any colour whose OKLCH hue is between 262°
   and 335° with chroma 0.04 or more fails - the purple, violet, indigo and
   lilac the owner refused on 28 Nov (`rule-no-purple`). The Rust test covers
   every token; `hue_fence_test.dart` covers every colour literal in the new
   Dart files, with an allowlist of old files that R3 empties.
5. **`Paper` sits beside `Palette`.** The existing theme choice picks it:
   Light gives paper light, and Dusk and Dark give paper dark. New screens read
   `Paper.of(context)`; old screens keep reading `Skin` until they convert.
6. **Ask is a "+ Ask" key** on the bar beside Today, Path and You. It opens a
   sheet that grows from the key. **Nothing is written until the one button
   under the reading is tapped** - Enter never writes. `Dest.ask` is removed.
7. **Row colour and the date the day last drew itself are settings**
   (`settings.json`), as the theme is. They are not ops: they say how the
   phone shows the record, not what happened.
8. **The day's words come from the core.** The now-and-next sentence, the
   free stretches ("Free until 4:00", 75 minutes or more) and which rows can
   be ticked, with which op, are a query on the day plan. **No new op and no
   schema change**: ticks write `TaskDone`, `ClassMarked` and
   `ExerciseLogged`, which exist.

## Consequences

- **Easy:** each screen converts on its own, with the old one beside it until
  it does. A colour that breaks the fence or the contrast floor cannot land.
  The frames before the core opens paint in the new look.
- **Hard:** two palettes and two sets of faces ship until R3 ends, about 1 MB
  more in the APK. The Dart token copy must be changed with the Rust one, and
  the test is the only thing that says so. Two or three days of a mixed app
  (new Today, old Path and You) are intended.
- **Forecloses:** an accent colour on buttons, coloured doors, glass sheets
  and a sky behind content, unless a later ADR brings them back. Five themes
  at launch. Ask as a place you move to.
- **Owed:** I-35 proved again for the new rows; a new invariant that content
  never sits under the top inset (the status band is solid ground on every
  screen, Today included).

## Revisit when

- The owner's 2-3 days with the slice APK end in anything but a yes - the
  look is redrawn before any conversion.
- The extension takes the look in R3 - the tokens go out through wire and
  WASM, and the copy test then covers the extension too.
- The five themes come back after the Play test - they are built on these
  tokens, through this module, and must pass the same fence.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

# ADR-0205: The old look draws the paper's colours and type until it is gone

- **Status:** Accepted
- **Date:** 2026-12-08
- **Deciders:** Claude, on the owner's 8 Dec ask: *"Please make sure theme is consistent and anything doesn't look broken and is easy to use"*, under `dec-one-new-look` and `dec-simple-first`

## Context

Only Today and half the sheets are in the paper look (ADR-0191, ADR-0198).
Path, You, the Desk, Review, the Atlas, Settings, day one and about 26 sheet
files still draw from the old `Palette` and `Typo`, and they will be converted
one surface at a time (M4-M7 of `docs/plans/2026-12-07-simple-first.md`, about
a week of work). Until then a reader sees two looks at once:

- **Dark mode clashed.** Old screens and sheets were navy (`#0A0C18`, sheets
  `#151830`) beside the paper's warm near-black (`#1A1917`), under a paper bar
  that sits on every screen.
- **The old action colour was indigo `#3451C7`**, inside the owner's no-purple
  fence (`rule-no-purple`), on 40 lines, the first-steps bar on Today among
  them.
- **Today itself mixed looks**: *Start here* in the serif with the indigo bar,
  an old toast, and old sheets that shrank the page to 92% over solid black
  where a paper sheet only dims it.
- **Settings > Look was confusing**: two options called *Calm* (a row colour
  and a background), a *Dusk* theme that paper draws as Dark, and a
  *Background* choice whose orbs (some of them purple) showed only on old
  screens. `dec-one-new-look` already settled one look, light and dark, with
  no orbs or glass.
- **Small breakages**: the text selection handles were iOS blue (the
  Cupertino handles fall back to `systemBlue` with no theme), the paper ink
  button's 600 weight was not applied (a `fontWeight` without the `wght` axis
  leaves a variable face where its variation says), Edit Today's drag shadow
  was drawn in ink and glowed in dark, and *Start Study mode* (ADR-0128 §3)
  had been drawn nowhere since Today was rebuilt.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Wait for M4-M7 and convert each surface fully | No interim state | A week or more of two looks, the clash the owner asked about, on the phone they are testing |
| Convert the most visible screens first, leave the rest | Today, Path, You look right sooner | Every sheet opened from them still clashes; the seam moves rather than going |
| **A bridge: the old tokens take the paper's values now, then convert surface by surface** | One look on the next APK; the conversions that follow change structure, not colour; nothing a reader sees is navy or indigo | Old surfaces keep their old shapes (glyph tiles, rows) until converted; two sets of tokens live side by side for a week |
| Delete the old tokens and point every caller at `Paper` in one change | No bridge to remove later | About 14,500 lines of sheets touched at once, no way to review it, and every golden moves for structure and colour together |

## Decision

1. **`Palette.light` and `Palette.dark` take the paper's own values**
   (`design/paper/tokens.dart`): ground, surface (the paper's sheet), sunk,
   rule, hairline (`ruleSoft`, `rim`, `glassEdge`), the three inks, pane and
   glass. **`accent` is ink and `onAccent` on-ink**, so a primary action is an
   ink button everywhere and the indigo is gone. The four temperature colours
   stay: colour still means a temperature. `orbs` is empty and `frost`
   transparent. The extension's `popup.css` and `content.js` carry the same
   values (`extension/test/palette.cjs`).
2. **`Typo` draws in the paper's two faces**: `hero` in Bricolage at width 80
   and weight 700, as the paper's sentence is; every other role in IBM Plex
   Sans, the figures with tabular figures where they were IBM Plex Mono.
   Newsreader, Geist and Plex Mono stay in `fonts/` until M7.
3. **Dusk and the Background choice go** (`dec-one-new-look`). `ThemeChoice`
   is Automatic, Light or Dark; a stored `dusk` opens as Dark and is written
   back as Dark; `Palette.dusk` remains only as a name for `dark`. Every stored
   backdrop opens as Paper, so old panes draw solid and the moving light never
   asks for a frame. The enum and the painter stay until M5 deletes them.
4. **An old sheet is a paper sheet to look at**: the paper's scrim, the
   paper's sheet colour and 28-point radius, no hairline and no shadow, and
   **the page holds still under it** and dims, as it does under a grown sheet.
   The shell's ground is the paper's, not black. The toast, the tablet rail
   and the empty pane are drawn from `Paper` and `PaperType`.
5. **Today is wholly paper**: *Start here* is a `PaperLabel` with its count,
   an ink bar on the sunk ground, `PaperRow`s and a tick; *Start Study mode*
   is drawn again under the study block on now or next, only where the core's
   `DayBlock.focus` says it may be offered.
6. **The small fixes**: the selection handles take ink from a
   `CupertinoTheme` in `Chrome`; `InkButton` and `QuietButton` name the `wght`
   axis; Edit Today's drag shadow is drawn from the scrim.
7. **A guard**: `app/test/one_look_test.dart` lists every file in `lib/` that
   still uses the old look (`Skin.of`, `Palette`, `Typo.`, `showSheet`,
   `showRoom`, `AppRow`, `Ledger`, `Frost`, `GlassPaint`, `MovingLight`, a raw
   `Curves.`, a colour literal that is not transparent). A new file may not
   join the list and a file that stops using the old look must leave it, so
   the list only shrinks; it is empty at M7.

## Consequences

- **The next APK is one look**, light and dark, though Path, You, Settings,
  Review and most sheets keep their old shapes until M4-M7.
- **Almost every golden moved** (255 re-recorded, read before recording): the
  navy and indigo became paper, the serif became Bricolage and Plex. Seven
  shots of states no reader can reach went with them: the three Dusk frames
  and You in the Calm and Soft backgrounds. One shot was added: the Look room
  at 200% in dark (`theme-small-dark-200`). 336 goldens.
- `tokens.dart` left `hue_fence_test`'s list: it no longer holds a fenced
  colour.
- **It forecloses** Dusk and the moving light as choices. ADR-0098 (Dusk) and
  ADR-0161's backgrounds are superseded in what a reader can choose; their
  code goes at M5 and M7.
- The page shrinking to 0.92 under a sheet (ADR-0156's lifted page) is gone
  for old sheets as it already was for grown ones; `Lift` and `_Receding`
  stay inert until M7 removes them.
- Nothing in the core changes: no op, no schema change.

## Revisit when

- The owner, on the phone, finds an old surface that still reads as a
  different app: convert it first, ahead of the plan's order.
- M7 finishes: `Palette`, `Typo`, the old fonts and this bridge are deleted,
  and `one_look_test`'s list is asserted empty.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

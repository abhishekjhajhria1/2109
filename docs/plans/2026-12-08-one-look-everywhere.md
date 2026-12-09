# One look everywhere, nothing broken, easy to use

*Approved by the owner on 8 Dec 2026. Step 1 (the bridge) is built: ADR-0205. Step 2 (M4) is built, with five deferrals named in the memory node `feat-m4-remaining-sheets`: the concept trail's frame and `showSheet` go in M6, the share card's map in M7, the Settings rows with their rooms (M6), goals with Path (M5). Step 3 (M5) is built: Path, You and the Desk in paper, the glass, the moving light and the Background pref deleted; its four leftovers are in `feat-m5-path-you`. Step 4 (M6) is built: Settings in five rooms with a search over them, the Sleep times row, the calendar's search entry, a test that every consent has a row, Review and Curious in paper, the concept trail on the grown sheet, `showSheet` and `Sheet` deleted, and a fault in every grown sheet's clip found and fixed; see `feat-m6-settings-rooms`.*

## Context

On 8 Dec 2026 the owner asked: *"Please make sure theme is consistent and
anything doesn't look broken and is easy to use"*. Three read-only sweeps found
the app is in two looks at once.

**Only Today and half the sheets are in the new paper look** (ADR-0191,
ADR-0198). Path, You, the Desk, Review, the Atlas, Settings, day one, the
"core did not open" screen and **26 sheet files (about 14,500 lines)** still
draw from the old `Palette`/`Typo`.

What a reader actually sees today:

- **Dark mode clashes.** Old screens and sheets are navy (`#0A0C18`, sheets
  `#151830`) next to the warm near-black paper (`#1A1917`), under a paper bar
  that sits on every screen.
- **The old action colour is indigo `#3451C7`**, which falls inside the
  owner's no-purple fence. It appears on 40 lines in 13 files, including the
  first-steps bar on Today.
- **Today itself mixes looks:**
  - *Start here* is in the old fonts with the indigo bar;
  - the toast is old;
  - old sheets opened from Today shrink the page over solid black;
  - the app's default text is Geist.
- **Settings > Look is confusing:**
  - two "Calm" options;
  - a Dusk choice that paper draws as Dark;
  - a Background choice whose orbs (with purples) only show on old screens.
- **Small breakages:**
  - text selection handles are iOS blue;
  - the paper ink button's 600 weight is probably not applied;
  - Edit Today's drag shadow glows in dark;
  - nine tap targets are under 44 pt;
  - two fixed-height boxes clip text at 200%: the Settings room title and the
    exam day cell.
- **Things you can't reach any more:**
  - *Start Study mode* (ADR-0128 §3) has drawn nowhere since Today was rebuilt;
  - 6 of + Ask's 13 Go-to doors open old screens.

The conversion itself is already approved: M4-M7 of
`docs/plans/2026-12-07-simple-first.md`, and the owner's yes to the new look
(`dec-simple-first`). It was queued after the + Ask chat (8 Dec plan, Phase 4).
The chat waits on the owner's yes to the drawing, so this moves forward now.

`dec-one-new-look` already settles that there is one look, light and dark, with
no orbs or glass. So Dusk and Background go without a new question.

## Approach

### Step 1: one look on day one of the work (a bridge, about a day, ships an APK)

Make every old surface draw in paper colours and type now, so nothing clashes
while the screens are converted one by one.

1. **Retint the old palette to paper values.**
   - In `app/lib/design/tokens.dart`, the `Palette.light`/`dark`/`dusk` fields
     take their values from `Paper` (`app/lib/design/paper/tokens.dart`):
     ground, surface, sunk, hover, rule, ruleSoft, the three inks, pane and
     glass.
   - `accent` becomes ink and `onAccent` becomes on-ink, so the indigo is gone.
   - Orbs go neutral or off. `dusk` equals `dark`.
   - The four temperature colours stay (colour still means a temperature).
   - `theme_test` contrast must still pass.
2. **Map the old type to paper type.** `app/lib/design/type.dart` `Typo`
   roles move to IBM Plex Sans for text, tabular for numerals, and Bricolage
   only for the hero/one-sentence role. The font files stay until M7.
3. **Paper defaults at the root:**
   - default text style (`design/chrome.dart:38`) and ground;
   - `WidgetsApp.color` follows the theme (`main.dart:114`);
   - the home-screen widget image is painted from Paper (`main.dart:357`).
4. **Old sheet frame in paper.** In `shell/sheet.dart`:
   - `Paper.scrim` and `Paper.sheet`, radius 28, no 40 pt shadow;
   - the page no longer shrinks over black (`shell/shell.dart:768`,
     `:1084-1092`); it recedes the way a paper sheet does.
5. **Paper toast** (`shell/shell.dart:1149`), plus the tablet rail and empty
   pane (`:1262`, `:1390`).
6. **Today's leftovers:**
   - *Start here* (`screens/first_steps.dart`) in paper: `PaperLabel`,
     `PaperRow`, an ink bar;
   - **put *Start Study mode* back** under the study block on now or next, as
     ADR-0128 §3 says, using `FocusStartRow` (`sheets/focus.dart:193`) restyled.
7. **Settings > Look made plain:**
   - theme is Light, Dark or System; a stored Dusk opens as Dark;
   - the Background choice goes;
   - the Calm/Pastel switch is drawn in paper (`shell/prefs.dart`);
   - the theme previews use Paper.
8. **Small fixes:**
   - selection handles in ink (`design/paper/kit.dart:1249`,
     `design/kit.dart:841`);
   - `InkButton`/`QuietButton` weight through the weighted helper
     (`paper/kit.dart:244`, `:274`; see `type.dart:193`);
   - Edit Today's drag shadow from the scrim, not ink (`edit_today.dart:474`).
9. **A guard so it can't drift back.** New `app/test/one_look_test.dart`, in
   the style of `hue_fence_test.dart`: it scans `lib/` for `Skin.of`,
   `Palette`, `Typo.`, `showSheet`, `showRoom`, `AppRow`, `Ledger`, `Frost`,
   `GlassPaint`, `MovingLight`, `Curves.`, and `Color(0x` outside the token
   files. Its per-file allow-list may only shrink, and it ends empty at M7.
10. **Record it.**
    - ADR-0205 (old tokens draw paper values until deleted; Dusk and
      Background go);
    - memory nodes;
    - the status doc.

### Step 2: M4, the rest of the sheets (about 2 days)

Template by template, on the M3 pattern (commits 9a3c891, c5b53a1, 563624b):
`showGrown` plus `ListSheet` / `FormSheet` / `PickerSheet`, with `PaperRow` in
place of `AppRow`/`Ledger`. The groups, in order:

1. Capture review: shot, document, facts with `_DateChoices`, caught, kept,
   listen, speak, quarterly.
2. Report: week, look back, letter.
3. Consent and pairing: focus, connect, devices, party, partner, folder.
4. The rest: concept, note, life (Timetable), practice, share, ask,
   shelf_note.

`chat.dart`'s answer cards keep their structure and take only the bridge's
colours, because the + Ask chat replaces them.

As each sheet converts:
- its tap targets go to 44 pt and fixed heights become `minHeight`;
- it gets a golden: pixel light and dark at 100%, small light at 200%.

`showSheet`/`Sheet` are deleted with their last caller.

### Step 3: M5, Path and You with the Desk (1-2 days)

- Both screens join `Shell.paper` (`main.dart:265`).
- `Frost`, `GlassPaint`, the `MovingLight` ground and orbs, the Background
  pref and Path's landscape picture are deleted.
- Old screens pass the tapped row, so sheets grow from it (known-traps 3490).

### Step 4: M6, Settings in five rooms, and Review (1-2 days)

- **Settings** becomes five rooms as the plan says: Your days, Assistant,
  Privacy, Connections, Look and data. The missing Sleep times row is added,
  and the calendar gets a search entry.
- **Review and Curious** move to paper; the room title stops clipping.

### Step 5: M7, the Atlas and day one (drawing first)

- The Atlas moves to paper.
- **Day one is drawn for the owner's yes before any code**, per the owner's
  rule.
- Then the deletions:
  - `Palette`, `Typo`, the old motion tokens, Newsreader/Geist, scene/sky;
  - the core-failed screen in paper;
  - the `hue_fence` and `one_look` allow-lists asserted empty.

If the owner says yes to the + Ask drawing, the chat build slots in after
Step 2, since it replaces the old answer cards.

## Showing the owner

After Steps 1, 2 and 3, a **contact sheet** of every screen and sheet (light
and dark, from the camera) is published as one private artifact, so the owner
can scan it on the phone. An APK follows: `node tools/build-apk.cjs
--no-message-watch`. The status doc says what changed.

## Verification

Run on every step:

1. `flutter analyze`, then the full `flutter test` with
   `LD_LIBRARY_PATH=../target/release`.
2. The camera: `flutter test test/shots/shots.dart`.
   - Read the failures and diffs before re-recording; only the intended
     surfaces may change (known-traps 2291).
   - New goldens for every converted sheet. Fix the stale shot counts in the
     docs.
3. `one_look_test` and `hue_fence_test` allow-lists shrink in the same commit.
4. Per flow, the `mobile-ux` eight-point check:
   - system back;
   - one primary action at the bottom;
   - empty and failure states;
   - 44 pt targets;
   - 200% on the 360 pt phone in both themes.
5. `cargo test`, only if the core is touched (this work is UI-only).

No emulator runs in this container (no KVM), so the last check is the owner's
phone with each APK. The plan says so in the status doc.

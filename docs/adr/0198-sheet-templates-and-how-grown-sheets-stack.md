# ADR-0198: Sheet templates, and how grown sheets stack

- **Status:** Accepted - 7 Dec 2026. Being built as M3 of
  `docs/plans/2026-12-07-simple-first.md`; **not run on a phone**. Extends
  [ADR-0191](0191-one-look-at-launch-ask-as-a-key-tokens-in-the-core.md) §6
  (the sheet that grows from what was tapped) to every list, form and picker
  sheet. Keeps [ADR-0101](0101-two-panes-a-detail-beside-its-list.md)
  (a sheet is the pane two panes wide) for the grown sheet. Leaves
  [ADR-0088](0088-one-sheet-however-deep.md) (one sheet however deep) to
  concepts.
- **Date:** 2026-12-07
- **Deciders:** the owner, who approved *Simple first* (`dec-simple-first`)
  and the M3 plan on 7 Dec 2026; the builder, for the stacking rule and the
  templates' parts.

## Context

The 5 Dec redo plan (R3) said the sheets would be *"merged into about 8
templates"*, and *Simple first* put the first half - lists, forms and
pickers - in M3. On 7 Dec the app drew a sheet two ways:

- **The grown sheet** (`shell/grow.dart`, ADR-0191) for five sheets: Today's
  item, due and get-back sheets, + Ask and Edit Today. It grows out of the
  tapped thing and goes back into it.
- **The old sheet** (`shell/sheet.dart`) for 48 `showSheet` calls in 38
  files, in the old kit (`AppRow`, `Ledger`, `Writing`, `Frost`,
  `HueTile`, `Act`, `Choice`, `Segmented`).

The first half is 23 sheets (5 pickers, 9 forms, 9 lists). Moving them onto
the grown sheet as it stood would have broken four things the old sheet
did:

- **Two panes wide** the old sheet draws itself as the pane beside the list
  (ADR-0101, I-76). The grown sheet covered the whole window like a mode.
- **Sheets open from sheets.** Money opens a spend, To do opens a task, a
  note opens the card maker and that opens Your own AI. Two grown sheets
  each laid a full-window shade, so the page went twice as dark.
- **A form's *Save*** sat at the end of the body, scrolling away above the
  keyboard.
- **Some sheets open with nothing tapped** - a shortcut, a notification,
  Ask with its key not drawn. The shell handed Ask its own context, which is
  above the `ShellScope` it builds, so opening Ask that way could not find
  the shell.

## Options considered

**A sheet opened from inside a sheet**

| Option | Pro | Con |
|---|---|---|
| Replace in place, as the concept trail does (ADR-0088) | One panel, one shade | A form over a list loses the list; closing the form shows nothing to return to, and every sheet needs a back step |
| Close the first, then open the second from the row that outlived it (what Today's sheets do) | Works today | The list is gone when the form closes; right for a hand-off, wrong for a list and its form |
| **Stack: the second grows out of the row inside the first, and lays no second shade** (chosen) | The list is still there when the form goes back into its row; the page darkens once | Two panels on screen; only the top one is reachable (as the shell already does) |

**The page behind**

| Option | Pro | Con |
|---|---|---|
| Recede the page under a grown sheet, as under the old sheet | The old depth | Today's grown sheets never did; two depths in one look |
| **No recede; the shade alone says a sheet is up** (chosen) | One behaviour for every grown sheet | The old sheets keep receding until M4 |

## Decision

1. **Three templates** (`design/paper/sheets.dart`), built from the Paper
   kit and opened with `showGrown`:
   - **List** - an optional lead line from the core, sections of rows under
     their labels, an empty line, buttons at the end.
   - **Form** - fields and choices, and *Save* in the sheet's **foot**:
     under the scroll, above the keyboard.
   - **Picker** - the options as rows; a tap is the choice. It writes,
     closes, and says what happened, with Undo where the core can undo.
   They draw the approved sheet: a 22 pt title, sentence-case labels, 40 pt
   pills that go ink when chosen, sunk value boxes, ink and quiet buttons.
2. **A sheet opened from inside a sheet stacks on it.** It grows out of the
   row tapped and goes back into it, so what was under it is still there.
   **The page darkens once, however deep:** a sheet - grown or old - lays no
   shade over a sheet that has already laid one (`UnderSheet`). Its scrim
   is still a *Dismiss* button (I-48). A hand-off that should not come back
   (a capture into a note) still closes first and opens from the row.
3. **Two panes wide, a grown sheet is the pane**, exactly as the old sheet
   is (ADR-0101): beside the list, no scrim, fading in rather than growing,
   closed by its *Close*; a new pane replaces the one under it.
4. **With nothing tapped, a grown sheet rises from the window's foot**
   (`rise`) and goes back down into it. Ask opened with its key not drawn is
   given a context under the shell and rises.
5. **No recede.** The page behind a grown sheet stays where it is; the
   shade says a sheet is up.
6. **Haptics follow ADR-0197:** a choice inside a form is a *step*; a pick
   that writes and closes, or a *Save*, is *done*; a refused write is
   *refused*; opening is silent.
7. **Sentences stay where they are for now.** The converted sheets still
   build about 300 sentences in Dart. Each converted file joins
   `slice_words_test` with its count frozen; the count may only fall.
   Moving them into the core is later work.

No op, no schema change.

## Consequences

- The four capture-review, report, consent and room templates follow in
  M4 on the same sheet; `_DateChoices` moves there with the reviews it
  opens over.
- A sheet no longer knows whether it is the first on the stack; it asks
  `UnderSheet`. A room (opaque, the whole window) lays no shade, so a sheet
  over Settings still darkens it.
- The old sheet keeps its recede, glass-era handle and pane for the M4
  half; `showSheet` is deleted in M4.
- Forecloses a second shade per depth, and replacing a list with its form.
- Only a phone can say whether a stacked form reads clearly over its list,
  and whether *Save* above the keyboard feels right.

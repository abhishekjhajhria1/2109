# `app/` — the phone

The Flutter surface. **It owns no logic.** Every number, every sentence, every
schedule and every temperature comes from the Rust core over the C boundary; this
module decides only how to put them on glass. If you are writing a threshold, a
palette entry, a duration or a scheduling rule in Dart, it belongs in
`crates/core/` instead — see rule 3 in `../AGENTS.md`.

Deleted on 2 Sep 2026 and rebuilt from nothing over 2–3 Sep 2026.

## What is here

| Path | Owns |
|---|---|
| `lib/core/` | The FFI boundary. `brain.dart` binds the C API, `answers.dart` parses every DTO, `view.dart` holds `CoreHost` — the single read/write path. `worker.dart` reads the refresh on the core's own isolate, so the screen keeps drawing (ADR-0199); writes stay on the UI isolate, and under `flutter test` the refresh is read inline. |
| `lib/design/` | The design system: palette, type, glyphs (stroke paths, never a font), the hue tiles a place wears (`hue.dart`), the kind tints of a block (`atmosphere.dart`; its light and frost went in M5, ADR-0205), the paper look (`paper/`), metrics, motion, the sky painter, and the six haptics (`feel.dart`, ADR-0197: done, refused, toggle, step, graded, finished, behind Settings' Vibration switch; the two Android-only kinds go to `Feel.kt`). |
| `lib/design/paper/` | **The new look** (ADR-0191), which Today, the + Ask sheet, the item sheet and, since M3, the first half of the sheets are drawn in: `Paper` colours held to the core's `design::paper` by `test/paper_test.dart` (`tokens.dart`), Bricolage and Plex (`type.dart`), springs from the core's (response, damping) pairs (`motion.dart`), the timed row, buttons, the pen tick and pictograms, and for the sheets the row, the entry (a row with buttons under its words), the field, the one-of choice, the sunk value box and the empty line (`kit.dart`), the three sheet templates - list, form, picker - over the grown sheet (`sheets.dart`, ADR-0198), and the day's sentence rewritten word by word (`say.dart`). The older screens read `lib/design/` until they convert. |
| `lib/shell/` | Three peers (Today, Path, You), the bar with its **+ Ask** key (`bar.dart`), the sheet that grows out of what was tapped (`grow.dart` - a body with a foot under it, or a page a form lays out itself with `SheetScroll` and `SheetFoot`, ADR-0198), sheets and rooms, settings (`prefs.dart`) and the frame meter that *Speed on this phone* reads (`frames.dart`). **No `Navigator`, no Material.** |
| `lib/screens/` | Day one (`begin.dart`), Today in the new look (`your_day.dart`, with the week in `your_week.dart` and the sections drawn as tiles in `day_tiles.dart`, ADR-0195 §6), Path (`path.dart`), You, the Atlas, and Review. Today draws the core's `day.sections` in order, as rows or tiles, and decides neither which nor how (I-89). The older Today (`today.dart`) went in M1 of the simple-first plan; `chat.dart` holds the cards and the thread the + Ask sheet shows; the full-screen Ask they came from went in M2 (ADR-0197). |
| `lib/sheets/` | Every sheet: the + Ask sheet (`plus.dart`), a row of the day (`block.dart`), a deadline from Due soon (`due.dart`), a person from Get back to (`get_back.dart`, ADR-0194), Edit Today (`edit_today.dart`, ADR-0195: the four setups, the sections on and off in order, Tile or Row beside each), a concept, To do (`tasks.dart`), Timetable (`life.dart`), Look back (`week.dart`), a skill, Settings, work hours (`work_hours.dart`, ADR-0192) and the rest - and the doors (`doors.dart`): thirteen places, then Settings' own rows, found by typing in + Ask (ADR-0155, ADR-0197). **Two looks until M4** (ADR-0198): 23 sheets are grown sheets on the list, form and picker templates - the pickers (come back to, exam day, what's in the way, count as practice, remind), the forms (Your own AI, a card, a goal, food and water, a spend, the budget, a skill, words to listen for, work hours) and the lists (*Needs you* and its cards in `lib/screens/`, keep something, a date in a note, money, a kept page, roadmaps, To do and a task, your topics); the rest still open on the old `Sheet`. |

## The rules that bite

- **`CoreHost.act` is the only write, and it re-reads every projection after.**
  A screen never patches its own state. See the header of `lib/core/view.dart`.
- **Never a bare `as int?` or `as double?`** on anything from the core. A whole
  JSON number decodes as `int`, the cast throws, and a release build shows a grey
  rectangle with no message. Use the coercers in `lib/core/answers.dart`.
- **`expectedSchema` in `lib/core/brain.dart` must match the core's
  `SCHEMA_VERSION`.** Two build systems that know nothing about each other; this
  check is the only thing between a forgotten core rebuild and a wrong schedule.
- **Every screen survives 85% and 200% text scale on a 360pt phone.** That width
  is where four grade columns, the bar's three words and its + Ask key, and a
  two-line row all run out of slack.
- **The `.so` files are not built by anything here.**
  `android/app/src/main/jniLibs/` holds a prebuilt `libbrain.so` per ABI. Change
  the core and nothing in this module rebuilds them for you.

## Verifying a change

```
flutter analyze
flutter test                      # assertions
flutter test test/shots/shots.dart   # the camera: 374 golden screenshots
```

The camera is named `shots.dart`, not `shots_test.dart`, **so `flutter test` does
not collect it** — a camera has no business failing the suite. Update it with
`--update-goldens` and *look at the PNGs*.

**None of the three catches a dead tap.** `ShellScope` was broken for every
destination in the app while all three were green — see the entry in
`../docs/known-traps.md`. Run it on a device before calling a surface done:
`../docs/runbooks/run-on-android.md`.

## Known gaps

- Three ADR citations in this code do not resolve — `ADR-0010` (`review.dart`),
  `ADR-0024`, `ADR-0025`. Those ADRs were deleted on 2 Sep 2026 and the decisions
  live in `../WHAT-WE-ARE-BUILDING.md`.
- `_CloseScreen.reviewed` in `screens/review.dart` is passed and never read.
- The app calls 25 of the 58 functions the C boundary exports. The inbox, the
  library, the workings page, rapport, export/import and the sync primitives are
  all compiled into the shipped `.so` and never asked for.

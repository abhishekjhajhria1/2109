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
| `lib/core/` | The FFI boundary. `brain.dart` binds the C API, `answers.dart` parses every DTO, `view.dart` holds `CoreHost` — the single read/write path. |
| `lib/design/` | The design system: palette, type, glyphs (stroke paths, never a font), the hue tiles a door wears (`hue.dart`), first light and frost (`atmosphere.dart`), metrics, motion, and the sky painter. |
| `lib/shell/` | Three peers (Today, Grow, You), the liquid-glass bar with its lens, sheets and rooms. **No `Navigator`, no Material.** |
| `lib/screens/` | Day one (`begin.dart`), Today, Grow (`path.dart`), You, Ask, the Atlas, and Review. |
| `lib/sheets/` | Every sheet: a concept, the list, the week, a skill, Settings and the rest - and the doors (`doors.dart`): every place, found by typing it in Ask (ADR-0155). |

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
  is where four grade columns, four navbar labels and a two-line row all run out
  of slack.
- **The `.so` files are not built by anything here.**
  `android/app/src/main/jniLibs/` holds a prebuilt `libbrain.so` per ABI. Change
  the core and nothing in this module rebuilds them for you.

## Verifying a change

```
flutter analyze
flutter test                      # assertions
flutter test test/shots/shots.dart   # the camera: 100 golden screenshots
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

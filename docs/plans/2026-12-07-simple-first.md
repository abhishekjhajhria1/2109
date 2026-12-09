<!-- Approved by the owner on 7 Dec 2026 (their answers to q-simple-lovely: "Simple first (Recommended)", all eight widgets, the four setups). Copied from the planning session so it survives; the memory graph records each answer in the owner's words. -->

# Simple first: convert the app, Edit Today, the feel, then eight widgets

*(The plan before this is done. Test APKs without the listener, the status doc, deadlines and people to get back to are all pushed to PR #21. The head is 5bde4f7; CI passes except Cloudflare's known saekhi branch build.)*

## Context
**What the founder said on 7 Dec:** *"it is just wayy too much and just trying to understand what we do is a task for users"*. They asked for:
- a minimal app, with *"cool animations haptic feedback"*;
- a Today people can customise: *"let's give them option"*;
- more home-screen widgets that are *"extremely use full and interac..."*;
- easier navigation;
- a list of the features we took from other apps.

**What I sent back:** the *Simple and lovely* drawing (https://claude.ai/artifact/FhbJ2C8UwwUqFaPGrwdSVk).

**Their answers:**
- **Simple first (before smart files).** This also counts as their yes on the new look (`q-redo-slice`), so R3 starts.
- **All eight widgets.**
- **Edit Today with four setups:** Student, Work, Learner, Just the day.

**Measured in the code:**
- 51 `showSheet` calls in 40 files;
- 34 Go-to doors in Ask;
- 10 Settings groups with about 45 rows;
- 3 surfaces titled "Your week";
- 4 widgets, only one with a tick.

**Two findings on Edit Today:**
- ADR-0081's `TodayComposed` exists, but the live Today (`your_day.dart`) never reads it.
- The widgets are plain RemoteViews, not Glance.

**Outcome:** one look and one name per thing. Today, the home screen and every page give each person what they chose, and each milestone ends in an APK for the founder's phone.

## Step 0: record and correct (one commit, before any code)
- **`docs/memory/graph.json`:**
  - The founder's three answers go in verbatim.
  - `q-simple-lovely` and `q-redo-slice` become answered, with decision nodes for: simple first, all eight widgets, the four setups.
  - `feat-widget-set` is corrected: RemoteViews, not Glance.
  - The State line is updated.
- **The drawing**, republished at the same URL:
  - widgets are "Android's own widget views", not Jetpack Glance;
  - Needs you stays fixed inside the timeline, because it holds go-aheads (ADR-0184), so it comes off Edit Today's switches;
  - the presets match the list below.
- **The status doc:** "Building now: simple first, M1".

## Milestones (one commit per step; docs and memory in the same commit; each milestone ends in an APK)

| # | What | Deleted in it |
|---|---|---|
| **M1** | Today and Edit Today (detailed below) | `screens/today.dart`, `ahead.dart` and `add_row.dart` (move `WardCard`→`needs_you.dart` and `openResurfaced`→`desk.dart` first); `sheets/compose.dart`; Settings' `_Composition` row; `brain_today_composed_op` and its WASM twin; `screens/picture.dart`; the 11 tests and the shots that import them |
| **M2** | **Ask's Go-to list cut to about 12.** | `AskScreen` in `chat.dart`; the duplicate doors; the extra "Your week" titles |
| | **One name per thing:** "To do"; "Week" only on Today; "Look back"; "Timetable". These change in core `day.rs:180`, `life.rs:1224`, `about.rs:870`, in Dart and in the widget strings, and Ask still understands the old words. | |
| | **The haptics map and its switch.** | |
| | **ADR-0197:** thirteen doors, one name per thing, six haptics (built 7 Dec). | |
| **M3** | Sheet templates, first half: list, form and picker (23 sheets) on `showGrown` and the Paper kit. **ADR-0198** (detailed below; built 7 Dec) | `showSheet`, Frost and HueTile in those files; the dead `showReminder` |
| **M4** | Second half: capture review, report, consent/pairing, full-screen room (with `_DateChoices`, which only opens over the reviews) | `shell/sheet.dart`'s `showSheet`, `showRoom`, the rest of Frost |
| **M5** | Path and You | GlassPaint; the MovingLight orbs, including the ground at `shell.dart:997`; the Background pref |
| **M6** | **Settings in five rooms:** Your days, Assistant, Privacy, Connections, Look and data. It adds the missing **Sleep times** row, which makes `ready.dart:227` true. | The ten groups and the old search index (`settings.dart:202-651`) |
| | **Review.** | |
| **M7** | **A 30-second day one**, drawn first for a yes. It ends on the four setups and says, in three lines, what Saekhi does. | scene, sky, Newsreader/Geist with `type.dart` and the font files, the old motion tokens; `hue_fence_test`'s allow-list is emptied and asserted empty |
| | **Atlas.** | |
| **M8** | **Widgets: Now, Today, Review, + Ask.** Two ADRs of their own, numbered when written (0199 went to the core's isolate on 8 Dec). **Review's privacy rule is asked before it is built** (below). | The Landscape/Sky widget (Android and Swift); `glance.dart`'s Dart-chosen "next" (a rule-3 breach) |
| **M9** | **Widgets: Due, Get back to, This week, Counters (water, spent, practice).** The same names on iPhone. | `CalendarGlance`'s separate copy, now one core answer |

If a Play-test date comes up, M8 and M9 can move to just after M2: they touch no screens.

## M3 in detail: the first half of the sheets (ADR-0198)
Approved by the owner on 7 Dec 2026 (the M3 plan). 23 sheets, about 4,700 lines:
- **Pickers (5):** come back to, exam day, what's in the way, count as practice, remind.
- **Forms (9):** Your own AI, make a card, a goal, food and water, a spend, the budget, a skill, words to watch, work hours.
- **Lists (9):** Needs you, keep something, a date in a note, money, a kept page, roadmaps, To do, one task, your topics.

**The grown sheet first** (`shell/grow.dart`): the pane two panes wide (ADR-0101, I-76); stacked over a sheet it lays no second shade (`UnderSheet` in `shell/shell.dart`, and the old sheet honours it too); `rise` for a sheet with nothing tapped (and Ask with its key not drawn, which handed `showGrown` a context above the shell); a `foot` for *Save* above the keyboard.

**Then the kit and the templates** (`design/paper/`): `PaperPress` lets go at touch slop; `PaperRow`, `PaperField` (+ Ask's field made public), `PaperChoice`, `PaperBox`, `PaperEmpty`; `ListSheet`, `FormSheet`, `PickerSheet`; one `sheetWrite` that plays *refused* on the core's refusal.

**Then pickers, forms, lists**, one commit each. The skill form's *Remove* stops closing twice (it closed whatever was under it when opened from a door). Each converted file joins `slice_words_test` with its sentence count frozen.

## M1 in detail: Edit Today (ADR-0195, schema 38→39)

**Core** (`crates/core/src/op.rs`, `projection/shape.rs`, new `today.rs`):
- **Nine new `Band` variants**, appended at the end of the enum: `GetBackTo`, `DueSoon`, `Timetable` (attendance, marks, a crowded week), `Goals`, `Money`, `FoodWater`, `Practice`, `ComeBack` (resurfacing), `Review`.
  - `Notes` and `Next` are reused.
  - The other seven old bands still decode and are never offered.
- **A setup is a preset, not an op of its own.**
  - `Setup { Student, Work, Learner, JustTheDay }` is added as an optional `setup` field on `TodayComposed`.
  - Absent means it is left out of the encoding, so old ops re-encode byte for byte.
  - A tap on a setup writes the preset's bands. A switch or a drag rewrites the whole list with the same setup.
  - The core's label reads "Student" or "Student, changed".
- **When the reader hasn't chosen:** the setup comes from `DaysSaid` (`op.rs:978`): Studying or Both → Student; Working → Work; otherwise Just the day. Older ops without a setup are ignored.
- **The presets:**
  - **Just the day:** Get back to, Due soon. This is exactly today's Today, so nobody's screen changes.
  - **Student:** Due soon, Timetable, Get back to, Review, Money.
  - **Work:** Get back to, Due soon, Goals, Money.
  - **Learner:** Review, Next, Practice, Due soon, Come back to, Notes, Goals.
- **Always there:** the date, the sentence, Day|Week, the timeline (Earlier, Now, Needs you, Later today), first steps.
- **`today.rs`, at the end of `Session::day_with`** (`session.rs:1922`), fills `Plan.sections` in the reader's order:
  - it drops bands whose feature hasn't arrived, and sections with nothing in them;
  - it computes only the wanted sections, from the existing queries (`life_today`, `goals`, `spending`, `health`, `practice`, `resurface`, `note_shelf`, due cards);
  - money, food and water, and practice get a one-line starter from the core.
- **Section names come from the core.**

**Wire, FFI and WASM:**
- `today_set_op(op_id, at, setup, bands)` replaces `today_composed_op` and refuses unknown, legacy or repeated bands.
- `composition()` answers `{setup, changed, setups, sections:[{key, name, on}]}`.
- `DayDto` (`wire/src/tasks.rs:526`) gains `sections`.
- `brain_today_set_op` is added to `brain.h` and WASM, and to the test that checks C and WASM return the same bytes.
- The migrate step 38→39 is `Widens`. `SCHEMA_VERSION` and `expectedSchema` both go to 39.
- Both `libbrain.so` files are rebuilt and stamped (`build-cores.sh`) in the same commit.

**App:**
- `your_day.dart` loops over `day.sections` with one Paper section widget. No Dart `if` decides whether a section shows.
- New `sheets/edit_today.dart`, opened with `showGrown`:
  - it uses the widgets library's `ReorderableList`;
  - it opens from Today's foot and from a long press on a section name;
  - it has a "Back to the setup" button.
- **Roomy or Compact** is a `density` pref in `settings.json`, beside `RowColour` (`shell/prefs.dart:114`). It is not an op. Its compact tokens live in `paper.rs`, mirrored in `tokens.dart`, and targets stay at least 48 dp.

**Tests:**
- **`shape.rs`:** order is honoured; a later op replaces an earlier one; a setup-less op is ignored; the setup for each answer to `DaysSaid`; presets name only bands that can be offered.
- **`today.rs`:** an empty section is hidden; only wanted sections are computed.
- **Migration:** a schema-38 log loads, and its ops re-encode identically.
- **Wire:** the refusals; C and WASM give the same bytes.
- **Dart:** `edit_today_test`, Today's order, `slice_words_test` entries, `schema_test`.
- **Goldens:** "Just the day" must match the current Today pixel for pixel; the four setups; Edit Today.
- **New invariant:** Dart never decides whether a section is present.

## Widgets (M8 and M9): two ADRs, numbered when written
**Data:**
- A new `crates/core/src/home.rs` and wire `home_with(session, now, offset, phone)` build every widget's slice from the same `Plan`, `calendar.rs` and the due cards. It has a C export and a WASM twin.
- Dart passes the JSON through whole (`Glance.home`, as `Glance.calendar` does today), and each Kotlin provider draws its own slice.
- Kotlin writes no words and makes no decisions.

**Interaction (minSdk 33):**
- RemoteViews lists with compound-button ticks.
- Taps go to the existing inbox (`Inbox.kt` → `inbox.jsonl`) and are recorded on the next open. The widget redraws at once to show Done.
- **New inbox kinds:** `water`, `spent{amount}` (the reader's three most-used amounts, as the core picks them), `practice_started`, `card_graded{card, grade, shown_ms}`.
- Every inbox line carries an id minted in Kotlin, which becomes the op id. Dart takes an optional `opId` on `lifeOp`, `markTask` and `review`. This closes an existing bug: `record()` writes and then clears, so a crash in between recorded a tap twice; the log already drops a repeated op id.
- Every kind has its own case in `inbox.dart` and `inbox_test.dart`.

**What each widget does:**
- **Now:** tick, or Start opens the block.
- **Today:** a scrolling list with ticks.
- **Review:** below.
- **+ Ask:** type, speak or photo into the app. It replaces Say it.
- **Due:** opens the task.
- **Get back to:** Replied is `task_done`.
- **This week:** replaces Your days.
- **Counters:** the core precomputes the next lines, so Kotlin never writes a word.

**The Review ADR:** `glance.dart:17` says no card text goes to the home screen. This is proposed to the founder before M8 is built. The proposal:
- the card is hidden until tapped;
- home screen only, never the lock screen (`not_keyguard`);
- it folds away after 30 s;
- cards are sent only while the widget is placed, and deleted in `onDisabled`;
- the core refuses a grade if the card was reviewed after `shown_ms`.

**What waits for M29 (the native read path):** recording at the tap, a re-plan after a widget tick, a midnight refresh with no app open, and iPhone buttons that act (M28).

## The feel (in M2, as built: ADR-0197)
- **One `Feel` class with six moments**, each an Android kind:
  - **done:** `CONFIRM`, through Flutter's `successNotification` - a tick, a keep, a commit;
  - **refused:** `REJECT`, through `errorNotification` - the core refusing a write, never a warning;
  - **toggle:** `TOGGLE_ON`/`OFF` on API 34+, `CLOCK_TICK` on 33 - a switch;
  - **step:** `SEGMENT_TICK` on API 34+, `CLOCK_TICK` on 33 - Day|Week, setups, pickers, a drag lifting or dropping;
  - **graded:** `selectionClick` - grading a card;
  - **finished:** `mediumImpact` - the one stronger buzz, at the end of a review or of the whole day.
- The first draft's *lift/drop* and *threshold* folded into `step`; nothing fires on scroll, on open or on arrival.
- **The switch:** Look and voice › Vibration (Look and data from M6), a `feel` pref in `settings.json`. The phone's own touch-feedback setting still wins.
- **The platform call:** a `constellation/feel` channel to a small `Feel.kt`, Android only, holding nothing but the call; with no handler, `selectionClick`.
- **Motion still to do:** every sheet on `showGrown` (in M3/M4), a ticked row folding into "Earlier", the reorder lift. A short fade under Reduce Motion.
- **Tests:** `feel_test` with a fake channel; nothing fires with the switch off; a source scan bans `HapticFeedback.` outside `feel.dart`.

## Risks and how each is checked
- **Schema 39:** a schema-38 log fixture; both ABIs and core freshness in the same commit.
- **Today regressing:** the pixel-identical "Just the day" golden.
- **Deleting old systems:** move importers first; `flutter analyze` clean; walk tests; run on the emulator to catch dead taps and screens drawn over others (known traps).
- **The Settings rewrite losing a consent:** a test that every consent op is reachable from one of the five rooms and from search.
- **The cost of sections:** time `day_with` for Learner against Just the day.

## Verification (every milestone)
- **Rust:** `cargo fmt --check` and clippy `-D warnings`, both from the repo root; `cargo test --workspace` (report the count).
- **App:** `flutter analyze`; `flutter test` with the host core; `flutter test test/shots/shots.dart`, looking at every changed golden.
- **Builds and checks:** `node tools/core-freshness.cjs` reports 3 current; the extension harnesses; `node tools/memory.cjs tidy` then `check`.
- **APKs:** `node tools/build-apk.cjs` and `--no-message-watch`; the listener present or absent as expected; the 16 KB check.
- **Then:** `/code-review` and ship-check; the PR #21 body; the status doc; the APK sent with what to try.

**On the founder's phone (can't be checked here):**
- cold start ≤ 0.7 s;
- a tap shows its change in ≤ 100 ms;
- no dropped frames in a fling, a reorder or Day↔Week;
- whether the six haptics feel distinct;
- widgets at 2×2, 4×2 and 4×4, light and dark, at the largest text size;
- each widget tap recorded exactly once after an open;
- the R1 tap counts again.

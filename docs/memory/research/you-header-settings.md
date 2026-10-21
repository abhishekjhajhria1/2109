# You and Settings: redesigning the top of You, and making Settings its own screen

This is research and design only. Nothing in `/home/user/2109` was edited, committed or pushed.

**Sources read:**
- **Code:** `app/lib/screens/you.dart`, `app/lib/screens/desk.dart`, `app/lib/sheets/settings.dart`, `app/lib/shell/shell.dart`, `app/lib/shell/sheet.dart`, `app/lib/screens/curious.dart` (the pattern for a screen pushed through `pushSheet` with no frame around it), `app/lib/core/answers.dart`.
- **Decisions and plan:** `docs/adr/0117-you-holds-the-desk.md`, `docs/adr/0040-…`, `docs/plans/2026-10-19-the-plan.md` (M10 and M11), `docs/glossary.md`, `docs/known-traps.md`, `WHAT-WE-ARE-BUILDING.md` (the refusals).
- **Skills:** `mobile-ux`, `apple-feel`, `motion`, `glass-and-depth`, `taste`.
- **Screenshots:** both images.

---

## 1. What the screenshot shows, and why

| What the owner sees | Cause in the code | Already admitted? |
|---|---|---|
| The sky is a grey scribble of lines | `_ShortSky` draws `SkyTuning.portrait` in a band 11% of the screen tall. On day one that is all 237 unlit syllabus nodes plus their connecting lines, so it reads as grey wire. The fix that would show only the reader's lit stars ("the framing", plan step M10, `SkyTuning.band`) was never built. | Yes. ADR-0117 *Revisit when* says: "The short sky reads as grey dust on a new reader's phone, which is the framing step (M10) not done." The screenshot meets that revisit condition. |
| The gear sits on top of the sky | `you.dart` `_ShortSky` places `_Gear` with `Positioned(top: top + 4, right: M.margin - 10)` inside the picture, on a 78%-transparent disc. | The ADR chose this placement. |
| "237 UNLIT  ONE TICK = 2" is cryptic | `CensusTicks` + `CensusLegend`. This is Today's instrument ruler (ADR-0054), copied under the picture. | No. |
| "0 of 237 held" is bleak | `You.held()` prints a zero on day one. That breaks `mobile-ux` ("Absent beats empty", "Unknown is not zero"). It is also a sentence composed in Dart, which is a small breach of I-9 (the core writes the sentences). | No. |
| The Desk is mostly empty | On day one `Desk` has only the "gathers here" line and two rows. Search, Coming up and Saved are deliberately absent. | Deliberate. |

**The second screenshot ("App was denied access", App usage data, Nogging 0.2.0).** This is Android's *restricted setting* block. Android applies it to apps installed outside an app store, which is how the owner installed this APK.
- The usual fix: Android Settings → Apps → Nogging → ⋮ (top right) → **Allow restricted settings** → confirm → come back and turn on Usage access.
- The current `_ScreenTime` refusal copy only says "Turn on Usage access for Nogging in Android settings". That copy dead-ends on this phone.
- A Play-installed build should not hit the block. Please confirm on the device which installs are affected.
- The Settings design below gives this state its own steps (§4.6).

---

## 2. Where the owner's wish meets the repo's rules

| The owner's wish | The rule it touches | Options |
|---|---|---|
| "Good evening, *name*" | **No name exists anywhere.** There is no op and no pref for it. Storing it in the log is a schema change, which needs an ADR (rule 5). `settings.json` (prefs.dart) would hold it but it would not travel to a new phone (ADR-0113). And I-9 says the greeting sentence must come from the core, not Dart. | (a) **No name.** "Good evening." alone, cheapest. (b) A **`settings.json` name**: device-local, no schema change, lost on a phone move unless backup carries it. (c) A **`NameGiven` op**: travels with the log, needs a schema bump and an ADR via `new-op`. Recommend (a) now and (c) later. In every case the greeting is a core query (`you_header(now)`) taking the clock as a parameter (rule 3). |
| A "Jarvis" status at the top (habits, health, screen time) | Rule 4: only with `WatchingAllowed` and the phone's grant. ADR-0103 / `_Sleep` say "nothing about it is kept". `taste`: never describe the person beyond what the log proves, and no scores. | The header line may *include* a consented signal, worded by the core (e.g. "A long day on screens, so start with a rest"). It must never become a wellbeing score or a ring. If nothing is consented, the line just doesn't mention it. |
| An "N days to GMAT" header | Refused: **no countdown** (WHAT-WE-ARE-BUILDING.md refusals, the Outlook doc). | Say the date ("GMAT on 14 December"), never the days left. |
| A progress ring or percentage at the top | Refused (ADR-0117: "the percentage went, and stays gone"; ADR-0039). | Counts in words, with shape and word, never colour alone (I-35). |
| Settings as "a different screen" | `mobile-ux` allows exactly three kinds of place (destination, mode, sheet). ADR-0117 §3 says Settings "is a sheet, not a destination". A pushed full-screen page with a back arrow is a **fourth kind**. | It needs an ADR, a new row in the `mobile-ux` table and a new row in the `motion` duration table. **Naming:** "page" is already taken in the glossary (kept page, Workings page). I propose calling the new kind a **room** ("a room inside a destination"). |
| Search inside Settings | The plan (Part 2, M11) says: "**Search in Settings: no.** … a second search box beside the Desk's would be a second way to search." | See §4.5. My reading: it searches *switch names*, a different set of things from the Desk, so it is not a second way to the same thing. Still the owner's call. |

---

## 3. Three designs for the top of You

All mocks are at **412pt wide**, about 8.2pt per character, with the 20pt `M.margin` shown as two spaces. The status bar is the first line. In all three, **the gear never sits on a picture**.

### Design A: Greeting header ("an assistant that knows your desk")

You stops being a portrait and becomes the reader's desk, greeted. "Where do I stand" moves wholly to Path ("N of M held", ADR-0039) and Atlas. You then answers one question only: **"What have I kept?"**

```
412pt ────────────────────────────────────────────────
|9:25                                     ✱ ▾ ▮20 |
|                                                 |
|  Good evening                            ╭───╮  |  Typo.hero (Fraunces)
|  Tuesday 20 October                      │ ◡ │  |  44pt target, 36pt disc:
|                                          ╰───╯  |  person glyph or initial
|  What you write, save and say you will do       |  ← core line (you_brief)
|  gathers here. All of it stays on this phone.   |
|                                                 |
|  ┌─────────────────────────────────────────┐    |
|  │ ✎  Write a note                       → │    |  day-one verbs, not an
|  │ ⤓  Keep something you're reading      → │    |  empty state: each is
|  │ ☐  Say what you'll do                 → │    |  an existing flow
|  └─────────────────────────────────────────┘    |
|                                                 |
|  A topic of your own                         →  |
|                                         ( 🎙 )  |  capture key, foot corner
|  [ Today ]  [ Path ]  [ Atlas ]  [● You ]       |
```

**Day 60:**
```
|  Good evening, Riya                      ( R )  |  initial once a name is given
|  Tuesday 20 October                             |
|  Mock test on Saturday. 2 pages to read and     |  core line: soonest found date,
|  3 things to do.                                |  Saved queue, open tasks
|                                                 |
|  [ ⌕  Search notes and what you kept        ]   |
|  COMING UP · 3                                  |
|  Sat 25 Oct   Mock test (from "GMAT plan")   →  |
|  ...                                            |
```

- **Scrolling:** the greeting collapses 1:1 with the scroll into a 52pt bar showing "You" and the disc, on solid ground with the shell's status-bar fade. No glass until ADR-0118 is written. Scroll-linked, so no duration and nothing to add to the motion table.
- **Settings entry:** the disc, top right. It is still the one top corner `mobile-ux` allows, a 44pt target, read as "Settings, Riya". It sits on plain ground.
- **The core line:** one sentence from a new `you_brief(now)` query. On day one it says what gathers here. Later it names the next found date, the Saved queue and open tasks. Plain counts, never "0".
- **Pros:**
  - The calmest and most "assistant" of the three, and what the owner asked for.
  - Deletes the ruler, the cryptic legend and the zero. Everything left reads in one glance.
  - Pairs naturally with Settings: the same disc and name lead the Settings screen (§4), so the top of You and Settings feel like one system, which is the owner's "together".
- **Cons:**
  - You loses the reader's sky (it stays on Today's band and the Atlas).
  - "Where do I stand" leaves You, so the `mobile-ux` screen table changes.
  - The name needs a decision (§2).
- **Supersedes in ADR-0117:**
  - §2 bullet 1 (the short sky, 11%, "You" on the picture, tap opens Atlas);
  - §2 bullet 2 (the census ruler and caption on You);
  - §2's question ("…and where do I stand?");
  - §3's "gear" glyph and "full-height sheet";
  - the Consequences lines about the jump row and the collapsing header.
- **Elsewhere:** replaces ADR-0040's portrait. Plan M10's `SkyTuning.band` and `desk_today_ticks` are no longer needed for You.

### Design B: Compact status card ("where you stand, in words")

This keeps both halves of ADR-0117's question but replaces the picture and the ruler with one card in plain words.

```
412pt ────────────────────────────────────────────────
|9:25                                     ✱ ▾ ▮20 |
|                                                 |
|  You                                     ( ⚙ )  |  Typo.title on ground;
|                                                 |  gear in the title row
|  ┌───────────────────────────────────────────┐  |
|  │ GMAT                                      │  |  one row per followed
|  │ 237 ideas to meet. Each lights up the     │  |  roadmap (max 3)
|  │ first time you review it.                 │  |  day 1: no bar, no zero
|  │                          Open your map →  │  |
|  └───────────────────────────────────────────┘  |
|                                                 |
|  What you write, save and say you will do       |
|  gathers here. All of it stays on this phone.   |
```

**Day 60:**
```
|  ┌───────────────────────────────────────────┐  |
|  │ GMAT · exam on 14 December                │  |  date, never days-left
|  │ ██████████▓▓▓░░░░░░░░░░░░░░░░░░░░░░░░░░░  │  |  6pt bar, 3 segments
|  │ ● 96 held   ◐ 7 fading   ○ 134 not yet    │  |  shape + word (I-35)
|  │                          Open your map →  │  |
|  └───────────────────────────────────────────┘  |
|  [ ⌕  Search notes and what you kept        ]   |
```

- **Scrolling:** the card scrolls away and "You" pins as a 52pt bar.
- **Settings entry:** a gear in the title row, on ground, 44pt target.
- **The card:** reads `roadmap` (Path's source) and the census.
  - The three counts are the census folded into three words. The core should name the folding, so the surface doesn't decide what counts as "fading".
  - The card uses the "well" surface (the solid card from plan M03), opaque, never glass.
- **Pros:**
  - Keeps "where do I stand" on You, and fixes the cryptic legend directly: held / fading / not yet, in words.
  - Easy to read for the tester who found the colours hard. Colour only ever appears beside a pip and a word.
- **Cons:**
  - It states Path's quantity again, so two screens now say one thing. Same source, so they can't disagree, but `taste` would ask whether it earns the space.
  - A bar of a person's syllabus edges toward a progress meter. Keep it counts-only, with no percentage label and no animated fill (`motion`: a number about the person never counts up).
- **Supersedes in ADR-0117:**
  - §2 bullet 1 (the sky leaves You);
  - §2 bullet 2 (the ruler is replaced by the card; the "held" caption is reworded and absent on day one);
  - §3 "full-height sheet" (the gear stays).
- **Elsewhere:** ADR-0040's portrait is retired. Plan M10's sky framing is not needed for You. The `desk_today_ticks` query could become a small "in today's review" pip count on the card.

### Design C: A calm picture ("your sky, only what is lit")

The smallest departure. Keep a picture, but draw only what is true and calm, and take the words and the gear off it.

```
412pt ────────────────────────────────────────────────
|9:25 (status bar over the picture)       ✱ ▾ ▮20 |
|░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░|  140pt full-bleed band:
|░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░|  soft two-stop gradient,
|░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░|  NO unlit dust, NO threads
|▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒|  fades into ground
|                                                 |
|  You                                     ( R )  |  title + avatar on GROUND
|  Your sky starts dark. Each idea you learn      |  core line
|  lights a star here.               Open map →   |
```

**Day 60:**
```
|░░░░░░·░░░░░░░*░░░░░░░░░░·░░░░░░░░░░*░░░░░░░░░░░░|  96 lit stars, framed by
|░░*░░░░░░·░░░░░░░░░*░░░░░░░░·░░░*░░░░░░░·░░░░░░░░|  the core (M10) on the lit
|░░░░░░░░░░░░*░░░░░·░░░░░░░░░░░░░░░░░░░░░░░*░░░░░░|  region; fading ones dimmer
|▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒|
|  You                                     ( R )  |
|  96 held, 7 fading.                Open map →   |
```

- **Settings entry:** the avatar disc, top right **of the title row on ground**, under the picture rather than on it.
- **Pros:**
  - Keeps the one place the app pictures the *reader* (ADR-0040's intent).
  - Mostly executes plan step M10 (the framing in the core: the painter decides nothing) plus moving the title and gear off the picture.
  - The least ADR churn of the three.
- **Cons:**
  - Day one is an empty gradient. That is honest, but it is still "nothing" on the first open.
  - Two painted heroes in the app (Today's ADR-0095 painting and this one) may read as repetition.
  - The tester's "hard to read graph" complaint is about this same visual language.
- **Supersedes or amends in ADR-0117:**
  - §2 bullet 1 is *amended*: "You" and the gear leave the picture; the drawing shows lit stars only; no dust or threads in this band.
  - §2 bullet 2: the ruler is replaced by one core sentence.
  - §3: sheet becomes a room; gear becomes an avatar.

### Comparison and recommendation

| | A, Greeting | B, Status card | C, Calm picture |
|---|---|---|---|
| Owner's "assistant", "simple", "eye-friendly" | strongest | good | medium |
| Fixes the scribble, the gear on the picture, the cryptic legend and the bleak zero | all four | all four | all four, if M10 lands |
| Ideas on screen (`taste`: three or fewer) | 2 (greeting + desk) | 3 (standing, desk, search) | 3 |
| Core work | `you_brief(now)`; name later | census folded to 3 words | M10 framing (`SkyTuning.band`) |
| Rule risk | the name (schema), I-9 greeting | a progress meter by another name | low |
| ADR-0117 churn | largest | medium | smallest |

**Recommendation: A**, with one line borrowed from B. When an exam date exists, the core brief may lead with "GMAT on 14 December", the date in words, never a countdown or a bar. The sky stays on Today's band and on the Atlas, where it is the subject rather than wallpaper. If the owner wants "where do I stand" to stay on You, choose **B**.

---

## 4. Settings as its own screen (a room) in a shell with no Navigator

### 4.1 What the shell already supports, and what must be built

**Already there:**
- **`pushSheet`** keeps a stack of `_Held` builders drawn at `Positioned.fill`, above the destinations *and* the navbar. Only the top entry is reachable, and the layers below drop out of focus and semantics.
- **System back** (`didPopRoute`) works through back claims, then closes the top entry, then returns to Today, then lets the app exit. `SystemNavigator.setFrameworkHandlesBack(ours)` already turns on whenever anything is stacked.
- **`claimBack` / `releaseBack`** come with a depth, so only the top entry can answer back.
- **The mode pattern:** Review and Curious are pushed bare. Each owes its own opaque ground and a drawn way out (known-traps: "`pushSheet` hands the shell a widget with no ground under it"; `app/test/modes_test.dart` asserts this). Curious has no entrance transition at all.
- **The page behind recedes:** `Lift` + `_Receding` scales the *destination layer* to 0.92 while the *first* sheet rises.
- **Motion helpers:** `handOff`, `Springs.move` (damping 1.0), `Springs.thrown` (0.8), `ease`, `reduced()`, `D.sheet` = 340ms.
- **Building blocks:** `AppRow`, `Ledger`, `Heading`, `Writing`, `Segmented`, `Pressable`.
- **Glyphs:** `arrow`, `chevron`, `close`, `gear`. There is **no** back arrow, person or search glyph.
- **Two panes:** `PaneHost` covers sheets only. A mode never claims the pane.

**Must be built (sizes in the plan's S/M/L):**

| # | Piece | Size | What it is |
|---|---|---|---|
| 1 | `Room` frame (`app/lib/shell/room.dart`) and `showRoom(context, builder)` | M | The frame, like `Sheet`:<br>• opaque `p.ground`<br>• a 56pt top bar with a 44pt **back arrow** (`Glyphs.arrow` mirrored, Semantics "Back") and the title in `Typo.title`<br>• the body in a `CustomScrollView` with `BouncingScrollPhysics`<br>• `Semantics(scopesRoute, namesRoute, label: title)`<br>• its own `AnimationController` for entering and leaving. |
| 2 | Transition | S | **Enter:** the room slides from x = +100% to 0 on `ease`, 340ms (`D.sheet`), with a soft shadow on its leading edge. The layer behind slides to −25% and dims (scrim 0.10 light / 0.30 dark). It slides rather than scales: a sheet *rises above*, a room is *inside*, and the slide is the honest metaphor. `motion` refuses slides only between peers.<br>**Leave:** the exact reverse, along the same path (`apple-feel` §8).<br>**Reduce Motion:** a 140ms cross-fade, no travel.<br>Add one row to the `motion` table: *Push a room: 340 / reduced 140 cross-fade*. |
| 3 | Shell: generalise "behind" | M | `Lift` is scale-only, recedes only the destination layer, and follows only the first sheet. A room needs the layer directly under it (a destination **or another room**) to slide and dim. A sheet opened over a room (Roadmaps, Exam day, Words to listen for, Connect, Assistant are all sheets today) must recede the **room**, not the hidden destination. Proposal: each `_Held` carries an optional `Animation<double>` "cover" that the entry *below* listens to. `_Receding` becomes per-layer. Keep its rule of "the same two parents at every value" (the shell_test-caught teardown bug). |
| 4 | iOS edge-swipe back | M | A horizontal drag starting within 20pt of the leading edge tracks 1:1 (`apple-feel` §2). On release it projects momentum (§5) and commits if the projected position is past half the width. It settles with `handOff(..., spring: Springs.move)`: placed, not thrown, so no overshoot on a full-width surface. Edge-only start, so the horizontal day chips and segmented controls inside groups never fight it. Without this, **iOS has no way out but the arrow** (the Curious trap). |
| 5 | Android predictive back | M (v2) | Implement `handleStartBackGesture` / `handleUpdateBackGestureProgress` / `handleCommitBackGesture` / `handleCancelBackGesture` on `_ShellState` (check they exist in the pinned Flutter SDK; it isn't installed in this container). Forward them to the top entry if it registered a gesture handler; widen `claimBack` to carry those four callbacks. The room follows the back progress (the same translate as the edge swipe) and springs home on cancel. **v1 can ship without this**: commit already reaches `didPopRoute`, so the room animates out on release. It just doesn't track the finger (`apple-feel` §13.5). |
| 6 | Doors into a group | S | `showSettings(context, {SettingsGroup? at})`.<br>• From the avatar or gear: push the **Settings room**.<br>• From a door (the ladder whisper, the AI key prompt in `sheets/ask.dart`, the backup reminder, the tile or assistant offers): push **only the group room**. Back returns to where the reader was, since they came for one switch. An "All settings" row at the foot of every group room covers the rare wider visit.<br>• An absent group (People with no party host) opens the Settings room instead. |
| 7 | Two panes (≥840pt, ADR-0101) | S | The Settings room draws as a split: the group index in a 320pt column, the selected group beside it, like iPad or tablet Settings. Rooms never claim `PaneHost`. |
| 8 | Glyphs | S | back (mirrored arrow), search, person (avatar fallback). Monochrome strokes on the 24-unit grid. **No coloured group icons**: a temperature is the only colour, and the summary line does the identifying. |
| 9 | Tests | M | • `shell_test`: back order (table below), pressed the way the platform presses it.<br>• `modes_test` extended: every room has an opaque ground and a drawn way out.<br>• A sheet over a room recedes the room.<br>• An edge swipe released at 30% with a hard flick commits; one released at 70% while still stays.<br>• Reduce Motion cross-fades.<br>• `scale_test` at 200%.<br>• Camera: the Settings room plus one golden per group room, at both widths, both themes and three type sizes.<br>• **Run on a device** (AGENTS.md: none of the three checks catches a dead tap or a screen showing through). |
| 10 | Docs | S | • `mobile-ux` "Destinations, modes and sheets" gains a **Room** row: enters with a slide from a row or the avatar; leaves by back arrow, edge swipe or system back; keeps no state.<br>• The motion table row.<br>• The glossary (**Room**, and the *Settings* entry updated).<br>• A known-traps entry: a room under a sheet must recede, not the destination.<br>• The `you.dart` / `settings.dart` library docs. |

**Back order:**

| State | System back, back arrow or edge swipe |
|---|---|
| A sheet over a group room | closes the sheet |
| A group room (opened from Settings) | returns to the Settings room |
| A group room (opened by a door) | returns to the door's origin |
| The Settings room | returns to You |
| You | returns to Today (existing behaviour) |
| Today | leaves the app |

### 4.2 The Settings room (the index)

```
412pt ────────────────────────────────────────────────
|9:25                                     ✱ ▾ ▮20 |
|  ←   Settings                                   |  56pt bar; ground + fade
|                                                 |
|  ╭───╮  Riya                                 →  |  "You" row: the same disc
|  │ R │  GMAT · everything stays on this phone   |  as You's header ("together");
|  ╰───╯                                          |  opens name + exam (Your path)
|                                                 |
|  [ ⌕  Search settings                       ]   |  optional, see 4.5
|                                                 |
|  Your path                                   →  |  title (Typo.body, ink)
|  GMAT · exam on 14 December                     |  summary (inkSoft, ≤2 lines)
|  ───────────────────────────────────────────    |  hairline (M.hair)
|  Your rhythm                                 →  |
|  Mon to Fri · 30 minutes                        |
|  ───────────────────────────────────────────    |
|  Look and voice                              →  |
|  Automatic · plain words                        |
|  ───────────────────────────────────────────    |
|  Ways in                                     →  |
|  What you copy · the Capture tile               |
|  ───────────────────────────────────────────    |
|  How it learns                               →  |
|  Adapting to you                                |
|  Your own AI · People · Your data · About  …    |
```

- **Day one:**
  - The "You" row reads "Add your name" with a person glyph.
  - Summaries say the default plainly ("Every day · 20 minutes", "Automatic"). Never "Not set" in a way that reads as a fault.
  - A group with nothing to draw is absent (ADR-0117 §3 rule kept).
- **Day 60:** summaries carry the current state, e.g. "Last backup 3 October", "1 browser paired".
- **Every summary is read, not invented.** Each comes from `CoreView` or `prefs.dart`. Any sentence *about the reader* is worded by the core (I-9).
- **Group order:** ADR-0117's nine groups, unchanged. *About* is new: the version, the privacy policy, *Delete everything*, licences. Both stores need these reachable in the app, as the plan already says.
- **One addition worth discussing: "What it may use".** It would be one page listing every consent op and the phone's permission beside it: Screen time (`WatchingAllowed`), What you copy and screenshots (`CatchingAllowed`), connectors (`ConnectorAllowed`), observing (`ObservingAllowed`), sleep, notifications. It is the rule-4 audit made visible, and the natural home for the owner's wellbeing signals.
  - **Conflict:** these switches currently live in *Your rhythm* and *Ways in*.
  - **Option (i):** move them here, so each switch still has one home.
  - **Option (ii):** keep them where they are and make this a read-only receipt that links to each switch.
  - Recommend (i). AGENTS.md: one way to each thing.

### 4.3 A group room

```
|  ←   Your rhythm                                |
|                                                 |
|  DAYS YOU MEAN TO WORK                          |  the one section label (M03)
|  [M] [T] [W] [T] [F] [S] [S]                    |  existing _Routine
|  HOW LONG YOU CAN GIVE IT                       |
|  [ 15 | 30 | 45 | 60 ]                          |
|  Last four weeks: kept 18 of 20 days.           |  existing _Kept (core words)
|                                                 |
|  Screen time                       [ On | Off ] |  existing _ScreenTime
|  Only today's total is read, never which apps,  |
|  and nothing is kept.                           |
|                                                 |
|  All settings                                →  |  only when opened by a door
```

Every control keeps its caption and note, as `settings.dart` already requires. Group bodies are today's private widgets (`_Routine`, `_Kept`, `_Sleep`, `_ScreenTime`, …) moved as they are. This is mostly relayout, not new logic.

### 4.4 Sheets stay sheets

Roadmaps, Exam day, Words to listen for, Connect, Assistant, Share your map and the partner sheet all keep `showSheet`. They open over the group room, which recedes (build item 3). Nothing becomes a second way to anything.

### 4.5 Search in Settings: the owner's call

- **(a) No search.** The Settings room *is* the index: nine rows with summaries, one tap to any group. This matches the plan as written.
- **(b) A filter field at the top of the Settings room.**
  - It runs over a surface-owned table of control labels and synonyms (e.g. Theme → dark, light, night, dusk). That is UI wording, not domain logic, so it stays clear of rule 3.
  - Results are rows like "Theme · Look and voice". Tapping one opens that group room scrolled to the control. No flashing highlight, because there is no motion-table row for one.
  - It filters as you type with no submit, like the Desk search (`mobile-ux`).
  - It searches *switches*, not what the reader kept, so it is not a second way to the Desk's contents.
- **Recommendation:** ship (a) first. Add (b) when the switch count passes about 40 or a device test shows readers hunting. If the owner wants it now, (b) is about S in size. Either way, record the decision, because it reverses the plan's explicit "no".

### 4.6 The restricted-setting state (from the second screenshot)

When Screen time is on in the log but the phone refuses, the Screen time row becomes three steps, worded by the surface (they are about the phone, not the reader):

```
|  Screen time                       [ On | Off ] |
|  Android is blocking this for Nogging because   |
|  it was installed outside a store.              |
|  1  Open Nogging's app info                  →  |  intent: APPLICATION_DETAILS_SETTINGS
|  2  Tap ⋮, then Allow restricted settings       |
|  3  Turn on Usage access                     →  |  existing screen.ask()
```

- **Which copy to show:** the Kotlin side can read the installer (`PackageManager.getInstallSourceInfo`). Show the three steps only for a non-store install; otherwise keep the one-line refusal.
- **Day one:** if `available()` is false, the row stays absent, as today. This follows `mobile-ux`: "a denied permission is a state to design… says once what it needs and where to turn it on, then goes quiet."

---

## 5. What gets superseded, and the ADR to write

The new ADR takes the next free number. The plan reserves 0118 for glass (not yet written), so it is probably **0119**: *"Settings is a room, and You opens on <A/B/C>"*. ADRs are immutable, so ADR-0117's status line gets "partly superseded by 0119" and its body stays untouched.

| ADR-0117 | A | B | C |
|---|---|---|---|
| §1 the bar stays at four | kept | kept | kept |
| §2 bullet 1: the short sky at 11%, "You" on the picture, tap opens Atlas | **superseded** (no sky) | **superseded** (card) | **amended** (lit stars only; title and gear off the picture) |
| §2 bullet 2: the census ruler and the "held" caption | **superseded** (leaves You) | **superseded** (words + bar card) | **superseded** (one core line) |
| §2 the question "…and where do I stand?" | **changed** to "What have I kept?" | kept | kept |
| §2 bullet 3: the Desk and its order; the capture key in the foot | kept (day-one verb rows added) | kept | kept |
| §3 "Settings is a full-height sheet… a sheet, not a destination" | **superseded**: a room | **superseded**: a room | **superseded**: a room |
| §3 the gear glyph | becomes the avatar disc | kept, moved to the title row on ground | becomes the avatar disc, on ground |
| §3 the nine groups and "every control keeps its caption" | kept, each group a room; About added; maybe "What it may use" | same | same |
| Consequences: the jump row, the collapsing glass header, Settings opening at a named group | jump row **dropped**; header collapses on ground; doors open group rooms | same | same |

**Outside ADR-0117:**
- **ADR-0040:** its portrait retires (A, B) or is refined (C).
- **`mobile-ux`:** the three-kinds table gets a fourth row; the line "The one control in a top corner is You's gear" is updated.
- **`motion`:** a new table row.
- **The plan:**
  - M11's "full-height sheet… jump row", "Search in Settings: no" and the collapsing Glass header are replaced.
  - M10's `SkyTuning.band` and `desk_today_ticks` stay needed only for C.

**Outside this change, noted only (AGENTS.md: don't expand scope):**
- `You.held()` composes a sentence in Dart (I-9).
- Today still carries the same cryptic ruler legend (ADR-0054).
- The `_ScreenTime` refusal copy dead-ends on sideloaded installs. §4.6 fixes it if Settings is rebuilt; otherwise it needs its own change.

**Files that would change if A is built:**
- `/home/user/2109/app/lib/screens/you.dart`
- `/home/user/2109/app/lib/screens/desk.dart` (day-one verbs)
- `/home/user/2109/app/lib/sheets/settings.dart` (moves to `app/lib/screens/settings.dart` as rooms)
- `/home/user/2109/app/lib/shell/shell.dart` (cover layer, predictive back)
- new `/home/user/2109/app/lib/shell/room.dart`
- `/home/user/2109/app/lib/design/glyph.dart`
- core: `you_brief(now)`, and later `NameGiven`
- `/home/user/2109/docs/glossary.md`
- `/home/user/2109/.claude/skills/mobile-ux/SKILL.md`
- `/home/user/2109/.claude/skills/motion/SKILL.md`
- `/home/user/2109/docs/known-traps.md`
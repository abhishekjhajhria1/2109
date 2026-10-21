# Atlas: why it is hard to scroll, read and reach, with three redesigns

This is research only. Nothing in the repo was edited, committed or pushed. I read `atlas.dart` in full, plus `lenses.dart` and `cartography.dart` (which hold all of the painting and layout), `sky.dart`, `tokens.dart`, `metrics.dart`, `territory.dart`, ADRs 0036, 0037, 0038, 0053, 0058 and 0091, the map entries in `known-traps.md`, `atlas_test.dart`, and the Atlas goldens. I also measured the shipped content and the palette contrast with two small scripts. **`crates/core/src/design` does not exist.** The layout, the zone ruler and the sky tuning all live in Dart: `app/lib/design/cartography.dart`, `zone.dart` and `metrics.dart:200-222`. That fact matters for rule 3 (see §6).

## 1. The short answer

The Atlas is hard to use for five reasons:

1. **Pan and zoom are not the main problem. Finding things is.** There is no search, no list and no level structure. The map opens at a zoom where **no concept is named** (see 2.2). The only ways to reach a concept are hunting for a 5–7 pt dot or arriving from Today.
2. **The temperature colours cannot be told apart in light mode**, which is the theme the owner uses. The four lit colours have almost the same lightness, so between each other they reach only 1.04–1.41:1. Unlit rings, roads and contours are all 1.1–1.7:1 against the ground.
3. **About ten visual codes are stacked on one canvas.** The taste skill's limit is three ideas per screen.
4. **Larger text makes the map less readable.** At 200% the labels double in size while the map does not, so collision drops almost every name. The golden `atlas-small-dark-200.png` shows no concept name at all.
5. **For TalkBack the map does not exist.** The canvas has no Semantics at all.

## 2. Findings, with citations

### 2.1 How gestures work

- **No InteractiveViewer and no scroll view around the map, so there is no nested-scroll fight on the canvas.** It is one `GestureDetector` with `onScaleStart/Update/End` and `onTapUp` over a `CustomPaint` (`atlas.dart:858-865`). The shell has no `PageView` or horizontal swipe competing with it.
- **Inertia exists.** A fling carries on with exponential decay (`atlas.dart:679-688`). The map rubber-bands at its edges (`atlas.dart:620-635`) and settles back (`692-699`). The pinch keeps the point under your fingers fixed (`364-378`). This part is well built.
  - One small fault: the focal velocity at the end of a *pinch* also becomes drift (`atlas.dart:396-398`), so letting go of a zoom can slide the map.
- **Zoom needs two fingers and nothing else offers it.** There is no double-tap to zoom, no +/− buttons, and no "back to whole map" or "recentre" control. The camera is only re-framed when the canvas changes size or the lens switches (`atlas.dart:848-856`, `903-913`). Once you pan away there is no way home, and one-handed use cannot zoom at all.
- **The tap targets overlap.**
  - A place draws at a radius of 2.4–5.7 pt (`metrics.dart:244-252` × `scale: 1.35`, `lenses.dart:266-274`) and hit-tests at 22 pt, nearest wins (`metrics.dart:263`, `atlas.dart:409-427`).
  - Places sit at least `_touch = 27×1.25 ≈ 34` world units apart (`cartography.dart:67,102`).
  - At zoom 0.62, the first zoom with names, neighbours are about 21 pt apart, so two or three fall under one fingertip. At zoom 0.3 they are about 10 pt apart and four or more do.
- **A missed tap throws away your exploring.** A tap on empty ground calls `_select(null)`, which also clears the step-back trail (`atlas.dart:427`, `437-445`).
- **Selecting a place forces zoom ≥ 0.85** (`atlas.dart:529`). A tap from the far view jumps the camera.
- **The panel's list very likely cannot be scrolled.**
  - The panel is a `SingleChildScrollView` (`atlas.dart:983-994`). Its *content* is wrapped in a `GestureDetector(onVerticalDragEnd: …)` for swipe-to-close (`atlas.dart:1572-1575`).
  - In Flutter's gesture arena the inner vertical-drag recognizer gets the pointer first and wins every vertical drag. The comment at `1569-1571` says "a slow drag inside its list still scrolls the list". By Flutter's arena rules that should not be true.
  - Where it bites: at 200% the panel content (88 pt rows, `atlas.dart:1766`, up to 2×4 neighbour rows plus a header and a footer) is far taller than its 287 pt window. **I have not seen this on a device; confirm it before relying on it.** If true, it is a literal "hard to scroll".
- **The panel takes about half the screen.** On a 412×915 phone it runs from y≈301 to the bar (`atlas.dart:931`, `937`, using `_drop` at `558-566`). That is about 490 of 915 pt over the map.
- **System back gestures sit at both screen edges** of a full-bleed pannable canvas, so a pan that starts at the edge triggers back. This is minor, but it adds to "fiddly".

### 2.2 How a reader finds a concept

- **There is no search or list on the Atlas.**
  - `brain_search` searches only captures, notes and highlights (`app/lib/core/brain.dart:611-630`, `2403-2425`), not concept names.
  - The core *does* have the matcher this would need: `Lexicon::scan`, `concepts_in` and `near_misses` (`crates/core/src/lexicon.rs:303,355,404`).
- **The three ways in are:**
  - hunt and tap;
  - a jump from Today through `MapTarget` (`atlas.dart:172-183`);
  - stepping through the panel's "Stands on" and "Opens up" lists, capped at 3 each (`atlas.dart:1560`, `1614-1635`).
- **The opening view is usually nameless.**
  - Concept names appear only at zoom ≥ 0.62 (`lenses.dart:321-323`, `797`). Below that, *no* concept is named, lit ones included.
  - `_home()` puts at least 250 world units of margin on each side of what you have lit (`atlas.dart:312`).
  - On a 412 pt phone, zoom ≥ 0.62 needs a framed width ≤ 412×0.94/0.62 ≈ 625 units. So the lit spread must be under about 125 units, roughly four places across. On 360 pt the limit is about 46 units.
  - Result: as soon as your lit concepts span more than one district, the Atlas opens with no concept names. On day one it frames the whole followed path (`atlas.dart:305`, `317-332`), which for a 237-concept GMAT path is also nameless.
- **Most districts have no name.**
  - A district is named only by the exam that covers at least half of it, and one exam names at most one district (`territory.dart:143-150`, `429-439`).
  - On the full shipped syllabus: **2,045 places, 267 districts, 22 regions, roughly 75 named districts** (my approximation of that rule).
  - A named district is drawn only if its radius × zoom ≥ 26 pt (`lenses.dart:782`) and zoom < 1.6 (`775`).
  - **Regions (subjects) are never labelled at all.** `Region` has no name field (`territory.dart:160-172`) and `_paintLabels` draws only districts and places.
  - The goldens show the oddity: districts labelled with exam names such as "CAT Quant" and "Civil engineering".
- **Between 0.62 and 1.6 only some places get names:** lit ones, depth-0 ones and traced ones (`lenses.dart:827-832`). Names that are still an id are skipped (`848`). Names lose collisions (`762-764`).
- **The comments describe a smaller world.** They assume about 277 places (`atlas.dart:191`, `276`; `lenses.dart:636`). The syllabus is now about seven times that.

### 2.3 How a concept's state is shown

**What is drawn on one canvas** (`lenses.dart:389-393`, `461-866`):

- a graticule;
- 5 contour lines;
- near roads and faint far roads;
- dot hue, one of 5 temperatures;
- unlit as a hollow ring, the rest as filled discs (`641-656`);
- dot size, from 3 size classes × recall (`metrics.dart:244-252`);
- a glow in dark mode (`622-634`);
- a "something of yours" footnote dot (`662-667`);
- a selection ring (`669-677`);
- dimming when a chain is traced (`617`);
- two kinds of label.

That is about ten visual codes. The taste skill says more than three ideas per screen and "the person will not find the one they came for" (`.claude/skills/taste/SKILL.md`, "Reviewing your own work", item 4).

**Contrast in Light, the owner's theme.** Measured as WCAG ratios against the ground `#F0F1F2` (`tokens.dart:90`):

| Mark | Contrast |
|---|---|
| unlit ring `#B9BBC1` (`tokens.dart:99`) | **1.70:1** (non-text minimum is 3:1) |
| near road (inkFaint at 0.30) | **1.35:1** |
| far road | **1.10:1** |
| faintest contour | 1.34:1 |
| place labels, inkSoft (`atlas.dart:1073`) | 6.49:1 (good) |
| district labels, inkFaint (`atlas.dart:1082-1085`) | 3.17:1 (weak for 12 pt) |

- **The four lit temperatures are almost the same lightness**: relative luminance 0.104–0.167. Between each other they reach 1.04 (seen vs mastered) to 1.41.
- So in greyscale, or for colour-blind readers, rust, ochre, teal and plum are one colour. On a 6 pt dot they are hard to tell apart even for a typical eye. Dark mode spreads them better (1.15–2.49), but seen and cooling are still 1.15 apart.
- Size helps only for encoded and mastered. Seen, cooling and unlit share one radius class (`metrics.dart:224-230`).
- The temperature *word* exists only in the panel (`atlas.dart:1582-1593`) and in neighbour rows (`1781-1790`). **I-35 (colour never carries meaning alone) is marked UNPROVEN** (`docs/invariants.md:48`).
- **The Stars lens breaks the ring-vs-disc rule.** Unlit is drawn as a *filled* disc there (`lenses.dart:1114-1124`), so the one non-colour cue that ADR-0053 §3 relies on disappears. Only the selected star is named (`1186-1193`).

### 2.4 Label density and size

- Labels use `Typo.caption`: 12 pt, weight 450 (`type.dart:158`). They are cut off at 132×scale pt (`lenses.dart:233`).
- Shipped titles have a median of 20 characters and a 90th percentile of 31. Long ones become "Soil phase relationshi…", which is visible in `atlas-pixel-light-100.png`.
- Names can never be placed inside the top and bottom chrome bands (`lenses.dart:719-726`). At 100% on 412×915 that removes about a third of the screen.
- **The bottom band is reserved for two rows, but only one word lives there now.**
  - The reservation is `_chromeBottom = paddingOf.bottom + M.rowMin*2*k` (`atlas.dart:836`). The comment at `824-825` still says "the toolbar is two rows and a rule".
  - Since ADR-0117 the foot holds only *Curious* (`atlas.dart:1357-1359`, `1387-1399`).
  - The reservation is stale. It costs names and pushes the framing.

### 2.5 200% text and a 360 pt phone

- `_chromeTop` is about 24+38+78+88 ≈ 228 pt, because the title stacks (`atlas.dart:823-831`, `1242-1265`). `_chromeBottom` is about 112+240 ≈ 352 pt.
- That is **72% of an 800 pt screen covered by chrome or reserved bands.** The clear band is held up only by a floor of 40% of the screen height (`atlas.dart:243-246`, `561-564`).
- The labels double (`LabelCache` scale, `atlas.dart:1072-1090`; `lenses.dart:232-233`) while the map does not, so collision drops nearly all of them. **The camera shows this:** `app/test/shots/golden/atlas-small-dark-200.png` has "CAT Quant" and nothing else. Integers and Fractions, both lit, are unnamed.
- The test `the map survives 200% type on the narrow phone` (`atlas_test.dart:635-655`) asserts only "no exception". It cannot see this.

### 2.6 Accessibility

- **The canvas has no `Semantics` or `semanticsBuilder`** (`atlas.dart:858-865`, `1133`, `1143`). For TalkBack, the screen is:
  1. "Atlas";
  2. the lens switch, which is labelled (`atlas.dart:1314-1319`);
  3. "Curious", also labelled (`1433-1436`).

  No concept can be reached, and panning is impossible.
- The panel rows (`_Neighbour`, `_Step`) are bare `GestureDetector`s with no `Semantics(button: true)` (`atlas.dart:1754-1759`, `1811-1813`).
- Reduce Motion is respected for flights (`atlas.dart:538-543`, `767-771`).

### 2.7 The You header the owner screenshotted

The grey mesh at the top of You is `sky.dart`. It draws **proximity threads** between every pair of stars closer than `tuning.density` (`sky.dart:381-390`) over all 237 unlit path rings. ADR-0036 and ADR-0037 refused proximity threads for the map ("a claim nothing made"), but the sky still draws them. ADR-0058's revisit condition, "the path-sky reading as a wall of rings" (`docs/adr/0058-…md:122`), is now met by the owner's own screenshot.

### 2.8 The ADR checkpoints are now met

ADR-0091 says the owner had **not yet seen the layout on a phone** (`docs/adr/0091-…md:6`). Its revisit condition is "the owner has used it on a phone and says where it reads wrong" (`:98`). The owner has now said that. So a superseding ADR is the correct route, not a quiet change.

## 3. Repo rules any redesign runs into

| Owner's wish / likely fix | Conflicts with | Options |
|---|---|---|
| "Simple, easy on the eyes": drop contours and graticule, fill the land | ADR-0036 and known-traps "draws terrain as contour lines and fills nothing" (`known-traps.md:1411-1421`) | (a) a new ADR superseding 0036's "land" section with a single flat land tint; (b) keep the contours in the zoomed-in map only |
| Fewer modes: delete the Stars lens | ADR-0037 | A new ADR. The 3D lens gives nothing a list or level map cannot, and it breaks ADR-0053 §3 (2.3 above) |
| A list of concepts on the Atlas | ADR-0036's "a list that scrolls over a canvas fights every pan" (`docs/adr/0036-…md:143`), and "don't introduce a second way" (Path is a list) | Keep the list and the map on *separate* views, not a list sheet over a live pan. Order the Atlas list by **where** (subject, then district); Path stays ordered by **when** |
| Per-subject progress ("how am I doing in Algebra") | Taste refusals: no scores of a person, no ranks; "two numbers next to each other, one is losing" | Show counts of concepts as facts ("4 of 23 held", as You already says "0 of 237 held"). No percentage rings, no "health" colours, no sorting subjects by performance |
| Region and district names | Content does not author them (`territory.dart:143-150`) | Add `name` to regions and districts in the content bundles, which is a content-format change (check ADR-0034's precedent for whether the format number has to move). Or keep exam-derived names and show the id-free fallback in the list only |

## 4. Three redesigns

### A. List first, with a small map overview (recommended for "simple")

- **The page:**
  - A search field at the top: "Find a topic".
  - Under it, a 120–160 pt static overview of the whole world, reusing `MiniaturePainter` (`lenses.dart:1222-1303`). Tapping it opens the full map.
  - Then a normal scrolling list: **Subject** headings (regions), then **District** rows (name, "4 of 23 held" in words, one short six-pip strip). Tapping a district expands its concepts in depth order, each row with a pip, the temperature word and a chevron to the concept sheet.
  - "Stands on" and "Opens up" stay on the concept sheet, which keeps the product's sentence.
- **Scrolling:** one axis, the platform scroll physics, no canvas gestures and no panel-in-scroll fight.
- **Reading:** 16 pt `Typo.row` titles at full contrast, and the temperature word on every row. This satisfies I-35 by construction and works at 200% for free.
- **Access:** every row is a widget, so TalkBack reads it in order. Search gives a non-spatial way in.
- **What the core must provide (rule 3):**
  - `brain_atlas(now_ms)` returning regions, then districts, then concept ids in depth order, with names and a per-district census of temperature counts (the core already has `Knowledge::census`, `crates/core/src/projection/knowledge.rs:763`).
  - `brain_find_concept(query, limit)` on top of `Lexicon` (`lexicon.rs:303-404`).
  - Grouping, depth and naming move out of `territory.dart:399-420` and `429-439`.
- **Cost:**
  - App: about 3–4 days for the list, search, overview and tests.
  - Core: about 2 days for wire, FFI and WASM, rebuilding both `libbrain.so`, and `node tools/core-freshness.cjs`.
  - One ADR superseding 0036's "Atlas is a map" as the destination.
  - Lowest risk, and it directly answers the tester.

### B. A zoomable map with clear levels (Google/Apple Maps style)

- **Three discrete levels with snapped transitions:**
  1. **Subjects**: about 22 large labelled regions as soft single-tint areas with their name and "n held".
  2. **Districts**: labelled circles with their name.
  3. **Concepts**: named dots, with the temperature word on the selected one.
- Labels are sized per level, not per collision lottery. Nothing below a level's threshold is drawn.
- **Controls:**
  - double-tap to zoom one level;
  - +/− and "Whole map" buttons at the thumb, 44 pt (`metrics.dart:88`);
  - a search bar that flies to a concept;
  - a tap on a region or district zooms to it, instead of trying to hit a 6 pt dot from far out.
  - Empty-ground taps no longer clear the trail.
- **The colour system rebuilt:**
  - a neutral ground with one flat land tint;
  - roads only inside the selected chain;
  - temperatures carried by **shape and lightness first**, hue second. For example: unlit as a ring, seen as a half-filled dot, encoded as a filled dot, mastered as a filled dot with a halo ring, cooling as a filled dot with a dashed ring;
  - lit colours re-tuned so neighbouring states differ by at least 3:1 in lightness.
- **The panel** becomes a bottom sheet with detents and a drag handle as its *only* swipe target, which removes the arena conflict at `atlas.dart:1572`.
- **Accessibility:** a `semanticsBuilder` that exposes the current level's items as buttons, plus the same search. The core's census and names can feed it.
- **What the core must provide:** everything A needs, plus the layout itself. `Cartography.chart` is a graph-layout algorithm (`cartography.dart:258-395`), and rule 3 says graph algorithms belong in the core. Moving it to Rust also lets the browser extension draw the same world. Label priority per level can stay on the surface, since it is presentation.
- **Cost:**
  - About 2 weeks for the Rust port of the layout with its determinism and crossing tests (`atlas_test.dart:167-396` move to Rust), the level painter, the sheet and the controls.
  - New ADRs superseding 0036 (land), 0037 (delete Stars) and 0091 §4 (label rules).
  - Highest effort; keeps the spatial-memory promise.

### C. A progress shelf of cards

- **The page:** horizontal shelves per subject, with one card per district: the name, "n of m held", and a row of up to roughly 24 pips in depth order. Pips are shapes, not a bar, so it reads as concepts and not as a score.
- Tapping a card opens the district as a short radial "local map" of 5–25 dots: the existing `_district` tree (`cartography.dart:661-885`) drawn alone, big, and fully named. One district is small enough to label everything.
- **Scrolling:** vertical page plus horizontal shelves. Use two-axis scrolling with care. The flutter-craft and apple-feel skills apply, and horizontal shelves are weaker at 200%, so stack the cards vertically at large text.
- **Reading:** very readable, and nearest to "eye and mind friendly".
- **Risk:** it drifts toward the taste refusals if cards are sorted by progress or coloured by health. Keep the order fixed (content order) and the numbers as counts.
- **What the core must provide:** the same `brain_atlas` as A. The per-district local layout can stay a pure function either side, but by rule 3 it belongs in the core.
- **Cost:** about 1 week in the app plus A's core work. It drops the whole-world spatial view, so it needs an ADR saying so (superseding ADR-0036 Decision §1).

### Recommendation

Ship **A now**, with B's cheap fixes on the existing map behind the overview:

- re-tuned temperature lightness and shapes, unlit rings at ≥3:1;
- remove the Stars lens;
- +/−, "Whole map" and double-tap zoom;
- a 1:1 label scale cap (labels grow at most to 1.3× on the map; the list carries large text);
- fix the stale bottom reservation (`atlas.dart:836`);
- move swipe-to-close onto a handle;
- add Semantics.

Plan **B's level map** as the later "explore" mode once the layout is in the core. Each step needs its ADR first (§3). Before calling any of it done, run `ship-check` and use it on a device: none of the failures above, apart from the 200% golden, show up in a test.

## 5. Tests are blind to these problems

- `atlas_test.dart` tests the layout geometry well (`:114-396`).
- The widget tests check that nothing crashes and where things are placed (`:398-725`). None asserts that a lit concept is *named* at the opening zoom, at 200%, or that the panel scrolls.
- Any redesign should add three tests:
  - a lit concept is named on the first frame;
  - every on-screen concept is reachable through Semantics;
  - a drag inside a panel taller than its window moves its scroll offset.

## 6. Rule 3 conflict

Several graph algorithms run in Dart today:

- depth (`territory.dart:399-420`);
- district grouping and naming (`429-439`);
- the layout (`cartography.dart:258-1111`);
- chain tracing and neighbours (`atlas.dart:489-502`, `585-608`).

ADR-0036 justified this as "facts about the syllabus, not the reader" (`territory.dart:24-27`). AGENTS.md rule 3 says plainly that a graph algorithm in Dart belongs in the core. The options are:

1. **Move them as part of this redesign.** Recommended, because A and C need core-side groupings and names anyway.
2. **Record a standing exception in an ADR**, and accept that the extension can never draw the same Atlas.
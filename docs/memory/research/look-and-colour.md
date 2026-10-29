# Visual audit: why Nogging "looks nice but feels hard", and three calmer directions

Research and design only. Nothing in the repo was edited, committed or pushed. The contrast and colour-blindness scripts are in the scratchpad:
- `/tmp/claude-0/-home-user-2109/a5af2a23-97bf-582d-9705-f61592cd8fe6/scratchpad/contrast.py` measures the current palettes against every surface.
- `/tmp/claude-0/-home-user-2109/a5af2a23-97bf-582d-9705-f61592cd8fe6/scratchpad/propose.py` checks proposed palettes for contrast, colour-blind separation (Machado 2009 simulation, colour difference measured as ΔE76) and greyscale separation.
- `/tmp/claude-0/-home-user-2109/a5af2a23-97bf-582d-9705-f61592cd8fe6/scratchpad/gen.py` generates temperature colours in OKLCH, ordered by lightness.
- `/tmp/claude-0/-home-user-2109/a5af2a23-97bf-582d-9705-f61592cd8fe6/scratchpad/dirs2.json` holds the final proposed palettes.

What I read: `app/lib/design/{tokens,type,skin,kit,sky,chrome,instrument,metrics,cartography}.dart`, `app/lib/screens/{you,atlas}.dart`, ADR-0053, ADR-0054, ADR-0098, the `taste` and `glass-and-depth` skills, `app/test/theme_test.dart`, `docs/invariants.md`, the owner's You screenshot, and the Atlas and Today goldens.

---

## 1. Summary

The tester is right, and the cause is measurable. It is not the colours. It is that **almost everything except the headline is drawn at the edge of visibility, in a voice built for an instrument rather than a person**:

1. **The "faint" grey (`inkFaint`) fails 4.5:1 in every theme**, on every surface: 2.85–4.47:1. It is used about 114 times. That includes the **NOTES** heading, `ONE TICK = 2`, the Atlas area names, the inactive `STARS` switch, and 15 places where it colours a whole sentence (`Typo.sub` or `Typo.body`). That breaks the token's own rule: "A caption or a unit. Never a sentence."
2. **Lines between rows, and every "not started" mark, are close to invisible.** `rule` measures 1.11–1.65:1, `ruleSoft` 1.01–1.29:1, and lines are 0.5pt thick. `unlit`, the colour of everything not yet started, is 1.52–1.98:1. On day one, which is the owner's phone today ("0 of 237 held"), unlit is most of what is on the screen.
3. **In light mode the four learning temperatures are the same darkness.** Their luminance runs 0.104–0.167, and Seen against Mastered differs by ΔE 1.0 in greyscale. For a deuteranope, Mastered and Cooling differ by ΔE 5.3, which is barely different. On the map nothing shows the word with a star until you tap it, so on the map colour is carrying the meaning alone. I-35 ("colour is never the only thing carrying a meaning") is already listed as **UNPROVEN** in `docs/invariants.md`. These numbers say it is broken on the sky and the Atlas for every star that has been studied.
4. **The You sky is a hairball.** 220 stars (the cap) are joined to every neighbour within 58pt (`SkyTuning.portrait.density = 3400`) in a band about 380×118pt. That works out to several thousand overlapping thread lines, plus about 70 dust dots. Each line is faint, but stacked they become the dark grey mass in the screenshot, with the title "You" and the gear sitting on top of it.
5. **Labels are monospaced capitals.** Since ADR-0054 §5, `Typo.section` and `Typo.instrument` are IBM Plex Mono, 11pt, capitals, letter-spaced 1.0–1.3. `237 UNLIT  ONE TICK = 2` is an instrument reading, not a sentence. "Unlit", "held", "encoded" and "one tick = 2" are model words with no plain-language translation next to them.
6. **Hierarchy is grey on grey.** On paper the ground is #F0F1F2 and panels are #FFFFFF (1.13:1). Separation depends on fill steps and 0.5pt lines a tired eye cannot resolve, and there is no single clear colour that means "you can tap this".

---

## 2. Contrast table: current palettes (WCAG 2.x relative luminance)

The thresholds are 4.5:1 for small text (everything in this app below 18pt regular or 14pt bold, including the 11pt mono labels) and 3:1 for large text and for marks and glyphs that carry meaning (WCAG 1.4.11). The glass column is `glass` composited over the ground. `land` and `landRise` are the Atlas ground tones.

### Light (paper)
| token | ground F0F1F2 | surface FFFFFF | surfaceSunk E6E7E9 | land E4E5E8 | landRise FFFFFF | glass/ground |
|---|---|---|---|---|---|---|
| ink 111214 | 16.57 | 18.74 | 15.15 | 14.88 | 18.74 | 18.30 |
| inkSoft 54565C | 6.49 | 7.34 | 5.93 | 5.82 | 7.34 | 7.16 |
| **inkFaint 85878E** | **3.17 ✗** | **3.59 ✗** | **2.90 ✗✗** | **2.85 ✗✗** | **3.59 ✗** | **3.50 ✗** |
| **unlit B9BBC1** (mark) | **1.70 ✗** | **1.92 ✗** | **1.55 ✗** | **1.52 ✗** | **1.92 ✗** | **1.87 ✗** |
| seen A8502F | 4.82 | 5.45 | 4.40 | 4.33 | 5.45 | 5.32 |
| encoded 946A17 | 4.29 | 4.85 | 3.92 | 3.85 | 4.85 | 4.73 |
| mastered 0F7A66 | 4.65 | 5.26 | 4.25 | 4.17 | 5.26 | 5.13 |
| cooling 874566 | 6.04 | 6.83 | 5.52 | 5.42 | 6.83 | 6.67 |
| **rule D9DADD** | **1.24** | **1.40** | 1.13 | 1.11 | 1.40 | 1.36 |
| **ruleSoft E8E9EB** | **1.07** | 1.21 | 1.02 | 1.04 | 1.21 | 1.19 |

### Dusk
| token | ground 1C1D20 | surface 26282C | surfaceSunk 151618 | land 222327 | landRise 2B2D31 | glass/ground |
|---|---|---|---|---|---|---|
| ink E0E1E4 | 12.89 | 11.29 | 13.85 | 12.01 | 10.55 | 12.33 |
| inkSoft A4A6AC | 6.93 | 6.07 | 7.44 | 6.45 | 5.67 | 6.62 |
| **inkFaint 7C7E85** | **4.16 ✗** | **3.64 ✗** | **4.47 ✗** | **3.87 ✗** | **3.40 ✗** | **3.98 ✗** |
| **unlit 46484E** | **1.84 ✗** | **1.62 ✗** | **1.98 ✗** | **1.72 ✗** | **1.51 ✗** | **1.76 ✗** |
| seen C4704E | 4.63 | 4.06 | 4.98 | 4.32 | 3.79 | 4.43 |
| encoded D09A4F | 6.76 | 5.92 | 7.26 | 6.29 | 5.53 | 6.46 |
| mastered 4DBA9D | 7.08 | 6.21 | 7.61 | 6.60 | 5.80 | 6.77 |
| cooling A8698A | 4.06 | 3.55 | 4.36 | 3.78 | 3.32 | 3.88 |
| **rule 36383D** | 1.44 | 1.26 | 1.54 | 1.34 | 1.18 | 1.37 |
| **ruleSoft 2A2C30** | 1.20 | 1.06 | 1.29 | 1.12 | 1.01 | 1.15 |

### Dark
| token | ground 050506 | surface 141518 | surfaceSunk 0B0B0D | land 0E0F11 | landRise 1B1C20 | glass/ground |
|---|---|---|---|---|---|---|
| ink ECEDEF | 17.39 | 15.59 | 16.79 | 16.37 | 14.53 | 15.94 |
| inkSoft 9B9DA4 | 7.52 | 6.74 | 7.26 | 7.08 | 6.28 | 6.89 |
| **inkFaint 6C6E76** | **4.01 ✗** | **3.59 ✗** | **3.87 ✗** | **3.77 ✗** | **3.35 ✗** | **3.67 ✗** |
| **unlit 3A3C42** | **1.85 ✗** | **1.66 ✗** | **1.78 ✗** | **1.74 ✗** | **1.54 ✗** | **1.69 ✗** |
| seen D27A57 | 6.46 | 5.79 | 6.24 | 6.08 | 5.40 | 5.92 |
| encoded E6B566 | 10.83 | 9.71 | 10.46 | 10.20 | 9.05 | 9.93 |
| mastered 7EE8D2 | 13.93 | 12.49 | 13.45 | 13.11 | 11.64 | 12.77 |
| cooling B27394 | 5.60 | 5.02 | 5.41 | 5.27 | 4.68 | 5.13 |
| **rule 26282C** | 1.38 | 1.24 | 1.33 | 1.30 | 1.15 | 1.26 |
| **ruleSoft 1A1B1E** | 1.18 | 1.06 | 1.14 | 1.11 | 1.01 | 1.08 |

✗ marks a value under 4.5 (text) or under 3 (mark); ✗✗ marks a value under 3 even for large text.

### Marks built from tokens, measured on the ground
| mark | light | dusk | dark | needs |
|---|---|---|---|---|
| sky thread (`link` × 0.6) | 1.17 | 1.20 | 1.11 | decorative, but several thousand of them stack into a grey mass |
| sky dust (`unlit` @ 0.55) | 1.32 | 1.37 | 1.30 | decorative |
| empty census tick (`inkFaint` @ 0.5) | 1.68 | 2.01 | 1.78 | 3:1, because it counts something |
| `glassEdge` line around the navbar | 1.20 | 1.30 | 1.16 | 3:1, because it is a component boundary |
| gear disc (ground @ 0.78) on ground | 1.00 | 1.00 | 1.00 | the disc only shows where a star is behind it |

### Text drawn on the Today landscape (pixels sampled from `today-pixel-light-100.png`)
| text | background | ratio |
|---|---|---|
| `WED 2 SEP · END OF HEAT` (white, 11pt mono) | sky #407ECC | **4.14 ✗** |
| same | sky #4F87CF | **3.68 ✗** |
| `GMAT FOCUS` (white) | cloud #C2D1E6 | **1.55 ✗✗** |
| same | cloud #D0DAE7 | **1.41 ✗✗** |

### Colour-blind and greyscale separation of the four studied temperatures (smallest ΔE76 between any pair)
| palette | normal | deutan | protan | tritan | greyscale |
|---|---|---|---|---|---|
| current light | 27.9 | **5.3** (mastered/cooling) | 21.8 | 13.1 | **1.0** (seen/mastered) |
| current dusk | 25.0 | 15.1 | 22.1 | 17.8 | **1.5** (encoded/mastered) |
| current dark | 30.4 | 18.6 | 25.6 | 22.1 | **4.2** (seen/cooling) |

A ΔE under about 10 is hard to tell apart on a phone in daylight. In light mode the luminance order is cooling < seen < mastered < encoded, which has no meaning at all. "Mastered", the thing the map exists to show, is no darker than "Seen".

`app/test/theme_test.dart` passes today because it never tests `inkFaint`, `unlit`, rules, colour-blind separation or luminance order. Its floors (ink ≥7, inkSoft ≥4.5, temperatures ≥3) are fine as far as they go.

---

## 3. What concretely makes it read as "hard"

| # | Symptom (where) | Cause in code | Effect |
|---|---|---|---|
| 1 | The You header is a dark grey scribble with "You" and the gear on top | `sky.dart` draws a thread between every pair of stars within √density pt. Portrait density 3400 gives 58pt over about 220 stars, so several thousand lines. The dust bed always draws. On day one every star is unlit | The densest, most textured thing on the screen means nothing yet, and it is the first thing the eye lands on |
| 2 | Gear floating on stars | `_Gear` is a disc of the ground at 78% with a 0.5pt rule (1.24:1). It only shows when a star is behind it | Feels stuck on rather than part of a header. The owner asked for this whole top section to be redone |
| 3 | `237 UNLIT  ONE TICK = 2` | `CensusLegend`: `Typo.instrument` (Plex Mono 11pt capitals, letter-spaced 1.0). `ONE TICK = 2` is in inkFaint (3.17:1) | A unit conversion and a model word ("unlit"), with no sentence. Uppercase is commonly measured about 10% slower to read in running text, and dyslexia guides advise against it |
| 4 | Tick ruler with 119 ticks | `CensusTicks` / `Ticks.per`. ADR-0054 chose ticks because "a count a reader can check with a finger" | At 2 per tick it can no longer be counted with a finger, so the reason for using ticks is gone and only the texture is left. The empty ticks are 1.68:1 |
| 5 | `0 of 237 held` | `You.held`, in inkSoft body | "Held" is in the glossary, not in everyday speech |
| 6 | `NOTES` label, faint | `Heading` → `Typo.section` + inkFaint (3.17:1 light) | Fails contrast, and it is mono capitals again |
| 7 | Rows separated by ghost lines | `M.hair = 0.5`, `rule` 1.24:1 | Rows float on the page and grouping has to be guessed |
| 8 | Everything is grey | ADR-0054 removed hue from the neutrals. ADR-0053 removed every non-temperature colour. On day one there is no temperature to show | A screen with no lit concepts has no colour at all. Nothing marks what can be tapped except an arrow in inkFaint (3.17:1) |
| 9 | Atlas labels collide with lines | `cartography.dart` draws 4–5 contour lines per area, roads, and a grid. Labels have no halo or background, so "Integers" and "Data sufficiency" sit on top of contour lines in the golden | Edge crossings are the strongest known predictor of a graph being hard to read (Purchase, cited in the arXiv survey) |
| 10 | Atlas hard to "scroll and dive" | It is a pan/pinch world (zoom 0.55–3.4). `_home()` returns null when nothing is lit, so on day one it opens on the whole world, which the code's own comment says is "a texture rather than a place" | **The owner's phone is in exactly that state.** There is no list, no search, and no zoom-to-area step, only pinch |
| 11 | Atlas area labels and the inactive lens | Caption 12pt in inkFaint (2.85–3.59:1); `STARS` in inkFaint | Both fail |
| 12 | Today date line on clouds | White mono capitals on the illustrated landscape, with no scrim | 1.41–4.14:1 |
| 13 | Pure-black dark theme | `dark.ground #050506`, ink 17.4:1 | Halation for people with astigmatism. Google's dark-theme guidance uses #121212 for this reason. Dusk (#1C1D20) is the better night theme, but it is hidden behind a picker and `Automatic` never chooses it |
| 14 | Three typefaces, three jobs, two of them technical | Fraunces (headlines), Plex Sans (interface), Plex Mono (labels and numbers) | The mono "instrument voice" is what most makes it look like a cockpit |

The owner's sense that it is "nice but hard" is accurate. The headline type, the restraint and the one-voice rule are genuinely good. The trouble is everything at the third level of the hierarchy and below.

---

## 4. Three directions

All three keep:
- the honesty rules: no streaks, ranks, badges or percentages of a person, counts rather than scores, and every string worded by the core;
- one display voice per screen (ADR-0053 §1);
- glass only on the navbar and sheets;
- the ring-versus-disc distinction for unlit.

All palettes below were run through the existing `theme_test` floors (ink ≥7, inkSoft ≥4.5, temperatures ≥3, on both ground and surface) and pass. Each one also adds three things the current palettes lack:
- **inkFaint ≥4.5 everywhere**, so the "faint" grey stops failing;
- **unlit ≥3:1**, so a "not started" mark is visible;
- **temperatures ordered by lightness to match meaning**: on paper, more known means deeper ink; at night, more known means brighter light. Greyscale and colour-blind readers then get the order for free. The worst colour-blind pair improves from ΔE 5.3 to ≥10.3.

The one greyscale collision left in each palette (encoded/cooling on paper, seen/cooling at night) is handled by **shape**: Cooling becomes a disc with a broken outer ring. I-35 then holds on the map without anyone tapping.

### Temperature shapes (all three directions)
| state | mark |
|---|---|
| Unlit | thin ring (as now) |
| Seen | small disc |
| Encoded | disc |
| Mastered | disc plus a concentric halo ring on paper, glow at night |
| Cooling | disc with a dashed or broken outer ring ("slipping") |

### Direction A: "Clear graphite". The current look, made legible. Smallest change

The same product and the same graphite, with nothing in the hierarchy left at the edge of perception.

| token | Light | Dark (lifted, replaces #050506) |
|---|---|---|
| ground | `#F4F4F5` | `#141517` |
| surface | `#FFFFFF` | `#1E2023` |
| ink | `#16171A` (16.3) | `#E6E7E9` (14.8) |
| inkSoft | `#45474D` (8.5) | `#B4B6BC` (9.0) |
| inkFaint | `#62646B` (5.4 / 5.9 on surface) | `#91949B` (6.0 / 5.4) |
| unlit (ring) | `#84868D` (3.3) | `#6A6D74` (3.5) |
| rule | `#C9CBD0`, drawn at 1pt | `#393C41`, drawn at 1pt |
| accent | none (ink stays the action colour) | none |
| Seen | `#D76F04` (3.1) | `#BE7449` (5.0) |
| Encoded | `#89620B` (5.0) | `#DAB055` (9.0) |
| Mastered | `#015046` (8.5) | `#8EEFD6` (13.5) |
| Cooling | `#8E4789` (5.6) plus broken ring | `#BA89C5` (6.5) plus broken ring |

Smallest colour-blind ΔE: light 13.3 (protan), dark 19.9 (tritan); the old light worst was 5.3. Dusk, if kept: inkFaint `#8E9097` (5.3 / 4.6), Seen `#BD7348`, Encoded `#D0A74B`, Mastered `#7CDEC4`, Cooling `#B484BF`. Alternatively, retire Dusk, because the new Dark sits between the old Dark and Dusk.

**Type**
- Fraunces stays, for headlines only.
- Plex Sans for everything else.
- `Typo.section` becomes **Plex Sans 13–14pt semibold, sentence case, inkSoft**: "Notes", not `NOTES`.
- Plex Mono survives only as tabular figures inside numbers.
- Body 16 → 17. Sublines 14 → 15. Captions 12 → 13, and nothing smaller than 13.

**Instrument labels replaced by plain sentences, worded in the core**
- `237 UNLIT  ONE TICK = 2` and `0 of 237 held` become a single line: *"Nothing learned yet · 237 topics in GMAT Focus"*.
- Once something is lit: *"12 known · 5 learning · 3 slipping · 217 not started"*, each with its pip.
- The ruler becomes a short proportional bar. It stays an exact count, because the words say the count.

**Sky, You header and Atlas**
- **You header, redone.** A plain top bar holds "You" (Fraunces) and the gear as a proper 44pt icon button on the same line. The gear opens Settings as a full screen with a back arrow, not a popup: the owner asked for this, and it fits `mobile-ux` (a destination, with system back). The sky drops below the bar as a short card that opens the Atlas.
- **Sky.** Threads are drawn only between studied stars. The dust is dropped once there are real stars. Unlit stars in the *portrait* are drawn at dust weight, because the sentence above already states the count.
- **Atlas.**
  - Labels get a halo in the ground colour, and are 14pt in inkSoft.
  - One contour per area instead of 4–5, and the grid goes.
  - On day one it opens on the reader's exam area, not the whole world.
  - It gains **+/− zoom buttons** and a **"List" lens**: areas, then concepts, with pips and words.

**Rules**
- Keeps ADR-0053 entirely; colour still means only heat.
- **Needs one ADR superseding ADR-0054 §5** (the monospaced instrument voice) and the "ruler of ticks" part of §2.
- Changing the dark ground **amends ADR-0098** if Dusk is retired.
- Any change to hex values must also land in `extension/src/popup.css` and `content.js` (ADR-0054 notes the palette lives in three places).

### Direction B: "Soft daylight". Warm, friendly, one action colour. Most "appealing"

This is the most consumer-friendly of the three: warm paper, softly tinted panels, rounded cards, and **one calm blue that only ever means "you can act on this"**. That is the Material 3 Expressive idea: Google reports its eye-tracking tests found key controls up to 4× faster when they carry clear colour and shape.

| token | Light | Dark |
|---|---|---|
| ground | `#FAF8F4` (warm paper) | `#1A1917` (warm charcoal) |
| surface | `#FFFFFF` | `#25231F` |
| ink | `#1F2328` (14.9) | `#EEEBE5` (14.8) |
| inkSoft | `#4A5059` (7.7) | `#C0BBB2` (9.2) |
| inkFaint | `#6B7079` (4.7) | `#9A958C` (5.9) |
| unlit | `#8C8F96` (3.05) | `#6E6A63` (3.3; 2.9 on surface, so keep unlit off panels) |
| rule | `#DDD8CF` | `#3A3732` |
| **accent** (buttons, selection, links, toggles) | `#3451C7` (6.3; white on it 6.7) | `#AFC0FF` (9.9; `#14214F` on it 8.7) |
| Seen | `#D9722F` (3.1) | `#C57444` (5.0) |
| Encoded | `#896600` (5.0) | `#DDB458` (9.0) |
| Mastered | `#05542E` (8.6, deep green) | `#9DEFBA` (13.0) |
| Cooling | `#A24174` (5.6) | `#D187AA` (6.5) |

Smallest colour-blind ΔE: light 10.3, dark 15.4. The accent hue (blue) is kept away from all four temperatures, so an action can never be mistaken for a state.

**Type**
- Fraunces with **SOFT raised (50–100) at headline size only**, for rounder, friendlier terminals. `type.dart` currently pins SOFT to 0.
- Plex Sans, or a rounder humanist sans, for the interface.
- Sentence-case labels. Body 17.
- Cards with 16–20pt continuous corners replace the hairline-separated lists.

**Instrument labels.** The same plain sentences as A, set inside a soft summary card.

**Sky, You header and Atlas**
- **You header.** A warm card holding your name or exam, the one-line summary, and a small sky thumbnail. The gear sits in a top bar and Settings is a full screen.
- **Sky.** Unchanged in meaning, but drawn on a card without the crowded threads.
- **Atlas.**
  - Areas become **softly filled neutral land** (tone steps, not hue) with rounded outlines instead of contour stacks.
  - Labels sit on small pills.
  - Selecting a concept traces its chain in the **accent**, not in ink.
  - A pull-up sheet lists the areas with counts and pips.

**Rules (the conflicts are real and need decisions)**
- **Breaks ADR-0053 "colour only means heat"** and the palette rule written in `tokens.dart` and `skin.dart`. It needs a superseding ADR. ADR-0053's own reopen condition ("if the product ever needs colour for something else") is the hook.
- **Breaks ADR-0098's "Forecloses: a tinted ground in any theme"**, so it needs an ADR.
- It also needs the ADR-0054 §5 change from Direction A.
- Precedent that weakens the purist argument: the Today landscape (ADR-0095) already puts non-temperature colour (sky blue, clouds) at the top of the most-opened screen.
- The risk is real: taste warns that colour is a claim. One accent, used only on things you can act on, is a narrow and checkable meaning. A second accent would not be.

### Direction C: "Hyperlegible". Accessibility first, plain, list first

Built for tired eyes, low vision and dyslexia: big type, high contrast, a plain grey dark theme, and lists before pictures.

| token | Light | Dark |
|---|---|---|
| ground | `#F7F7F7` (off-white, not paper-white) | `#121212` (the Material dark baseline) |
| surface | `#FFFFFF` | `#1E1E1E` |
| ink | `#111111` (17.6) | `#EDEDED` (16.0) |
| inkSoft | `#3B3B3F` (10.4) | `#C4C4C4` (10.7) |
| inkFaint | `#55565B` (6.8) | `#A0A0A0` (7.2) |
| unlit | `#75767B` (4.2) | `#777777` (4.2) |
| rule | `#BDBDC2`, 1pt | `#3D3D3D`, 1pt |
| Seen | `#CE7406` (3.2) | `#BE7139` (5.0) |
| Encoded | `#826709` (5.0) | `#D9B54B` (9.5) |
| Mastered | `#004F3C` (9.0) | `#8AF2CF` (14.0) |
| Cooling | **`#1666AA` blue** (5.6) | **`#609ED1`** (6.5) |

Smallest colour-blind ΔE: light 12.6, dark 22.1. Cooling moves from mauve to **blue**. That fits its meaning ("cooling") and follows Okabe-Ito practice of pairing orange and amber with blue for colour-blind safety.

**Type**
- **Atkinson Hyperlegible Next** (Braille Institute, 2025: 7 weights, a variable font and a mono companion, free via Google Fonts) for all interface text and numbers. It replaces both Plex families.
- Fraunces only for the screen headline, at 28pt or larger.
- Body 18, line height 1.5, letter spacing +0.2. Nothing below 14pt.
- No capitals anywhere.

**Instrument labels.** Plain sentences, as in A, but the temperature words become reader words shown with the model words: "Not started (unlit)" the first time, then "Not started". This needs a glossary entry for display words against model terms. The words belong in the core or in `Temperature.word`, not composed per screen (I-9).

**Sky, You header and Atlas**
- **You.** Starts with a plain summary block. The sky becomes optional (Settings: "Show my sky").
- **Atlas.**
  - **The list is the default lens**: area, then concept, with shape-coded pips and words, and search.
  - The map is the second lens, with **step zoom** (World, Area, Concept) through buttons and taps rather than pinch only, and 44pt tap targets.

**Rules**
- Keeps ADR-0053 (no accent). Every temperature mark is shape-coded as well as coloured, which proves I-35 by construction.
- Needs ADRs for the typeface change (superseding ADR-0054 §5 and the three-family rule in `type.dart`), for the Cooling hue change, and for list-first Atlas (it amends ADR-0036 and ADR-0091's "map, not a scatter" framing).
- The palette must change in the extension too.

### Side by side
| | A Clear graphite | B Soft daylight | C Hyperlegible |
|---|---|---|---|
| Size of change | small | large | medium to large |
| Keeps "colour means heat" (ADR-0053) | yes | **no, needs an ADR** | yes |
| Tinted ground (ADR-0098) | no | **yes, needs an ADR** | no |
| Mono labels retired (ADR-0054 §5) | needs an ADR | needs an ADR | needs an ADR |
| Answers "appealing" | partly | most | least, but most "easy" |
| Answers "eye and mind friendly" | well | well | most |
| Atlas usability | halos, fewer lines, +/− zoom, List lens | filled land, sheet list | list first, step zoom |

**Recommendation:** ship **A now**, because it is mostly token and type changes. Take from C the shape-coded temperatures, the Atlas list lens and step zoom, and the 13pt minimum. Then put **B's single action accent** to the owner as a separate, explicit ADR decision: it is the one thing that most changes "appealing", and it is exactly what ADR-0053 forbids. Whichever direction is chosen, extend `theme_test.dart` to cover inkFaint ≥4.5, unlit ≥3, rules ≥1.5 at 1pt, temperatures ordered by lightness, and colour-blind ΔE ≥10, so the floor is enforced rather than remembered.

---

## 5. Where the owner's wishes meet repo rules

- **"Make everything look appealing" against ADR-0053.** Every coloured option beyond the temperatures (an action accent, colour-coded areas, tinted cards) needs a superseding ADR. The options are: A (stay neutral, fix legibility); B (one action accent, with an ADR); or colour areas as well. I advise against the last, because it collides with temperature hues on the map.
- **The You header and Settings "as a different screen".** No rule blocks it. ADR-0117 put Settings behind the gear as a sheet. Making it a full screen is a small new ADR, or an amendment noted in ADR-0117's successor.
- **Taste.** Nothing proposed here adds a score, streak or percentage. One thing to note: Today shows `11% RECALL` (the moon, ADR-0092), the only percentage on screen. It is worth checking against the "a percentage is a score" principle.
- **The Digital Wellbeing screenshot.** Outside this audit, but noted. The dialog is Android's restricted-settings block on "App usage data" for a sideloaded APK. Under rule 4, reading usage data needs its own consent op and a `may_*` check in the core, and must be asked for in context, not by sending the reader to system settings.

---

## Sources
- WCAG 1.4.11 Non-text Contrast: [W3C Understanding](https://www.w3.org/WAI/WCAG21/Understanding/non-text-contrast), [Deque](https://dequeuniversity.com/resources/wcag2.1/1.4.11-non-text-contrast), [TabNav](https://tabnav.com/academy/wcag/success-criterion-1.4.11), [Digital A11y](https://www.digitala11y.com/understanding-sc-1-4-11-non-text-contrast/), [HK Digital Policy](https://www.digitalpolicy.gov.hk/en/our_work/digital_government/digital_inclusion/accessibility/promulgating_resources/handbook/wcag2aa/9_9_non-text_contrast.html), [WCAG 2.2 Understanding index](https://www.w3.org/WAI/WCAG22/understanding/)
- Apple HIG, Dark Mode (4.5:1 minimum; test with Increase Contrast): [developer.apple.com](https://developer.apple.com/design/human-interface-guidelines/dark-mode.md), [developer-mdn mirror](https://developer-mdn.apple.com/design/human-interface-guidelines/foundations/dark-mode)
- Material dark theme (#121212, avoid pure black): [Dark Theme with MDC (Google)](https://goo.gle/39nUZwC), [UX Planet](https://uxplanet.org/8-tips-for-dark-theme-design-8dfc2f8f7ab6), [Made Good Designs](https://madegooddesigns.com/dark-mode-design/)
- Material 3 Expressive (46 studies, 18,000+ participants, up to 4× faster to spot key controls): [Dezeen](https://www.dezeen.com/2025/05/28/google-ushers-in-age-of-expressive-interfaces-with-material-design-update/amp/), [Design Compass](https://designcompass.org/en/2025/05-1tp-3tea/15/material-3-expressive/), [Droid Life](https://www.droid-life.com/2025/05/05/material-3-expressive-might-be-the-future-of-android-design/)
- Material 3 tonal palettes: [Color.Palette.Theme docs](https://hexdocs.pm/color/Color.Palette.Theme.html), [Material palette tool](https://tool.teamzlab.com/mobile/material-design-color-palette/)
- Dark mode, halation and astigmatism (evidence mixed): [Pratt IxD, Dark mode](https://ixd.prattsi.org/2020/09/assistive-technology-dark-mode/), [a11y with Diana](https://a11ywithdiana.substack.com/p/and), [ezud](https://ezud.com/dark-mode-accessibility-feature/)
- Dyslexia style guidance (avoid capitals, off-white backgrounds, 12–14pt or larger, sans serif): [Wigan Dyslexia Style Guide](https://www.wigan.gov.uk/Docs/PDF/Business/Professionals/SEN/HEFA/Dyslexia-Style-Guide.pdf), [QMUL guidelines](https://dds.qmul.ac.uk/media/disability-and-dyslexia-service-/documents/Guidelines-for-inclusive-writing-and-formatting-of-documents-and-presentations-v7-12-12-2019.pdf), [BU dyslexia-friendly guide](https://www.bumc.bu.edu/jmedday/files/2025/05/Dyslexia-friendly-style-guide.docx), [Ako Aotearoa](https://ako.ac.nz/assets/Knowledge-centre/ALNACC-Resources/Dyslexia-resources/230907-Dyslexia-Friendly-Style-Guide.pdf), [Atlantis Press (quotes the BDA guide)](https://atlantis-press.com/article/125947156.pdf)
- Reading speed of capitals: [W3C WAI-IG thread](https://lists.w3.org/Archives/Public/w3c-wai-ig/2017AprJun/0161.html), [Made Good Designs](https://madegooddesigns.com/?p=2820), [Southampton digital learning](https://generic.wordpress.soton.ac.uk/digital-learning/wp-json/wp/v2/posts/6418)
- Atkinson Hyperlegible Next: [All About Vision](https://www.allaboutvision.com/low-vision/atkinson-hyperlegible-typeface/), [GDUSA](https://gdusa.com/news/fresh/braille-institute-launches-typeface-for-low-vision), [Adobe Fonts](https://fonts.adobe.com/fonts/atkinson-hyperlegible-next), [GitHub](https://github.com/googlefonts/atkinson-hyperlegible)
- Okabe-Ito colour-blind-safe palette: [NYU Siegal lab](https://siegal.bio.nyu.edu/color-palette/), [ConceptViz reference](https://conceptviz.app/blog/okabe-ito-palette-hex-codes-complete-reference)
- Graph readability (hairballs, edge crossings): [Survey of empirical graph-vis studies (arXiv 1809.00270)](https://arxiv.org/pdf/1809.00270), [UTS: crossing number and crossing angle](https://opus.lib.uts.edu.au/handle/10453/18242), [Sedlmair talk](https://www.vis.uni-stuttgart.de/documentcenter/staff/sedlmaml/talks/CAS_2016.pdf)
# You holds the Desk, and the switches move behind a gear

- **Status:** Planned, not built. No code until the owner says start.
- **Date:** 19 Oct 2026
- **Changes:** [the Desk plan](2026-10-19-the-desk-plan.html) of the same day.
  It moves the Desk out of the bar and onto You. Everything else in that plan
  stands unless a section below says otherwise.
- **Becomes:** ADR-0117, which records this design instead of the fifth tab.
  No ADR was written for the fifth tab, so nothing has to be superseded.

## What the owner decided

Said on 19 Oct 2026, in their words:

> "move desk into you and the current you section will become a tab / button
> "setting" or "manage app" (on top right corner in you section with a gear
> logo there) current you will be new setting tab and the desk will be there in
> you"

Then, answering three questions:

| Question | Answer |
|---|---|
| Where the portrait goes: the sky, the held count, *Share your map*, the people you study with | A **short sky** stays on You with the held count, then the Desk. *"make it cool minimal more detailed"*. *Share your map* and the study group move into Settings. |
| What the gear opens | A **full-height sheet titled *Settings***. It slides up over You and closes with a swipe down or back. |
| Where roadmaps go: choosing GMAT / GRE / CAT, the exam date, a second path | **Into Settings**, not into Path. |

Already decided earlier on 19 Oct, and still true:

- **Glass "every where we can have it".** The look ADR that supersedes
  ADR-0053/0054 must quote the owner and keep the accessibility fallbacks.
- **The notification catch comes later, and it is opt-in.**
- **The name may change**, then the domain, then the application id.

## The bar

```
Today · Path · Atlas · You            (four, as today)
```

- **Still four tabs.** The five-word fit test at 200% was the biggest risk
  of the fifth-tab design, and it no longer applies. "You" stays the
  fourth word and keeps the same glyph.
- **The bar appears when it does today**: after a path is chosen (`barFor` in
  `main.dart`). On day one there is no bar and no You, so nothing about day
  one changes.
- **No badge on You, ever.** That includes *N to read* and *N to add*.
- **Why the name stays "You".** The tab now holds what you kept, as well as
  your sky. That fits "You" better than it did when the tab was mostly
  switches: these are your notes, your pages and your plans. The plan
  considered "Desk" as the tab's word and dropped it. With Desk inside You,
  a tab called Desk would be a second name for the same place.

## You, top to bottom

The screen answers one question: **what have I kept, and where do I
stand?** The Desk plan's question was *what have I kept?*. The short sky adds
*where do I stand*, as a caption, not a scoreboard.

```
┌───────────────────────────────────────┐
│ ░░ the reader's own sky, short ░░  (⚙)│  ← gear: glass disc over the sky
│ ░ ·  ✦    ·   ✧  ·   ✦  ·    · ░░░░░░ │
│ You                                   │  ← hero title, on the picture
├ ││││││││││┊┊┊┊┊┊┊┊┊┊┊┊··············· ┤  ← census ticks (ADR-0054)
│ 3 of 48 held · 2 fading               │  ← one caption line
│                                       │
│ COMING UP                             │
│  GMAT info session · Fri 6 pm         │
│  Submit the form · due Friday         │
│  In your notes · 2 to add        Add  │
│                                       │
│ NOTES                     Ratios Bayes│  ← labels, scrolling sideways
│  ▣ Packing list      1 of 3 done      │  ← pinned first
│  ▢ Screening and base rates           │
│                                       │
│ SAVED                                 │
│  Bayes, plainly · 1 min               │
│  Later · Archived                     │
│                                       │
│ [ Search notes and what you kept ] (+)│  ← the foot, in reach of the thumb
└ Today   Path   Atlas   You ───────────┘
```

### 1. The short sky: cool, minimal, more detailed

The owner asked for **more detail in less room**. A smaller picture that
says more, with nothing invented:

- **Height.** About half of today's portrait: `0.11 × screen height`, and
  never less than 112 pt. It still sits above the safe area, and it still
  fades into the ground over its last quarter. It is **never scaled by the
  reader's type size**: two readers at different text sizes see the same
  picture (the rule in `you.dart` today).
- **What the sky draws.** The same `SkyView` with a new `SkyTuning.band`
  between `portrait` and Today's 84 pt band. It uses the same nodes and the
  same temperatures. Only the framing changes: the core's camera fits the
  lit part of the sky into the band, so a short band still shows the
  reader's own stars and not a stretch of grey dust. The fit belongs in the
  core (`design/`), not in Dart, because the painter decides nothing.
- **The title** "You" sits on the picture in `Typo.hero`, bottom-left. It
  moves there from the top so the gear has the top-right corner to itself.
- **The gear** goes top-right, inside the safe area. It is a 44 × 44 pt
  target holding a 32 pt **glass disc**, and the glyph is a stroke path on
  the 24-unit grid, never a font character. It samples the sky behind it,
  so this glass has something real to blur. Its Semantics label is
  *Settings*.
- **The census ruler** follows directly under the picture: the same
  `CensusTicks` Today stands on its horizon, one tick per concept.
- **One caption line** under the ruler, replacing today's two:
  `3 of 48 held · 2 fading`. It is counts, never a percentage (ADR-0039).
  *Fading* appears only when the core says something is decaying. Before
  anything is in scope, the line reads *Your sky fills in as concepts come
  into scope.*, as it does today.
- **Tap the sky** to open the Atlas, as today (ADR-0071).
- **On scroll** the sky collapses into a **glass header**, about 52 pt plus
  the status bar: "You" in `Typo.title` on the left, the gear on the right,
  and the blurred sky behind both. It replaces a hairline with a scroll-edge
  effect (`glass-and-depth`). It is the same object, smaller, and not a
  second header. Reduce Motion skips the morph and cross-fades, 140 ms.
- **The extra detail** goes in the ruler, not in new words:
  1. **Temperature on the ticks.** Tick colour is already the census
     temperature. The ruler is one tick taller where today's review will
     land (the core sends which ticks, `desk_today_ticks`), so the ruler
     says where today's review falls.
  2. **The exam date as a mark** at the end of the ruler, from the
     existing outlook, with no countdown number. A countdown is refused
     (plan, *Deliberately not doing*). A small notch with the date under it,
     `12 Dec`, is a fact the reader set, not a clock.
  3. **Long-press the ruler** to see what each tick colour means (seen,
     encoded, recalled, decaying, blocked), using the glossary's words.
     Nothing on the screen explains it today.

  None of the three is a score. Each is a fact already in the log, drawn
  where it belongs.

### 2. The Desk, under the sky

This is the Desk from the Desk plan, now part of You. **Three sections, no
more** (`taste`: count the ideas):

1. **Coming up.** The soonest found dates and tasks together, in the core's
   order (`desk_soon`, M10). After them comes *In your notes · N to add*:
   lines in notes that say what to do (ADR-0116). The section is absent
   when there is nothing.
2. **Notes.** Labels scroll sideways in the section's head (ADR-0110), with
   pinned notes first. A checklist note says *1 of 3 done*. *All notes*
   opens the notes grid, inside the Desk, not a second sheet.
3. **Saved.** First what is waiting to be read, then two rows: *Later* and
   *Archived*. Kept screenshots and pages are here (ADR-0115).

**The foot** stays at the bottom edge, above the bar:

- **The one search** (ADR-0115), on the left. It filters as you type and
  has no submit button.
- **The capture key**, on the right: the same key in the same corner as on
  Today. It offers *Write*, *Say it* and *Record the room* (from today's
  *What you write*), and *Scan a page* once M22 lands.

**Day one of You** (after a path is chosen, before anything is kept): the
short sky, the caption, one line (*What you write, save and say to do
gathers here.*), and the foot. No zeros, no "No notes yet".

**The learning link (M14) is unchanged**: a card that came from a note says
*From your note "Ratios"* in Review, and that opens the note.

## Settings, behind the gear

**What it is.** A full-height sheet titled *Settings*, from the shell's
sheet stack (`pushSheet`). It is not a destination, because a destination
never slides (`mobile-ux`). It opens with the shell's existing sheet spring,
and closes with a swipe down, a tap on the grabber, or system back.

**What moves into it.** Everything below *What you write* in today's
`you.dart`, plus *Share your map*, the study group and Roadmaps. Nothing is
deleted. Every control keeps its caption and its note (the *Every control
says what it sets* rule in `you.dart`).

**The order** follows the reader's question, *what am I changing?*, and
puts what is changed most first:

| # | Group | What is in it, from today's You | Notes |
|---|---|---|---|
| 1 | **Your path** | `_Roadmaps` (choose, add a second, drop one), `_ExamDay` | The owner put roadmaps here. The exam date moves with them out of *Your rhythm*, because they are one decision. The ceiling copy stays: *Following 3 of 3. Drop one to add this: nothing you've learned is lost.* |
| 2 | **Your rhythm** | `_Routine`, `_Kept` (the four-week mirror), `_Sleep`, `_ScreenTime` | Unchanged, minus the exam date. |
| 3 | **Look and voice** | Theme, the sky, how it speaks, `_Composition` (what Today shows) | Unchanged. Gains *Glass*: *Full* / *Reduced* (M09), for readers who want it calmer without turning on Reduce Transparency for the whole phone. |
| 4 | **Ways in** | `_QuickTile` (both tiles), `_PhoneAssistant`, `_Catching` (*What you make elsewhere*), *Words to listen for*, `_Browser` | Today's *What you make elsewhere* and *Your browser*, put together. Each answers *how does something get in here*. Later the text-selection menu (M17), exact alarms (M18) and the widget (M21) get their rows here. |
| 5 | **How it learns** | `_Learning` | Unchanged. |
| 6 | **Your own AI** | `_Assistant`, `_Connectors` (*In your AI app*, only when a host exists) | The consent screen that names the provider (policy review) opens from here. |
| 7 | **People** | *Share your map*, `_Party` (*Studying with you*) | The owner moved both here. Report and block (App Store 1.2) go here when they are built. The group is absent in a build with no party host, except *Share your map*, which needs no server. |
| 8 | **Your data** | `_Backup`, `_Arrived` (*What arrived*, the receipt) | Unchanged. |
| 9 | **About** | Version, the privacy policy, *Delete everything* and account deletion, licences | New. Both stores require these to be reachable in the app. Today they are only in `docs/store/`. |

**Inside the sheet:**

- The title *Settings* in `Typo.title`, then a **jump row** of the nine
  group names as chips that scroll sideways. A tap scrolls to that group.
  Nine groups is a long sheet, and the jump row stops the reader having to
  scroll it all.
- Group headings use the **one section label** from ADR-0118 (M03), not
  seven `Typo.title` headings at the same weight.
- **Search in Settings: no.** Nine groups and a jump row is enough, and a
  second search box beside the Desk's would be a second way to search.

### Doors that used to land on You

Anything that sends the reader to a switch now **opens Settings at that
group**: `SettingsSheet(open: Group.ways)`. Most of these come from a
prompt that says *turn it on in You*. Every one is changed in M13:

- the ladder's *What arrived* whispers;
- the Quick Settings and assistant offers (ADR-0076, ADR-0114);
- the AI key prompts from Ask (`sheets/ask.dart`);
- the backup reminder (the *come back* sheet);
- every place a sentence says "in You". Those words become "in Settings".
  `grep -rn "in You" app/lib docs` finds them, and the core's sentences
  are included because the core writes most of the words (I-9).

**The Settings sheet is never a second way to the Desk.** It holds no notes,
no saved pages and no tasks.

## Glass on You, everywhere it can be

The owner's choice, made concrete for this screen. **Each surface has a
fallback**: Reduce Transparency, battery saver and high contrast turn every
one of them solid. It is tested, as M03 already requires.

| Surface | Glass | What it blurs | When it goes solid |
|---|---|---|---|
| The gear disc | Thin | The sky | The three signals |
| The collapsed header | Regular | The sky, scrolled under it | The three signals |
| The foot (search and key) | Regular, grouped with the bar | The Desk scrolling under it | The three signals |
| Desk section cards | **Ultra-thin, over a fixed graphite field** | See below | The three signals, and *Glass: Reduced* |
| The Settings sheet | Thick, over a dimmed You | You, behind it | The three signals |

**The one hard problem: glass over a flat ground is a grey box**
(`glass-and-depth`). The Desk's cards would sit on flat ground, so the plan
puts something real behind them:

- Below the short sky, **the sky continues as a fixed graphite field**: the
  same stars, much fainter, **with no temperature colour**, staying still
  while the content scrolls. In this app colour means a temperature (I-35),
  so a blurred coloured star behind a note would be mood colour where only
  a temperature is meant to be. Graphite is not a temperature.
- The cards get ultra-thin glass over that field: a hairline edge, and a top
  highlight in the light theme. They are never tinted, and **glass never
  samples glass**, so the foot and the header blur the field and the
  content, never a card's own blur.
- **This must be judged on a device, and is solid by default until it has
  been.** If the field reads as noise behind text, or the dark-theme text on
  a card falls under 4.5:1, the cards ship as the solid well from M03 and
  the field is removed. The camera checks the contrast: a golden test
  samples ink against the field.
- **Frame budget.** The field is one `RepaintBoundary` and does not repaint
  on scroll. Each card is a `BackdropFilter` inside a
  `ClipRRect` with continuous corners. On a long Desk, cards off-screen are
  not built, because the list is lazy. M31 measures a cold scroll of 50
  notes in profile mode on the device, and the budget is 8.3 ms.

## What changes in the 31 steps

Every step not named here stays exactly as the Desk plan has it.

| Step | Was | Now |
|---|---|---|
| **M02** | ADR-0117: the Desk, a fifth tab | **ADR-0117: You holds the Desk; the switches move to Settings behind a gear.** It records the owner's words, the three answers above, and the two designs not chosen: the fifth tab, which scored 28, and the old You with no Desk. The fit-test decision about a 1.5× cap on the bar's words is **dropped**, because there is no fifth word. |
| **M03** | ADR-0118: glass in the navigation layer only | **ADR-0118: glass wherever it can be.** It supersedes ADR-0053/0054 on this point, quotes the owner, and keeps every fallback. The graphite field is its worked example. |
| **M10** | Split the band list; `desk_soon` | The same, plus **`desk_today_ticks`** and the **`SkyTuning.band`** fit in the core, both in the C/WASM parity test. |
| **M11** | Five tabs behind the fit test | **You splits in two.** `screens/you.dart` becomes the short sky and the Desk. A new `sheets/settings.dart` holds everything from *What you write* down, in the nine groups. The gear is added, and `SettingsSheet(open:)` takes a group. **No new destination, and `Dest` keeps its four values.** |
| **M12** | `desk.dart`: three sections, the search and the key | The same body, built **inside `you.dart`** under the sky, with the collapsing header and the graphite field. A file `screens/desk.dart` may hold the three sections, but it is not a screen. |
| **M13** | Retarget Today's rows, trim You, take Saved off the Atlas, delete the old openers | The same, and every **door into a switch** above is pointed at `SettingsSheet(open:)`. Every "in You" sentence becomes "in Settings". `NotesSheet` and `LibrarySheet` fold into the Desk, and `RoadmapsSheet` opens from Settings. |
| **M16** | The design language through the sheets, Path, You, Review and Arrival | Covers **Settings** in place of the old You. Its nine headings are the first users of the one section label. |
| **M21** | The widget; pin it from You | Pin it from **Settings › Ways in**. The switch to show only the count lives there too. |
| **M25** | Lending notes to a model is its own grant, withdrawable on You | Withdrawable in **Settings › Your own AI**. |

**Sizes.** M11 grows from M to L: moving fifteen widgets and their doors is
more work than adding a tab. The fit test it no longer needs gave some of
that back. The total is about the same.

## Tests that have to change, and the ones to add

- **The camera** (`test/shots/shots.dart`, 216 goldens). Every You shot is
  re-shot. **Settings is added at both widths, in both themes and at all
  three type sizes**, with one shot per group opened through the jump row.
  Once Settings is added the camera takes about 270 shots. The count is
  updated where it is claimed (AGENTS.md, Part 14).
- **New assertions, each against a literal core answer:**
  - `the_gear_opens_settings_and_back_closes_it`
  - `every_group_a_door_names_is_in_settings`: each `Group` value scrolls
    to a heading that exists.
  - `nothing_on_you_is_a_switch`: the You tree holds no `Toggle` or picker.
  - `the_short_sky_keeps_its_height_at_200_percent`: the picture does not
    scale with type size.
  - `settings_holds_no_notes`: no Desk content in the sheet.
  - `no_sentence_still_says_in_you`, over the core's words and the app's.
  - `glass_turns_solid_under_each_of_the_three_signals`, for every surface
    in the table above.
- **`shell_test.dart`, `scale_test.dart`, `yours_test.dart`** are updated for
  the new places of their rows. Nothing is weakened: a test that looked for
  a row on You now looks for it in Settings.
- **On a device** (M31, and a short look straight after M11): system back
  in each state (Settings open, the Desk scrolled, the header collapsed),
  TalkBack reading You in order, the gear's 44 pt target at 200%, and the
  graphite field behind cards in both themes.

## What this does not change

- **Today.** Today keeps its bands. The Notes band leaves Today's default
  but can still be turned on, as the Desk plan says. *N to read* and *All
  notes* now open You.
- **Path and the Atlas**, except that the Atlas loses its *Saved* word
  (M13), as already planned.
- **The core's ops and the schema.** Moving a surface is not a schema
  change. The two new queries are pure projections of what is already in the
  log (M10).
- **Rule 4.** No switch's meaning changes. Every consent op stays where it
  is in the log; only the row that sets it moves.

## Decided here, and why

- **Settings is a sheet, not a destination.** Destinations are peers in the
  bar, and Settings is not a fifth peer. A sheet has a back gesture that
  already works on both platforms.
- **The gear goes top-right**, which `mobile-ux` normally keeps free of
  actions ("primary action top-right … never here"). That rule is about the
  *primary* action, and Settings is the least-used control on the screen.
  The far corner is right for something a reader opens a few times a month.
  The owner placed it there.
- **The exam date moves with the roadmaps**, because choosing GMAT and
  saying when you sit it are one decision. Leaving the date in *Your rhythm*
  would split it across two groups.
- **No search inside Settings**, so there is still one search in the app.

## Still open for the owner

Nothing in this change blocks on the owner. These are the open items from
the Desk plan, unchanged:

1. **The app's name**, then the domain, then the application id
   (ADR-0119). Shortlist so far, with the domains GoDaddy showed free on
   19 Oct (not yet trademark-searched): Merkheft (`merkheft.com`,
   `merkheft.app`), Denkheft (`denkheft.com`, `denkheft.app`), Oboegaki
   (`oboegaki.com`, `oboegaki.app`), Shiori (`shiori.study`), Techō
   (`techo.app`, beware Hobonichi's *Techo*).
2. **Personal or organisation Play account.**
3. **The AI-report host** (ADR-0120).
4. **Whether the party and connector hosts are live** at the first upload.
   This decides whether *People* and *In your AI app* appear in Settings
   in that build.
5. **The privacy-policy blanks**: name, contact, deletion days, minimum age.
6. **Keep or drop Health Connect sleep** in the first build. It is a row in
   *Your rhythm*.

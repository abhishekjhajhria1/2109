# ADR-0197: Thirteen doors, one name per thing, and six haptics

- **Status:** Accepted - 7 Dec 2026. Built as M2 of
  `docs/plans/2026-12-07-simple-first.md`; **not run on a phone**.
  Amends [ADR-0155](0155-quieter-glass-and-places-found-in-ask.md)
  §2 (which places Ask offers) and retires the glossary's *"the product
  never says 'to-do'"*. Sets the haptics that
  [ADR-0087](0087-ink-paper-and-the-seal.md) (still Proposed) described as
  *five fixed calls*.
- **Date:** 2026-12-07
- **Deciders:** the owner, who approved the *Simple and lovely* drawing
  (https://claude.ai/artifact/FhbJ2C8UwwUqFaPGrwdSVk) and chose *Simple
  first* on 7 Dec 2026 (`dec-simple-first`); the builder, for the list of
  thirteen and the words in sentences.

## Context

The owner, 7 Dec 2026 (`q-simple-lovely`): *"How else this can be made more
easy to use and super pleasent on eyes how this can be done any little
tweaks to make our app look as if top designers and engineers have worked
on it"*. The drawing they approved promised three things for this step,
and the code was far from each:

- **Ask's *Go to* offered 34 doors** (`sheets/doors.dart`), in six folders.
  Three repeated the bar's tabs, thirteen sat inside another door, six were
  Settings groups and three were look-backs. A reader typing *week* got
  three places with nearly the same name.
- **One thing had several names.** The list was *Your list*, *Things to
  do*, *Something to do* and *Reminder*. Three different sheets were
  titled *Your week* (the timetable, the look back, Desk's week). *Week in
  review* and *Look back* were separate doors to one sheet. The timetable
  sheet was *Classes and gym*.
- **Haptics were five calls used unevenly** (`design/feel.dart`): 34
  `captured`, 25 `done`, a `star`, a `voice`, a `queueDone`, an `arrived`
  nobody called, and one stray `HapticFeedback` outside the class. A switch
  had no vibration, a refusal felt like a success.

`AskScreen` in `chat.dart`, the old full-screen Ask, was built only by two
tests: + Ask (`PlusSheet`) had replaced it, and it held the only readers of
a door's glyph and hue.

## Options considered

**Doors**

| Option | Pro | Con |
|---|---|---|
| Keep 34, hide the folders | Nothing lost | The same three *weeks*; the list is the complaint |
| **Thirteen doors, then Settings rows** (chosen) | Every door a different place; what was cut stays one search away, as the row that holds it | A Settings row opens Settings, not the thing itself |
| Twelve doors and no Settings search | Shortest | *rules*, *privacy*, *ai* would find nothing |

**Names**

| Option | Pro | Con |
|---|---|---|
| Keep both words where both are used | No retraining | The drawing's promise broken; *Your week* still means three things |
| **One name each: To do, Timetable, Look back; Week only on Today** (chosen) | One word to learn per place | *To do* in a sentence reads a little stiff (*Added to To do.*) |

**Haptics**

| Option | Pro | Con |
|---|---|---|
| Keep the five, fix the stray call | Small | A switch and a refusal still feel like nothing or like success |
| **Six moments, each a platform kind, behind a switch** (chosen) | Android's own patterns (`CONFIRM`, `REJECT`, `TOGGLE_ON/OFF`, `SEGMENT_TICK`); the phone's own setting still wins | Two of them need a small channel, and API 34 for their best form |
| ADR-0087's composed seal haptic | Richest | Still proposed; a composition per device, and no seal on screen to press |

## Decision

1. **Ask's *Go to* offers thirteen doors**, one flat list in this order:
   To do, Timetable, Money, Food and water, Look back, Review, Atlas,
   Roadmaps, Add a skill, Keep something, Make a card, Study together,
   Settings - and each of the reader's own skills by name, as before.
   Each keeps its old names among its search words.
2. **After the doors, Settings' own rows.** Go to also searches Settings'
   index and its group titles, so *rules*, *privacy*, *ai* or *study mode*
   offer the row and open the room that holds it. At most three in all,
   doors first. The index gains *Your rules*, *Your devices* and
   *Vibration*. Everything cut is reachable: the bar (Today, Path, What you
   kept), notifications and Ask's own answers (Your letter, the evening
   look back), another door (Next three months in Timetable; Say it and
   Record a room in Keep something and + Ask; Your own topics on You), or a
   Settings row.
3. **One name per thing:**
   - **To do** is the list everywhere: *Added to To do.*, *Nothing in To
     do.*, *3 things in To do. First: ...*, *Take it off To do?* A task's
     source on a row reads **To do** (the plan said *From To do*; the bare
     name matches *Timetable* and *Your calendar* beside it).
   - **Timetable** is the sheet that was *Classes and gym* and titled *Your
     week*. A class's or a gym session's source reads **Timetable** (the gym
     plan lives on that sheet). Its weekly section, *Your timetable*,
     becomes **Every week**, since it holds shifts, coaching and practice as
     well as classes.
   - **Look back** is the week looked back on: the door that was *Week in
     review*, and the sheets that were titled *Your week*. The evening one
     stays *Look back at today*; the month stays *Your letter*.
   - **Week** is left only to Today's *Day | Week*. The home-screen widget's
     *Your days* waits for M9, which replaces that widget.
   - **Old words still work**: the doors keep *your list*, *things to do*,
     *classes and gym*, *week in review*, *your week* as search words, and
     the core's `about::read` reads *timetable*, *your list* and *to do*.
4. **Six haptics**, one method each on `Feel`, and nothing else in the app
   calls `HapticFeedback`:

   | Method | Android | Fires on |
   |---|---|---|
   | `done()` | `successNotification` (`CONFIRM`) | a tick, a keep, a commit |
   | `refused()` | `errorNotification` (`REJECT`) | the core refusing a write; never a warning |
   | `toggle(on)` | `TOGGLE_ON`/`TOGGLE_OFF` on API 34+, `CLOCK_TICK` on 33 | a switch |
   | `step()` | `SEGMENT_TICK` on API 34+, `CLOCK_TICK` on 33 | Day/Week, a setup, a picker, a drag lifting or dropping |
   | `graded()` | `selectionClick` | grading a card |
   | `finished()` | `mediumImpact` | the end of a review or of the whole day |

   `toggle` and `step` go through a `constellation/feel` channel to
   `Feel.kt`, which holds the Android call and nothing else; with no handler
   (tests, iPhone today) they fall back to `selectionClick`. Nothing fires
   on scroll, on open, on arrival or for something the reader did not do.
   `View.performHapticFeedback` obeys the phone's own touch-feedback
   setting.
5. **A Vibration switch**, Settings › Look and voice, on by default. It is a
   `feel` field in `settings.json`, a preference of this phone and not an
   op, like the theme. Off, every method above is silent.

No op, no schema change.

## Consequences

- Ask's Go to can no longer offer three *weeks*. Tests pin the thirteen,
  unique, none longer than eighteen characters.
- `placeOf`, which turns the core's door word in an answer into a link, is
  keyed by that word, not by a door's name, so cutting or renaming a door
  cannot silently drop Ask's link.
- `AskScreen` and its private parts are deleted; its tests move to + Ask.
- *To do* replaces a word the glossary had forbidden; the glossary says why.
- Haptics are fenced: a source scan fails if `HapticFeedback.` appears
  outside `design/feel.dart`.
- Forecloses a door per Settings group; the five rooms of M6 take their
  place.
- Only a phone can say whether the six feel distinct and few, whether
  `TOGGLE` and `SEGMENT_TICK` fire on Android 14+, and whether the switch
  silences all of them.

## Revisit when

- Testers type a place and Go to finds nothing: the word belongs among a
  door's search words, or the place deserves a door.
- Readers turn Vibration off in numbers: the six are too many or too
  strong.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

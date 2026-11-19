---
name: mobile-ux
description: Product and interaction design for Constellation's phone app — what a screen is for, one primary action inside thumb reach, the navigation model (destinations, modes, sheets, system back), day one and empty states, waiting and failure states that never block, input that never loses what was typed, choosing one path or several, asking for permission in context, and making a curated experience explainable and reversible. Use whenever you design or review a screen, a flow, onboarding, a picker, a settings row, an error message, an empty state or anything personalised, whenever a request says UX, flow, journey, onboarding, intuitive, futuristic, minimal, or curated, and before building anything a reader will tap. Pair with `taste` for whether a thing should exist and `flutter-craft` for how to build it.
---

# Mobile UX, in this app

`taste` decides whether something should exist. This file decides whether a
person can **use** it — with one thumb, tired, on a bus, on day one and on day
ninety. Most of what makes a phone app feel designed rather than assembled is
here, not in the palette.

The reader to design for: preparing for something that matters, opening the
app two or three times a day for a few minutes, usually one-handed, often in
bad light, never wanting to be in the app for its own sake. Every rule below
comes from that person.

## One sentence per screen

Every screen answers exactly one question, and the answer is written in the
screen's library doc comment before any widget exists.

| Screen | The question it answers |
|---|---|
| Day one (`begin.dart`, ADR-0156) | What are you working towards, and what is your week like? |
| Today | What should I do right now? (Its foot holds the Ask box.) |
| Grow (Path, renamed, ADR-0156) | What am I working towards, in what order, and how far along am I? |
| Ask (a room, from Today's box) | What do you want to know, or get done? |
| Atlas (a room, behind *Open the Atlas* on Grow) | What do I actually know? |
| You | What have I kept? (Where you stand is Path's, ADR-0139.) |
| Settings (a room, behind the disc on You) | How is the app set up for me? |
| Review | This one card. |

If you cannot write the sentence, the screen is two screens. If two screens
have the same sentence, one of them should be deleted.

## One primary action, and where it goes

- **Exactly one primary action per screen**, and it is the thing a person does
  on most opens. Everything else is a row.
- **Thumb reach decides placement.** Most phone use is one-handed, and on a
  6.1–6.7" phone the bottom third of the screen is easy to reach, the middle is
  fine, and the top corners take a grip change. So: **read at the top, act at
  the bottom.** Review's *Show answer* sits at the bottom edge for this reason,
  and it is the most-pressed control in the product.
- A web habit that gives builds away: primary action top-right, as a text
  button in a header. Never here.
- The one control in a top corner is You's gear (ADR-0117): Settings is
  opened a few times a month, so the least-reachable corner is right for it.
  It is never a primary action, and nothing else goes up there.
- A destructive action is never primary and never adjacent to the primary.

## Destinations, modes and sheets

The shell has no `Navigator`, so there is no push stack to fall back on. There
are exactly four kinds of place, and a new surface must be one of them. The
fourth, the room, arrived with Settings (ADR-0139).

| Kind | Examples | Enters by | Leaves by | Keeps state |
|---|---|---|---|---|
| **Destination** | Today, Grow, You (ADR-0156) | the navbar, cross-fade 140ms | another tab | yes, alive while hidden |
| **Mode** | Review | one row on Today | one visible exit, and system back | no, runs to completion |
| **Sheet** | a concept, a note, roadmaps | a tap on a row | drag down, tap behind, system back | no |
| **Room** | Settings and its groups; the Atlas (`fill`) | a row, the disc on You, Path's button | the back arrow, system back, a swipe from the leading edge | no |

**Doors** (ADR-0155): every place in the app is a door in
`sheets/doors.dart`, and Ask offers it when the reader types its name. A new
surface gets a door there - with the words it will be searched by - as well
as the row or button it is reached by in context. **No button in the bar
for it**: the owner turned down an *All* button (6 Nov 2026).

Rules that follow:

- **System back must do something sensible in every state**, in this order:
  close the top sheet, leave the mode, return to Today, leave the app. A sheet
  that ignores back is a trapped reader, and nothing in the widget tests catches
  it. Check it on a device.
- **A destination never slides.** The four are peers; a slide means one is
  inside the other.
- **A tab never carries a badge count.** Refused (see `taste`).
- **No tab arrives later** (ADR-0071). Day one has no bar; from the first
  chosen path all four are there. Nothing is ever drawn locked.

## Day one, and empty states

Day one is the screen every user sees. Rules:

- **Absent beats empty.** A section with nothing in it is not drawn — no
  heading over nothing, no "No notes yet" (the party block is the precedent).
- Where the emptiness *is* the information, say what will be here and the one
  action that puts it there, in one line. No illustrations of sad robots.
- **Unknown is not zero.** A number with no evidence behind it is `null` on the
  wire and absent on the screen, never `0 of 0` (`Companion::kept` is the
  precedent).
- **The best empty state is full of what is coming.** Choosing a path fills
  the map with the whole syllabus, unlit. That is day one done right: the
  reader sees the territory before they have walked any of it.

## Waiting: loading, fetching, failing

- **The core is local and synchronous. Nothing it answers has a loading
  state.** A spinner in front of a core read is a bug, and it tells the reader
  the architecture is something it is not.
- **The network is never on the path to a screen.** Draw from what is on the
  phone; fetch after the first frame; apply what arrives on the *next* launch
  (`updates.dart`). A syllabus that reshuffles under a reader is worse than a
  stale one.
- Latency, as the reader feels it: under 100ms is instant — respond on
  touch-down (`apple-feel`); up to 1s needs only the pressed state; past 1s
  needs to say what is happening; past 10s needs a way out.
- **Failure copy says three things: what happened, what is kept, what to do.**
  *"Couldn't reach the server. Everything you did is on this phone."* Never
  "Something went wrong", never an error code alone, never an apology with no
  information in it.
- A failure the reader did not cause and cannot fix is usually said to nobody.
  The content fetch fails silently on purpose.

## Input that never loses anything

- **Nothing typed is ever lost** — not to backgrounding, rotation, a phone call
  or the OS killing the process. The note editor stores what was typed
  (ADR-0050); a new text field inherits the same obligation.
- The right keyboard: `keyboardType`, `textInputAction`, autofill hints on
  account fields, suggestions off for anything that is a code or a key.
- **Undo beats confirm.** A dialog before a reversible action is friction with
  no protection in it. Do it, then offer undo in the toast. In an append-only
  log almost nothing is irreversible — dropping a path is undone by choosing it
  again, and nothing learned is lost either way.
- Search filters as you type, has no submit button, and reaches the words that
  only exist in the blurb (ADR-0041).

## Choosing one path, or several

A reader may follow one roadmap or several at once. The pattern:

- **The whole row is the toggle.** No checkbox column, and no *Save* button at
  the bottom of a long list, out of reach. Each tap writes its op immediately
  (`ExamChosen` / `ExamDropped`) and is undone by tapping again.
- **State is shape plus word, never colour alone.** A filled mark and the word
  *Following* versus a ring and a count. Colour on this screen would claim a
  temperature the roadmap does not have.
- **Show the consequence before the tap.** The overlap — *"12 already done"* —
  is what makes adding a second path an overlay rather than a restart, and it
  is the only line on that row about the reader rather than the roadmap.
- **A ceiling is said plainly, with what frees a slot.** *"Following 3 of 3.
  Drop one to add this — nothing you've learned is lost."* Never a greyed row
  with no reason, never a paywall dressed as a limit.
- **Do not invent a hierarchy the core does not use.** A "main path" is only
  worth drawing if something behaves differently for it, such as the exam date.

## Permission, and the right to interrupt

- **Ask in context, at the moment of value, never at launch.** The Android 13+
  notification prompt belongs to the moment somebody sets a routine, after one
  sentence in our own words about what they will get.
- **A denied permission is a state to design, not an error.** The feature says
  once what it needs and where to turn it on, then goes quiet.
- **A manifest permission means the app can. The op means the reader agreed it
  should** (rule 4, `WatchingAllowed`). Never read a signal without both.
- One interruption a day at most, usually unspent (the companion).

## Curated, without being creepy

When the app adapts to what somebody does, the adaptation is part of the design
and it has rules:

1. **It can say why, in a sentence the log proves.** *"You answer Fractions
   slowly — so it's first today."* Never "Picked for you", which is vagueness
   pretending to be care.
2. **It can be declined, and the refusal is remembered.** Dismissing a curated
   suggestion is an op and is respected forever.
3. **It optimises for what they came for** — what they still hold on the day —
   and never for time in the app. An adaptation that would work better on a
   growth dashboard than on an exam result is the wrong one.
4. **It is silent until the evidence exists** (I-29). A new reader sees the
   plain plan, not a guess about them.
5. **It never describes the person beyond what the log proves.**

## Accessibility is the design, not a pass at the end

- Touch targets 44×44pt, reached with padding inside the detector.
- Contrast 4.5:1 for body text, 3:1 for large text and for glyphs that carry
  meaning. `inkFaint` is for captions, never for a sentence.
- Text scaling to 200% on the 360pt phone, both themes (the camera).
- `Semantics` carries real words — the section capitals are drawn, not
  announced. Focus order follows reading order.
- Reduce Motion, Reduce Transparency and high contrast are three separate
  signals (`glass-and-depth`). Colour is never alone (I-35).
- **Run TalkBack on a device** before calling a new screen done. A screen that
  reads as "button, button, button" has failed whatever the goldens say.

## Words the surface owns

The core writes every sentence about the reader (I-9). The few words a surface
writes follow these rules: verbs on actions (*Begin*, *Show answer*), nouns on
destinations, sentence case, no "Oops", no exclamation marks, no emoji, no
"click". Numbers that change use tabular figures so they do not jitter.

## "Futuristic" and "minimal", made usable

These words arrive in almost every brief. What they can honestly mean here, per
`taste` and ADR-0053: one object per screen, type as the interface, instrument
precision (hairlines, true scales, tabular figures), motion that shows cause and
effect, and empty ground doing the work that containers used to. What dates in
two years and is refused: neon glow, HUD brackets, scanlines, gradient borders,
glass on content, and display faces that look like a film poster for the future.

The test for any proposed "futuristic" move: **does it make one true thing
easier to see?** If it only makes the app look like it is from the future, it
is decoration and it spends credibility the honest sentences need.

## Before you call a flow done

1. The screen's one sentence is written, and every element serves it.
2. The primary action is reachable one-handed.
3. System back from every state lands somewhere sensible — on a device.
4. It has been seen on day one, empty, full, offline, at 200%, in both themes.
5. Every tap responds visibly in under 100ms.
6. Nothing typed or chosen is lost on process death.
7. A TalkBack pass reads it in order, in words.
8. Everything curated can say why.

## Where the rest lives

- `taste` — whether it should exist at all. `apple-feel` and `motion` — how it
  moves. `glass-and-depth` — layers. `flutter-craft` — how to build it.
  `mobile-engineering` — what happens under it.
- `WHAT-WE-ARE-BUILDING.md` Parts 9–10 — the surfaces and the design system.
- `docs/prototypes/design-book.html` — every screen as designed.

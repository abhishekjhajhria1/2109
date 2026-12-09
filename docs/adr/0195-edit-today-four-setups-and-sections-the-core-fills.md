# ADR-0195: Edit Today - four setups, sections the core fills, tiles, and the timeline that stays

- **Status:** Accepted - 7 Dec 2026. Being built (M1 of
  `docs/plans/2026-12-07-simple-first.md`); **not run on a phone**.
- **Date:** 2026-12-07
- **Deciders:** the owner. Shown the *Simple and lovely* drawing
  (https://claude.ai/artifact/FhbJ2C8UwwUqFaPGrwdSVk), they answered
  *"Simple first (Recommended)"* and *"Yes, those four (Recommended)"* to the
  four setups (`q-simple-lovely`, `dec-simple-first`, `dec-today-setups`).
  Their words on 7 Dec: *"do we give users to customize today
  section...let's give them option"*. On tiles (§6), shown them drawn
  inside the app, they said *"The widget tiles are cool add some cool
  minimal tiles like widgets also if we can in our app"* and answered
  *"Number sections as tiles (Recommended)"* together with *"Each person
  picks"*, *"Now, inside Edit Today (Recommended)"* (`q-in-app-tiles`,
  `dec-in-app-tiles`). Built by Claude.
- **Builds on:** [ADR-0081](0081-today-composed-by-the-reader.md) (Today
  composed by the reader), [ADR-0184](0184-needs-you-today-shows-the-day.md)
  (Needs you), [ADR-0185](0185-what-fills-your-days.md) (what fills your
  days), [ADR-0191](0191-one-look-at-launch-ask-as-a-key-tokens-in-the-core.md)
  (the new Today, and row colour as a phone setting), ADR-0193 (Due soon) and
  ADR-0194 (Get back to).
- **Supersedes in part:** ADR-0081 - its bands, its default and its
  composer. Its rule that the core answers the order and no `if` in Dart
  decides what appears stands, and is extended here.

## Context

ADR-0081 (20 Sep 2026) let the reader choose the old Today's bands -
*Noticed*, *Missing*, *Fading*, *Asked*, *Waiting*, *Notes*, *Next*,
*Curiosity*, *Day* - in a Settings row, *What Today shows*. ADR-0191 (6 Dec)
replaced that Today with a new one (`your_day.dart`): the date, one
sentence, *Day | Week*, and a timeline of *Earlier*, the now row, *Needs
you* and *Later today*, with *Get back to* and *Due soon* under it. The new
Today never read the composition, so since 6 Dec the Settings switch has
done nothing at all.

Meanwhile much of what Saekhi does has no place on Today: attendance and a
crowded week (M51, M52), goals (M37), spending (M42), food and water
(ADR-0171), practice (ADR-0153), notes coming back (M26), the review queue.
Each is two or three taps away behind Ask's *Go to* list. On 7 Dec the owner
asked for the app to be easier and for Today to be the reader's own, and said
yes to four setups.

Three things had to be decided: how the choice is recorded, what stays fixed,
and who decides whether a section shows. A fourth came the same day, once
the owner saw the home-screen widgets drawn: whether a section can look
like one inside the app, and who decides that.

## Options considered

**How it is recorded.**

1. **A new op, `TodaySet { setup, bands }`**, leaving `TodayComposed` to the
   old Today. Clean, but it makes two op kinds for one decision about one
   screen, and a reader's first `TodaySet` would have to be read as replacing
   a `TodayComposed` the new Today never drew.
2. **A setup op and a separate band op.** Rejected for the reason ADR-0081
   gave against one op per band: the setup and the list are one decision,
   and two devices changing them apart would be a merge with no right answer.
3. **`TodayComposed` widened: nine bands appended, and an optional `setup`.**
   Chosen. One op kind keeps meaning *the shape of Today, whole, superseding
   the last*. The setup's presence is what marks an op as written for the new
   Today; an op without one was written for the old Today and is ignored, so
   nobody who touched the old switch in September gets a strange new Today.

**Who decides whether a section shows.** The phone could hide a section
when its list is empty, as `your_day.dart` does for *Get back to* today.
Rejected: the browser would have to repeat every rule, and "a section the
reader switched on shows a line telling them how to start it" is a rule,
not drawing. The core fills the sections and leaves out the empty ones.

**How a tile is chosen.** Three ways were drawn for the owner: every
section a tile; the sections that are one number a tile and lists as rows,
fixed; or each person picking, section by section. They chose the second
as the default *and* the third on top. A look the phone remembers in
`settings.json`, as row colour is, was rejected: whether a section is a
tile changes what Today says (a figure and a line instead of rows), so a
laptop opening the same log should draw the same Today. It is recorded with
the list, in the same op.

## Decision

### 1. Nine bands appended, the setup optional, schema 38 → 39 (`Widens`)

`Band` gains `GetBackTo`, `DueSoon`, `Timetable`, `Goals`, `Money`,
`FoodWater`, `Practice`, `ComeBack` and `Review`, appended so the old
variants keep their places. `Notes` and `Next` are reused. The other seven
old bands still decode, so every log written since September still loads,
and are never offered or drawn.

`TodayComposed` gains `setup: Option<Setup>`, `Setup` being `Student`,
`Work`, `Learner` or `JustTheDay`, and `tiles: Vec<Band>`, the sections
drawn as tiles (§6). Each is left out of the encoding when absent or empty,
so an old op re-encodes byte for byte.

The whole list every time, as before: a tap on a setup writes that setup's
bands and its tiles; a switch, a drag or a turn of one section's look
writes the whole list and the whole set of tiles again with the same setup.

### 2. A setup is a preset, and the first one follows what the reader said

| Setup | Sections, in order |
|---|---|
| Just the day | Get back to, Due soon |
| Student | Due soon, Timetable, Get back to, Review, Money |
| Work | Get back to, Due soon, Goals, Money |
| Learner | Review, Next, Practice, Due soon, Come back to, Notes, Goals |

**Just the day is exactly the Today of 7 Dec**, so a reader who never opens
Edit Today and never said what fills their days sees no change.

Until the reader picks, the setup follows their answer to day one's first
question (ADR-0185): *Studying* or *Both* is Student, *Working* is Work,
anything else or no answer is Just the day. Following the answer *as it
changes* is deliberate, as ADR-0081 kept the default: a reader who has
never chosen should not be frozen in the first guess.

The core says which setup is in force and whether the reader changed it:
*"Student"*, or *"Student, changed"* with *Back to the setup* beside it.

### 3. The spine stays, and Needs you is in it

Never in the list: the date, the sentence, *Day | Week*, the timeline
(*Earlier*, the now row, *Needs you*, *Later today*) and first steps.
**Needs you is not a switch** because it holds what waits on the reader's
go-ahead (ADR-0184): a reader who hid it could leave a message unanswered
or a draft unsent without knowing. The sections come after the timeline,
in the reader's order; first steps stay at the top of the day, above the
timeline, until they are done.

### 4. The core fills the sections and leaves out the empty ones

`Plan.sections` is filled at the end of `Session::day_with`, in the
reader's order, from the queries that already exist - attendance and a
crowded week, goals, this week's spending, food and water, practice,
`resurface`, the review queue, the note shelf and the next concept. **Only
the wanted sections are computed.** Each is a name and a few lines, every
word from the core; a line says what a tap opens (the review, the
timetable, a skill, a note, a concept). *Get back to* and *Due soon* keep
their own rows (ADR-0193, ADR-0194), and their section only says where they
go.

A section with nothing in it is left out. Five get one line to start them
instead - Timetable, Goals, Money, Food and water and Practice, the ones the
reader sets up themselves - when there is nothing of the kind yet, because
a switch turned on that draws nothing reads as broken. Once there is
anything, Money leaves out a day with nothing spent; the others say how
today stands.

**Edit Today lists all eleven sections, always**, the ones on in the
reader's order and the rest after them, each with a line saying what it
is. ADR-0081 §3 hid a band whose *feature* had not arrived on the ladder;
none of these waits on the ladder, and a section the reader cannot yet fill
says how to start, or stays empty and out of the way. Hiding rows would
also lose a switched-on section from the list the next time it is written.

### 5. Roomy or Compact is the phone's, not the log's

How tightly Today's rows are packed is a fact about this screen on this
device, like row colour (ADR-0191): `RowSpacing`, *Row spacing* in
Settings, lives in `settings.json` and is not an op. Compact keeps every
target at 48 dp or more.

### 6. Tiles: a section can look like a widget, and the core says which

Every section has a tile form, built in the core beside its lines: the
section's name, **one figure** (*12 cards*, *₹240*, *82%*, or a name -
*Aman*, *Percentages* - drawn smaller), a line under it, and at most one
button. A tile may carry a bar (how far along: attendance, a goal, water)
or the last seven days as dots (Practice). The button is *Start* (Review,
Practice) or a plus: Money's plus opens the money sheet; **Food and water's
plus records a glass at once**, through ADR-0171's `WaterLogged`, because
that is the one thing a reader does there a dozen times a day. No new op.

**The default look.** A section that is one number or one thing to do is a
tile - Timetable, Review, Goals, Money, Food and water, Practice, Next. A
list to tick is rows - Get back to, Due soon, Come back to, Notes - because
a tile shows one item and hides the rest, and a list to tick needs every
item and its tick. **Just the day is all lists, so its Today is unchanged.**

**Each person picks.** Edit Today has *Tile* or *Row* beside every section
on Today. A turn writes the op again with the same list and the new set of
tiles. A section ticked on joins with its default look. *Back to the setup*
restores the setup's sections and their default looks, and the label says
*changed* when either differs.

**Dart decides neither presence nor look.** `DaySection` carries `look`
(`rows` or `tile`) and, for a tile, every word on it; `composition()` gives
each section's `tile` and each setup's `tiles`, so Edit Today hands back
the core's own flags and never holds a list of which sections are tiles.
How tiles sit is drawing, and the phone's: two consecutive tiles share a
row when each half is still `TILE_MIN` wide at the reader's text size, and
otherwise each takes the full width; a lone tile is full width.

### 7. A correction to ADR-0081 §5

ADR-0081 §5 says `Band` is `#[serde(other)]`-tolerant, so an op naming a
band from a newer build is skipped. That tolerance was never built: `Band`
has no `other` variant. It has not mattered because an older build refuses
a newer log whole at the schema check (I-12), before any band is decoded,
and that is what protects a layout written by a newer build. This ADR
relies on that check, not on §5.

## Consequences

**Easy:**

- A reader sees the parts of Saekhi they use on Today, in their order, and
  the browser can draw the same sections from the same answer.
- `your_day.dart` loses its own decisions about *Get back to* and *Due
  soon*: it draws `day.sections` in order, as rows or as tiles.
- The home-screen widgets (M8, M9) and Today's tiles show the same figure
  for the same section, because both can read the core's tile.
- The old Today (`today.dart`), the composer (`compose.dart`), the Settings
  row and `brain_today_composed_op` go, with ADR-0081's default list.

**Hard:**

- `day_with` does more work for a Learner than for Just the day. Measured
  before calling it done; the sections reuse queries Today's other screens
  already run.
- The camera cannot shoot every order: it shoots the four setups and Edit
  Today, and Just the day must match the Today of 7 Dec pixel for pixel.
- A section's line can now open a sheet from Today, so each kind of line
  needs a sheet that already exists; a new kind of line is a change on both
  sides of the boundary.
- Every section now has two forms in the core, and a change to what a
  section says is made twice: once for its lines, once for its tile.
- A tile shows less than its rows: Money's tile has today, not the week;
  Get back to as a tile shows one person and *and 2 more*. That is why the
  lists are rows by default.

## Revisit when

- A setup is chosen by almost nobody, or almost everybody changes the same
  one the same way: then the preset is wrong, not the reader.
- A widget wants the same sections (M8): `home.rs` should read
  `Plan.sections` and their tiles, not compute its own.
- Readers turn the same default section the other way, again and again:
  then the default look is wrong for it.

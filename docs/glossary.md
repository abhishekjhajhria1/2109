# Glossary

**This is the most important document in the repository.**

Half the words below sound interchangeable in English and are strictly distinct
here. Using the wrong one produces code that compiles, passes review, and is
wrong. If you introduce a new term, add it here in the same change.

If you are an AI agent: do not invent synonyms. Use exactly these words.

---

## Content the user brings in

**Capture**
Raw source material the user explicitly saved: a clipped article, a video, a
highlighted selection, a PDF. **Immutable.** We never edit a Capture — it is a
record of what the world said. Annotations point *at* it; they don't change it.

**Item**
A Capture as it appears in the user's queue, with triage state (inbox / later /
archived), estimated time, and reminders. One Capture, one Item. "Item" is the
*queue-facing* view; "Capture" is the *content-facing* one.

**Highlight**
A user-marked range inside a Capture. Has an anchor (so it survives re-rendering),
an optional colour with meaning, and an optional attached note.

**A page's words** *(a capture, ADR-0115)*
The readable text of a saved page, read by the core out of its HTML - the
article, never the navigation - and kept in the log by `CaptureRead`, 60,000
characters at most. What search reaches inside a page and what gives a shared
link its reading time. Still the world's words, not the reader's: a Capture's
text is never a Note, and the connector's *Notes* grant does not carry it.

**Related** *(ADR-0115)*
What else the reader has about the same thing as one note or one page: found
by the words that set it apart from everything else kept, a concept both name,
or a label both carry - always with the core's reason (*"Both mention ..."*).
Computed, never stored. **Not a Link**: a link is written by the reader in
`[[brackets]]`; related is found, and is wrong sometimes.

## Content the user writes

**Note**
A user-authored markdown document. Editable, versioned through ops. Distinct from
a Capture: the user wrote it.

**Block**
An individually addressable unit inside a Note or Capture — a paragraph, a list
item, a heading. Has a **stable ID** that survives edits to surrounding blocks.
Blocks are what Cards and Highlights anchor to. **Not** a synonym for "paragraph"
in the display sense.

**Pinned** *(a note, ADR-0110)*
A note the reader keeps first: at the top of the Desk's notes and of Today's
Notes band, when the reader has turned that band on. `NotePinned { pinned }`, and the last one for a note is its state.
**Pinning never makes a note newer** - `edited` is when a word changed, and
arranging the shelf is not writing.

**Desk** *(ADR-0117)*
The lower half of You: what the reader kept, in three ideas - *Coming up*
(found dates and the way to the task list), *Notes* (the shelf) and *Saved*
(kept pages by their queue) - under the one search. **Not a destination**:
the bar is Today, Path and You with the **+ Ask** key (ADR-0191), and a door that names a section
(`openDesk`) opens You there. **Not a sheet** either: the notes and library
sheets it replaced are gone, so there is one way to each thing.

**Ask** *(ADR-0150; a key and a sheet since ADR-0191)*
Since 6 Dec 2026 **not a destination**: the **+ Ask** key at the right of the
bar grows a sheet out of itself, and closing it puts the reader back where
they were. Before that it was the third destination, in the place the Atlas
had. The sheet holds a box and a conversation the core answers on the phone - something to do offered for the
list (written only on *Add*), a question answered from what was kept, a
concept opened, anything else searched. **Not a model chat**: no model off
the phone is asked anything there without a tap, and the conversation is not
kept. Since ADR-0180 the phone's own model, if the reader downloaded it,
reads a sentence the rules found nothing in; it names an action and the core
decides the rest (*Understood*). Not the `ask` query (ADR-0129), which is
one of the answers it shows.

**+ Ask** *(ADR-0191)*
The key at the right of the bar, the one black thing on it: a plus and the
word *Ask*, sized to the word, and only the plus when the word does not fit
(at 200% on a narrow phone). Tapped, the **Ask** sheet grows out of it.
**Not a tab** - it has no screen of its own and never stays lit.

**Grown sheet** *(ADR-0191)*
A sheet that opens out of what was tapped - a row on Today, the + Ask key -
and closes back into it, or downward if that is gone (`showGrown`,
`shell/grow.dart`). Follows the finger down and hands the throw to a spring.
Not the older **sheet** (`Sheet`), which rises from the bottom; since M3
(ADR-0198) the grown sheet holds the first half of the app's sheets, and
the old one only the second half (the capture reviews, the report, consent
and pairing), until M4. With nothing tapped - a shortcut, a notification,
day one's button - it **rises** from the foot of the window. Two panes
wide it is the **pane**, as the old sheet is (ADR-0101).

**Sheet template** *(ADR-0198)*
One of three shapes a grown sheet's page takes, built from the Paper kit
(`design/paper/sheets.dart`), so every sheet in the first half is drawn
the same way:
- **List sheet** (`ListSheet`) - a lead line, sections of rows under their
  labels, an empty line, buttons at the end. *Needs you*, money, To do.
- **Form sheet** (`showFormSheet`, `FormSheet`, `FormFoot`) - fields and
  choices that scroll, *Save* in the foot above the keyboard, faint until
  there is something to keep. A goal, a spend, work hours.
- **Picker sheet** (`PickerSheet`) - the options as rows; a tap is the
  choice. It writes once, closes and says what it did, with *Undo* where
  the core can undo. Come back to, exam day, remind.
Not a **section** (a part of Today, ADR-0195), and not a **mode** (a room
that covers the whole window).

**Stacked sheet** *(ADR-0198 §2)*
A grown sheet opened from a row of another sheet, on top of it: it grows
out of that row and goes back into it, and the sheet under it is still
there after - a spend over money, a task over To do. **The page darkens
once** however deep (I-90). Not a **hand-off** (`Grown.handOff`), where a
sheet closes first and the next one opens from the row it came from, so
one *Close* lands back on the page - *Keep something* hands off to what was
chosen. A list chooses one or the other on purpose. **Two panes wide
nothing stacks**: the new sheet takes the pane, as every new pane does
(ADR-0101, ADR-0198 §3), so the list it came from is gone when it closes.

**Row colour** *(ADR-0191)*
How Today's rows are drawn, the reader's choice of two: **Calm** (the
default - ink on paper, hairlines between rows) and **Pastel** (each row on
a soft fill by its kind: a class, study, exercise, a task due today, and
anything else of the reader's; a break or rest has none). A look, so a
setting (`Settings.rows`) and never an op. The fill never carries a meaning
alone: every row says its kind in words (I-35). Not the **background**
(ADR-0161), whose own *Calm* is a different thing: the background is what
stands behind the old look's pages, and the new look has none.

**Setup** *(ADR-0195)*
One of four starting shapes for Today - **Student**, **Work**, **Learner**,
**Just the day** - each a list of sections in order, with its own tiles. A
preset, not an op of its own: a tap on one writes `TodayComposed` with its
list and its `setup`. Until the reader picks, the setup follows what fills
their days (ADR-0185). *"Student, changed"* once the list or a look differs.
Not a **mode** (ADR-0145), which changes what the phone does for a while.

**Section** *(ADR-0195)*
A part of Today under the timeline that the reader switches on in Edit
Today: Get back to, Due soon, Timetable, Review, Goals, Money, Food and
water, Practice, Come back to, Notes, Next. In code a `Band` (the old word,
kept because the op stores it). The core fills each one and leaves out the
empty ones; the date, the sentence, Day | Week, the timeline and Needs you
are never sections and never switch off. Not a **block** (a row of the
day's plan).

**Tile** *(ADR-0195 §6)*
A section drawn like a home-screen widget, on Today: its name, one figure,
a line, at most one button (*Start*, or a plus). A number or one thing to
do is a tile by default; a list to tick is **rows**. The reader turns any
section either way with *Tile* or *Row* in Edit Today, recorded in the same
op as the list (`TodayComposed.tiles`). Every word on a tile is the core's.
Not a **widget** (on the phone's home screen, outside the app) - though
the two show the same figure for the same section.

**The new look** / **Paper** *(ADR-0191)*
The October look made better, chosen on 5 Dec 2026: one sentence per screen
in Bricolage, everything else in IBM Plex Sans, no colour but the **row
colour**, black buttons. Its colours are `Paper` (`design/paper/`), held to
the core's `design::paper` by a test; the older screens read `Palette`
until they convert. Today, Path, You and the Desk, the + Ask sheet and
every sheet but Settings' are drawn in it (M5, 8 Dec 2026). Not the
**Paper** background (ADR-0161), the older look's solid cards.

**The day's sentence** *(ADR-0191)*
The one line at the top of Today, worded by the core for the stretch of the
day it is in - *Ratios review now, then Physics at 11.* - and rewritten word
by word as the day moves (`said_from`, `SayLine`). When the core has no
sentence for now, its lead stands instead, with *Start* under it while
cards are due.

**Busy stretch** *(ADR-0182)*
A time the core says the reader cannot answer a message: a class, the
exercise session or a calendar-busy block from today's plan, or the sleep
hours they said - plus Study mode or a running practice clock, which only the
phone knows. The only time message notifications are read, and the unit a
busy reply is sent once in. **Not** every block of the day: a study block on
the plan is not busy until the reader starts it.

**ActingAllowed** *(ADR-0182)*
Consent for Saekhi to do something on the reader's behalf, as
`SignalAllowed` is consent to read: `busy_replies` (tell the people they
picked that they are busy) and `send_sms` (send a text they asked for, only as
the phone's assistant). What is sent, and to whom, is never an op.

**Rule** *(ADR-0183)*
How the reader said their days should go, kept until they take it away: no
study after or before a time, a day kept free of study, or a watch - words
whose matches in what they kept come to Today. Read by the core from a
sentence, offered in Ask, written as `RuleSet` only on the tap. **Not** a
routine (`RoutineSet` says when the reader wakes and works) and **not** a
trigger: a rule binds only study, every day.

**Understood** *(ADR-0180)*
What the phone's own small model made of a sentence Ask's rules missed: one
call from a short list (`task_done`, `class_missed`, `spent`, `remind`,
`ask_day`, `none`...), read back by the core (`understood.rs`) into the same
offer the rules would make - or nothing, when the call names something the
reader did not say or the log does not hold. **Not a decision and not an
op**: the model names, the core decides, the tap writes. Shown under the
answer as *Read as "..." by the model on this phone*.

**Settings** *(ADR-0117)*
The full-height sheet behind You's gear: everything the reader can switch,
in nine groups (their path, their rhythm, look and voice, ways in, how it
learns, their own AI, people, their data). **Holds nothing the reader
kept** - it is never a second way to a note or a page.

**Archived** *(a note, ADR-0110)*, and **the archive**
A note the reader put away: off Today and the grid's own shelf, on the archive
instead. **About the shelf and nothing else** - it is still searched, linked
and backlinked, and its cards are still asked and its concepts still lit
(I-81). Not deleted: nothing in this log is, and the archive is the only
delete a note has. Brought back, it is pinned again if it was.

**Shelf** *(ADR-0110)*
Which notes the grid draws: the reader's own, pinned first and then newest
work, or the archive - optionally narrowed to one Label. A query
(`note_shelf`), never stored. Today's band is the first four of the reader's
own shelf.

**Glimpse** *(ADR-0110)*
The first few lines of a note as the shelf draws them: a heading, a Box, or
plain words cut on a word. The core chooses them. **A note on a shelf is never
called a Card** - a Card is asked in review, and the two words colliding once
already produced two `CardDto`s in one file.

**Label** *(ADR-0110)*
A `#tag`, seen as a filter on the shelf. Case-folded, so `#Exam` and `#exam`
are one label. **Not a colour and not a folder**: typed in the note, so filing
happens while writing and never before it; and a colour here means a
Temperature.

**Box** *(in a note, ADR-0110)*
A `- [ ]` line in a note, drawn as a box. **Ticked by rewriting that one line**
- the same block, the one character inside the brackets - so a card or a
highlight anchored to it survives (I-7). Not a Task: a box is ticked inside a
note; a task is something to do, on the list. **Two words share this
spelling**: the party's Box, below, is a sealed share, and the two never meet
in one file - in code this one is `Look::Box`, `BoxDto` and `NoteBox`.

**Found date** *(ADR-0111)*
A date - perhaps a time, perhaps a place - that the core read out of the words
of a note (`dates::find`): *Fri 23 Oct, 6 pm, British Council*. **Derived,
never stored**, so it is right again the moment the note is edited; relative
words are read against when their line was written. Offered while it is ahead,
and only through a tap does it become anything - a calendar entry the
reader's own calendar app writes, or a reminder that is an ordinary Task.
`DateHidden` is the one op about one: the reader saying *not this one*.
**Never called a Mention**: the Lexicon's `Mention` is a concept named in a
text, and that one says *what* where this one says *when*.

## Knowledge

**Concept**
A unit of knowledge, **exam-agnostic**. "Time, Speed & Distance." "Bayes'
Theorem." Concepts are global and shared across all exams and all users — there
is exactly one "Time, Speed & Distance" in the system. Concepts are the nodes of
the knowledge DAG.

**Easy days** *(ADR-0214)*
The step after FSRS that moves **when** a review is asked, never what the
model knows: a **spread** of a day or two either way, by the card's own id,
so cards learned together do not come back together; and a review that would
fall on a **day off** asked the day before. An interval under two days is
never moved. Not the **light day**, which only shortens study.

**Edge**
A *typed* relation between two Concepts. Types: `requires` (prerequisite),
`part-of`, `example-of`, `contradicts`. An untyped "these are related" link is
not an Edge — that's what made Obsidian's graph useless. Every Edge has a type.

**Syllabus Node**
An **exam-specific overlay onto a Concept**. Says: is this in scope for GMAT?
what weight? what question formats? what PYQ frequency? One Concept can have a
Syllabus Node for GMAT, GRE, and CAT simultaneously, each with different weights.
**A Syllabus Node is not a Concept.** This distinction is the reason we can
support several exams without triplicating content.

**Knowledge Graph**
The Concepts + Edges, as a whole. Global structure, per-user state.

**Workings**
One Concept's page: what it stands on, what it is made of, what illustrates it,
and what else runs on the same principles - every one of them drawn at *this*
reader's Temperature. A Workings page is a **query**, not content: there is no
authored article anywhere, the graph is the article. Named for Macaulay's *The
Way Things Work*, and it is the surface a user can arrive at with no goal. See
ADR-0013.

**Gap**
A principle a Workings page stands on that this reader does not hold - `Unlit`,
`Seen` or `Cooling`, since none of the three is safe to build an explanation on.
A Gap is **named, never a gate**: the page renders in full and says which part
will not land yet. Deliberately the same test as `missing_prerequisites`, so the
explainer and the review diagnosis can never tell a user two different stories
about the same hole.

**Explanation**
A paragraph a curator wrote saying what one Concept **is**. Authored content: it
lives on the Concept in the content bundle, ships with the app, and is the same
for everybody on a release. **The opposite of a Workings page**, which is a
query with no authored words in it - and the two are complementary, not
alternatives: Workings says what an idea stands on and what runs on it, an
Explanation says what it is. Most Concepts have none, and that is not a defect.
Plain prose, no markup. See ADR-0034.

**Own concept**
A Concept the **reader** named, for something they study that no syllabus
holds - a coaching class's chapter, a book's idea. Declared by a
`ConceptDeclared` op and only ever under the id prefix `yours/`; a declaration
of any other id is ignored, so a reader cannot rename a curated Concept through
their log. Once declared it is a Concept like any other: it carries Cards, a
Temperature, a place on the Atlas. **Not a Note**, and not a free-text topic.
See ADR-0090.

## Learning state

**Card**
A single review item — a prompt and an expected recall — anchored to a Concept
and usually to a Block. Scheduled by FSRS. A Card is not a Note and not a Concept.

**Review**
One attempt at a Card, with a grade. Recorded as an op. Never deleted.

**Mastery**
**Derived**, per-user, per-Concept. Computed from the op log — never stored as
truth, always recomputable. Roughly: exposure + encoding + recall success +
decay since last successful recall.

**Decay**
The FSRS-modelled prediction that a user has forgotten a Concept. Drives the
review queue and dims nodes in the graph view.

**Recall** and **recalled**
Two answers to "how likely is this to be remembered", and **mixing them up
makes a flattering number**. `Knowledge::recall` answers 1.0 for a Concept with
no answered Card, which is right for *is it slipping* (nothing is).
`Knowledge::recalled` answers nothing for it, which is right for *how much could
be remembered* - a Concept only Seen (a saved page, a Workings read) has nothing
the forgetting curve can speak for. The moon and the exam outlook read
`recalled` (I-61, ADR-0092).

**Within recall** (the moon)
How much of what the followed paths cover could be recalled right now: the mean
of `recalled` across the scope, weighted by exam weight, 0 to 1. Drawn as the
lit share of the moon on Today and keyed `NN% RECALL`. Waxes with an answer,
wanes between answers; nothing in it is consecutive. **Not the real moon** and
never drawn as one. See ADR-0092.

**Example** (on a concept)
The same idea met in ordinary life - a queue, a bill split, a pressure cooker -
written by a curator beside the explanation (ADR-0097). Never a second
definition.

**Hook**
One line to remember a concept by: a mnemonic, an image or a rule of thumb
(ADR-0097).

**Diagram** (on a concept)
A `flow`, `cycle`, `tree` or `compare` table in the bundle, checked at load and
laid out by the core; drawn in ink, never in temperature colours (ADR-0097).
Not the Atlas, which is a map of concepts rather than a picture of one.

**Scene**
Today's landscape (ADR-0094): a mountain per followed path, a **tree per
concept at its temperature** (seed, sapling, young conifer, grown conifer, bare
and shedding), mist for the slipping share of what was learned, a **lantern**
per piece of today's work (only lit ones exist), and the season's marks. The
core composes it (`brain_scene`); the surface only holds the drawings. **Not**
a reward: nothing in it is earned, unlocked, kept or lost for absence.

Since ADR-0095 it is **painted in colour, as an anime background is**, and has
two kinds of thing in it. The **stage** (sky, far ranges, lake, hills, grass)
claims nothing about the reader and is coloured by the **Light**. The
**facts** (mountains, trees, mist, lanterns, clouds, the moon) are each proven
by the log, and the only colour a fact carries is a temperature.

**Light**
The hour the scene is painted in: the sun's height from the reader's own clock
and the date, at 30°N for everybody (`scene::light_at`), named as a **phase** -
`night`, `dawn`, `golden`, `day`, `dusk`. **Never the reader's location**,
which Saekhi does not know. Not "weather" and not "mood".

**Dusk** (the theme)
The third palette, between Light and Dark (ADR-0098): a graphite ground lifted
off black, ink that is never pure white, stars at half glow. A way of looking,
kept in `settings.json`, never an op. **Not the `dusk` Light**, which is the
hour the landscape is painted in and follows the reader's clock whatever the
theme.

**Cloud**
One per five cards due in the scene (ADR-0095), the review button's own count;
none is a clear sky. Not mist: mist is memory slipping, clouds are work
waiting.

**Season**
The solar term an instant falls in - one of the twenty-four steps of the sun's
longitude kept by the Japanese, Korean and Chinese calendars (*Autumn
Equinox*, *White Dew*). From a table checked against Japan's National
Astronomical Observatory, never a formula; absent outside it. It turns over at
an instant, not on a date. See ADR-0092.

**Roadmap**
A user's personal ordered traversal of the Concept DAG, filtered by their chosen
exam(s) and ordered by what unlocks the most. Derived, not stored. **Not** the
same as a Syllabus — the Syllabus is the exam's fixed content; the Roadmap is
this user's path through it.

**Promise**
A [Routine] the reader set - the days they mean to work, the hour, and how many
minutes - treated as a **claim to be measured against**, not as a preference.

**Kept**
The Promise joined to the op log: how many of the occasions it asked for, inside
a fixed four-week window, the reader actually turned up for - split by weekday,
because the split is what makes it actionable. **Deliberately not a streak**:
nothing is consecutive, nothing resets, today is never counted as missed, and
"nothing promised" answers null rather than zero. See ADR-0035.

**Never**
The weekdays inside a Kept that came round at least three times and were never
once managed. What a surface offers to *remove from the Promise* - a promise
made smaller is a promise made true, and it is the opposite of a nag.

## The companion

**Companion**
The tier that decides *what is worth saying and when*, over a core that decides
what is true. It computes nothing about the user's knowledge itself — it reads
the projections and judges the moment. See ADR-0015.

**Notice**
One observation the Companion can make, **carrying the evidence that produced
it**: `KnownButSlow { concept, pace_ms, typical_ms }`, never a bare sentence.
Every Notice must be provable from a projection. If you cannot write the query,
it is an opinion, and the Companion does not have opinions.

A Notice is made **once, ever** — recorded as a `NoticeShown` op, exactly as a
`FeatureOffered` op spends a rung of the ladder.

**Tone**
How the Companion talks: `plain`, `warm`, `roast`. The user's choice, recorded,
never inferred. **Tone changes only the wording** — never which Notice fires and
never what is true. That separation is the whole reason a sharp voice is safe.

**Routine**
When the user said they mean to work: days, hour, minutes. It is the whole of
the Companion's right to speak first — with no Routine it waits to be opened.
Not a schedule the app enforces; a window in which it is welcome.

**Task**
Something the reader means to do, outside the syllabus or inside it: a title,
and optionally when it is **due** (a deadline), when it is **planned** (when
they mean to do it), an estimate in minutes, a concept, and a **source** — a
line of a note it came from. Three ops: `TaskSet` (the whole task,
superseding), `TaskDone`, `TaskDropped`. **Not a card and not a capture**: a
card is asked, a capture is read, a task is done. Done is never counted
anywhere (I-80). See ADR-0103.

**Repeat** *(ADR-0211)*
The rule on a task that comes round again: daily (with dose times or
without), weekly on named days, monthly on a day, or every N days; owed on its
own rhythm (rent: paid late, the next is still the 1st) or counted **from
done** (a recharge: 28 days after the day it was done); and perhaps an
**end**, after so many times or on a date. Written in `TaskSet.repeat`, read
from words by `repeat::read`. Not the **Timetable**'s *Every week*: a repeat
is a task to tick, a timetable entry is a block that is planned around.

**Series** *(ADR-0211)*
A repeating task's times, one after another. The task's `due` (or `planned`)
is the **current time** of its series, derived from the rule and its ticks,
never written. Ticking it moves it to the next time; an ended series is done;
`TaskDropped` ends it. **Occurrence** is which time a tick was for, so the
same time ticked on two devices is one tick.

**To do** *(ADR-0197)*
The reader's name for their tasks, everywhere: the sheet's title, a task's
block source, every sentence (*Added to To do.*, *Nothing in To do.*, *Take
it off To do?*). It replaced *Your list*, *Things to do* and *Something to
do*. Not `ToDo` in code, which is *Waiting on you*.

**Timetable** *(ADR-0197)*
The sheet of what repeats every week - classes, the gym plan, shifts,
coaching - with attendance, and the next three months. It was *Classes and
gym* and was titled *Your week*; its weekly section is *Every week*. A
class's or a gym session's block source reads *Timetable*.

**Look back** *(ADR-0197)*
The week looked back on (`showWeek`): the door that was *Week in review* and
the sheets that were titled *Your week*. The evening one stays *Look back at
today*; the month stays *Your letter*. **Week** alone is left to Today's
*Day | Week*.

**Deadline** *(feat-deadlines, ADR-0193)*
A task's `due` - when it must be done by - and nothing else: there is no
deadline op. A `due` at 23:59 local means *by the end of the day* and has no
time of its own (`life::due_minute`). **Not the reminder**: that is the
task's `planned`, the reader's own ring. A deadline with no `planned` gets
two rings the core derives - the evening before, in free time, and the
morning of - and none of them is recorded. Today's **Due soon** is the week
ahead of deadlines, with the exam among them.

**Person to get back to** *(feat-reply-owed, ADR-0194)*
A task whose **source** is `TaskSource::Reply`: who, which app, when they
wrote, and how it came - `busy` (a message while busy replies watched),
`told` (Saekhi already told them the reader would reply), `shared` (a message
the reader shared in) or `said` (*"reply to Aman tonight"* in + Ask). **Never
the message's words**, and only ever on the reader's tap. **Not homework**:
it is never placed in the day, never in Due soon and never given the deadline
rings; it rings once - when the class, the gym or the busy calendar hour it
was added in ends, else an hour after, never in sleep hours - unless the
reader picked a time. Today's **Get back to** group lists them, longest
waiting first. Not a **reply** in the busy-replies sense: that is the
reader's own sentence Saekhi sends (ADR-0182).

**Owed** (a task's source) *(ADR-0202)*
Something someone else owes the reader - *"Arjun owes me the deck by
Thursday"* - kept as a task with `TaskSource::Owed { person }`, titled as
the question its day asks: *Did Arjun send the deck?* Ticking it means it
came. The mirror of a **person to get back to**: never placed in the day,
never given the evening-before ring, rung once on its day. Unlike a reply it
**is** in Due soon, until a *Waiting on* group is drawn. On the wire it rides
the task's `reply` with `via: "owed"`, so `reply` there means *who the task
is about*, told apart by `via`. Ask's topic for *"What am I waiting on?"* is
`owed`; *"Who is waiting on me?"* is `replies`, the other way round.

**Skill** *(ADR-0153)*
Something the reader practises towards hours - guitar, code, drawing - with a
goal (10,000 hours unless they chose another) and a plan (days a week,
minutes a session). Written whole by `SkillSet`; a session is `Practised`.
**Not a concept and not a course**: a concept is learned and reviewed, a
course has classes kept or missed, a skill has hours put in. Dropping a skill
takes it off the list and leaves its hours in the log.

**Heat** *(of a skill, ADR-0153)*
How alive a skill is: every session's minutes, halved for each week since,
read as cold, cool, warm, hot or glowing. **In place of a streak**: nothing
resets, a quiet week cools a skill and one session warms it back, and a skill
practised today is never less than warm. Not a learning temperature - those
belong to concepts.

**Level** *(of a skill, ADR-0153)*
A word for the hours in one skill: Beginner, Apprentice (20 h), Practitioner
(100 h), Skilled (500 h), Expert (2,000 h), Master (5,000 h), Goated
(10,000 h). Read from the hours by the core; never compared with anybody
else's.

**Intention** *(ADR-0116)*
Words that say the reader means to do something: what they type on the task
list, what they say to *Say it instead*, or a note's line that opens with
*remind me*, *remember to*, *need to* and the like - or an open box that says a
date. The core reads one into a task's title, when it is **due** and when it is
**planned** (when the phone rings). **Found, never stored**, like a found date;
it becomes a Task only at a tap. Not an *ask*: asking is the reader's AI
(ADR-0070).

**Day** (the day plan)
The rest of today as the core plans it on request — `day::plan`, a Query, never
stored. Built from the routine, open tasks, the queue, what is slipping, the
next concept and the exam, and **as arguments only** last night's sleep and
today's screen time. It answers **blocks** and **nudges**. Not the companion's
`plan` (that is "what to do with the next twenty minutes"); the day is *when*,
for the whole day. See ADR-0103.

**Block**
One stretch of the day: `rest`, `task`, `review`, `learn` or `break`, with a
start, a length, a title and a reason in the reader's tone. A block the reader
chose the time of is **chosen**, and everything else flows around it.

**Nudge**
An instant the reader asked to hear from the app today: the start of their
routine's study on a routine day, or a time they chose for a task. Never in
**quiet hours** (23:00–07:00 local, from 22:30 after a short night), and
nobody is nudged who never said when (I-78). The phone sets one alarm per
nudge and chooses nothing.

**Words to listen for** (keywords)
Words or short phrases the reader wants found in what they record and keep —
`KeywordsSet`, the whole list, at most 24. Matched as **whole words**, ignoring
case and Latin accents: *exam* never finds *example*. A **hit** is one line
holding at least one of them; a transcript with no line breaks is split into
sentences so a hit is something a person can read. A hit becomes a task — *Come
back to: "…"* — planned at a time the reader picks. See ADR-0104.

**Archetype**
The shape of how somebody studies: `Magpie`, `Crammer`, `Steady`, `Deliberate`.
**Derived, never stored** — there is no op for it, because it is not a fact
about the user but a reading of their behaviour that must change when the
behaviour does. It shapes what gets *offered* and which Tone the setup screen
leads with. It never decides what is true and never gates a Notice. See
ADR-0017.

**Fit**
Fitting the forgetting curve's shape (`w[20]`) to one person's own review
history. **The one thing in the system that genuinely gets better with use** —
not a threshold calibrated to somebody, but the memory model itself refitted to
the person it is modelling. Deterministic, on-device, no model call. Iterative:
each rebuild changes the stabilities the next fit sees. See ADR-0017.

**Budget**
How much work a Fit may do, **counted in steps and never in milliseconds**. A
time-boxed optimiser would give a fast phone and a slow one different answers
from the same log, which is I-4 and I-9 broken in a way that only shows up as
two devices disagreeing about what is due. The core is told how much work to do;
the caller decides when it is affordable.

**Rapport**
How well the app knows someone: `New`, `Familiar`, `Known`, counted in **days
they actually showed up** — never days since install. It gates Notices, and the
gate is an *honesty* gate rather than pacing: a Notice above `New` is one whose
evidence cannot exist for a stranger. Nobody has a best hour after four reviews.
See ADR-0016.

**Plan**
The Companion's answer to "what should I do with the next N minutes": at most
four Suggestions, best first, nothing that does not fit, at most one of each
kind. A list of everything that fits is not a Plan.

**Waiting on you**
What is on the reader today, as one list both devices compute from the same ops
(ADR-0068): what is fading, what they asked to come back to, what is due, and
saves left a week or more. **Not a Plan.** A Plan fits the minutes somebody has
and leaves out what does not fit; this fits nothing and leaves nothing out, and
what happens to each row is the reader's to say. In code it is `ToDo`, because
the type name had to be short. **Not the reader's *To do***, which since
ADR-0197 is the name of the list of tasks; until then the product never said
"to-do", and `ToDo` keeps its old meaning in code.

## The assistant (Ward, in code)

**Ward**
The code name of the assistant (ADR-0138), and only the code name: a reader
never sees it. A reader meets the assistant as **Saekhi**, the app's own name
(ADR-0144), or as a name of their own - those are the only two choices, and no
other name is ever offered (the owner, 28 Oct 2026). Not a model and not a
second companion - the **voice** of the day plan (ADR-0103) and the Companion,
which still decide everything. Never speaks first until a `ButlerSet` op says
when. "Butler" survives in code (`ButlerSet`, `butler::Morning`) because ops
are forever; in words a reader reads, it is "your assistant".

**Brief** (the morning brief)
Ward's morning message: the day's sentence and up to four lines, each with its
reason, built from the day plan. A brief with nothing in it is not sent. Not
the same thing as `Brief` in `crates/core/src/brief.rs`, which is what the
core tells an AI model about a learner (ADR-0030) - the word is overloaded, and
in code the morning one is `butler::Morning`.

**Look-back**
Ward's evening message and the sheet it opens: what was done today **by
name**, what moves to tomorrow, and the mood asked once. Never a tally.

**Mood**
The reader's one tap in the evening: `low`, `okay` or `good` (`MoodNoted`).
Their own answer, never inferred. Read for one thing only: after a low evening
the next day keeps 80% of itself, and says so.

**Nudge kind**
What a nudge is for: `morning`, `evening`, `study`, `fading` or `task`.
**Helpful** nudges are `study` and `fading`, and they are the ones the limit
caps; a `task` nudge is a time the reader chose and is never cut.

**Heard** (`NudgeHeard`)
A nudge that has fired, and whether the reader opened the app from it. The one
op Ward writes without a tap, because it is about the app's own output, not
about the person; it is what the limit counts.

**Room**
The fourth kind of place (ADR-0139), beside a destination, a mode and a sheet:
a full screen inside a destination, entered from a row, left by the back
arrow, system back or an edge swipe. Settings and its groups are rooms.

**Door** *(ADR-0154, ADR-0155, ADR-0197)*
One place in the app with a name, the other words it is found by and what it
opens (`sheets/doors.dart`). Typed in + Ask, a door is offered under *Go to*.
Since ADR-0197 there are **thirteen**, one flat list - To do, Timetable,
Money, Food and water, Look back, Review, Atlas, Roadmaps, Add a skill, Keep
something, Make a card, Study together, Settings - and each of the reader's
skills by name. Each keeps its old names among its words, so *your list*
still finds To do. After the doors, *Go to* offers **Settings' own rows**,
each with the room it is in (*Your rules, in Your rhythm*), at most three in
all. A door to a destination closes any sheet; one to a sheet or room opens
it. (ADR-0154's Everything sheet and *All* button are gone, and a door has
had no glyph or hue since ADR-0197.)

**Hue tile** *(ADR-0154 to ADR-0156)*
A small sunk square with one ink mark - how a place is drawn beside a
Settings group and on the rows on Today and Grow that open it. Its hue (the
family) is not painted since ADR-0156. Never without its word beside it
(I-35). Ask's *Go to* has shown names alone since ADR-0197.

**Day one** *(ADR-0156)*
The first launch: four questions, one to a page - what the reader is
studying, what they would like to learn, when they go to the gym, whether
they sleep at a fixed time. Each answer is an op written on the tap
(`CourseSet`, `ExamChosen`, `ConceptDeclared`, `SkillSet`,
`ExercisePlanSet`, `SleepSet`). **Started** is the core's answer to whether
the reader has said what they are working towards; until then day one
stays up, and the bar appears with it. Since ADR-0185 the first question is
*what fills your days* (`DaysSaid`), and answering it is enough to start.

**Days** / **`DaysSaid`** *(ADR-0185)*
What fills a reader's days, in their own answer to day one: `studying`,
`working`, `both` or `other`. Never inferred. It starts the app on its own
and picks words - a reader who does not study is asked to *get better at*
something, not to *learn*. Not the study routine's "days you mean to work"
(`RoutineSet`), which are weekdays.

**Sleeping hours** *(ADR-0156)*
When the reader goes to bed and wakes, as the core uses it for quiet hours:
their `SleepSet` answer when fixed, else worked out from the latest
fortnight of nights the phone reports, else 23:00 to 07:00. Bed after
midnight is kept past 1440. Nights stay an argument, never an op.

**Grow** *(ADR-0156)*
The second destination: what the reader is working towards - roadmaps, the
route through them, skills, and the door to the Atlas. Path, renamed.

**Offer** / **go-ahead** *(ADR-0157)*
Something Saekhi prepared and is waiting on one tap for, in *Ready for your
go-ahead* on Today: a note's line, a class to mark, a task in the way, a
skill behind its week, the hours the nights suggest. Worked out again from
the log on every reread - an offer is a reading, never state. *Go ahead*
writes the one op it stands for; *Not now* writes `OfferDeclined` with its
stable **key**, and it never comes back. Not a **nudge** (which rings) and
not a **re-plan** (which moves the day).

**Helper** *(ADR-0157)*
The role that signs an offer or a job: the **Planner** (the day), the
**Keeper** (what was written and recorded), the **Coach** (habits and
hours), the **Writer** (a job's draft). A role, never a name - the
assistant is Saekhi or the reader's own name for it.

**Job** *(ADR-0157)*
What the reader asks Saekhi to get done, typed in Ask: a **draft** (an
email or a message), an **event**, or a **plan**, with the **steps** it
took listed after the fact. Done as far as the phone can and handed to the
reader's own apps; a job writes no op. Not an **intention** (a line for the
list).

**Replies** *(ADR-0157)*
Two or three answers the core offers for a message shared into Saekhi,
copied and handed to the share sheet on a tap; a request also offers its
line for the list, a meeting at a time the calendar. Never for what was
copied.

**Block source** *(ADR-0157, ADR-0197)*
Where a block of the day came from, in the core's words: *Timetable*, *Your
calendar*, *From a note*, *To do*... Drawn beside the block's time.

**Meter** *(ADR-0160)*
The stopwatch in the FFI boundary that times every call into the core: how
often, how long in all, the slowest run. Read with `brain_costs`; shown in
Settings as **Speed on this phone**. Not in the core, never in the log.

**Haptic** *(ADR-0197)*
One of six moments the phone is felt, each a method on `Feel`
(`design/feel.dart`) and nothing else: **done** (a tick, a keep, a commit),
**refused** (the core refusing a write), **toggle** (a switch), **step**
(Day/Week, a setup, a picker, a drag lifting or dropping), **graded** and
**finished** (the end of a review). Never on scroll, open or arrival, never
for what the reader did not do. **Vibration** in Look and voice silences all
six; it is a preference of this phone in `settings.json`, not an op.

**Memo** *(ADR-0160)*
What a query read out of a text - a note's dates, the concepts it names, a
kept page's dates - kept until that text changes, by a fingerprint of the
text. Never written, never authoritative; answers are the same without it.

**Refresh** *(ADR-0160)*
The app re-reading every answer after a write. What a tap waits for.

**Weekly goal** *(ADR-0167)*
How much a week the reader means - minutes of a skill, gym sessions, study
days, or times of something of their own - counted from the log each
Monday-to-Sunday week, with next week's size suggested from the last four.
Not **GoalSet**, which is an exam's date. Never a streak.

**Food and water** *(ADR-0171)*
Glasses of water (about 250 ml each) and whether each meal - breakfast,
lunch, dinner - was eaten or skipped, as the reader taps or says them. No
number of glasses is right unless the reader sets one; nothing is said
about a condition.

**Letter** *(ADR-0170)*
A month of the reader's own record written to them by Saekhi, in their
tone: what they practised, exercised, studied, finished and spent. Read
from the log, never stored. Compared only with their own month before,
and only when it grew; never a rank, badge or streak.

**Can wait** *(ADR-0169)*
A task the day has no room for today, moved out of the plan so the rest
fits, with why (*"Due Friday, and today is full"*). Only tasks owed because
their planned time passed; nothing due today or overdue is ever one.
*Bring back* puts it at a free time today.

**Spend** *(ADR-0168)*
An amount the reader logged as spent - typed in the money sheet or said in
Ask (*"spent 120 on lunch"*) - kept in the currency's smallest unit with
what it was on and a kind the core reads from the words. Named by its
`Spent` op's own id, which *Take back* (`SpendDropped`) uses. Never read
from a message, a notification or a statement.

**A deed** *(ADR-0165)*
Something said in Ask to be done to the day - a task done or dropped, a
class attended or missed, the session done or skipped, a skill practised -
read by the core (`deed.rs`) and **offered for one tap**. Nothing is
written until the tap. Not a **job** (ADR-0157), which is handed to another
app; not a **question about the day**, which is asked.

**Glass** *(ADR-0164; gone since M5)*
A pane as it was painted from 11 Nov 2026: a graded fill, a rim lit along
the top, and a shadow outside the pane only (`GlassPaint`). Deleted with
`Frost` in M5 of the simple-first plan (ADR-0205): one paper look, with no
glass.

**A question about the day** *(ADR-0163)*
Words typed in Ask that ask about the reader's own day - what is next,
whether a time is free, the next class, attendance, what is due - answered
by the core in a sentence (`about.rs`, **Told**). Not a **question** in
ADR-0129's sense, which is answered from what was *kept*; not a **job**,
which asks for something to be done. No model answers it.

**Read once** *(ADR-0162)*
An answer whose words came back exactly as they were last time is not
turned into objects again; the ones from last time are handed back
(`ReadOnce`). Keyed by the answer's whole text, so it cannot be stale. Not
a **memo**: that is in the core and keeps what was read out of a note; this
is in the app and keeps what an answer read as.

**Battery saver** *(ADR-0162)*
The phone's own power-saving switch, asked at launch and on return to the
front, never watched. The **moving light** held still while it was on;
since that went (M5) nothing reads it. Nothing is recorded.

**Background** *(ADR-0161; no longer a choice since ADR-0205)*
What stands behind the page. It was the reader's choice of four - **Calm**,
**Soft light**, **Moving light** and **Paper** - until 8 Dec 2026, when one
look (`dec-one-new-look`) left only **Paper**: every stored background opens
as Paper and the choice is gone from Settings. The enum went in M5 with the
screens that read it; a stored `look` is no longer read. A look, so it was a
pref and never an op.

**Moving light** *(ADR-0159, a choice from ADR-0161 to ADR-0205)*
Soft orbs of colour drifting slowly behind one painted frost. Since ADR-0205
nobody could choose it, and in M5 it was deleted (`design/light.dart`): a
mode stands on **PaperGround** instead. It stopped when a room or sheet
covered it and under Reduce Motion.

**Dusk** *(ADR-0098, gone since ADR-0205)*
The theme between light and dark. One look, light and dark, ended it: a
reader who chose Dusk opens in Dark, and the picker offers Automatic, Light
and Dark.

**Your things** *(ADR-0159)*
The first section of You, and the core's answer behind it
(`Session::things`): what was kept, counted by what a reader calls a thing
(notes, screenshots, links and pages, PDFs), the **dates found** in it that
are still ahead, and what came in most recently. Not a tab; the counts open
the **Desk**.

**The week ahead** *(ADR-0159)*
Seven days planned by the same planner as Today (`Session::week_ahead`):
each day's blocks as a strip, what is due, a line for the day and one
sentence for the week. Drawn by Today's *Week* switch.

**The day's arc** *(ADR-0159)*
The line across the top of Today from the reader's own waking time to their
bed time, with now on it and the day's blocks as points.

**Journal** (of a skill) *(ADR-0159)*
Each practice session's own words - what was worked on, what is next - and
the lessons counted, newest first. Derived from `Practised` ops; nothing new
is recorded for it.

**Now card** *(ADR-0158)*
The pane under Today's lead that answers *what should I do right now*: the
block of the day that is on (*Now · until 11 am*, a hairline filling as it
goes) or next (*Next · 2 pm · in 25 min*), with its one action. The day's
other blocks follow as *Later today*.

**The hour's light** *(ADR-0158; gone since ADR-0159)*
The wash that was at the top of Today: the sky's colour at this hour on the
reader's clock. Replaced by the **moving light**.

**Path picture** *(ADR-0158)*
The landscape - a mountain per path, a tree per concept at its temperature,
the moon lit by recall - as Grow's framed, still picture, with the census
under it. Today's opening until ADR-0158; **gone from the app since
ADR-0159**, where Path opens on a plain horizon pane.

**Scroll watch** / **stop the scroll** *(ADR-0157)*
A word once a stretch when the reader has been in an app they named for
longer than they chose. The choice is the consent, `ScrollWatchSet
{ minutes, apps }`; 0 minutes is off. Never in the **sleeping hours**.

## The party

**Box** *(the party)*
What a reader shares (`brain_shared`), sealed on their phone for exactly one
partner and dropped on the party host, which cannot open it (ADR-0096). Not a
"message" and not "sync": nothing but the shape travels, and never the log.

**Party code**
Eight characters, Crockford base 32 with a check character, that two readers
meet by - typed, or scanned as the QR the core draws. For one person, a
guardian, or a group. There is no other way to find anybody. ADR-0096.

**Guardian**
A partner who sees a reader's shape and shares nothing back - a parent, a
mentor. Made by a *guardian* code, which the one being looked after shows.

**Group** (`circle` in the host's database)
A code for many: everyone who enters it is linked with everyone already in it,
both ways. Each person still sets their own grain; there is no group grain.

**Party**
The people a reader has pinned. Uncapped, **alphabetical and nothing else**, and
absent from the screen entirely when it is empty — there is no empty state and no
invitation to recruit. It carries no total and no rank at any length, because
the moment two numbers sit next to each other one of them is losing. ADR-0033.

**Partner**
One person in the Party, held as an id and *the name this reader calls them*.
The name rides on the `PartnerPinned` op rather than being fetched, so a row
still draws with the server unreachable.

**Peer**
A *device* that trades ops or blobs directly with another device on the same
network (ADR-0012). **Not a Partner.** A Partner is a person you can see; a Peer
is a machine you sync with, and one of your own phones is a Peer while never
being a Partner. Getting these two words the wrong way round produces code that
authenticates a person and trusts a device, or the reverse.

In the app since ADR-0190, one list of the devices this one has pinned
(`Peer` in `core/link.dart`): its key, the name and **kind** it gave
(`phone`, `tablet`, `laptop`, `browser`), its **role**, the address its last
code pointed at, and two cursors. The only role today is `own` - one of the
reader's own devices, whose record and this one's are one record - and only an
own device may exchange ops. A friend's device, later, gets a role and key
labels of its own. The labels are public, so they only keep an honest friend's
app from sealing a record exchange; **what refuses one is the listener's role
check** (`LinkKeeper.mayExchange`). A stronger promise needs something only the
reader's own devices hold, and is the friends' ADR to make (ADR-0190 §10).

**Link**
The sealed exchange between two of one reader's own devices on a network
(ADR-0069, ADR-0190). One device shows its code and listens; the other types
the code and calls. A browser only calls. **Since link v2 any Saekhi may call
any Saekhi**: a phone or a tablet can listen and can call, and the pin is
mutual, so whichever showed the code, either may call the other later. Each
holds the other's pinned public key. **Not sync.** Sync is a server, a cursor
and sequence numbers the server mints; a Link has no server, and the caller
keeps a cursor into each log. Every page carries its schema number, and an
answer opens only for the call it answers (I-85). A device on a Link is a
Peer.

- **Code**: the eight characters a listener shows. **An address, not a
  secret**, and not the pairing: it changes when the network does, and the
  pairing - the pinned key - does not.
- **Pin**: keeping the other device's public key once a person has said the
  six digits match on both screens - and only the key those digits were
  worked out for. Pinning is the pairing. Not a *Pinned*
  note (ADR-0110) and not `PartnerPinned`: a pinned device is never an op.
- **Ticket**: what a caller keeps between its call and the answer - the
  call's nonce and both cursors, no secret - and hands back to the core to open
  the answer.
- **Catch up**: one exchange, page by page, until neither side has more. Two
  apps catch up only on a tap; a browser also reaches the phone on its own.

**Endpoint**
Where a model call goes: a dialect (`anthropic` or `openai`), an address and a
model name (ADR-0070). Data rather than code, which is why one list of providers
serves every surface and adding one is a row in a table.

**Your own key**
A provider key the reader brings, until this product has a model of its own
(ADR-0070). **The core never holds it**: a call comes back naming the header the
key goes in, and the surface puts it there. Never in the op log, which is
exported and merged onto other devices.

**Liveness**
Whether a Partner showed up, to **day resolution and no finer** — "showed up
today", "last here Tuesday", and nothing else expressible. It is a server answer
that a surface caches. **It is not an op, not a projection and not on disk.**
`docs/phone.md` proposed a `PartnerSeen` op for a fortnight; ADR-0033 §1 rejects
it, because an append-only record of somebody else's study habits would sit in
your archive export forever with no way for them to withdraw it.

**Grain**
How much of your graph the Party may see: `nothing`, `shape` (which concepts,
and how they connect, in one ink) or `warmth` (the same, plus how well each is
held). One switch for the whole Party; the per-person control is removing the
person. **The default is the absence of the op**, so a log that has never
carried a `SharingAllowed` shares nothing.

## What leaves for the reader's own AI

**Connector**
One part of what is here that an AI app the reader connected may read:
**Studied** (paths, concepts by name and standing, what is next and missing -
never the course text) or **Notes** (their notes as typed, saved pages by title
and address - never the pages). Each is its own `ConnectorAllowed` grant, and
neither opens the other. **Not a Partner and not a Peer**: a connector is read
by software the reader chose, on their behalf, about themselves. ADR-0089.

**Address**
What the reader pastes into their AI app: the host, the connector's name, and a
64-hex secret minted on the phone. Whoever holds it can read that connector
until it is turned off; it can never write. Not in the log.

**Copy**
The connector's answer, sealed on the phone so the host cannot read it, and
refreshed each time the app opens. Always says *as of* when. Turning the
connector off deletes it.

**Slot**
Where the host files a copy: derived from the address's secret, and impossible
to turn back into it or into the key. The host sees slots, never addresses.

**Trail**
The concepts a reader walked through inside one concept sheet, oldest first
(ADR-0088). Each concept is on it once; reaching one already there goes back to
it. **Not a stack of sheets** - there is one sheet, and the trail is drawn
across its top.

## The machinery

**Op**
One immutable, append-only entry in the log. The atomic unit of change *and* of
sync. Every user action becomes an Op. Ops are never mutated and never deleted;
a correction is a new Op. **Everything else in the system is derived from Ops.**

**Op Log**
The per-user, ordered, monotonically-sequenced sequence of Ops. The single source
of truth. Sync is "give me every Op after sequence N."

**Projection**
Any derived structure built by replaying the Op Log: the graph, mastery scores,
the queue, search indexes, the roadmap. Projections are disposable by definition
— if you cannot delete a projection and rebuild it from the log, it is a bug.

**Core**
The Rust library holding all logic. Compiled three ways: WASM (extension), FFI
(Flutter), native (server). If logic exists in only one surface, it is in the
wrong place.

**Surface**
A UI layer consuming the Core: the browser extension, the Flutter app, the web
view. Surfaces render and collect input. Surfaces do not decide anything.

**Catch** *(ADR-0212)*
What one notification holds for the reader's day, read by `catch::caught`: a
**date** (a fee due, an interview), a **change** (a class cancelled, moved,
postponed, a holiday) or an **ask** (*can you send*, *please submit*),
matched against the reader's courses and open tasks and **offered** - *Add
it?*, *Move it?*, *Clear it?* - never applied and never answered. Not
*catching*, which is the clipboard offer below, and not a `busy::Caught`,
which is a message read during a busy stretch (ADR-0182). Nothing on the
phone asks for one yet.

**Clash** *(ADR-0213)*
Something in the reader's calendar over a class, a lab or an exam in the week
ahead, found by `life::clashes` and said with the course's standing: *Tomorrow:
Interview at 10:30 am is over Physics. You have 1 miss to spare.* Only a real
overlap with the calendar's own events: not the class itself written in the
calendar, not a whole day marked, not a plan the reader is weighing. Said,
never applied: nothing moves the event or the class.

**Catching** *(ADR-0080)*
Noticing something the reader made **elsewhere on the phone** — a screenshot, or
whatever they last copied — and offering to keep it. Deliberately not called
*capturing*: catching is the offer, capturing is what happens if they accept.
Nothing is read or written between the two, which is the whole reason this sits
beside the refusal of ambient capture rather than against it. Per source, behind
its own grant (`CatchingAllowed`), defaulting to off. **Since ADR-0083 the only
source either phone catches is the clipboard**: a screenshot is *shared*, which
is capturing from the first tap, and the screenshot grant in old logs governs
nothing.

**Pane** *(ADR-0101)*
The companion column beside a list on a window two panes wide - a tablet, a
desktop window, an open fold. A sheet opened there is drawn in it, with no
scrim; a new one replaces it; it never navigates. **Not a destination** (Today,
Path, You) and **not a mode** (a review), which still cover the window.

**Drift** *(ADR-0099)*
Time spent, in one sitting, on a site the reader named as where they lose
evenings - and the one notice that says what is slipping once it has gone on
longer than they chose. Behind its own grant (`DriftingAllowed`), never
`WatchingAllowed`. Browser only. **Not a record**: the time lives in the
browser for the sitting and is gone; nothing about it is an op.

**Drift place**
A host the reader typed for Drift (`youtube.com`), normalised by the core; it
matches its own subdomains and nothing else. **Not a `Place`**, which is a
screen of this app (`PlaceVisited`, ADR-0057). Say *drift place* when the two
could be confused.

**Sitting** *(of a Drift)*
Continuous time on any of the reader's drift places while the browser is in
front and the machine is in use; three minutes away from all of them, idle or
lock ends it. At most one notice a sitting and three a day. **Not a study
session** (`SessionStarted`), and not the review *sitting* Today's agenda
measures - that one is cards answered before attention drops.

**Band**
One section of Today that the reader can keep or drop — *noticed*, *missing*,
*fading*, *asked*, *waiting*, *next*, *curiosity*. **Not every section**: the
hero, the lead and the foot are the screen's spine and are never offered, so a
reader cannot end up with an app that never says its one sentence or has no way
in (ADR-0081).

**Composition**
The reader's own ordered list of Bands, carried whole by one op
(`TodayComposed`), a later one superseding an earlier one entirely. Absence
means the default Today, which is what the design book describes.

**Exercise plan** *(ADR-0145)*
The reader's own statement of how often they want to move: a kind, sessions a
week, minutes, a window and whether sessions are hard. Where each session goes
is never stored; it is the core's answer, re-placed when one is missed.

**Course** *(ADR-0145)*
One subject the reader takes, with its credits, the attendance it needs and
the percent aimed for. Classes marked and marks recorded belong to it. Not a
Concept, not a Roadmap: a course is the college's unit, a concept is ours.

**Exam date** (of a course) *(ADR-0201)*
When a course's next exam begins, set by its own op (`CourseExamSet`), never
on the `CourseSet` that states the rest of the course - four writers rewrite
that whole, and each would clear a date it did not know. One at a time: after
the midsem, the end sem's date replaces it. Not the **exam** of the companion
(GMAT, GRE, CAT), which is chosen on Path and has concepts behind it.

**Revision** *(ADR-0201)*
A block of the day (`revise` on the wire) for a course whose exam is inside
its window: 14 days, 21 for 4 credits or more, a week more when the target is
far off. Practice questions in the last 7 days. Study, so Study mode and the
reader's limits on study apply; nothing to press, because a session done is
not recorded. Not **review**, which is cards due.

**Day off** (on one date) *(ADR-0203)*
One date the reader is off - a holiday, a day of leave, a college closed -
kept by `DayOffSet { date, off }`, where `date` is a day of the reader's own
calendar (days from 1 January 1970), never an instant. On it there are no
work hours, no classes kept as `class`, no study and no "were you in class?";
a `weekly` slot (the gym, coaching) still stands. Not the **weekly day off**,
the rule `DayOff` (ADR-0183), which is a weekday kept free of study every
week: *"Saturdays off"* is the rule, *"holiday on Saturday"* is one date.

**Later** *(ADR-0145)*
A task's planned time moving later. Counted from `TaskSet`, never written as
its own op. Three of them on one task bring the question "What's in the way?".

**Light day** *(ADR-0145)*
The weekday the reader keeps light: half the usual, nothing new.

**Slot** *(ADR-0146)*
One weekly time of a course: a weekday, a start and a length. A course's slots
are its timetable, kept on the `CourseSet` that states the whole course.

**Kind** (of a course) *(ADR-0146)*
`class` or `weekly`. A **class** keeps attendance, takes marks and asks *were
you there?* when it ends. A **weekly** thing - a shift, a standup, coaching,
practice - is only planned around (since ADR-0192, the hours of a job are
**work hours** instead). Since ADR-0146 a Course can be either, so
"course" in the code means anything on the reader's weekly timetable; on
screen a weekly thing is never called a course.

**Fixed block** *(ADR-0146)*
A block of the day the reader's life put there rather than the plan: a class
or weekly thing, today's exercise session, or a **Busy** time from the phone's
calendar. Placed as it is; suggestions flow around it; never counted as work
the day was sized for.

**Busy** *(ADR-0146, ADR-0192)*
A time the phone's calendar says is taken, read as a start and an end, with
the reader's `SignalAllowed { calendar }`. Never kept. Since ADR-0192 it may
carry the event's title (`day::BusyTime`), only with **meeting names** allowed
too. Times with no name merge into one Busy block, as they always did; a time
with a name is its own block, covered only by a class or the gym. Either way
the busy replies see one stretch for times that touch.

**Meeting names** *(ADR-0192)*
`SignalAllowed { meeting_titles }`: the reader's yes to the core reading each
calendar event's title beside its times. Off until turned on, it means nothing
without the calendar's yes (the wire's `signals()` says `calendar &&
meeting_titles`), and it stays on the device. A title is display-only: never
in the log, never parsed, never sent to a model, the connector's copy, the
widget, a busy window or a nudge (I-87). `Session::meetings` is the one
place a title survives; `day::clean_title` makes it one line of at most 80
characters with control, direction and zero-width characters dropped. The
switch is recorded since schema 37. The phone asks the calendar for titles
only while the core's `signals()` says `meeting_titles`, and only from
calendars the reader shows; Settings has no row for it yet (ADR-0192's plan,
step 6).

**Work hours** *(ADR-0192)*
When the reader works, the whole week: the slots of a `WorkHoursSet`, each a
weekday, a start and a length of up to sixteen hours. A slot may cross
midnight, so a night shift is one slot, and a day may hold two (a split
shift). The whole answer replaces the last; an empty list is *no fixed hours*,
and no `WorkHoursSet` at all means never asked. It syncs. Not a weekly
Course - a course cannot cross midnight and is placed as a block - and never
a block, nor a busy stretch messages are read in (ADR-0182). Not **work** in
`day.rs`, which means the minutes a day was sized for. Settings words it
*"Mon to Fri, 9 to 6"*: bare for a morning-to-evening shift, with am and pm
where it could be read two ways.

**Work stretch** (`WorkStretch`) *(ADR-0192)*
One stretch of work hours that falls in a planned day, on `Plan.work_hours`:
today's hours, or a night shift begun yesterday, with its real start and end
and the line Today draws, *"At work until 6:00"*. A stretch, never a block:
meetings inside it stay rows, it keeps out only what Saekhi picks the time
of, and it is never a busy stretch messages are read in. See
`docs/known-traps.md`.

**Part of the day** *(ADR-0146)*
Morning (until noon), midday (noon to five) or evening. What moved in the plan
is said against the plan as it stood when the part began - so at most three
times a day. Not a Moment, which is the Rust `Now` type.

**Quarterly draft** *(ADR-0146)*
What `quarterly::read` found in a calendar file, a chat export, a timetable or
a photo: the weekly things (each guessed a class or not) and the dates in the
next three months. A draft is never in the log; only *Keep* writes ops.

---

## Words we deliberately do not use

- **"Atom"** — too vague, means Block to some people and Concept to others. Banned.
- **"Node"** *unqualified* — say "Concept" or "Syllabus Node". A bare "node" is ambiguous.
- **"Document"** — say Note or Capture. They behave differently and the distinction matters.
- **"Event"** — say Op. Same idea, one name.
- **"Nudge" / "reminder"** for what the Companion says — both describe the
  delivery and hide the claim. A Notice is an observation with evidence; a nudge
  is something an app does at you. Say Notice.
- **"Tracking"** for the idle signal — we do not track. The Companion may be
  told the machine went from idle to active, if the user granted it, and that is
  the entire extent of it. See ADR-0015 section 6.
- **"Explainer" / "article"** for a Workings page — both imply authored prose
  sitting in a table somewhere. There is none, and there is not going to be
  (ADR-0013, first rejected alternative). Say Workings, or say "the page".
- **"Topic"** — say Concept or Syllabus Node depending on which you mean.
- **"Friend" / "following" / "connection"** — say Partner. The other three carry
  a social network's expectations (a count, a feed, a graph of people) and this
  product has none of them.
- **"Streak" / "activity" / "online"** for Liveness — all three imply something
  finer than a day, and the day *is* the privacy budget. Say "showed up today"
  or "last here Tuesday", which are the only two sentences the data can make.
- **"Leaderboard" / "score" / "progress vs."** — there is nowhere in the design
  to put a second number next to a first one, and adding one supersedes
  ADR-0033 rather than extending it.

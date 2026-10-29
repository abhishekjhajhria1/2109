# ADR-0111: Dates found in what you keep, offered to your calendar

- **Status:** Accepted - 17 Oct 2026
- **Date:** 2026-10-17
- **Deciders:** the owner (*"let's make it more like a second brain and let it
  have Google notes and oneplus plus mind app features too"*, 17 Oct 2026; part
  2 of the three they chose, in order), with Claude
- **Builds on:** [ADR-0110](0110-notes-kept-like-keep-on-today-pinned-archived-labelled-ticked.md)
  (the shelf this finds things on), [ADR-0083](0083-a-screenshot-arrives-by-share-like-a-message.md)
  and [ADR-0102](0102-a-link-shared-to-the-phone-is-kept.md) (how a screenshot
  and a message become a note), [ADR-0103](0103-tasks-and-a-day-the-core-plans.md)
  (a task, and the nudge at its planned time), [ADR-0108](0108-the-second-brain-may-act-on-the-phone-each-power-asked-for.md)
  (*Block this time*: a calendar insert the reader saves themselves)

## Context

OnePlus's Plus Mind keeps what is on screen in one gesture, files it in a
*Mind Space*, and reads it: the date of an event in a screenshot becomes an
*Add to calendar*, its venue a map. That is the half of the owner's ask that
Google Keep does not have, and it is the half that makes a kept thing *do*
something.

What this app had on 17 Oct 2026:

- A screenshot shared to it, words copied in it, and a message shared to it
  all become **a note** (ADR-0083, ADR-0080, ADR-0102). A link becomes a
  capture, which keeps its title and address: **the words of the page are not
  in the log**.
- A note's line can become a task at a time the reader picks (ADR-0104), and a
  task planned at a time is nudged then (ADR-0103).
- **Nothing read a date out of anything.** A poster saying *GMAT info session,
  Fri 23 Oct, 6 pm, British Council* was kept as words and stayed words.

Three things constrain how:

- **The core owns all logic** (AGENTS.md rule 3). A date found on the phone and
  not in the browser is two surfaces disagreeing about the same note.
- **Nothing is recorded without a tap** (rule 4). Reading a note the reader
  already kept is reading their own words in their own log, on their device -
  but turning it into anything is a tap.
- **No new power.** Reading the calendar is ADR-0108's `CalendarAllowed` and is
  not needed to *add* to it: Android's insert intent hands a filled-in event to
  the reader's own calendar app, which needs no permission and reads nothing.

## Options considered

**Who reads the date.**

| Option | Pro | Con |
|---|---|---|
| The reader's own AI (ADR-0089's key) | Reads anything, any language | Needs a key and a network; sends a note away to find a date in it; two answers for the same note on two days |
| Android's on-device entity extraction (ML Kit, `TextClassifier`) | Good, multilingual, free | Logic in Kotlin: the browser and iOS find different dates in the same note, or none (rule 3, I-9) |
| **Rules in the core** | One answer on every surface, offline, private, testable to the minute | English only, and only the forms it was written for |

**What is stored.** A found date is derived from the note, so storing it would
be derived state pretending to be authoritative (rule 2) - and it would be
wrong the moment the note was edited. What a reader *says* about one is not
derivable: *this is not a date*. So **one op, carrying its state**, as
`NotePinned` does.

**Where it is shown.**

| Option | Pro | Con |
|---|---|---|
| A *Mind Space* destination | Plus Mind's own shape | A fifth peer (ADR-0110 refused it for notes, for the same reader) |
| A band on Today | Seen | Today already carries what the reader *decided* to do; a date in a note is not that until they say so |
| **The notes sheet, a note, and the moment of keeping** | Where kept things already live; the moment of keeping is the moment Plus Mind uses | Not seen unless the notes are opened - but a date made a reminder *is* a task, and Today carries tasks |

## Decision

1. **The core reads dates, times and places out of a note** (`dates.rs`), a
   pure function of the text, when each line was written, and the reader's
   offset. What it reads:
   - a day and month in either order, with or without a year or a weekday
     (*24 Oct*, *Oct 24th, 2026*, *Fri, 24 October*), and a span of days
     (*24-26 Oct*);
   - a numeric date with a four-digit year, **day first** unless only the
     other order is a date (*24/10/2026*; *10/24/2026* is October), and ISO
     (*2026-10-24*). A numeric date without a year is never read: *3/4* is a
     fraction;
   - *today*, *tonight*, *tomorrow*, *the day after tomorrow*, and a weekday
     after *on*, *this*, *next*, *by*, *till* or *until*, or beside a time;
   - a time with *am* or *pm* (*6 pm*, *6.30pm*), a twenty-four hour time with
     a colon (*18:30*), *noon* and *midnight*, and a span of either (*6-8 pm*);
   - a place from a labelled line (*Venue:*, *Location:*, *Place:*, *Where:*,
     *Address:*) or *at* before a capitalised name on the dated line.

   **A time alone is not a date**, and a time or place on the line next to a
   date belongs to it: a poster's *Date:* / *Time:* / *Venue:* lines are one
   found date. A date said with *by*, *before*, *due*, *last date* or *closes* is
   a **deadline**.
2. **Relative words read against when the line was written**, not against
   today. The `Notes` projection keeps when each block's words last changed;
   ticking a box is not writing it, so it does not move. A date with no year is
   the first such day from three months before its line was written: *results
   came 2 Oct*, written on the 19th, is this October's, and *exam 15 May*,
   written in October, is next May's.
3. **A found date is derived and never stored.** It is shown only while it is
   ahead, and never from an archived note.
4. **`DateHidden { note, block, said, hidden }`** - schema 15 to 16, a
   widening. *Hide* is the reader saying this is not a date, or not one they
   want offered; it is done at once and undone from the toast.
5. **Add to calendar** hands the event to the reader's calendar app
   (Android's `ACTION_INSERT`: title, start, end, all-day, place, and the line
   it came from). **No permission, nothing read, nothing written here**: the
   reader saves it there, or does not. iOS's twin, EventKitUI's editor, is not
   built.
6. **Remind me** is a task (ADR-0103): the date's title, due at its start
   (at the end of its day for a deadline), planned at a time the core offers -
   an hour before, that morning, the evening before, a week before a deadline -
   with the note and line as its source. The day plan nudges at that time.
7. **A place opens in Maps** through a `geo:` search: no location permission,
   and Nogging learns nothing about where anyone is.
8. **Shown in three places.** At the top of the notes sheet, *Coming up* - the
   next few, soonest first, across every note on the shelf. In a note, *Dates
   in this note*, under its words. And at the moment of keeping a screenshot,
   copied words or a shared message - which is that same section, because
   keeping one opens its note: the date is named with *Add to calendar* one
   tap away, and no second receipt is drawn over it. **Nothing on Today.**

## Consequences

- **Easy:** a poster, an email or a timetable kept as a screenshot offers its
  date in one tap, on the phone and - once the extension draws it - in the
  browser, from the same answer.
- **English, and the forms above.** *२४ अक्टूबर* and *next fortnight* are not
  read. A missed date costs nothing; a wrong one costs a *Hide*.
- **The offset is today's.** A date across a change of clocks lands an hour
  out; India has none, and the calendar app shows the time before it is saved.
- **Old logs read unchanged**; an older build refuses a log holding
  `DateHidden` (ADR-0014). Both `libbrain.so` are rebuilt.
- **Forecloses:** storing what was found. If found dates are ever needed in the
  log - to sync a reminder the reader never made - that is a new decision.
- **Not here:** dates in a link's page (its words are not kept), reading the
  calendar (`CalendarAllowed`), and keeping the screen in one gesture (part 3).

## Revisit when

- Readers hide more than one found date in five: the rules are reading things
  that are not dates.
- A reader keeps notes in Hindi, or another language, and asks.
- A link's words are kept in the log.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

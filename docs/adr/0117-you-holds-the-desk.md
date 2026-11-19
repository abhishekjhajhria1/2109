# ADR-0117: You holds the Desk, and the switches move to Settings behind a gear

- **Status:** Accepted - 20 Oct 2026; **§2's sky, ruler and caption and §3's sheet superseded by ADR-0139** (25 Oct 2026); **the bar's list superseded by [ADR-0150](0150-ask-in-the-bar-and-the-atlas-on-path.md)** (5 Nov 2026: Ask in the Atlas's place, the Atlas a room opened from Path)
- **Date:** 2026-10-20
- **Deciders:** the owner, with Claude. The owner's words:
  - 18 Oct 2026: *"add an tab for second brain it cant be set in today"*.
  - 19 Oct 2026, changing the first plan: *"move desk into you and the
    current you section will become a tab / button "setting" or "manage app"
    (on top right corner in you section with a gear logo there) current you
    will be new setting tab and the desk will be there in you"*.
  - 19 Oct 2026, answering three questions: keep a short sky on You,
    *"cool minimal more detailed"*; the gear opens *"'Settings', full
    sheet"*; the roadmaps go *"Into Settings"*.
  - 20 Oct 2026: *"Continue with development"*.
- **Supersedes:**
  - ADR-0110 §3's default placement of `Band::Notes` on Today, and its §4
    notes sheet (the grid now lives on You);
  - ADR-0111 §8's *"top of the notes sheet"* (*Coming up* is on You; nothing
    is added to Today);
  - ADR-0036's Consequences line that the library is *"still the same
    destination"* (the Atlas).
- **Amends:** ADR-0040, whose portrait becomes the short sky at the top of
  You.
- **Builds on:**
  - [ADR-0071](0071-nothing-is-hidden-the-ladder-only-volunteers.md): no bar on day one, then all four;
  - [ADR-0081](0081-today-composed-by-the-reader.md): what Today shows;
  - [ADR-0115](0115-a-kept-page-keeps-its-words.md): one search.
- **Plan:** `docs/plans/2026-10-19-the-plan.md`, Part 2 and steps M02 and
  M10-M13.

## Context

The second brain had no home. Notes, kept pages, found dates and tasks were
sheets reached through four doors that came and went with state:

- Today's *N to read* row and its Notes band;
- the Atlas's *Saved* word;
- *What you write* near the bottom of You, under eight other headings;
- the concept sheet.

Some of those doors appeared only in some states. The library's fallback,
which two docs said was on You, did not exist.

Meanwhile You was ninety percent switches: a portrait of the reader's sky,
then roughly fifteen groups of settings. A reader who wanted their notes had
to know which of four doors was open today. A reader who wanted the theme
had to scroll past their own sky to find it.

Three designs were scored out of 40 on 18 Oct:

| Design | Score |
|---|---|
| A fifth tab, *Desk* | 28 |
| You becomes the second brain, with the settings behind a row | 22 |
| Two halves of the bar | 15 |

The owner chose the second, with a gear in place of the row and the portrait
kept, in less room.

What did not turn out to matter:

- **Muscle memory for You.** The app has not shipped, so nobody has it.
- **The five-word fit test at 200% text.** It belonged to the fifth tab and
  went with it.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **You holds the Desk; Settings behind a gear** (chosen) | The bar stays at four; the second brain gets one stable address; switches a reader opens a few times a month go one tap deeper, where they belong | Settings is a top-corner control, which `mobile-ux` reserves; the portrait has less room |
| A fifth tab, *Desk* | The highest score; the portrait keeps its room | Five words at 200% on a 360 pt phone; a fifth peer for something that is the reader's own, as You is; the owner withdrew it |
| Settings as a row at the bottom of You | Thumb-reachable | Below every note, so the further a reader writes, the further away the theme is; the owner placed the gear |
| Settings as a fifth destination | One tap from anywhere | A tab for the least-used screen in the app |
| Keep the notes sheet and add a row | Least work | The fourth door to the same place (AGENTS.md: *don't introduce a second way*) |

## Decision

1. **The bar stays at four: Today · Path · Atlas · You.** `Dest` keeps its
   values. No badge on You, ever (ADR-0100 §5).

2. **You answers one question: *what have I kept, and where do I stand?*** It
   holds, top to bottom:
   - **the short sky:** the reader's own sky in a band about 11% of the
     screen's height (never under 112 pt, never scaled by type size), with
     *You* in the hero face on the picture. Tapping it opens the Atlas, as
     before;
   - **the census ruler and one caption line**, *3 of 48 held*, in counts,
     never a percentage (ADR-0039);
   - **the Desk**, in this order:
     - the one search (ADR-0115);
     - **Coming up:** the dates found in what was kept (ADR-0111), and the
       way to the task list;
     - **Notes:** the label filter, pinned first, the grid and the archive
       (ADR-0110);
     - **Saved:** what was kept to read, by its queue (to deal with, later,
       archived), each opening the kept page;
     - *Reached for, never written*, and the reader's own topics.

   The capture key stands in the foot's corner, the same key in the same
   corner as on Today.

3. **Settings is a full-height sheet** titled *Settings*, opened by a gear at
   the top right of You:
   - The gear is a 44 pt target with a stroke glyph, labelled *Settings* for
     a screen reader.
   - It is a sheet, not a destination: a destination is a peer, and Settings
     is not. System back closes it, as it closes every sheet.

   It holds everything that was on You, unchanged, in nine groups:

   | # | Group | What is in it |
   |---|---|---|
   | 1 | **Your path** | the roadmaps and the exam date |
   | 2 | **Your rhythm** | |
   | 3 | **Look and voice** | including what Today shows |
   | 4 | **Ways in** | the tiles, the assistant, what you make elsewhere, words to listen for, the browser |
   | 5 | **How it learns** | |
   | 6 | **Your own AI** | with the connectors |
   | 7 | **People** | *Share your map* and the study group |
   | 8 | **Your data** | the backup and *What arrived* |
   | 9 | **About** | |

   Every control keeps its caption. A group with nothing to draw in this
   build is absent.

4. **Doors.**
   - Today's *N to read* opens You at **Saved**, and *All notes* opens it at
     **Notes**.
   - The Atlas loses its *Saved* word.
   - The notes and library sheets are deleted; their bodies are the Desk's.
     There is one way to each thing.

5. **Today's Notes band leaves the default** that a reader who never composed
   Today sees. It stays composable in *What Today shows*: a reader who wants
   their pinned notes on Today turns the band on.
   - A Today the reader already composed keeps exactly what they chose
     (ADR-0081).
   - The core keeps every band in the list the composer offers, so the band
     is never hidden from it.

6. **No schema change.** A visit to the Desk records the existing
   `Place::Notes`. The band split is a code constant.

## Consequences

- **One address for the second brain**, two taps from anywhere, the same
  whether the inbox is full or empty.
- **You says something about the reader again**: their sky, what they hold,
  and what they kept. The switches are one tap away, behind a mark everybody
  knows.
- **Settings is a long sheet.** Nine groups is a lot; group headings are the
  only navigation it has in this build. A jump row of the nine groups is
  planned and not built here.
- **Doors that said "in You"** now point at Settings. A sentence the core
  composes that says *You* has to be found and changed with it.
- **The goldens of You change**, and Settings gains frames of its own.
- **Not done here, and planned:**
  - the core framing the short sky on the lit part of the reader's sky
    (M10);
  - today's ticks on the ruler and the exam date as a mark (M10);
  - glass on the gear, the header and the foot (ADR-0118, M03 and M09);
  - the header collapsing on scroll;
  - Settings opening at a named group from a door;
  - the side panel at 840 pt.

  Until those land, the sky is the existing portrait drawing in a shorter
  band, and Settings opens at its top.
- **It forecloses** a fifth tab for the second brain. Reopening it needs a
  new ADR.

## Revisit when

- Readers on a device cannot find Settings, or open it many times a day:
  the gear is in the wrong place, or something in it belongs on You.
- The Desk on You grows a fourth idea: one of the three has to give way, or
  the Desk has become a destination of its own.
- The short sky reads as grey dust on a new reader's phone, which is the
  framing step (M10) not done.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

# ADR-0158: Today on the hour's light, the picture moved to Grow, and a student's first day made true

- **Status:** Accepted - 9 Nov 2026. Built the same day, not yet on a
  device; walked through the real app with the real core (`test/walk_test.dart`,
  `test/walk_exam_test.dart`). Supersedes in part ADR-0054 and ADR-0094 (the
  landscape as Today's opening), ADR-0081's default composition, and
  ADR-0093's rule that a reader with no path may be asked anything.
- **Date:** 2026-11-09
- **Deciders:** the owner, with Claude. Their words, 9 Nov 2026: *"Let's
  make it better and genuinely useable"*; then, answering what to remove:
  *"Remove dead code and broken bits, Walk through it as a student, Also redo
  what today shows and how it appears that's no where minimal or cool and the
  animation looks broken and dead similarly to today we need to make other
  sections more awesome and easily use able and also the apps we are taking
  refrence from let's use them and let's use smart and better ways to do
  things that we do"*.
- **Builds on:** ADR-0095 (the hour's colours), ADR-0103 (the day's plan),
  ADR-0117 (notes on You), ADR-0156 (day one for everyone), ADR-0157 (the
  go-ahead list, block sources)

## Context

Today opened on an illustrated landscape - clouds, a moon, mountains, a lake,
falling leaves - then census jargon (*02 encoded · 38 unlit · 11% RECALL*),
a large review capsule and the go-ahead list; the reader's day was below the
fold. The landscape's drift was drawn at 25 frames a second, which on a
phone refreshing at 90 or 120 reads as stutter. Eight bands sat under all of
it by default.

The apps the owner points to open on the day, not on a picture: Structured
puts tasks, calendar events and routines on one vertical timeline; Things'
Today is almost all grey with colour only where it means something; Raven
pairs one sourced schedule with what is ready for a go-ahead.

Walking the real app as two students - one with college courses and a
skill, one preparing for the GMAT - found what no test had: the first was
told **"10 cards due"** of GMAT arithmetic they never chose; Grow told them
*"Toward your exam"*; day one said their courses could be changed "later,
in Grow", where they did not appear; an empty day said *"Nothing here yet.
Everything starts with one thing you read."*; and day one's roadmap sheet
stayed open over the page with no way out but a swipe, so the next tap chose
a second exam.

## Options considered

| Option | For | Against |
|---|---|---|
| Keep the landscape, fix only its frame rate | Least change | Still a picture first and the day second; still the least minimal thing in the app |
| Remove the landscape everywhere | Simplest | Throws away the one picture that shows a path at a glance, and the moon |
| **Today opens on the hour and the day; the landscape becomes Grow's picture, still** | Today answers *what now*; Grow answers *how far along*, which is what the picture shows; no motion to stutter | Grow grows longer |

## Decision

1. **Today's top is the hour's light.** A wash in the sky's own colour at
   this hour on the reader's clock (the landscape's `SkyLook` table, keyed by
   the sun's height the core answers), let down into the ground, under the
   date, the season and the path, and the core's one sentence. It claims only
   what hour it is.
2. **A Now card** answers *what should I do right now*: the block of the day
   that is on, or next - *Now · until 11 am* with a hairline that fills as
   the block goes, or *Next · 2 pm · in 25 min* - its kind, length, source
   and reason, and one action (begin the review, start a concept, open a
   task; a class or the gym has none). Cards due ride inside it as a quiet
   row when something else is on: one filled button on the screen, never two.
3. **The rest of the day is a timeline**, *Later today*: the time down the
   side, each block marked by its kind beside the word, then where it came
   from and why. The block in the Now card is not drawn twice.
4. **Today's default composition is what to do now**: noticed, missing, the
   day, what was asked. Fading and Next are Grow's (it draws *Slipping back*
   and the route); the reading queue is You's; Curiosity went with them. Each
   is one switch away in *What Today shows*; a composed Today is untouched.
   Which path leads today is said under the lead.
5. **The landscape is Grow's picture**, framed, **still**, with the moon and
   the census keyed under it; a tap opens the Atlas. Grow says *1 of 41
   held* and *Unlocks 38*, not *01 / 41 HELD* and *Opens 38*.
6. **Motion that means something**: the go-ahead list closes over what was
   answered (the dismissed whisper's 200 ms); the Now card cross-fades when
   one block hands over to the next; the screen re-reads the clock every
   half minute, so *Now* and the hairline stay true. Nothing ambient.
7. **A student's first day is true.**
   - With no path, nothing new is introduced (`Session::fresh`). ADR-0093
     let a reader with no path be asked anything, when no path meant not
     having decided; since ADR-0156 it can mean courses or a skill.
   - An empty day says *"Your day is clear."*
   - Grow shows *Your courses* (each opening Your week) and, with no exam,
     *Add an exam or a roadmap*, not *Toward your exam*.
   - Day one's roadmap sheet closes on a pick (`closeOnPick`).
8. **Quieter parts.** *Your week* is one row on Today and You. The week's
   cards are one calm pane each, not coloured borders that said warn or ask
   with colour alone. *Not now* sits at a go-ahead card's top.
9. **Broken and dead bits removed.** The four camera drives failing since
   early November were looking for words earlier redesigns changed; they
   photograph where their subjects live now, and the camera passes whole.
   Eight unused Dart symbols and a pane's dead `blur` setting are gone. The
   forty comments citing the seven deleted ADRs point at ADR-0100's
   sections.
   - **Left on purpose:** nineteen C exports have no caller in the app.
     Most expose features whose screens were deleted on 2 Sep and not rebuilt
     (highlights, lending, note blocks, graph edges, the party code). They
     are the core's API for those surfaces, not leftovers:
     `brain_block_removed_op`, `brain_block_upserted_op`,
     `brain_calibration`, `brain_duplicates_of_hash`,
     `brain_edge_asserted_op`, `brain_edge_retracted_op`,
     `brain_highlight_added_op`, `brain_highlights`, `brain_lend_open`,
     `brain_lend_proof`, `brain_mark_recall`, `brain_merge`,
     `brain_ops_since`, `brain_party_code_mint`, `brain_phase`,
     `brain_read_scan`, `brain_recall_prompt`, `brain_review`,
     `brain_worth_doing`.

## Consequences

- The camera has a whole-page frame of Today (`today-whole`), light and dark:
  until now it had only seen the first screen.
- `test/walk_test.dart` and `test/walk_exam_test.dart` run the real app on
  the real core where a host build exists (`cargo build -p brain-ffi`, then
  `LD_LIBRARY_PATH=../target/debug`), and say they were skipped elsewhere.
  One student per file: a second app launch in one process does not start
  from nothing.
- The extension's review, like the phone's, introduces nothing to a reader
  with no path.
- Open, for the owner: an exam student's queue refills with new cards as
  they answer (*10 cards due* stays 10 through a session); whether new cards
  should have a daily ceiling is a learner-model question.

## Verification

Rust 1,281 tests, clippy and fmt clean; both `libbrain.so` rebuilt and
stamped. Flutter: analyze clean, 488 tests pass (4 skipped: the walks without
a host core); both walks pass with the host core; the camera's 20 drives all
pass. Not yet on a device.

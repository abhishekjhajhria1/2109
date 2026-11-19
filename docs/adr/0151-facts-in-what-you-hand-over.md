# ADR-0151: Facts in what you hand over: dates, links, numbers and amounts, with codes left out

- **Status:** Accepted - 5 Nov 2026. Built the same day: `crates/core/src/facts.rs`
  (15 tests), `brain_facts` on the FFI boundary, *Found in this* in the
  screenshot and PDF reviews (`app/lib/sheets/facts.dart`, 5 tests), and the
  dialler and email intents. The first part of plan step M33; not yet on a
  device.
- **Date:** 2026-11-05
- **Deciders:** the owner (*"let's just have ocr and thing to extract
  information from docs and screenshots that user provides us"*, 5 Nov
  2026), with Claude
- **Builds on:** ADR-0111 (dates found in what you keep), ADR-0116 (words read
  as something to do), ADR-0083 and ADR-0142 (screenshots arrive by share),
  ADR-0127 (PDFs read on the phone); plan step M33, which named this ADR-0136
  before that number was used for other work

## Context

A screenshot of a class group or a fee notice holds what a student has to
act on: a last date, a form to fill, a number to call, a fee, a roll number.
The phone already reads the words (ML Kit, ADR-0083), and the review showed
what they meant for study (the concept, what it stands on). Nothing in the
review let the reader do anything with a deadline or a link.

## Options considered

| Option | For | Against |
|---|---|---|
| Gemini Nano or a cloud model reads the page | Handles any wording | Only a few phones have Nano (ADR-0149's research); a cloud model sends the reader's page away; neither gives the same answer twice |
| **Rules in the core, as dates and intentions are read** | Every phone, offline, the same answer on every surface, checkable against the line it came from | Misses wordings the rules do not know |
| Keep the page, then find dates in the note (already built) | No new code | Only dates, and only after Keep |

## Decision

1. **The core reads facts from the words** (`facts::read`): dates and
   deadlines (the notes' own reader, ADR-0111); links, made whole and named by
   what they open (a form, a meeting, a document, a video), with the host
   they really reach shown even when an address hides it behind `user@`;
   Indian mobile numbers in their usual forms and international numbers
   written with `+`; email addresses; amounts in rupees (`₹`, `Rs.`, `INR`,
   `500/-`), dollars, euros and pounds; application, roll, registration and
   enrolment numbers, PNRs, booking, order, tracking and transaction ids;
   addresses with a six-digit PIN; and a title from the first heading-like
   line. At most eight of a kind.
2. **One-time passwords, verification codes and card numbers are left out.**
   A line that speaks of an OTP, a PIN or a password gives no facts; a run of
   13 to 19 digits that passes the card check is blanked before anything else
   reads the line. Only their count is said. A twelve-digit number grouped
   four, four, four is never read as a phone.
3. **The reviews show them as *Found in this*** - the screenshot review
   (shared, from the tile or the assistant press) and the PDF review - above
   everything else, because they are what the reader came to do. A date opens
   two choices: *Remind me* (a task, the core's reminder time) or *Add to
   calendar* (the calendar app saves it). A link opens in the browser, a
   number in the dialler, an email in the email app, an address in the map;
   every row has *Copy*, and amounts and reference numbers are copied.
4. **Nothing is written without a tap**, and nothing found is stored: facts
   are read from words the review already holds, as dates are. The dialler
   and the email app open ready, and send nothing themselves. No new
   permission and no schema change.

## Consequences

- Rule 4 holds: the page is read only because the reader handed it over, and
  only *Remind me* and *Keep* write.
- The rules know English wordings. A notice in Hindi gives its numbers,
  amounts and links but not its dates. Hindi dates wait for the rules to learn
  them, or for Gemini Nano (M34) on the phones that have it.
- Not built yet from M33: facts on a screenshot already kept (the Desk), notes
  and labels on a screenshot, the link a screen came from (AssistContent), and
  Ask answering "what is my application number" from kept facts.
- Tests: `crates/core/src/facts.rs` (15: a class-group deadline and form, a
  fee notice, rupees in every spelling, an admit card, OTPs and cards left
  out, an Aadhaar never a phone, phone forms, numbers that are not phones,
  links by kind, a hidden host, file names, an address, a title, determinism),
  `crates/wire/src/facts.rs` (1), `app/test/facts_test.dart` (5). Both
  `libbrain.so` rebuilt with `brain_facts` and stamped. Not run on a device:
  the dialler, the email app and the calendar from the review.

## Revisit when

- Readers share pages whose facts the rules miss often (collect them, with
  consent, as test cases).
- Gemini Nano is in (M34): it may word a summary, never decide a fact.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

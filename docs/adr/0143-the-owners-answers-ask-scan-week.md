# ADR-0143: Your own AI words an answer; a page can be scanned; the week is offered once

- **Status:** Accepted - 25 Oct 2026
- **Date:** 2026-10-25
- **Deciders:** the owner, with Claude. The owner's words, 25 Oct 2026:
  *"If google play services are free have them otherwise wait , yes let ai do
  that we can have that permission switch , yes your week is good, maybe
  dunno do what's best"*.
- **Amends:** ADR-0129 (option (b), now chosen), ADR-0126 §7 (the scanner,
  now built), ADR-0131 §1 (the week is now offered once).
- **Numbering:** 0119-0137 are held by the plan's steps.

## Context

Three questions were left open: whether the reader's own AI may word an
answer to a question asked of what they kept (ADR-0129's option (b));
whether to take Google Play services' document scanner (ADR-0126 §7); and
whether the ladder offers *Your week* (ADR-0131 §1).

## Options considered

| Question | Chosen | Rejected |
|---|---|---|
| Lending cited passages to the reader's AI | **Its own grant, `AskingAllowed`**, in Settings > Your own AI | Reusing `ConnectorAllowed { notes }` - a connected AI app reading notes is a different disclosure from a one-question call on the reader's key |
| The scanner | **ML Kit's document scanner** (free; Google's own screen and camera; no camera permission here), returning one PDF | A camera screen of our own (a permission, and an edge detector to maintain) |
| Offering the week | **Once, after 14 days of use**, in Ward's band on Today | On the ladder alone (the phone draws ladder offers only in Settings, where nobody would meet it) |

## Decision

1. **`AskingAllowed { granted }`**, absent is no; `Shape::may_lend_to_ask`.
   With it, an answer on the Desk offers *Word this with your AI*: one call
   on the reader's own key (ADR-0070), `AiPurpose::Ask`, whose material is
   **only the passages the core cited**, each fenced as untrusted, labelled
   a note or a saved page. Nothing cited, no call. The words are labelled as
   the AI's and checked like any reply (`Proposed::check`); nothing is
   written but the metering op. I-33 is narrowed for this purpose only: the
   brief still carries no captured content; the cited passages travel as
   material, and only with the grant and the tap.
2. **Scan a page** on the capture sheet: Google's scanner, up to 20 pages,
   no gallery import, one PDF back, which takes the PDF review (ADR-0127) -
   one scan, one note. A phone without Play services is told so and offered
   the photo picker.
3. **The week is offered once**, after `WEEK_OFFER_DAYS` (14) days of use:
   *Turn on* or *Not now*, either answer remembered (`FeatureEnabled` /
   `FeatureDismissed`), never asked again. Its name stays *Your week*.

## Consequences

- **Schema 22 to 23**, a widening: `AskingAllowed` and `AiPurpose::Ask`.
- `brain_ai_ask` and `brain_asking_allowed_op` cross both boundaries.
- A new dependency: `play-services-mlkit-document-scanner:16.0.0`.
- The privacy policy says what an answer sends and to whom, and names the
  scanner.

## Revisit when

- Readers turn the AI answer on and get answers worse than the passages:
  the job wording, or off by default stays.
- Scans of more than 20 pages are common.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

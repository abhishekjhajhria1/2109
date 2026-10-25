# ADR-0129: Asking what you kept - answered from your own things, with no model

- **Status:** Accepted - 25 Oct 2026 (option (a); option (b) waits on the
  owner)
- **Date:** 2026-10-25
- **Deciders:** the owner, with Claude. The owner's words, 25 Oct 2026:
  *"Complete the pending half baked and planned but priorities features
  first"*, then *"Do whatever is and will be good"*.
- **Plan step:** M25 (`docs/plans/2026-10-19-the-plan.md`).

## Context

Every second brain now answers questions about what was kept. Here an
answer must not break I-33 (a brief carries no captured content), I-31
(nothing a model returns is written unconfirmed), or the trust that nothing
the reader kept leaves the phone without a tap.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **(a) Retrieval only: the core's search answers with cited passages** (chosen now) | No model, no network, I-33 untouched; works offline on every phone | Answers are the reader's sentences, not a composed reply |
| (b) The reader's own key words an answer over the cited passages | A fluent reply | Lends note passages to a provider: needs its own grant and the store disclosures |
| (c) The reader's own AI through the connector host | Already allowed | The host is not deployed |

## Decision

1. **(a) now.** `ask::is_question` decides when a query is a question - it
   ends with `?`, or opens with a question word or *ask*, and is more than
   one word; `ask::terms` keeps the words that carry it.
   `Session::ask` searches with them (no guessed matches), gathers the
   hits by the note or saved page that holds them, and answers **at most
   three, each with the passage in the reader's own words and where it is**.
2. **Never filled in.** Nothing kept says it: *"Nothing you kept says that
   yet."* - no suggestion, no guess.
3. **One search, not a second.** The Desk's search field asks when the
   query is a question: *From what you kept* above the ordinary results,
   each row opening the note or page in place.
4. **No schema change**: no model is called, so `AiPurpose::Ask` waits for
   (b), with the grant (b) needs; nothing written means no Report row is
   owed (M06's report is for a model's words).

## Consequences

- `brain_ask` / `ask` cross both boundaries, in the byte-parity test.
- **It forecloses**, until (b) is decided: any model reading a note to
  answer, and any answer not made of the reader's own words.

## Revisit when

- The owner chooses (b): its own grant, withdrawable in Settings > Your own
  AI, `AiPurpose::Ask`, the brief built only from the cited passages.
- M33's facts from screenshots land: a fact can lead the answer.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

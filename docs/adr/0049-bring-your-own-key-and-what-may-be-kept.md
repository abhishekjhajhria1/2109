# ADR-0049: Bring your own key, and what may be kept from it

- **Status:** Proposed — **not implemented**. This is the decision that has to
  be settled before any AI code is written.
- **Date:** 2026-09-06
- **Deciders:** the user, who wants readers to be able to use their own AI now,
  with requests and responses captured precisely so a better model can be
  trained later
- **Builds on:** [ADR-0004](0004-api-inference-not-self-hosted.md),
  [ADR-0011](0011-storage-and-encryption.md),
  [ADR-0030](0030-the-rails-a-brief-out-and-a-proposal-back.md)

## Context

The ask has two halves and they have very different weights.

**Let readers use their own key.** Uncontroversial and good. It makes every AI
feature free to run, removes the metering question from the first release, and
is the standard shape for a small product.

**Capture requests and responses precisely, to train on later.** This is a
different kind of decision. It is the first time this product would keep
something *for its own benefit* rather than the reader's, and this codebase has
been unusually strict about exactly that:

- *"Nothing is captured without an explicit user action."* — one of the five
  rules.
- *"No signal read without a recorded grant. Consent is itself an op
  (`WatchingAllowed`), so it defaults to off, can be withdrawn, and is auditable
  a year later."*
- ADR-0011 §4 already refuses end-to-end encryption **and says so out loud**,
  because an assistant that cannot read the corpus cannot help.

So the question is not whether to keep transcripts. It is **under what grant,
stored where, and for how long** — and getting that wrong once is the kind of
thing a product does not recover from.

## Decision

### 1. Bring your own key

The reader supplies an API key, held in `settings.json` beside the theme and
never in the op log. **A key is not a fact about learning** and does not belong
in something that syncs, exports and replays forever.

Calls go direct from the device to the provider. No proxy, so there is nothing
in the middle that *could* keep a transcript by accident — which matters for the
next section, because it makes retention a thing that has to be built rather
than a thing that happens.

`AiCallMade { purpose, tokens_in, tokens_out }` already exists and already meters.
It is unchanged.

### 2. Transcripts are opt-in, and the grant is an op

A new `TrainingAllowed { allowed: bool }` op, exactly the shape of
`WatchingAllowed` and `SharingAllowed`:

- **Default off.** The absence of the op is the safe state, so a reader who
  never sees the setting never contributes anything.
- **Withdrawable**, and withdrawal is a second op — so the log says when
  permission started *and* stopped, and the pair is auditable a year later.
- **Never inferred.** Not from usage, not from a tier, not from a checkbox
  pre-ticked at signup.

### 3. Transcripts do **not** go in the op log

This is the part I want on the record as a recommendation, because it is where
the obvious implementation is the wrong one.

Putting prompt and response text in `AiCallMade` would:

- **Balloon the log.** Cold replay already degrades past 25k ops (~577ms at
  37k). Transcripts are the largest thing a reader produces and the log is
  replayed on every launch.
- **Put training data in the reader's export.** `brain_export` is *"the
  reader's entire history"* and is meant to be handed to them. Transcripts of
  model calls are not their learning history.
- **Make deletion impossible.** The log is append-only by the first rule. If a
  reader withdraws consent, the transcripts are still in it, in every backup and
  every synced device, forever. **An append-only log and a right to delete
  cannot both hold on the same bytes.**

So transcripts go to the **server**, keyed by a `call_id` that `AiCallMade`
carries. The op log keeps the meter and the pointer; the server keeps the text
and can actually delete it when consent is withdrawn.

That `call_id` is the only schema change, and it is additive.

### 4. What is kept is the pair, not the person

A stored transcript carries the request, the response, the purpose, and nothing
that identifies who sent it beyond the account that must own it for deletion to
be possible. No concept ids, no log, no graph — the training value is in
*prompt and completion*, and everything beyond that is a liability with no
matching benefit.

## Consequences

- Readers can use AI on day one, free, with no billing built.
- **The corpus grows only from people who said yes**, which is smaller and
  slower than capturing everything — and is the version that survives being
  described accurately in public, which the other version does not.
- One schema change (`call_id` on `AiCallMade`, plus `TrainingAllowed`), so this
  needs a `SCHEMA_VERSION` bump and a `Change::Widens` migration — use the
  `new-op` skill for the order.
- The server needs a transcript endpoint and a delete path. It currently has no
  TLS, so **this cannot ship before that does**: sending a reader's prompts and
  their own API key's output over plaintext HTTP is worse than not having the
  feature.

## The alternative I am recommending against

Capturing everything by default, with a note in a privacy policy.

It would produce more data sooner. It also contradicts four things this codebase
already committed to in writing, and the failure mode is not a bug — it is a
screenshot of the privacy policy next to a screenshot of the "no signal read
without a recorded grant" line, posted by somebody who reads code. The product's
whole differentiator is that its claims are checkable.

If the corpus needs to be bigger, the honest lever is to **make the opt-in worth
saying yes to** — the reader gets something concrete for contributing — rather
than to remove the question.

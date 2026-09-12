# ADR-0057: Observing, behind a first-start ask — and forgetting when told to stop

- **Status:** Accepted — core and boundary built 11 Sep 2026; schema 7 → 8
- **Date:** 2026-09-11
- **Deciders:** the user — "check everything monitor every thing that can be
  done for better assessment and usage and service", then, choosing between
  asking after the first session and asking at install, "ask user for
  permissions during first start"
- **Builds on:** [ADR-0015](0015-the-companion.md) (`WatchingAllowed`), rule 4
  in `AGENTS.md`, [ADR-0014](0014-widening-the-schema.md)

## Context

The user asked for everything that could improve assessment, usage and service
to be monitored. Much of the most useful evidence about a learner is not *what*
they answered but *how*: how long they looked at a question before checking, where
they put a review down, which parts of the app they actually use, whether they
answer aloud. None of it was recorded. `took_ms` was the only signal of its kind.

Rule 4 in `AGENTS.md` is not negotiable: nothing is captured without an explicit
user action, and consent to use a signal is itself an op that defaults off, can be
withdrawn, and is auditable. Play's user-data policy asks for the same thing in
different words. So the question was never whether to ask, only what to ask for
and when.

## Decision

### 1. A separate grant, asked on first start

`OpKind::ObservingAllowed { granted }` — **separate from `WatchingAllowed`**.
That grant covers signals from outside the app (screen time, other apps) and
needs a system permission as well; this one covers only the app's own screens.
Folding them together would mean that saying yes to the modest question also
said yes to the invasive one.

It is asked **during first start**, on a screen that lists exactly what is
noticed and that it stays on the phone. Until the answer is yes, it is off.

### 2. What is recorded, once allowed

| Signal | Where | Improves |
|---|---|---|
| The pause before revealing an answer | `CardReviewed.revealed_ms` (optional) | Confidence: a slow *Good* is weaker evidence than a fast one |
| Voice or tap | `CardReviewed.via` (optional) | Which way of answering to put first |
| Where a review was put down | `ReviewLeft { answered, left }` | Sessions sized to where this reader stops |
| Which place was opened | `PlaceVisited { place }` | What the app leads with, and what it offers |

The two new fields are `skip_serializing_if = "Option::is_none"`, so a review
without observations is byte-identical to one written before this schema. `Place`
is coarse on purpose — "they open the map most days" is a fact the app can act
on; "which sheet, scrolled how far" is a record of somebody's evening.

This is a **widening** (`Change::Widens`, schema 7 → 8): old ops are untouched,
and a v7 build refuses a v8 log at the sync guard rather than dropping ops it
cannot read.

### 3. Consent is enforced where the op is born

An op cannot be taken out of an append-only log, so **the boundary refuses to
build an observing op for a reader who has not allowed it** — `place_visited_op`
and `review_left_op` return an error, and `review_ops_observed` silently drops
`revealed_ms` and `via`. The fold (`projection::Usage`) holds the line a second
time: an observation that arrives while observing is off is ignored.

### 4. Withdrawing forgets

`ObservingAllowed { granted: false }` makes `Usage` drop everything it had
concluded. The ops stay in the log — nothing is ever deleted (I-1), and the log
is the reader's to export — but the app stops acting on them at once. That is
the only honest meaning "turn it off" can have.

### 5. The receipt sits beside the switch

`Session::noticed` returns what the app has concluded, in sentences, shown in You
beside the switch that stops it: *"You usually put a review down after about 14
cards, so reviews are offered in runs that size."* Somebody who allowed watching
is owed what the watching found.

### 6. Off the phone: nothing, unless separately allowed

Nothing here leaves the device. Service health — anonymous daily counts
(`reader_day`, already in `db/accounts.sql`) and crash reports — is a separate,
later opt-in, and is not built by this ADR.

## Consequences

- `SCHEMA_VERSION` is 8; the app's `expectedSchema` is 8; the migration chain
  has a widening step naming this ADR.
- `Session::sitting` takes the smaller of `session_length` and the observed
  typical stop, once both exist.
- `projection::Usage` is the tenth projection, with a rebuild-twice test.
- Invariant I-47: *no observing op enters the log before `ObservingAllowed`*,
  proven at the boundary by `crates/wire/tests/observing.rs`.

## What was considered and rejected

**On from install, with a switch in You.** Offered to the user and not chosen;
it would have meant overturning rule 4 in writing and declaring collection in
Play's data-safety form before the reader had seen the app.

**Reusing `WatchingAllowed`.** Rejected above: one yes would have covered two
very different questions.

**Recording everything and filtering at read time.** Rejected: an append-only
log would then hold observations the reader never agreed to, forever, in every
export.

## Revisit condition

When a signal worth having turns out to need more than this grant covers — any
reading outside the app, or anything that would leave the phone. That is a new
question for the reader, not a wider reading of this one.

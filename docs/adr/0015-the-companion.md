# ADR-0015: The companion

- **Status:** Accepted
- **Date:** 2026-08-29
- **Builds on:** [ADR-0002](0002-rust-core-three-surfaces.md) (surfaces hold no
  logic), [ADR-0004](0004-api-inference-not-self-hosted.md) (hosted inference),
  [ADR-0009](0009-design-both-surfaces.md) (progressive disclosure),
  [ADR-0014](0014-widening-the-schema.md) (the schema bump this needed)

## Context

The app answers questions well and asks none. Everything it knows arrives only
if the user opens the popup and goes looking, which means the second brain is
useful exactly as often as someone remembers it exists.

The ask was a second engine: something that sits over the core's output, acts
like a companion, plans the user's time, notices patterns — including **which
applications they run and when they are wasting time** — and nudges them to
study or to pick something up from their library. Funnier, sharper, more alive.
Learning new things over time.

Three separate things are bundled in that, and they have very different costs.

### What made this hard

The obvious build is a chatbot with database access. It fails in a specific,
unrecoverable way: **the moment a generative layer can assert a fact about the
user, it can assert a false one.** "You've forgotten conditional probability"
is either computed and provable or it is a guess wearing the same clothes, and
the user cannot tell which. Every differentiator this product has rests on its
claims about you being true.

The activity-watching half had its own problem. `AGENTS.md` rule 4 —
*"Nothing is captured without an explicit user action. This is a trust
commitment, not a preference"* — and I-5 rule out ambient monitoring. And an
MV3 extension **cannot** see what applications are running: it has no reach
outside the browser at all. Doing it properly means a native desktop agent with
OS accessibility permissions, which is a different product with a different
install conversation and a different threat model.

The user, told this, asked for it anyway with a permission gate: *"we can ask
user for permission, it's totally the user's will to allow us or not."* That is
the right instinct and it resolves the trust question, but it does not conjure
an API that does not exist in an extension.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Chatbot over the data | Trivially "interactive"; feels alive immediately | Can assert false facts about the user, which kills the one thing this app is for. Costs a model call per sentence, forever. Nothing testable |
| Companion as a mandatory filter over all core output | Single voice over everything, exactly as asked | A chokepoint: every bug in the personality layer becomes a total outage, and correctness gets coupled to charm. Fails the free-tier promise |
| Native desktop agent watching app usage | The literal request | A different product. OS permissions, a background process, a threat model nobody has scoped — and "you are wasting time" apps get uninstalled during the week they would have helped most |
| **A deterministic notice engine, plus an optional expression layer** | Every claim provable and testable; works offline; a model can only change the wording | Two pieces instead of one; the catalogue of observations has to be written by hand |

## Decision

**One brain, one mouth, and a small typed contract between them.**

```text
   Rust core  ──── Notice ────>  expression layer ────> words
  (what is true,             (how it sounds - optional)
   and whether it
   is worth saying)
        ^                                                  │
        └────────────── ops ←── explicit user action ───────┘
```

### 1. The core decides; a model may only rephrase

`Notice` is a typed value carrying its own evidence — `KnownButSlow { concept,
pace_ms, typical_ms }`, not a sentence. The core also **writes the sentence**,
in three tones, in Rust. A model may rewrite that sentence to sound like
someone. It can never choose which notice fires, and it is never the source of
a fact.

So the worst failure available is a badly-worded true thing. A false one is not
reachable, and that is what makes a voice this sharp safe to ship.

### 2. It works with no AI at all

Every notice ships with real copy in `companion.rs`. The app is fully articulate
offline, on a dead free tier, and on the first day of development before any
prompt exists. `AiPurpose::Companion` exists for metering the phrasing call when
it happens; nothing waits on it.

This is what keeps the promise in `DECISIONS.md` that the app keeps working when
the free tier runs out. Losing the model costs personality, never function.

### 3. One thing at a time, once

Exactly the discipline the disclosure ladder already enforces for features
(I-14), because it is the same problem: `REPERTOIRE` is a rule table read in
one screen, precedence-ordered, and `NoticeShown` in the log means an
observation is made once and never repeated. Two remarks in one sitting reads as
a lecture.

### 4. The sentences live in the core, not the surface

Offer copy lives in the popup because an offer is a label on a button. A notice
is **a claim about the user's data**, and three surfaces must not be free to
disagree about what that data says.

### 5. Consent is an op, not a setting

`WatchingAllowed { granted }` records the user's answer about activity signals.
It defaults to false, is never inferred, and can be withdrawn — each change
another op.

The manifest permission says the API *can* be called; the op says the user
agreed that it *should* be. Only one of those two things is auditable a year
later, and only one of them is what rule 4 is actually about.

### 6. What is watched, concretely

`chrome.idle` — the machine going from idle to active. **Not** which
applications run, which sites are visited, or what is being done; an extension
cannot see any of that, and this build does not ask for a native agent that
could. The signal answers one question: *are you here right now.*

The framing follows from that, and it is the part worth keeping: **do not tell
someone they are wasting time; be there when they are free.** Same moment,
opposite posture, and no surveillance required — because the interesting signal
was never "which app is open", it was "what have you saved, what are you
forgetting, and how long until the exam."

### 7. It is a consumer, not a chokepoint

The companion reads core output and produces its own; it does not gate what the
core says. The popup renders Today with or without it — `renderCompanion(null)`
is a supported call and the pane is complete without it.

### 8. Speaking first

One repeating `chrome.alarms` asks the core what is due, rather than an alarm
per reminder — the log already holds the state and the worker rebuilds on every
wake. At most one unprompted notification a day, only inside the routine window
the user set, and only when there is something true to say. **No routine set
means it never speaks first**, and that is the default.

This also delivers the reminders item that has been open in `DECISIONS.md`.

## What was rejected, and why it stays rejected

- **Ambient app/usage monitoring.** Rule 4, and impossible from an extension.
  Revisit only alongside a decision to ship a native agent, which is an ADR of
  its own.
- **Streaks, points, and engagement mechanics.** ADR-0009 §3 already argues
  against a streak on the close screen. Retention here should come from the app
  being *more true about you* every month, not from making leaving expensive.
- **Runtime-invented observations.** A system that writes its own new claims
  about a user, with no test and no review, is precisely how an app ends up
  confidently telling someone something false about their own mind. New notices
  ship when a human writes one. This is the door that stays shut.
- **Humour as decoration.** `Tone::Roast` is allowed to be rude about the
  *behaviour* and never about the person or their ability. "This pile is a
  museum" is fair; "you are slow" is not.

## Consequences

**Easy.** Adding an observation is one `NoticeKind`, one `Cue`, one `Beat` and
three lines of copy, with a test that already checks every notice can be said in
every tone. The engine is ~600 lines and needs no network.

**It reads `took_ms` at last.** Answer times have been recorded on every review
since v1 and read by nothing. `KnownButSlow` is the first thing that uses them,
measured against *this user's own* median rather than a constant — being
consistently careful is a temperament, not a finding.

**It reads `GoalSet` at last.** The exam date has been in the schema since v1
with nothing folding it. Pacing needs it.

**Hard.** The catalogue is hand-written and will feel thin until it has more
entries. Every new one is a schema widening, which is cheap but not free.

**Forecloses.** A generative layer that can state facts. If someone later wants
the model to answer open questions about the user's data, that is a different
feature with a different safety story, and it does not get to reuse this seam.

## Revisit when

- A native desktop agent is genuinely on the table — §6 and the rejected option
  above are the whole argument to reopen.
- The repertoire passes roughly twenty entries: at that point precedence in one
  flat table stops being readable and wants grouping.
- Anyone measures how often the companion is right. Nothing here tracks whether
  a notice was useful, only that it was said — deliberately, since a "was this
  helpful" prompt is its own kind of nagging, but it does mean the ordering in
  `REPERTOIRE` is judgement rather than evidence.

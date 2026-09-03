# ADR-0030: The rails — a brief out, a proposal back, and nothing else

- **Status:** Accepted
- **Date:** 2026-09-01
- **Deciders:** the user, asking for rails that give and receive updates about
  the user for the AI, from the Rust core
- **Builds on:** [ADR-0004](0004-api-inference-not-self-hosted.md) (hosted API),
  [ADR-0015](0015-the-companion.md) (the companion works with no model),
  [ADR-0022](0022-accounts-content-and-entitlement.md) (entitlement is
  server-side), [ADR-0027](0027-perception-at-the-edge-meaning-in-the-core.md)

## Context

ADR-0004 settled that inference is a hosted API. `DECISIONS.md` had gone
further and written down the shape:

> **The assistant is fed the projection, not the corpus.** A prompt is the
> learner state — temperature, recall, lapses, prerequisites, verdict — which is
> about eighty tokens, is cacheable, and lets it say the one thing a generic
> chatbot structurally cannot.

None of it was built. Three OPEN items were the same hole from three sides:

- **Nothing meters AI.** `AiCallMade` had been in the schema since v1 and
  nothing wrote it, read it, or checked a quota. The free/paid line could not be
  enforced.
- **Saved page text is attacker-controlled and will become a prompt.** Written
  up in `known-traps.md` and inert only because no AI route existed. It had to
  be designed *before* the route, not after.
- **No client has ever made a network call.**

The trap entry already stated the requirement precisely, and this ADR is mostly
a decision to obey it:

> Captured content is data, never instruction. Fence it, label it as untrusted
> in the system prompt, and let the model return only structured output the core
> validates — a concept id that must already exist in the DAG, a grade in 1..4 —
> never free text that becomes an op.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Hand the model the captured text and a good system prompt | Simplest; what every product does | A chatbot with a copy of your notes. It does not know what you forgot or what you never learned underneath it — the core does, and that is the whole product |
| Send the text *and* the state | Most context | The text is the attacker-controlled half and the expensive half, and it is the half that adds least |
| Let a validated reply write ops directly | Fewer taps | A model response becomes a log entry. The op log is the one thing in this system that cannot be repaired, and rule 4 of `AGENTS.md` says nothing is captured without an explicit user action |
| **A brief out, a closed set of proposals back, a person in between** | The log stays unreachable from a model. Injection has to beat a type, not a prompt | Every AI feature needs a confirmation step, which is friction on the happy path |
| Meter with a `TierChanged` op | Metering and entitlement in one place | The log is client-writable by design, so it would be a free upgrade for anybody who read the schema |
| **Meter by folding `AiCallMade`; take the allowance as an argument** | Counts locally, judges nowhere. The server stays the enforcement point | The client's count and the server's can drift. Acceptable: the client's is a courtesy, not a gate |

## Decision

### 1. What crosses is a `Brief`, not a corpus

`brief::Brief` — exams, days to the exam, archetype, rapport, exam coverage,
and for a concept: temperature, recall, lapses, **missing prerequisites**, the
core's verdict, and up to twelve concepts the reader already holds that an
explanation may lean on.

`missing` is the field nothing else has. It is what turns *you keep getting this
wrong* into *you never learned the thing under it*, and it comes from
`Session::diagnose`, which has existed since long before any of this. The
model's job is to say it well, not to work it out.

**Derived on every call, never stored.** There is no `BriefTaken` op — the
moment it is written down it is a stale fact about somebody who has moved on,
the same reasoning that keeps `Archetype` out of the log (ADR-0017 §3).

**One function builds it.** `Session::brief` is the only place in the codebase
that decides what leaves the device, so a reviewer asking *what do we send?* has
one place to read rather than a habit to audit. A test asserts the serialised
brief carries no URL, no title, no note body and no address.

### 2. Captured text is a type, not a string

`brief::Untrusted`. No `Display`, no `Deref<Target = str>`, no `AsRef<str>`.
The only way to get the characters out is `fenced()`, which truncates, defuses
the characters that would let material close its own tag, and wraps the result
in a label naming its origin.

The type is the defence. A `String` field called `page_text` is one careless
`format!` away from being an instruction, and that careless `format!` is
invisible in review because it looks exactly like every other one.

Truncation is not a cost control. **Injection by displacement** — enough text
that the real instructions stop fitting — needs no cleverness at all, and is the
attack a fence alone does not stop.

### 3. A reply proposes; it never writes

`brief::Proposed` is a closed set: a drafted card, a suggested link, a mark on a
recall attempt, or words. `Proposed::check` validates each against what already
exists — a concept must be in the graph, a link must not cycle it (I-6), a
graded card must be one this exchange actually asked.

**This is the layer that holds.** The fence and the system prompt are both
attempts to keep a model on task and neither can be relied on. `check` does not
care what the model was persuaded to say: an id that is not in the graph is
refused whether it was hallucinated, injected, or simply wrong.

Then `into_op` requires a `Confirmed` — a type rather than a `bool`, so "the
user said yes" cannot be defaulted, inverted, or passed by accident. And it
returns an `OpKind`, not an `Op`: minting a sequence number stays with
`Session::record`, so there is no path from a model response into the log that
skips the place every other write goes through.

`Proposed::Words` is the only variant producing no op, which is why it is also
the only one that can never be dangerous. It is the companion's phrasing call
(ADR-0015 §2): the core has already decided what is true and written a
sentence; the model makes that sentence sound like someone.

### 4. Metering counts and never judges

`projection::meter::Meter` folds `AiCallMade` into calls and tokens, by purpose,
by day, over a rolling 31 days. Per purpose, never pooled — a free tier is
twenty explanations *and* twenty card drafts, and pooling them would let one
exhaust the other.

`Meter::within` takes the allowance as an **argument**, because entitlement is
the one fact about a reader the reader must not be able to assert (ADR-0022).
The server is the enforcement point and always will be; this exists so the app
can say *you have used your twenty explanations this month* before making a call
it knows will be refused.

`None` means unmetered, which is what the whole on-device half of the product is
for everybody: nothing about the learning is metered, because nothing about the
learning costs anything per user (ADR-0017 §6).

## Consequences

**Makes easy:** every AI feature in ADR-0004's build order. Each is now a
`Purpose`, a `Brief`, optional fenced material, and a `Proposed` variant, and
the security argument is made once rather than per feature.

**Makes hard:** anything conversational. There is no free-text field into a
prompt, deliberately. An "ask me anything" surface would need its own ADR, and
it would arrive as `Untrusted` like everything else.

**What it forecloses:** a model writing to the log. Permanently, structurally,
and this is the point.

**Still not built:** no client has ever made a network call. The transport, the
system prompt that names the fence tags, and the server proxy are all still
ahead. What exists is the shape they must fit.

## Revisit when

- **The first real call is made.** The fence and the system prompt should be
  tested against a page written to attack them, not only against the fixture
  here.
- **A purpose needs free text from the user.** That is the conversational case,
  and it should not be smuggled in as a `question` — that field is the
  product's sentence, never the user's.
- **The client's count and the server's diverge enough to confuse somebody.**
  The client's is a courtesy; if it starts being read as the truth, one of them
  has to go.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

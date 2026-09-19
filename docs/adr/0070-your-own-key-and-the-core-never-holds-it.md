# ADR-0070: Your own key, and the core never holds it

- **Status:** Accepted — built on **both** surfaces. The phone: the core, both boundaries, the key in the keystore, and both calls. The browser, from 19 Sep 2026: `extension/src/lib/ai.js`, five worker handlers, the concept page and the waiting list — with the key in the extension's own storage, **unencrypted and said to be**, because a browser has no keystore
- **Date:** 2026-09-17
- **Deciders:** the user, choosing that readers bring their own provider key
  until the product has its own model, and that the first two calls are
  *explain this concept* and *a note on something saved, when it comes up as a
  task*
- **Amends:** [ADR-0004](0004-api-inference-not-self-hosted.md) — the hosted API
  stays, but *our* key is no longer the only way to reach one
- **Builds on:** [ADR-0030](0030-the-rails-a-brief-out-and-a-proposal-back.md)
  (the brief out, the proposal back), [ADR-0068](0068-what-is-waiting-on-you-is-one-list-both-devices-compute.md)
  (the list a capture comes up on)

## Context

ADR-0004 chose a hosted model API and assumed the product's own key. That key
brings everything with it: a server to relay through so the key never ships in
an app, accounts to meter against, entitlement enforced server-side because the
op log is client-writable (ADR-0022), and a bill. **None of that exists.** No
client in this project has made a model call, and ADR-0030's rails — the brief,
the fence, the closed set of proposals, the meter — have been built, tested and
connected to nothing since August.

The reader's own key removes every one of those dependencies at once. A student
can create a Google AI Studio key with no card and a standing free quota, or an
OpenRouter key with free models. And the shape of the port already assumed a
surface would make the call: `Ask` says the core "does not know what a model is,
which provider is on the other end, or that HTTP exists".

## Options considered

| Option | For | Against |
|---|---|---|
| **Our key, relayed through our server** | ADR-0004 as written; one bill; one model | Needs a server, accounts, billing and enforcement first — months, and none of it is the product |
| **The reader's key, the call made by the surface** | No server; free tiers exist; the reader's material goes to a provider they chose, under their own account | A key has to be kept safe on a phone and in a browser; the cost of a wordy reply falls on the reader |
| The reader's key, relayed through our server | Keys never sit in an extension | Our server would hold every reader's key — a honeypot, for no benefit the reader gets |
| One vendor SDK per provider in each surface | Idiomatic per platform | Two surfaces times N providers of code that decides what is sent and what is accepted — exactly what "the core decides" exists to prevent |

## Decision

### 1. The core builds the call and judges the answer; the surface signs it

`brain_wire::ai::explain` and `capture_note` return a complete HTTP request —
address, headers, body — **except the key**, plus the name of the header the key
goes in and its prefix (`x-api-key`, or `authorization` with `Bearer `). The
surface sets that one header, POSTs, and hands the status and body to
`brain_wire::ai::answer`.

**No function on any boundary takes a key** (I-52). So a key cannot reach the op
log, an archive export, an error string or a panic message through the core,
because the core never had it. That is a property of the signatures rather than
of anybody's care.

### 2. Two dialects, and a provider is data

Anthropic's Messages API, and OpenAI's chat-completions shape — which OpenAI,
OpenRouter, Groq, a local Ollama and Gemini (at
`generativelanguage.googleapis.com/v1beta/openai`) all speak. A provider is a
dialect, a base address and a model name. `brain_wire::ai::providers` is the one
list both surfaces offer:

| | Dialect | Default model | Why it is there |
|---|---|---|---|
| **Google Gemini** — offered first | openai | `gemini-2.5-flash` | A free key with no card. **The note says Google may use free-tier inputs to improve its models** |
| OpenRouter | openai | `openrouter/free` | One key, many models, some free — slowed at busy hours, and they change without warning |
| Anthropic Claude | anthropic | `claude-haiku-4-5-20251001` | Paid per use |
| OpenAI | openai | *(typed by the reader)* | Paid per use; no default model worth guessing |
| Something else | openai | *(typed)* | Any OpenAI-shaped address, including a model on the reader's own computer |

### 3. A key never crosses the internet in the clear

An address is refused before a request exists if it is plain `http://` to a host
outside this computer, a `.local` name, or a private IPv4 range — or if it has a
name or password in it, the classic way to make one host read as another (I-53).
A local Ollama at `http://localhost:11434/v1` is fine.

### 4. What a model is told, in one place

`Ask::prompt` writes the call in the order of trust: the learner as the app knows
them, with every concept id beside its **title from the lexicon**; then the
syllabus's own explanation as **ground truth** (`Ask::reference` — our reviewed
text, never anything a reader captured); then the job, in the product's words;
and last, inside fences, anything a page or a microphone supplied. The standing
instructions are one constant, `brief::SYSTEM`.

### 5. The first two calls

- **Explain a concept** (`ExplainDeeper`). At most 180 words, building only on
  concepts the reader already holds (`can_lean_on`), naming a prerequisite that
  is not solid yet as the thing to learn first, and staying inside the
  syllabus's explanation.
- **A note on a capture** (`Summarise`), for when it comes up as a task. The
  lexicon reads the capture's **title** against the syllabus first, and the brief
  is about the concept it names — so "you are slipping on this" is a fact the
  core established, not one a model guessed. **The job says plainly that only the
  title and address exist**, because the extension never kept the text, and a
  note that sounded as if it had read the page would be inventing it.

### 6. An explanation may be longer than a line, and writes nothing

`Proposed::Explanation` — words, no op, up to 2,000 characters. A note stays
`Proposed::Words`, held to 600. Neither can do anything to the log, and
`Proposed::check` refuses either when empty or too long.

### 7. A refused key says nothing the provider said

Providers echo part of a rejected key back (`Incorrect API key provided:
sk-proj-abc***`). A surface would show that sentence, log it and paste it into a
bug report, so 401 and 403 become a sentence of ours alone.

### 8. Every call is metered, and the allowance is the reader's

A call that reached a provider writes `AiCallMade`, answered or not — a refused
answer still spent tokens. The allowance stays an argument (ADR-0030): with a
reader's own key it is a cap they choose, not an entitlement anyone enforces. A
provider that reports no usage is counted as a call with no tokens rather than a
guess.

### 9. What the surfaces owe (not built by this decision)

- **The key is never in the op log**, which is exported and merged onto other
  devices; a secret in it would be a secret in every backup (the same reason
  ADR-0069 keeps link keys out).
- **Android:** the Keystore, through a Kotlin channel beside `Speech.kt` — no new
  Dart dependency.
- **Browser:** `chrome.storage.local`, never `.sync`. It is **not encrypted at
  rest**, and the settings screen says so rather than implying otherwise.
- **Answers are cached, never written as ops.** They are refetchable, so they are
  not state; and I-31 still holds — nothing a model returns reaches the log.
- **Content that leaves says so, per call kind, the first time.**

## Consequences

- **AI ships before accounts, sync or our own model.** When we host a model, it
  is one more row in the providers list.
- The reader's material goes to a provider they chose, under their own account.
  On Gemini's free tier that provider may train on it, and the list says so.
- **The OpenAI dialect sends no token cap.** OpenAI's newer models refuse
  `max_tokens` outright, and the name they accept instead is not one every copy
  of the shape understands. Length is held by the job's word limit and by
  `Proposed::check` — but a runaway reply's tokens are spent before it is
  refused, on the reader's key.
- Anthropic's `anthropic-dangerous-direct-browser-access` header is always sent.
  It exists for a *shared* key in a web page; a reader's own key in their own
  extension is the case it permits, and on the phone it changes nothing.
- ADR-0022's server-side entitlement applies to our key, when there is one. It
  does not apply to a reader's.
- Model names drift. A default that a provider retires answers 404, which
  `answer` turns into "the provider does not know that model" — and the fix is
  one string in `PROVIDERS`.

## Revisit when

- We host our own model: add it as a provider, and decide whether it needs an
  account.
- Most readers have no key and still want these calls — then our key, the relay
  and entitlement come back, and ADR-0004 governs again.
- The OpenAI shape stops being what most providers speak.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

# ADR-0089: Connectors lend what you studied to an AI app you chose, and your notes only by a second grant

- **Status:** Accepted — **built 24-25 Sep 2026**: the grants, both answers,
  the sealing, the host (`connect/`), the rows on You and the phone's
  publishing, and Grok. The owner accepted §5 on 25 Sep 2026 ("do
  everything"). **The host is not deployed yet** - `node connect/stand-up.cjs`
  needs the owner's Cloudflare login
- **Date:** 2026-09-24
- **Deciders:** the owner ("Claude first, then all the rest from Grok to
  Gemini, with APIs and with a connector that lets users chat about what they
  learnt here in the agent's app; let them share what they studied, not the
  exact theory or content; let them share notes, but a separate permission and
  connector for notes and the second brain")
- **Builds on:** [ADR-0030](0030-the-rails-a-brief-out-and-a-proposal-back.md)
  (the brief), [ADR-0070](0070-your-own-key-and-the-core-never-holds-it.md)
  (your own key),
  [ADR-0077](0077-what-a-guardian-sees-and-how-they-get-there.md) (the second
  door), [ADR-0057](0057-observing-behind-a-first-start-ask.md) (a grant never
  widens)

## Context

A reader who studies here also talks to an AI app — Claude, ChatGPT, Gemini,
Grok — and today those two conversations cannot meet. The owner wants the
reader to be able to say *"what should I revise tonight?"* or *"quiz me on what
I keep forgetting"* inside the app they already chat in, and have it know.

What already exists, and why none of it is this:

- **The brief** (ADR-0030) goes to a model *per call*, from inside 11x, when
  the reader taps *Explain this to me*. The model never initiates, and never
  sees anything between calls.
- **Your own key** (ADR-0070) lets that call go to the reader's choice of
  provider: Gemini, OpenRouter, Anthropic, OpenAI or any OpenAI-shaped address.
  That is the "with APIs" half of the request, and it was already built. Grok
  was the one named provider missing from it.
- **The shared door** (ADR-0077) goes to a *person the reader knows*, and it is
  built to the anti-comparison rule: ids only, no counts, no dates, no names.

`shared.rs` says there are two doors that decide what leaves the device, and no
more. A connector is a third, and different from both: it goes to **the
reader's own assistant**, which they talk to about themselves. It has no
lexicon (so ids alone are useless to it) and it answers the reader rather than
judging them (so counts and dates are not a leaderboard waiting to happen). It
is also the first door that can be knocked on from outside: the assistant asks
when the reader asks it, not when 11x decides to send.

Agent apps reach outside data through **MCP** (the Model Context Protocol). An
MCP server lists tools, and the app calls them mid-conversation. Claude's apps
take a remote server by address as a custom connector. ChatGPT does the same in
developer mode, Gemini's CLI speaks MCP, and xAI's API takes a remote MCP server
as a tool. **One server, one address per connector, and no per-vendor code**:
that is what makes "Claude first, then everyone" one piece of work rather than
four.

## Options considered

| Option | Pro | Con |
|---|---|---|
| One grant covering studies and notes | One switch | Notes are the reader's own writing; a grant for a revision plan would silently include their diary. Refused by ADR-0057's rule |
| **Two grants, two connectors** (the owner's call) | Each can be given, withdrawn and audited alone; each has its own address to hand to an app | Two rows on You rather than one |
| Send the syllabus prose along with the study state | The assistant can quote the explanation | The syllabus is the moat (`DECISIONS.md`), and the owner excluded "the exact theory or content". The assistant knows the subject anyway; what it lacks is the reader |
| Let the assistant write back (add notes, grade cards) now | The loop closes | A reply that writes is exactly what ADR-0030 §3 refuses without the reader confirming; read-only first, proposals later |
| A local MCP server on the reader's computer | No copy leaves the reader's machines | The log is on the phone, not the computer; and Claude on a phone only takes a remote address |
| **A remote MCP server holding a copy the phone publishes, encrypted under a key only the connector address carries** | Works in every agent app, on every device; the server cannot read what it stores | A copy of reader data on a server, for the first time; the address is a bearer secret |

## Decision

1. **Two connectors, two grants.** `OpKind::ConnectorAllowed { connector,
   granted }`, with `Connector::Studied` and `Connector::Notes`. Absence is
   *no*, as with every consent in the log. Neither grant opens the other, and
   withdrawing one takes effect on the next answer: nothing is cached behind
   it.

2. **What *Studied* carries** is built by one function, `connect::studied`,
   and nothing else may assemble it:
   - each followed path by **name**, with how much of it is held;
   - each concept the reader has met, by **name**, with its temperature word,
     recall once a card has been answered, how many days since it was last
     seen, and whether it is cooling;
   - what the plan says is next, by name;
   - each missing foundation the core has diagnosed, by name.

   **Never**: an explanation, a card's prompt or answer, or any other syllabus
   prose; anything captured or written; the exam date. Names and figures are
   allowed here and refused at the party's door because this door leads to the
   reader themselves, through their own assistant. A test serialises the whole
   payload and searches it for every explanation and every card in the loaded
   syllabus.

3. **What *Notes* carries** is built by `connect::written`: the reader's own notes
   as they typed them (title and markdown), and what they saved by title,
   address and when. **Never the body of a saved page.** That text is
   attacker-controlled (ADR-0030 rule 2), and piping it into somebody's
   assistant is exactly how an instruction hidden in a page would reach it.

4. **Read-only.** An assistant can ask; it cannot write. Proposals back (a
   drafted card, a note) come later, through ADR-0030's `Proposed` and the
   reader's confirmation, in a new ADR.

5. **The transport.** One MCP server, Streamable HTTP, as a Cloudflare Worker
   (`11x-connect`) separate from the content host, so nothing about it can stop
   the syllabus being served:
   - Turning a connector on mints two random 32-byte secrets **on the phone**:
     a **read** secret, which ends the address the reader pastes into their app
     (`https://<host>/mcp/<studied|notes>/<read secret>`), and a **write**
     secret, which never leaves the phone except to publish.
   - The phone seals the connector's answer with XChaCha20-Poly1305 under a
     key derived from the read secret (HKDF-SHA256), and files it under a slot
     derived the same way with a different label (`crates/link/src/lend.rs` -
     the primitives already audited for pairing, so there is one construction
     and it runs on the phone through C and on the host through WASM). The host
     stores `slot -> sealed copy` and the hash of the write secret, and **never
     stores the read secret**: a copy of the store is unreadable without the
     addresses, which exist only on the phone and in the reader's app.
   - Publishing needs the write secret, so an app holding the address can read
     and never write.
   - The copy is refreshed whenever 11x opens with the grant on, and every
     answer says *as of* when.
   - Turning a connector off deletes the copy, and the address dies with it.
     Turning it on again mints a new one, and retires any address the phone
     still holds first.
   - Tools: *Studied* serves `what_i_studied`, and `how_am_i_doing_with`
     (one concept, by name). *Notes* serves `my_notes`, `read_note` and
     `what_i_saved`. All read-only.
   - **Claude first.** A custom connector in Claude takes the address as it
     is. The same address then works in ChatGPT's developer-mode connectors,
     in Gemini's CLI, and as a remote MCP tool on xAI's API.

6. **APIs.** Your own key gains **xAI Grok**, in the OpenAI dialect at
   `https://api.x.ai/v1`, with no default model, because the names change
   faster than builds ship. The order of the list (Gemini first, for the free
   key) is ADR-0070's and is unchanged.

## Consequences

- **Easy:** any agent app that speaks MCP can be connected with an address and
  no code. The core decides what each connector says, so the phone, the
  browser and the server can never disagree about it (I-9).
- **Easy:** withdrawal is honest, because the grant is in the log and the copy
  is deleted with it.
- **Hard:** §5 is the first time reader data sits on a server. The privacy
  policy, Play's data-safety form and Apple's rule on sharing personal data
  with third-party AI (explicit consent, naming the recipient) all have to say
  so before it ships. The grant row on You must say it in one sentence.
- **Hard:** the address is a bearer secret. Anyone the reader gives it to can
  read that connector until it is turned off. OAuth, which would bind an
  address to an account, needs the accounts this product does not have yet.
- **Forecloses:** a connector that quietly includes the syllabus text. Adding
  prose to `studied` would be a change to this ADR, not a patch.
- Built on 24-25 Sep 2026: the op (schema 11), the grants in `Shape`, both
  answers in `crates/core/src/connect.rs`, the sealing in
  `crates/link/src/lend.rs`, the wire, C and WASM boundaries, the host in
  `connect/`, the phone's `Lender` and the rows on You, and Grok. Checked by
  I-57 and I-58. **Not done:** deploying the host, which needs the owner's
  Cloudflare account; the privacy policy and store forms, which need the
  owner's words.

## Revisit when

- Accounts exist. The bearer address should then become an OAuth grant, and
  this ADR superseded.
- An agent app that matters to readers stops accepting a plain address as a
  connector.
- Readers ask their assistant to change something here. That is the proposal
  half, and it needs its own ADR.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

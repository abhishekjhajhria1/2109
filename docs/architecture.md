# Architecture

> Status: the surfaces were deleted on 2 Sep 2026 so they could be rebuilt from
> nothing, and **they were** — `app/` holds the Flutter app again. What is here
> is the Rust core, its two boundaries, the server, the browser extension, the
> app and the content.
>
> `crates/core`, `wire`, `link`, `store`, `wasm`, `ffi` and `server` are **built
> and tested** — **1409 Rust tests, green on 19 Nov 2026**
> (1166 on 25 Oct, 1141 on 20 Oct, 1120 on 18 Oct, 1104 on 17 Oct, 1047 on 4 Oct), with clippy silent at `-D warnings` and
> every compiled core fresh. ADR-0110's notes (pinned, archived, labelled,
> ticked, a band on Today), ADR-0111's found dates (*Coming up*, *Add to
> calendar*, reminders), ADR-0115's kept pages, one search and related
> things, ADR-0116's intentions, ADR-0117's Desk on You with Settings behind a
> gear, and Review's *From your note* line (ADR-0117 §6) pass `flutter analyze`
> and 399 Flutter tests (20 Oct; 397 earlier that day, 392 on 18 Oct, with
> ADR-0112's *Keep the screen* tile and ADR-0114's assistant). **25 Oct 2026:**
> Ward, the butler (ADR-0138, schema 18 - the morning brief, the evening
> look-back, a one-tap mood, nudges whose limit learns), You as a greeting and
> Settings as a room with a search (ADR-0139), the Atlas opening on a list
> (ADR-0140): 414 Flutter tests, all passing,
> the three master failures fixed. The camera was not run
> and **none of it has been on a device** - *Add to calendar* has never opened
> a real calendar app, and the tile has never kept a screen. The
> extension's eighteen harnesses pass, and `browser.cjs` drives it in **a real
> Chrome** (16 checks). The Flutter app is in `app/`: `flutter analyze` is clean,
> **351 tests pass and all 216 goldens match** (5 Oct 2026, after the rename to Nogging, ADR-0105). ADR-0103/0104's tasks, day plan, screen time and words were driven on the emulator on 4 Oct 2026. ADR-0097's lesson page (29 Sep) is in the camera and **has not been on a device**: the emulator would not start that day (`WHPX ... hr=80070005`, see the Android runbook). The 26 Sep changes - the moon,
> the painted landscape, the season, the queue scoped to the paths, a reader's own cards, and
> studying with someone against the party host run locally - were driven
> on the Android emulator against the real core. The party host passes 44 checks. The whole product is described
> in [`../WHAT-WE-ARE-BUILDING.md`](../WHAT-WE-ARE-BUILDING.md).
>
> The diagram below may still describe the deleted state; it is corrected here
> only as far as this sweep actually measured.
>
> `crates/ffi` exports **145** C functions (counted in both built `libbrain.so`, 17 Oct 2026),
> every one declared in `include/brain.h` and held to it by
> `crates/ffi/tests/header.rs`. **Its consumer is the Flutter app.** Note the
> removed iOS export-retention test at the top of that file before building any
> iOS surface.
>
> Update this file in the same change as the code that makes it real.

## The shape

```
                    ┌──────────────────────────────┐
                    │        RUST CORE             │
                    │  all logic lives here        │
                    │                              │
                    │  oplog · projection · graph  │
                    │  fsrs  · syllabus   · roadmap│
                    │  lexicon · voice · ingest    │
                    │  prose · deck · brief        │
                    │  blocks · sync · migrate     │
                    └───┬────────┬────────────┬────┘
                        │        │            │
                     WASM      FFI          native
                        │        │            │
              ┌─────────▼──┐ ┌───▼──────┐ ┌───▼───────┐
              │ Extension  │ │  (none)  │ │  Server   │
              │ (TS, MV3)  │ │ deleted  │ │(tiny_http)│
              └────────────┘ └──────────┘ └─────┬─────┘
                                                │
                                       ┌────────▼────────┐
                                       │ Postgres        │
                                       │ + pgvector      │
                                       │ partitioned by  │
                                       │ user_id         │
                                       └─────────────────┘
```

## The seams, and exactly what crosses each

Every boundary below carries a **JSON string**. Nothing carries an object, and
nothing on the far side of a seam holds a decision.

| Seam | Crate | Shape | Size |
|---|---|---|---|
| Phone / desktop → core | `crates/ffi` | plain `extern "C"`, hand-written `include/brain.h` | 95 functions |
| Browser → core | `crates/wasm` | wasm-bindgen, called from a worker | — |
| Both bridges → answers | `crates/wire` | one DTO set, shared by every surface (I-9) | 100 functions |
| Answers → decisions | `Session` | the bridge asks; it never decides | — |
| Decisions → disk | `crates/store` | one op per line, JSON, appended | 37 op kinds, schema 9 |
| Device ↔ server | HTTP | pull after a cursor, push an outbox | 11 routes |
| Phone ↔ party host | HTTPS | sign-in by a mailed code, party codes, and boxes sealed for one partner each - never the log | ADR-0096, `party/` |
| Device ↔ device | LAN | sealed pages of committed ops carrying their schema number, a cursor into each log, keys pinned by comparing six digits | ADR-0069, ADR-0190, built — one device shows its code and listens, the other calls; a browser only calls, and two of the reader's apps may call each other |

A bridge function that is more than one `brain_wire::` call, or a wire function
that is more than one `session.*` call plus a struct, means the missing
composition belongs one layer down. See ADR-0007 and ADR-0019.

## The one rule that explains everything

**The Core decides. Surfaces render.**

If you are writing a scheduling rule, a graph traversal, a mastery calculation,
or a parsing decision in Dart or TypeScript, it belongs in the Core instead.
Three surfaces consume it and they must agree exactly. See ADR-0002.

## Data flow

1. A user does something on a **Surface**.
2. The Surface calls the **Core**.
3. The Core appends an **Op** to the log. Ops are immutable. See ADR-0001.
4. The Core updates **Projections** by applying the Op.
5. The Surface reads projections and renders.
6. **Sync** is "give me every Op after sequence N". Projections never cross the
   wire - each client rebuilds its own.

The graph is never transferred as a graph. It is derived locally from ops. This
is why "fast graph sync" is not a hard problem for us.

## Modules

| Module | Owns | Status |
|---|---|---|
| `core/log` | Append, sequence, read ops. The only writer of truth. | **Done** |
| `core/projection` | Replay ops into derived state. Must be pure - see I-4. | **Done** (trait + `knowledge`) |
| `core/graph` | Concepts, typed Edges, DAG traversal, prerequisite ordering. | **Done** |
| `core/syllabus` | Syllabus Nodes, per-exam overlays, weighting. | **Done** |
| `core/fsrs` | Card scheduling, decay, review queue. | **Done** — weights unverified, see I-11 |
| `core/roadmap` | What to study next: graph + syllabus + knowledge. | **Done** |
| `core/projection/library` | Captures, triage, highlights, queue time. | **Done** |
| `core/projection/readiness` | The disclosure ladder as a rule table. | **Done** |
| `core/projection/calibrate` | The four numbers that were constants: session length, leech threshold, difficulty prior, weekly intake. Silent until the evidence exists. | **Done** — ADR-0029 |
| `core/projection/meter` | What has been spent on models, by purpose, over a rolling month. Counts; never judges. | **Done** — ADR-0030 |
| `core/projection/party` | Who else is here, and how much of the graph they may see. Holds no liveness — that is a server answer a surface caches, never an op. | **Done** — ADR-0033 |
| `core/connect` | The third door out: what an AI app the reader connected may read - **Studied** by name and standing, **Notes** as typed - each behind its own grant, and never the syllabus text. | **Done** — ADR-0089 |
| `core/brief` | The AI port: what the core tells a model about a learner, and the closed set it will accept back. | **Done**, no transport — ADR-0030 |
| `core/lexicon` | What a concept is called, and which concepts a stretch of text names. | **Done** — ADR-0026 |
| `core/prose` | What a concept *is*: the authored explanation the bundle carries, if anybody wrote one. Stored and returned; never rendered. | **Done** — ADR-0034 |
| `core/voice` | Live matching on a partial transcript, transcript cleanup, free-recall marking. | **Done** — ADR-0027 |
| `core/ingest` | OCR lines with boxes → paragraphs in reading order. | **Done** — ADR-0027 |
| `core/blocks` | Which block is which after an edit. Closes I-7. | **Done** |
| `core/search` | Finding things again: BM25 over captures and notes, exact in the index and forgiving in the query. **Vector search is deliberately not here** - it needs a model call and a network, and belongs beside this rather than instead of it. | **Done** — ADR-0063, ADR-0064 |
| `core/markdown` | Markdown into a tree of blocks: a heading owns its section, a list item is its own block, and inline formatting stays in the text. Depth is one number per line and the parent is the nearest earlier block with a smaller one. | **Done** — ADR-0050 |
| `core/sync` | Delta protocol, client cursor, conflict policy. | **Done** |
| `core/session` | Where features meet: agenda, diagnosis, forgetting, progress. | **Done** |
| `core/projection/yours` | The concepts a reader named for themselves, under `yours/` only. Names and nothing else: cards, temperature and edges come from the ops that already carry them. | **Done** — ADR-0090 |
| `core/season` | Which of the twenty-four solar terms an instant is in, from a table generated by `tools/solar-terms.py` and checked against Japan's observatory. Never a formula; `None` outside the table. | **Done** — ADR-0092 |
| `core/rest` | What a night did to the next day's recall. **Folds nothing**: nights are handed in like `Now` and never written, because sleep is refetchable and a log is forever. | **Done** — ADR-0073 |
| `core/todo` | What is waiting on the reader today: fading, asked for, due, left a week. Ordered and worded here, so both devices say the same thing. | **Done** — ADR-0068 |
| `core/projection/tasks` | What the reader means to do: a fold of `TaskSet`, `TaskDone` and `TaskDropped`. Reads no clock; which tasks are due is a question for `todo` and `day`. | **Done** — ADR-0103 |
| `core/day` | The rest of today, planned: blocks of time and the instants worth a nudge, from the routine, tasks, queue, exam and - **as arguments only** - last night's sleep and today's screen time. Never in quiet hours; nobody nudged who never said when. | **Done** — ADR-0103 |
| `core/keywords` | The words a reader listens for, cleaned, and the lines of a text that hold them - whole words, any case, a long transcript split into sentences. | **Done** — ADR-0104 |
| `core/migrate` | Version chain bringing stored ops forward. | **Done** |
| `crates/wasm` | WASM boundary. Owns the wire format, holds no logic. | **Done** |
| `crates/link` | Two of one reader's devices on one network: the typed code and which address it carries, pairing by numeric comparison, and the sealing, each answer bound to its call. Pure — no clock, no randomness, no I/O. | **Done** — ADR-0069, ADR-0190 |
| `wire/link` | The exchange itself against a `Session`: pages of ops both ways with their schema number, a cursor into each log, no echo, and no switch that stays on its device. | **Done** — ADR-0069, ADR-0190 |
| `wire/ai` | The reader's own key: a call built for Anthropic's shape or OpenAI's, the answer read and checked, and the one list of providers both surfaces offer. **Takes no key** — it names the header one goes in. | **Done** — ADR-0070 |
| `wire/sources` | What the reader adds, across the boundary: a topic of their own, a save filed against the concepts it names (at most six), what speaks of a concept, and their own topics listed. | **Done** — ADR-0090 |
| `wire/tasks` | Tasks, the day and the words across the boundary: four op builders (optional numbers the C way - a negative instant, zero minutes or an empty string is none), `day`, `tasks`, `keywords`, `keyword_hits`, `keywords_in_notes`. A line to come back to is titled here. | **Done** — ADR-0103, ADR-0104 |
| `link/lend` | A connector's copy, sealed on the phone so the host keeping it cannot read it: the slot and key from the address's secret, and the write proof. | **Done** — ADR-0089 |
| `connect/` | The connector host: an MCP server AI apps read, and the drop box the phone publishes into. A Cloudflare Worker running the extension's WASM core; decides nothing. | **Built, not deployed** — ADR-0089, `docs/runbooks/connect-an-ai-app.md` |
| `extension/` | MV3 capture UI. No logic. Files every page it saves against the syllabus (ADR-0090). | **Done** — driven in a real Chrome by `extension/test/browser.cjs` |
| `app/` | Deleted 2 Sep 2026 and rebuilt from nothing over 2-3 Sep. Seven screens, the design system, the shell and the Dart side of the FFI boundary. Driven on an Android device against the real core. | **Done** — the old one is in the zip |
| `website/` | The introduction site, saekhi.com, and the investor note at investors.saekhi.com, never linked from it. Vite and React, prerendered to plain HTML; a Cloudflare Worker routes by host and decides nothing about a reader. Not `site/`, which is the content host the app fetches from (ADR-0082). | **Built, not deployed** — `website/README.md` |
| `content/` | The syllabus. Content, not user data. | **460 concepts, 701 edges, 920 cards across 8 bundles** — GMAT quant is the seed every phone carries; the rest arrive per path from the content host (ADR-0082) |
| `server/` | Accounts, content, op relay, blobs, entitlement. | **Running** — no TLS, no rate limit, no billing |

## Boundaries that matter

- **Surfaces never touch storage directly.** Everything goes through the Core.
- **The server is a relay, not an authority.** It stores and forwards ops. It
  does not compute mastery - clients do, identically.
- **AI calls go through the server**, never from a client, so keys stay server-side
  and usage can be metered. See ADR-0004.

## Storage

- **Client:** SQLite (op log + projections). On the extension, SQLite via WASM.
- **Server:** Postgres partitioned by `user_id`, pgvector for embeddings.
- **Not a graph database.** Per-user graphs are 1k-100k nodes and fit in client
  memory. Adjacency lives in a normal table. See `DECISIONS.md`.

## TODO before first code

- [x] Op schema: 37 variants at schema 9 — see ADR-0005 and `crates/core/src/op.rs`.
- [x] Block ID generation and stability strategy — `core/blocks`, and I-7 now has tests.
- [ ] Concept ID scheme - global IDs shared across users, so they must be stable
      and content-addressed or centrally issued. Decide which.
- [ ] Sync cursor and conflict policy for the same op arriving twice.

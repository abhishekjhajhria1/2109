# Architecture

> Status: the surfaces were deleted on 2 Sep 2026 so they could be rebuilt from
> nothing, and **they were** — `app/` holds the Flutter app again. What is here
> is the Rust core, its two boundaries, the server, the browser extension, the
> app and the content.
>
> `crates/core`, `wire`, `store`, `wasm`, `ffi` and `server` are **built and
> tested** — 722 tests, green on 8 Sep 2026, with clippy silent at `-D warnings`.
> The extension is written, its three harnesses pass, and it has **never run in
> a real browser**. The Flutter app was rebuilt after the deletion and is back in
> `app/`: `flutter analyze` is clean and 57 tests pass. Earlier changes were seen
> on an Android device against the real core; **this one was not** — the content
> below was verified by tests only. The whole product is described in
> [`../WHAT-WE-ARE-BUILDING.md`](../WHAT-WE-ARE-BUILDING.md).
>
> The diagram below may still describe the deleted state; it is corrected here
> only as far as this sweep actually measured.
>
> `crates/ffi` still exports 43 C functions and still has its header. **It has
> no consumer.** Note the removed iOS export-retention test at the top of
> `crates/ffi/tests/header.rs` before building any iOS surface.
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
| Phone / desktop → core | `crates/ffi` | plain `extern "C"`, hand-written `include/brain.h` | 43 functions |
| Browser → core | `crates/wasm` | wasm-bindgen, called from a worker | — |
| Both bridges → answers | `crates/wire` | one DTO set, shared by every surface (I-9) | 51 functions |
| Answers → decisions | `Session` | the bridge asks; it never decides | — |
| Decisions → disk | `crates/store` | one op per line, JSON, appended | 28 op kinds |
| Device ↔ server | HTTP | pull after a cursor, push an outbox | 11 routes |
| Device ↔ device | LAN | unsequenced `PendingOp`s only, never a `Seq` | ADR-0012, not built |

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
| `core/brief` | The AI port: what the core tells a model about a learner, and the closed set it will accept back. | **Done**, no transport — ADR-0030 |
| `core/lexicon` | What a concept is called, and which concepts a stretch of text names. | **Done** — ADR-0026 |
| `core/prose` | What a concept *is*: the authored explanation the bundle carries, if anybody wrote one. Stored and returned; never rendered. | **Done** — ADR-0034 |
| `core/voice` | Live matching on a partial transcript, transcript cleanup, free-recall marking. | **Done** — ADR-0027 |
| `core/ingest` | OCR lines with boxes → paragraphs in reading order. | **Done** — ADR-0027 |
| `core/blocks` | Which block is which after an edit. Closes I-7. | **Done** |
| `core/search` | FTS + vector search over captures and notes. | TODO |
| `core/markdown` | Parse markdown into a *tree* of blocks. Flat paragraphs already work — see `core/blocks`. | TODO |
| `core/sync` | Delta protocol, client cursor, conflict policy. | **Done** |
| `core/session` | Where features meet: agenda, diagnosis, forgetting, progress. | **Done** |
| `core/migrate` | Version chain bringing stored ops forward. | **Done** |
| `crates/wasm` | WASM boundary. Owns the wire format, holds no logic. | **Done** |
| `extension/` | MV3 capture UI. No logic. | **Done** — unverified in a browser |
| `app/` | Deleted 2 Sep 2026 and rebuilt from nothing over 2-3 Sep. Seven screens, the design system, the shell and the Dart side of the FFI boundary. Driven on an Android device against the real core. | **Done** — the old one is in the zip |
| `content/` | The syllabus. Content, not user data. | **49 concepts, 92 cards, 3 exams** — the GMAT/GRE/CAT quant spine |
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

- [x] Op schema: 28 variants — see ADR-0005 and `crates/core/src/op.rs`.
- [x] Block ID generation and stability strategy — `core/blocks`, and I-7 now has tests.
- [ ] Concept ID scheme - global IDs shared across users, so they must be stable
      and content-addressed or centrally issued. Decide which.
- [ ] Sync cursor and conflict policy for the same op arriving twice.

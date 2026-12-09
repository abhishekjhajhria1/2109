# What we are building

Everything this project is, in one file, written so that it survives a fresh
start. If the repository were deleted tomorrow, this document plus
`content/gmat-quant.json` is what you would want back.

Written 2 Sep 2026 against the code as it actually stands, not as the docs
claim. Where the two disagreed, the code won and the disagreement is noted.

Working name: **Constellation**. Not settled. **Since 28 Oct 2026 the name
is Saekhi** (ADR-0144).

> **Update, 30 Oct 2026 - where Saekhi is headed.** Part 0 is rewritten to
> say it. What Saekhi has and does not have yet is
> `docs/feature-ledger.md` §2 and §3; the order of work is the plan,
> `docs/plans/2026-10-19-the-plan.md` (Part 3, then Part 5). Parts 1 to 14
> below are the record of how the product and the code got here, kept as
> written: where they describe the product as a second brain for GMAT, GRE
> and CAT, that was the start, and its engine is now the half of Saekhi that
> helps a person improve.

> **Update, 2 Sep 2026 — the surfaces were deleted after this was written.**
> The Flutter app, the design system, `docs/phone.md`, `docs/prototypes/`,
> `design/`, seven app/design ADRs and six app-only skills are gone from the
> repository and live in `../constellation-surfaces-removed-2026-09-02.zip`.
> What is left is the Rust core, its two boundaries, the server, the browser
> extension and the content.
>
> **Nothing in this document was rewritten to hide that.** Parts 9, 10 and 11
> describe surfaces that no longer exist, on purpose: they are the specification
> to rebuild from, and they are now the only full record of the design. Part 14
> says what is actually on disk today.

---

## Part 0 — The one paragraph

**Saekhi is a personal assistant on your phone.** It takes care of the
day: it catches what comes at you from every app, plans the day around what
is due and how you are, reminds you at the right moment, and keeps up when
things change. And it helps you do your best and keep improving: what you
learn comes back just before you would forget it, roadmaps take you toward
an exam, a job or a skill, and a map shows what you know. **The two halves
are equal partners** (the owner, 28 Oct 2026). Students first; then young
professionals; then anyone with a full day. Everything runs on the phone,
works offline, and reads nothing the person has not turned on.

The owner's words for it, 20-30 Oct 2026: *"Whole life assistant but it
starts with making people smarter from day one"*; *"help user do things
even with unorganised schedule"*; *"plan users day"* and *"remind users of
things that user had to do"*; *"guides user for maximum output and help
users achieve there goal"*; *"boost students performance and ... help them
improve"*.

**The owner's examples are examples.** Alfred and Jarvis, a butler, the
education royal families give their children, the unorganized life, the
campus market: each was given to show what Saekhi should feel like or do,
and none of them is the product, a new direction or a pivot. The direction
has been the same since 20 Oct 2026. What each example stands for is in the
`founder-advisor` skill.

**What it still lacks** for that promise, in order of how much it matters:
re-planning the day when one thing moves, saying what can wait, goals with a
plan the right size, and the timetable arriving by itself - then the rest in
`docs/feature-ledger.md` §3.

<details><summary>Part 0 as written on 2 Sep 2026, where the code started</summary>

A second brain and learning roadmap for people preparing for GMAT, GRE or CAT
(UPSC later). It captures what you read, maps it onto an exam syllabus, and
tells you what to study and when. **The differentiator is that it models the
learner, not just the library.** Obsidian knows a note exists. This knows
whether you understood it, whether you are forgetting it, and what it depends
on. Every concept carries a state — unlit, seen, encoded, recalled, cooling,
blocked — and once that number exists, the graph, the roadmap, the reminders
and the review queue stop being separate features and become four views of one
underlying thing.

</details>

---

## Part 1 — The product

### The wedge

Obsidian stores knowledge and has no model of the learner. Anki models memory
and has no model of a syllabus. Neither can say that you are not failing Bayes'
Theorem — you never learned conditional probability. That sentence is the
product. It is computable from a prerequisite DAG plus per-concept memory
state, and nothing on the market computes it.

**How it is described to the world: a second brain** (ADR-0071). Everything
inside — roadmaps, review, the map, the diagnosis — is reached by using it, and
none of it is hidden from a reader or advertised at them.

### Who it is for, first

College students preparing for **GMAT / GRE / CAT**. Specifically people who
would benefit from Obsidian but either have not found it or find it too heavy.
UPSC is later and deliberately so — it needs a current-affairs editorial
pipeline, which is an operation, not a software feature.

### The three acts, and the test each must pass

The product starts narrow on purpose. Everything in acts two and three is
already built in the core; none of it is mentioned on day one.

| Act | What it is | Passes when |
|---|---|---|
| One | A guide to an exam | Somebody who opens it on day one and never returns still got a straight answer about what to study |
| Two | A second brain | The map is worth opening on a day nothing is due |
| Three | Something in your life | It is useful without being opened — the shade tile, the widget, the one notification |

### The second life

**The app must not die when the exam does.** Once someone stops preparing, the
value moves to the map they built and to what can be said across it. The shape
of that is **How Things Work** (ADR-0013), after Macaulay's book: principles
rather than topics, cross-references as the payload, openable anywhere with no
chapter one — and every principle drawn at *this reader's* temperature, so the
same page reads differently to two people. Reading it lights stars, so
curiosity keeps feeding the same second brain.

There is no authored prose anywhere in it. **The graph is the article.** A
Workings page is a query.

This is also the reason storage is not end-to-end encrypted by default: an
assistant that cannot read the corpus cannot do any of it. That trade is stated
out loud rather than hidden (ADR-0011 §4).

### The design principle

**Over-engineered substrate, deliberately minimal surface.** Features unlock on
*detected need*, never on time or usage milestones. Fifty notes with zero links
→ offer linking, once, in context. Power users get one switch that turns
everything on.

### What this product refuses, permanently

Product rules, not preferences. Each is enforced somewhere in code or in a
test, and each has cost something to hold.

- **No streaks.** Nothing that can be broken, nothing that punishes a day off.
- **No badges, ranks, levels, scores or leaderboards.** The moment two numbers
  sit next to one another, one of them is losing.
- **No countdown.** The exam view is a *floor* — what you hold now, and what
  you would still hold on the day assuming no further study — never a forecast
  and never a prediction about the person (I-30).
- **No daily nag.** At most one interruption a day, and only when the companion
  has evidence worth spending it on.
- **No badge count on the app icon.**
- **Nothing drawn locked.** A feature that has not arrived is not in the widget
  tree at all. There is no list of what you cannot have (ADR-0028).
- **No ambient capture.** Nothing is recorded without an explicit user action.

  **Read the next paragraph before quoting this line**, because since
  20 Sep 2026 it is narrower than it sounds. ADR-0080 lets the app *notice* a
  screenshot taken anywhere on the phone, behind its own grant, and offer to
  keep it. The refusal survives because it says **recorded**: the image is not
  opened, read, hashed or written until the reader taps Keep, and one they
  ignore leaves no trace anywhere. The honest summary is now *reads nothing
  without a recorded grant, and records nothing without a tap* — which is
  weaker than what this line used to promise, and is the price of the feature.
  Anything that reads a caught item before the tap breaks the rule outright.

  **Superseded on Android, 23 Sep 2026 (ADR-0083):** the screenshot watcher
  is gone. A screenshot reaches Saekhi only because the reader shared it, as a
  message is shared - *Keep in Saekhi* sits in the share sheet's first row -
  because Play grants the all-photos permission to photo-core apps only. The
  only whole-phone reach left is the clipboard, read when the reader opens the
  app. The iOS half is an extension whose target is not made yet.
- **No signal read without a recorded grant.** Consent is itself an op
  (`WatchingAllowed`, `ObservingAllowed`, `AdaptingAllowed`, `CatchingAllowed`),
  so it defaults to off, can be withdrawn, and is auditable a year later. **Per
  source, never folded**: a grant must never widen under somebody who is not
  looking, which is why allowing screenshots does not allow the clipboard.

### Business model

Free tier metered off the op log, then paid to go deeper. The app works
completely with the AI switched off — scheduling, the map, the roadmap and
review are local and always will be. Metering rides on `AiCallMade` ops, so the
free tier is a fold over the log rather than a billing system.

**Entitlement is server-side and is never an op.** The log is client-writable
by design, so a `TierChanged` op would have been a free upgrade for anybody who
read the schema. It is the one fact about a reader the reader must not be able
to assert.

### Milestones

| | | |
|---|---|---|
| **M1 — Capture** | ~4 weeks | Extension + Rust core (WASM) + local storage + a minimal web view where the library and graph visibly self-assemble as you save. Free, no account, no server. Useful standalone. Top of funnel. |
| **M2 — Prepare** | ~8–10 weeks after M1 | Account + sync + Flutter mobile + GMAT/GRE/CAT roadmaps + FSRS review. The paid product and the real GTM. |
| **M3 — Later** | | UPSC, richer editing, ambient logging. |

Estimates are rough. The ordering is the point.

---

## Part 2 — The five rules that explain the whole codebase

1. **The op log is append-only.** Never mutate or delete an op. Corrections are
   new ops. Sync, undo, analytics and the learning model all depend on this.
2. **Derived state is never authoritative.** Mastery, the graph, the roadmap
   and the search indexes are all computed from ops. If you cannot delete a
   projection and rebuild it identically from the log, it is a bug.
3. **The Rust core owns all logic. UI layers own none.** Three surfaces consume
   that core and they must agree exactly. A scheduling rule in Dart or
   TypeScript is in the wrong place.
4. **Nothing is captured without an explicit user action.** A trust commitment,
   not a preference.
5. **A schema change requires an ADR.** No exceptions.

Two corollaries that catch people:

- **Replay must be pure.** `Projection::apply` receives no clock. Ops carry
  their own timestamps; elapsed time is derived from the log, never observed.
  Anything needing *now* takes a `Now`, which makes it a Query and forbids it
  during replay. `clippy.toml` denies `SystemTime`, `Instant`, `HashMap` and
  `HashSet` inside the core, each with the reason in the error message. If
  replay is impure, mastery drifts silently and nobody ever reports it.
- **A budget is counted in steps, never milliseconds.** A time-boxed optimiser
  gives a fast phone and a slow phone different answers from the same log,
  which is two devices disagreeing about what is due.

---

## Part 3 — The vocabulary

Half of these sound interchangeable in English and are strictly distinct here.
Using the wrong one produces code that compiles, passes review, and is wrong.

### What the user brings in

- **Capture** — raw source material explicitly saved: a clipped article, a
  video, a highlighted selection, a PDF. **Immutable.** We never edit one; it
  is a record of what the world said. Annotations point at it.
- **Item** — a Capture as it appears in the queue, with triage state (inbox /
  later / archived) and estimated time. One Capture, one Item. "Item" is the
  queue-facing view; "Capture" the content-facing one.
- **Highlight** — a user-marked range inside a Capture, with an anchor that
  survives re-rendering.

### What the user writes

- **Note** — a user-authored markdown document. Editable, versioned through ops.
- **Block** — an individually addressable unit inside a Note or Capture, with a
  **stable ID** that survives edits to surrounding blocks. Cards and Highlights
  anchor to Blocks. Not a synonym for "paragraph".

### Knowledge

- **Concept** — a unit of knowledge, **exam-agnostic**. There is exactly one
  "Time, Speed & Distance" in the system. Concepts are the nodes of the DAG.
- **Edge** — a *typed* relation: `requires`, `part-of`, `example-of`,
  `contradicts`. An untyped "these are related" link is not an Edge — that is
  what made Obsidian's graph useless. Only `requires` constrains learning order.
- **Syllabus Node** — an exam-specific overlay *onto* a Concept: in scope for
  GMAT? what weight? what formats? what PYQ frequency? One Concept can carry
  Syllabus Nodes for GMAT, GRE and CAT at once. **A Syllabus Node is not a
  Concept.** This distinction is the entire reason three exams cost ~1.3× one
  rather than 3×.
- **Workings** — one Concept's page: what it stands on, what it is made of,
  what illustrates it, and what else runs on the same principles — all drawn at
  this reader's temperature. A query, not content.
- **Gap** — a principle a Workings page stands on that this reader does not
  hold. **Named, never a gate**: the page renders in full and says which part
  will not land yet. Deliberately the same test as `missing_prerequisites`, so
  the explainer and the review diagnosis can never tell two different stories
  about one hole.

### Learning state

- **Card** — one review item, anchored to a Concept and usually a Block.
- **Review** — one attempt at a Card, with a grade. An op. Never deleted.
- **Mastery** — derived, per-user, per-Concept. Never stored as truth.
- **Decay** — the FSRS prediction that the user has forgotten something.
- **Roadmap** — this user's ordered traversal of the DAG, filtered by chosen
  exams and ordered by what unlocks the most. **Not** the Syllabus: the
  Syllabus is the exam's fixed content, the Roadmap is this person's path.

### The companion

- **Companion** — the tier that decides *what is worth saying and when*, over a
  core that decides what is true. It computes nothing about knowledge itself.
- **Notice** — one observation **carrying the evidence that produced it**:
  `KnownButSlow { concept, pace_ms, typical_ms }`, never a bare sentence. If
  you cannot write the query, it is an opinion, and the companion does not have
  opinions. Made once, ever — recorded as `NoticeShown`.
- **Tone** — `plain`, `warm`, `roast`. The user's choice, recorded, never
  inferred. **Tone changes only the wording**, never which Notice fires and
  never what is true. That separation is the whole reason a sharp voice is safe.
- **Routine** — when the user said they mean to work. It is the entire basis of
  the companion's right to speak first; with no Routine it waits to be opened.
- **Archetype** — `Magpie`, `Crammer`, `Steady`, `Deliberate`. **Derived, never
  stored**, because it is a reading of behaviour that must change when the
  behaviour does. It shapes what is offered, never what is true.
- **Fit** — fitting the forgetting curve's shape to one person's own history.
  The one thing in the system that genuinely gets better with use.
- **Rapport** — `New`, `Familiar`, `Known`, counted in **days they actually
  showed up**, never days since install. An *honesty* gate: a Notice above
  `New` is one whose evidence cannot exist for a stranger. Nobody has a best
  hour after four reviews.
- **Plan** — the answer to "what should I do with the next N minutes": at most
  four suggestions, best first, nothing that does not fit, at most one of each
  kind. A list of everything that fits is not a Plan.

### The party

- **Party** — the people a reader has pinned. Uncapped, **alphabetical and
  nothing else**, absent from the screen entirely when empty. No total, no rank.
- **Partner** — one person, held as an id and *the name this reader calls
  them*. The name rides on the op rather than being fetched, so the row still
  draws with the server unreachable.
- **Peer** — a *device* that trades ops directly with another on the same
  network. **Not a Partner.** One of your own phones is a Peer and never a
  Partner. Getting these two words the wrong way round produces code that
  authenticates a person and trusts a device.
- **Liveness** — whether a Partner showed up, to **day resolution and no
  finer**. A server answer a surface caches. Not an op, not a projection, not
  on disk.
- **Grain** — how much of your graph the Party may see: `nothing`, `shape`,
  `warmth`. One switch for everyone; the per-person control is removing the
  person. The default is the **absence** of the op.

### The machinery

- **Op** — one immutable, append-only entry. The atomic unit of change *and* of
  sync.
- **Op Log** — the per-user, ordered, monotonically-sequenced sequence of Ops.
  The single source of truth. Sync is "give me every Op after sequence N".
- **Projection** — any derived structure built by replaying the log. Disposable
  by definition.
- **Core** — the Rust library holding all logic, compiled three ways.
- **Surface** — a UI layer. Surfaces render and collect input. They decide
  nothing.

### Words we deliberately do not use

"Atom" (banned, ambiguous). Bare "node" (say Concept or Syllabus Node).
"Document" (say Note or Capture). "Event" (say Op). "Nudge" or "reminder" for
what the companion says (say Notice — a nudge is something an app does *at*
you). "Tracking" for the idle signal (we do not track). "Explainer" or
"article" for a Workings page. "Topic". "Friend", "following", "connection"
(say Partner). "Streak", "activity", "online" for Liveness. "Leaderboard",
"score", "progress vs."

---

## Part 4 — The architecture

### The shape

```
                    ┌──────────────────────────────┐
                    │        RUST CORE             │
                    │  all logic lives here        │
                    │                              │
                    │  oplog · projection · graph  │
                    │  fsrs  · syllabus   · roadmap│
                    │  lexicon · voice · ingest    │
                    │  blocks · sync · migrate     │
                    │  brief · archive · calibrate │
                    └───┬────────┬────────────┬────┘
                        │        │            │
                     WASM      FFI          native
                        │        │            │
              ┌─────────▼──┐ ┌───▼──────┐ ┌───▼───────┐
              │ Extension  │ │ Flutter  │ │  Server   │
              │ (TS, MV3)  │ │ 5 platf. │ │ (tiny_http)│
              └────────────┘ └──────────┘ └─────┬─────┘
                                                │
                                        append-only files
                                        one per user
```

### The seams, and exactly what crosses each

Every boundary carries a **JSON string**. Nothing carries an object, and nothing
on the far side of a seam holds a decision.

| Seam | Crate | Shape | Size |
|---|---|---|---|
| Phone / desktop → core | `crates/ffi` | plain `extern "C"`, hand-written `include/brain.h` | 43 functions |
| Browser → core | `crates/wasm` | wasm-bindgen, called from a worker | — |
| Both bridges → answers | `crates/wire` | one DTO set shared by every surface (I-9) | 80 public functions |
| Answers → decisions | `Session` | the bridge asks; it never decides | — |
| Decisions → disk | `crates/store` | one op per line, JSON, appended | 35 op kinds |
| Device ↔ server | HTTP | pull after a cursor, push an outbox | 11 routes |
| Device ↔ device | LAN | unsequenced `PendingOp`s only, never a `Seq` | ADR-0012, not built |

A bridge function that is more than one `brain_wire::` call, or a wire function
that is more than one `session.*` call plus a struct, means the missing
composition belongs one layer down.

**One wire format, two adapters** (ADR-0019). `brain-wasm` used to own the DTOs,
which meant a second surface was either a duplicated DTO set or wasm-bindgen
inside an iOS binary. The format moved to `crates/wire`, and
`the_c_and_wasm_boundaries_return_identical_bytes` compares the actual bytes out
of each. I-9 stopped being a promise.

### Data flow

1. A user does something on a **Surface**.
2. The Surface calls the **Core**.
3. The Core appends an **Op**. Ops are immutable.
4. The Core updates **Projections** by applying the Op.
5. The Surface reads projections and renders.
6. **Sync** is "give me every Op after sequence N". Projections never cross the
   wire — each client rebuilds its own.

The graph is never transferred as a graph. It is derived locally from ops. This
is why "fast graph sync" is not a hard problem for us.

### Modules, and what each owns

| Module | Owns |
|---|---|
| `core/log` | Append, sequence, read. The only writer of truth. |
| `core/projection` | Replay ops into derived state. Must be pure (I-4). |
| `core/graph` | Concepts, typed Edges, DAG traversal, prerequisite ordering. |
| `core/syllabus` | Syllabus Nodes, per-exam overlays, weighting. |
| `core/fsrs` | Card scheduling, decay, review queue, the per-user fit. |
| `core/roadmap` | What to study next: graph + syllabus + knowledge. |
| `core/projection/knowledge` | Per-concept memory state. The number everything else is a view of. |
| `core/projection/library` | Captures, triage, highlights, queue time. |
| `core/projection/readiness` | The disclosure ladder, as a rule table. |
| `core/projection/calibrate` | The four numbers that used to be constants. Silent until evidence exists. |
| `core/projection/companion` | What is worth saying and when. |
| `core/projection/meter` | What has been spent on models, by purpose, over a rolling month. Counts; never judges. |
| `core/projection/party` | Who else is here, and how much of the graph they may see. Holds no liveness. |
| `core/brief` | The AI port: what the core tells a model, and the closed set it will accept back. |
| `core/lexicon` | What a concept is called, and which concepts a stretch of text names. |
| `core/voice` | Live matching on a partial transcript, cleanup, free-recall marking. |
| `core/ingest` | OCR lines with boxes → paragraphs in reading order. |
| `core/blocks` | Which block is which after an edit (I-7). |
| `core/session` | Where features meet: agenda, diagnosis, forgetting, progress, outlook. |
| `core/migrate` | Version chain bringing stored ops forward. |
| `core/sync` | Delta protocol, client cursor, conflict policy. |
| `core/archive` | Export and import. Plain JSON, readable without our code. |
| `core/search` | The inverted index over notes, captures (titles and, since ADR-0115, their words) and highlights, with typo tolerance and the words that set one text apart from the rest (ADR-0063, ADR-0115). No vector search. |
| `core/page` | A saved page's HTML read into its words: the article, never the navigation (ADR-0115). |
| `core/intentions` | What the reader said they would do, read into a task's title and times; which lines of a note say so (ADR-0116). |
| `core/markdown` | Parse markdown into a *tree* of blocks. **Not built** — flat paragraphs already work. |

### Boundaries that matter

- **Surfaces never touch storage directly.** Everything goes through the Core.
- **The server is a relay, not an authority.** It stores and forwards ops. It
  does not compute mastery — clients do, identically.
- **AI calls go through the server**, never from a client, so keys stay
  server-side and usage can be metered (ADR-0004).
- **The core never calls out.** A network call inside `brain-core` would be
  worse than the `SystemTime` the lints already deny.

### Storage

- **Client:** the op log as JSON Lines on disk (`files/ops.jsonl`, mode 0600 on
  Android); IndexedDB in the extension; projections held in the core in memory.
- **Server:** one append-only file per user under `root/logs`, via
  `brain-store`. **Not Postgres** — ADR-0020 reversed the earlier choice.
  Postgres remains the answer when one process is not enough, and the
  conformance suite is how it gets proved equivalent.
- **Not a graph database.** Per-user graphs are 1k–100k nodes and fit in client
  memory. Adjacency lives in a normal table. Layout is computed client-side.

### Stack decisions, settled

| | |
|---|---|
| Core | Rust. `brain-core` (lib `brain_core`) — **not** `core`, which collides with the built-in. |
| App | Flutter, `WidgetsApp` not `MaterialApp` (Material arrives carrying a brand colour). Windows / macOS / Linux / iOS / Android. |
| Bridge | Plain C ABI with a hand-written header — **not** `flutter_rust_bridge` in the end. |
| Extension | MV3, TypeScript/plain ES modules. Forced: Flutter cannot build extensions. |
| Extension build | **No bundler, no npm install.** Plain ES modules; the only compiled artefact is the WASM core. |
| Extension storage | IndexedDB holds the op log; the WASM core holds projections; the service worker replays the log on every wake. |
| Server | Rust, `tiny_http`, append-only files. |
| Accounts | Argon2id passwords, opaque session tokens stored hashed, one append-only file. The user id is a random `u_…`, never the email. |
| Editor | **Tiered.** T1 (M1–M2): plain markdown `TextField` + `flutter_markdown`. T2 (M3): `appflowy_editor` if block editing is demanded. T3 (maybe never): CodeMirror in a WebView. `super_editor` rejected — flat document model, no nesting. |
| Sync | Delta pull by sequence number. **No CRDTs in v1.** The server assigns every sequence number; clients hold an outbox of unsequenced ops, which removes seq conflicts entirely. |
| Imports | Pocket / Raindrop / Instapaper. Simple export formats, ~2–3 days, and Pocket's shutdown left a large audience with exportable libraries and nowhere to land. |

---

## Part 5 — The data model

### The op schema

A closed, typed `OpKind` enum. **35 variants** at schema v8. The hardest thing
in the project to change later — every projection, the sync protocol and the
on-disk format depend on it.

| Group | Variants |
|---|---|
| Capture | `CaptureSaved`, `CaptureTriaged`, `HighlightAdded`, `HighlightRemoved` |
| Authoring | `NoteCreated`, `NoteTitled`, `BlockUpserted`, `BlockRemoved` |
| Knowledge | `ConceptTouched`, `EdgeAsserted`, `EdgeRetracted` |
| Review | `CardCreated`, `CardReviewed`, `CardSuspended` |
| Goals | `ExamChosen`, `ExamDropped`, `GoalSet` |
| Disclosure | `FeatureOffered`, `FeatureDismissed`, `FeatureEnabled` |
| Companion | `RoutineSet`, `ToneChosen`, `WatchingAllowed`, `ObservingAllowed`, `AdaptingAllowed`, `SuggestionFollowed`, `NoticeShown` |
| Party | `PartnerPinned`, `PartnerReleased`, `SharingAllowed` |
| Sessions | `SessionStarted`, `SessionEnded`, `PlaceVisited`, `ReviewLeft` |
| Metering | `AiCallMade` |

Rules the enum enforces structurally:

- **Every variant is categorised** — `OpKind::category` matches with no
  wildcard arm, so a new variant cannot compile until it has been placed (I-15).
- **`CaptureSaved` carries `words`.** Reading time is derived at 220 wpm rather
  than stored (ADR-0006), because the interface promises it in two places and it
  is not otherwise computable from the log.
- **There is no `PartnerSeen` op** and there will not be one. A fact about
  somebody else has no business being permanent in your log or your archive
  export, with no way for them to withdraw it (ADR-0033 §1).
- **There is no `TierChanged` op.** Entitlement is server-side.
- **There is no `ReminderSet` op.** What a user wants reminding *of* turned out
  to be answerable from the log already, so the op records when they are willing
  to be spoken to (`RoutineSet`) instead of what to say.
- **There is no `ParamsFitted` op and no fit cache.** Observations are collected
  during the fold, the fit is a query, and applying it is a rebuild. Nothing
  derived goes into the log.
- **Archetype is not an op.** It is a reading of behaviour, not a fact.

### Concept identity

Curated concepts use namespaced slugs — `quant/arithmetic/ratio-proportion`.
User concepts use ULIDs. Both are interned to dense indices inside graph
algorithms only.

**Still open:** whether global concept IDs are content-addressed or centrally
issued. They are shared across users, so they must be stable.

### Schema evolution

Two kinds of version bump, and the distinction is load-bearing (ADR-0014):

- A **rewriting** step changes stored ops and is load-bearing.
- A **widening** step adds a variant or a field and **touches nothing** — old
  ops decode unchanged.

Old logs migrate forward automatically. A log from a *newer* build is refused
rather than guessed at. The chain must be contiguous and reach
`SCHEMA_VERSION` (I-16), and every step must be idempotent (I-17).

### The archive

Export and import, `crates/core/src/archive.rs`. Plain JSON, readable with
`serde_json` alone and no code of ours (I-28). **Import merges and never
replaces** (I-27), so restore, cross-device merge and re-importing the same file
are one code path.

Still missing underneath it: no automatic backup — a user who never presses the
button still has exactly one copy — and export is a single-shot call linear in
the size of the log.

---

## Part 6 — The learning model

### FSRS-6, pinned

**FSRS-6** (21 weights), not SM-2 and not FSRS-5. FSRS-7 has no fitted
production default anywhere yet. Pinned against `open-spaced-repetition/fsrs-rs`
reference vectors — eight vectors across two parameter sets (I-11).

The pinning found **three divergences and one missing formula** that no
structural test could have caught:

| What was wrong | Effect |
|---|---|
| Post-lapse stability capped at `S` rather than `S / e^(w17·w18)` | Forgetting a card could cost nothing at all |
| Mean reversion pulled towards a *clamped* `D0(Easy)` | With fitted defaults `D0(Easy)` is about **−4.8**; clamping it to 1.0 weakened every difficulty update in the system |
| `w[17]` and `w[18]` declared and never read | The two weights above were dead, which is what hid the first bug |
| No same-day formula at all | Under the long-term formula alone, a review at zero elapsed time has R = 1, the spacing term collapses to zero, and stability comes out **exactly unchanged**. Failing a card and relearning it in the same sitting taught the model nothing — and for exam prep that is the main path, not an edge case. |

A trap worth keeping: `fsrs-rs`'s own `test_next_states` builds its scheduler
from a test-local `PARAMETERS` constant, **not** `DEFAULT_PARAMETERS`. Checking
FSRS-6 defaults against FSRS-5 numbers looks exactly like a transcription bug in
your own code and is not one. Both sets are kept and run, so a weight index that
happens to look right under one curve has to be right under both.

### The per-user fit

`Params::fit_shape`, `Session::refit` (ADR-0017). Fits the **shape of the
forgetting curve** — `w[20]`, the one weight FSRS-6 added for it — to one
person's own review history.

- Deterministic, on-device, no model call.
- **Grid search, not gradient descent**, and counted in steps, not milliseconds
  (I-24).
- Iterative: each rebuild changes the stabilities the next fit sees.
- **Never worse calibrated than the population default**, and still pins
  `R = 0.9` at `elapsed == stability` (I-25).

**The other twenty weights are still the population average** and need a real
optimiser under the same step-budget rule. That is the single biggest remaining
model win.

### The four calibrations (ADR-0029)

Four numbers that were previously constants, now deterministic folds over the
log:

1. New-concept pacing (weekly intake)
2. Session length
3. Personal difficulty prior
4. Leech threshold

**Each is silent until its evidence exists** (I-29). Most readers see nothing
from them for months, and a surface must draw the *absence* rather than a
default. Two of the tests assert the absence of a finding, which is the half a
threshold gets dangerously wrong.

`difficulty_prior` is computed and **deliberately not yet consumed**: feeding it
into `Params::initial_state` changes every new card's schedule, and that needs a
measurement that it beats the population prior before it ships.

### The evidence gate

The rule under all of this: **a personalisation must be proved to beat the
population default before it ships.** A bad schedule is invisible for weeks and
then irreversible.

### The exam outlook, which is not a forecast

`Session::outlook` reads only `Knowledge::recall` at two instants plus the
syllabus scope. It assumes **no future study**, so no number in it is a
prediction about the person (I-30). `OutlookDto` has no score field. An exam
already sat stops generating bad news.

This is the anti-countdown: it says what you hold now and what you would still
hold on the day if you did nothing, which is a floor, not a threat.

---

## Part 7 — The companion

The tier that decides what is worth saying and when. **It already works with no
model attached** (ADR-0015) — the core computes the observation and writes the
sentence in three tones. A model's only job would be to make that sentence sound
more like someone. It is the cheapest call in the system, it is purely cosmetic,
and nothing breaks when it does not happen. Every other AI feature should copy
that pattern.

### The rules, enforced by tests

- **At most one notice at a time, and never twice** (I-19). `NoticeShown` is
  written the moment it is said.
- **Tone changes the wording and never which notice fires** (I-21). `Tone`
  reaches only `Notice::say`, never `Companion::notice`.
- **Every notice has copy in every tone** (I-22) — which also proves the app is
  articulate with no model involved.
- **Every notice gated on rapport is one whose evidence cannot exist for a
  stranger** (I-23). The test runs every gated cue against a nearly-empty log
  and requires silence.
- **Activity signals are never used without a recorded grant, and the grant can
  be withdrawn** (I-20). `Companion::may_watch` is the only reader and defaults
  to false.

### The one interruption

At most one notification a day, and only once there is evidence worth spending
it on. `RoutineSet` is the entire basis of the right to speak first.

### What is weak about it

- **The repertoire is eleven entries and its ordering is a guess.** Precedence
  in `REPERTOIRE` is judgement, not evidence. `SuggestionFollowed` measures
  which *plan steps* land; nothing measures which *notices* do — deliberately,
  since a "was this helpful?" prompt is its own kind of nagging. This leaves the
  ordering the least-defended thing in the tier.
- **Rapport is a global gate, not a per-notice one.** Someone with 300 reviews
  over 5 active days stays `New`, so `BestHour` says nothing even though the
  reviews would support it. Accepted for now: showing up is part of what makes a
  pattern real, and the alternative is a per-notice sufficiency rule nobody can
  read in one screen.

---

## Part 8 — The AI rails

Settled by ADR-0004: **hosted Claude API, not self-hosted.** Self-hosting is
roughly 20× more expensive at our scale. Haiku for interactive work, Opus for
one-time content generation, the Batch API for anything non-interactive, prompt
caching for syllabus context.

### The shape of the port (ADR-0030)

**A brief out, a proposal back, and nothing else.**

- **The assistant is fed the projection, not the corpus.** A prompt is the
  learner state — temperature, recall, lapses, prerequisites, verdict — which is
  about eighty tokens, is cacheable, and lets it say the one thing a generic
  chatbot structurally cannot: *"you are not failing Bayes, you never learned
  conditional probability."* That sentence comes from `Session::diagnose`, which
  already exists.
- **A brief carries learner state and no captured content and no identity**
  (I-33). One function, `Session::brief`, decides what leaves the device, and
  the test searches the serialised brief for the fields deliberately left out.
- **Nothing a model returns reaches the log without existing ids and an explicit
  confirmation** (I-31). `Proposed::check` refuses a concept id absent from the
  graph whether it was hallucinated, injected, or simply wrong.
  `Proposed::into_op` requires a `Confirmed` and returns an `OpKind`, never an
  `Op`, so `Session::record` still mints the position.
- **Text from outside the user's own typing cannot become an instruction**
  (I-32). `brief::Untrusted` has no `Display`, no `Deref` and no `AsRef<str>` —
  the characters are reachable only through `fenced`, which truncates against
  displacement and defuses the characters that would close the tag.

The real defence is `Proposed::check`, not the fence. The fence lowers the odds;
the closed set is what makes injection uninteresting.

### The reader's own key (ADR-0070)

ADR-0004 chose a hosted API and assumed *our* key — which brings a relay server,
accounts, billing and enforcement with it, none of which exists. **So the first
transport is the reader's own key**, and it needs none of that: a student can
create a Gemini key with no card, or an OpenRouter key with free models.

The core builds a complete request — address, headers, body — **except the key**,
and names the header the key goes in. The surface sets that one header and opens
the socket. **No function on any boundary takes a key** (I-52), so one cannot
reach the log, an archive or an error message through the core. A key is refused
before a request exists if it would cross plain http to anywhere but this machine
or this network (I-53).

Two dialects cover almost everyone: Anthropic's Messages API and OpenAI's chat
completions, which OpenAI, OpenRouter, Groq, a local Ollama and Gemini all speak.
A provider is therefore a row in a table, and **our own model, when it exists, is
one more row.**

The first two calls: **explain a concept**, leaning only on what the reader
already holds and naming the prerequisite to learn first; and **a note on
something saved**, for when it comes up as a task — grounded by the lexicon
reading the capture's title against the syllabus, and told plainly that only the
title and address exist, because the text was never kept.

### Metering

`projection::meter::Meter` folds `AiCallMade` into calls and tokens, per
purpose, over a rolling 31 days. `Session::may_call` answers whether another one
is inside an allowance. **The allowance is an argument, not an op.** The
client's count is a courtesy so a surface can grey out a button; **the server is
the enforcement point** and does not enforce it yet.

### Build order for AI features

1. Draft a card from a highlight — batch API, user edits before it saves.
2. Explain something using only concepts already mastered.
3. Grade free recall — on-device match first, model only if the tier allows.
4. Extend the concept DAG — one-time, Opus, human-reviewed, not a per-user cost.

When the free tier runs out the app keeps working.

### Where a model does not belong

- Concept matching against prose. `core/lexicon` does it deterministically, and
  a **near miss is a suggestion for the content bundle, never a match**
  (ADR-0031, I-34) — a separate return type from a separate call, so the two can
  never be confused.
- Perception at the edge, meaning in the core (ADR-0027): the platform
  recogniser and the platform OCR produce text; every decision about what that
  text *means* happens in Rust.

---

## Part 9 — The surfaces

### The browser extension (first surface, M1)

MV3, plain ES modules, no bundler, no `npm install`. The only compiled artefact
is the WASM core. IndexedDB holds the op log; the core holds the projections;
the service worker replays the log on every wake.

What it does: capture a page, capture a selection, highlight, triage, review,
and the Workings surface (press any star on the map or any concept name on a
page). Plus the companion pane.

MV3 constraints that shaped it, found by audit so nobody rediscovers them:

- Chrome kills the service worker after **30 seconds** idle. `setTimeout` and
  `setInterval` do not survive it.
- `chrome.alarms` is the only timer that does, and will not fire more often than
  **once every 30 seconds**.
- Alarm listeners must be registered **synchronously at the top level**.
  Registering after an `await` misses the event on a cold start, which is most
  of them.
- The manifest is checked against the code by `extension/test/wiring.cjs`, which
  needs no build and no browser. Permissions, web-accessible resources and
  import paths all fail silently in Chrome otherwise.

The reminder design that came out of this: one repeating alarm asking the core
what is due — no per-reminder alarms, since the log already holds the state and
the worker rebuilds on every wake anyway.

### The phone (the product)

Flutter. `WidgetsApp`, not `MaterialApp`. Nine screens under `app/lib/screens/`.
Only `lib/core/brain.dart` touches `dart:ffi`.

**Four destinations, and Library is not one of them:**

| # | Destination | For | Arrives |
|---|---|---|---|
| 1 | **Today** | What to do right now | day one |
| 2 | **Path** | The syllabus as an ordered spine | act two |
| 3 | **Map** | What you know, as a sky | day one (ADR-0071) |
| 4 | **You** | The person: standing, what arrived, who is with you, switches | day one |

Review is a **mode, not a destination** — full-bleed, no navbar. Library appears
**as a row on Today when the inbox has contents**, and lives in You when it does
not: an inbox tab with a zero on it is a chore you were given.

**What You holds, in order — and the order is the argument:** your standing
(days shown up, archetype) → your sky (census, style picker) → what arrived
(the receipt, newest first, with its true reason, then one *turn everything on
now*) → studying with you (the party) → library (when the inbox is empty) →
voice, routine, exams, export.

**You must never grow** a level, a rank, a score, a badge shelf, or a comparison
against another person.

### Progressive disclosure, and the screen that was deleted

The first design gave disclosure its own screen: fifteen features, most locked,
each labelled with the condition that would open it. **That is a paywall with no
price** — it manufactures a want the reader did not arrive with and then refuses
it. It was deleted (ADR-0028) and replaced by three rules:

1. **A feature arrives in place** — on Today, on Map, in You, wherever it will
   live. Never in a modal, a tour, or a screen of its own.
2. **It is said once.** One line, naming what arrived and why it arrived now.
   `FeatureOffered` is written the moment it is shown.
3. **Nothing is ever drawn locked, and since ADR-0071 nothing is withheld
   either.** Every feature is reachable from day one; the ladder only decides
   what to *volunteer*. The navbar was the one place that gated anything — the
   Map waited for a rung — and it no longer does. `barFor` in `app/lib/main.dart`
   is the whole rule, and it has a test.

What discharges the obligation — that a system deciding what you see owes you
the list — is **a receipt plus a switch**, in You.

**The ladder as the core holds it** (`projection/readiness.rs`, `LADDER` — data,
not control flow):

| # | Trigger | Feature | Lands in |
|---|---|---|---|
| 1 | `CapturesSaved(5)` | Highlighting | a capture |
| 2 | `HighlightsMade(3)` | Flashcards | a capture |
| 3 | `CardsReviewed(1)` | Review queue | Today |
| 4 | `ConceptsLit(10)` | Map | navbar |
| 5 | `ConceptsLit(20)` | Roadmap lens | Path |
| 6 | `SameCardFailed(3)` | Prerequisite diagnosis | Review |
| 7 | `SomethingCooling` | Decay view | Map |
| 8 | `InboxUnread(20)` | Triage tools | You · inbox |
| 9 | `VideosSaved(3)` | Watch queue | You · inbox |
| 10 | `NotesWritten(1)` | Linking | a note |
| ~~11~~ | *absent* | *Suggested links* | needs a `LinkCreated` op → needs an ADR |
| 12 | `ActiveDays(30)` | Progress over time | You |
| 13 | `ExamsChosen(2)` | Subject filters | Path |
| 14 | `ActiveDays(14)` | Free recall | Review |
| 15 | `ConceptsLit(40)` | Overlap view | Map |

Engine rules a surface must not work around: **at most one offer** (`next_offer`
returns `Option`, not a list — two arrivals in one sitting reads as a tutorial);
**offered once, ever**; **dismissed is forever**; **lowest rung wins**; and
**hidden is not absent** — nothing on this ladder *gates* anything. You must
expose everything. The ladder decides only what to volunteer. Position 5 is a
marked **proxy** — the real trigger is "opened the map three times" and no op
records that.

### The sky

> **Update, 5 Sep 2026 (ADR-0036).** Everything in this section still describes
> the **band on Today**, which is where the sky lives now and where it is the
> right drawing. It no longer describes the **Atlas**, which was rebuilt as a
> map — see *The Atlas* below. The two paragraphs that mattered most were the
> ones about why a simulated position is not to be trusted; the Atlas keeps that
> commitment and gets it a different way.

The map is not a graph layout. **Position always comes from
`FNV-1a(concept_id, salt)` with two salts.** A style decides only what to do
with those two numbers; colour, size and identity are untouched. Switch styles
and every star is exactly where it was — that is what stops personalisation from
costing the spatial memory the map exists to build.

| Style | Arrangement |
|---|---|
| **Constellation** *(default)* | Hashed scatter, threads between near neighbours. The only one that is *only* the hash. |
| **Stellar stream** | The same stars on a slow current; threads stretch and relax. |
| **Orbit** | Concentric rings by temperature — mastered at centre, unlit at rim, angle from the hash. |
| **Strata** | Horizontal bands, one per syllabus section. |

The stream is a **pure function of time and the star's own hash** — not a
particle system, not force-directed. A star whose position is a simulation is a
star that cannot be relied on. 18pt amplitude, 90s seamless loop, 30fps, stops
entirely off-screen, and renders as static Constellation under Reduce Motion or
Low Power.

> **Update, 11 Sep 2026 (ADR-0054).** Today's sky is now the top of the screen,
> 188pt, with the census standing on its horizon as ticks. It is still one
> gesture, a tap, for the reason below: it is a picture of the map, not the map.
>
> **Update, 26 Sep 2026 (ADR-0092): a moon and the season.** The owner asked
> for what *"a Japanese anime artist might have added"*. The sky now has a
> moon, drawn as manga draws one - screentone on the side in shadow, a clean
> lit side, an inked limb - whose **lit share is how much of the path the
> reader could recall right now** (`within_recall`, weighted by exam weight,
> answered cards only). New on day one, waxing with each answer, waning
> between them; never the real moon. The legend keys it `☽ 11% RECALL`,
> absent below 1%. And the date carries the **solar term** - *SAT 26 SEP ·
> AUTUMN EQUINOX* - from a table checked against Japan's National Astronomical
> Observatory, dropped whole when the line is too narrow.
>
> **Later on 26 Sep 2026 (ADR-0094): the sky became a landscape.** Asked for
> scenery the core builds from what the reader does: a mountain per path, a
> tree per concept at its temperature (seeds to grown conifers, bare and
> shedding when slipping), mist for the slipping share, a stone lantern per
> piece of today's work, the season's marks - composed by `brain_scene`, drawn
> in ink from `design/scene.dart`. The forest replaced the census ruler on
> Today; the legend keeps the numbers. Nothing in it is earned or lost for
> absence (I-65).
>
> **The same evening (ADR-0095): painted as an anime background.** The owner
> asked for it rich and anime-like, which ADR-0094 had declined. The stage
> (sky, far ranges, a lake holding the mountains, hills, grass) is coloured by
> the hour on the reader's own clock - the sun's height at 30°N for everybody,
> never their place - and a cloud per five cards due drifts across it, so a
> finished review leaves a clear sky. Every fact still carries only a
> temperature. Clouds drift and petals fall on a phone only (`Ambient`), never
> in a test or under Reduce Motion. The painting runs up behind the status
> bar; the home-screen widget paints it too, as a still at noon or night by
> the home screen's theme, without lanterns or clouds.

**The band on Today** is 84pt — ten percent of an 844pt frame — full-bleed,
fading into the ground over its last quarter. At that size it cannot be the
interactive map, and the size decides the interaction: **one gesture, a tap,
which opens the Map tab.** That deletes the focus state, the hairline, the
gesture capture, the scroll lock and every tap-to-explore hint. The scroll
conflict stops existing rather than being solved.

### What "next" means (ADR-0043)

Read as a person rather than as a layout, Today was making two false moves.

`Next` offered **Fractions · Mastered** — because `Roadmap::next` filtered on
*actionable* (nothing underneath is missing), which is as true of something held
for a month as of something never opened. `Step::is_unlearned` now additionally
excludes `Mastered`, and only `Mastered`: encoded is still being learned and
cooling is the most urgent thing on the list.

And the diagnosis named a concept and its foundation, then **`Next` named both
again** two hundred points lower. One screen said *Factors and multiples* twice
and *Integers* twice, which reads as a bug and spends the best space repeating
what the reader was just told. Today now drops from `Next` anything the
diagnosis already named — reconciled on the surface, because the core cannot
know what else a given screen is drawing.

### Several paths, a plan that adapts, and the one question (ADR-0055, 0056, 0057)

Built 11 Sep 2026, core and screens.

**A reader may follow one path or several.** The core always merged several
exams into one plan; now every screen says so. Every row in the picker toggles —
`ExamDropped` existed since ADR-0023 and no screen had offered it — and each tap
is its op. Path draws **one track per followed path**, chips to narrow the route
to one, and every step says which paths want it: *both*, or a name. One queue
still, because the forgetting curve does not know about exams.

**The plan adapts, from the log and nowhere else**, three ways, each silent
until it has evidence and each carrying its own sentence: which path **leads**
today (a near date, a path left waiting, clearly more due), whether **new
concepts wait** because this week's intake reached the reader's own measured
limit, and how long a **run** of reviews is. Two calibrations that had been
computed since ADR-0029 and read by nothing are finally consumed. None of it
touches a schedule. **"Adapt to how I study"** in You switches all three off and
returns the plain plan; it is an op, `AdaptingAllowed`, and it defaults on
because it is a preference over the reader's own log, not consent to a new
signal.

**Observing is asked once, at first start**, after the picker's *Start*: the
pause before a reveal, where a review is put down, which places are opened, and
whether answers are said aloud — listed exactly, kept on the phone, and off
until the answer is yes. `ObservingAllowed` is separate from `WatchingAllowed`
so the modest question never answers the invasive one. The boundary refuses an
observing op for anybody who said no (I-47), and **withdrawing makes the core
forget** what it had concluded. You shows what was noticed, in the core's
sentences, beside the switch that stops it.

**Paths from the host** (ADR-0055 §4, built 12 Sep 2026; moved to a page host
by ADR-0082, 21 Sep 2026). The picker lists roadmaps only the host has, beside
the one that shipped; following one fetches the bundles it and its
prerequisites live in and loads them **at once** — the one time content changes
mid-session, because the reader asked. Offline, the follow is recorded and the
row says *when online*; the next launch fetches it.

There is no database any more: `tools/build-content-site.cjs` computes the
four answers `updates.dart` used to ask PostgREST for and writes them as
static files, which a Cloudflare Worker called `11x` builds and serves on every
push to `master` (`https://11x.jhajhria2112.workers.dev/content`). No account,
no key, no region, nothing that pauses when idle. Tested against a real HTTP
server on the loopback address, and the generator is checked in the sweep and
in CI. **Fetched from the live host by a release build on 24 Sep 2026**, on the
x86_64 emulator from a clean install: the picker listed 51 roadmaps, and
following one landed only that path's bundles in `files/content/`.

**A refresh keeps what is held current and never widens it** (24 Sep 2026).
`fetchContent` used to take every bundle `index.json` listed, so the first
launch with a network pulled the whole library and the next one loaded all of
it: ADR-0055's *a phone downloads only what its reader follows*, quietly undone.
It now refreshes only the bundles the phone holds plus the APK's seed, and
`view.dart` re-asks each followed path, so a prerequisite that moves into
another bundle still arrives. Pinned in `updates_test.dart` and
`content_site_test.dart`. **The live host runs the committed generator**, so
until the working-copy one is pushed, four paths are served a different set:
`frontend` and `devops` miss `curious.json` and `study.json` (prerequisites
written in those files), and `information` and `sharp-edges` pull a
`tech-roles.json` they no longer need.

### Review (ADR-0042)

The mode, not a destination, and the screen with more minutes in it than every
other combined.

The card is now **centred in the space it has**. Pinned to the top — which is
what a scroll view does by default — better than half the screen was empty
between a three-line card and the grades at the bottom. The answer **grows** on
the reveal curve rather than appearing, so the question does not jerk upward the
instant it is revealed; the settle reads as the card opening.

And the maths is **set as maths**: `Expand (a + b)²`, `2⁻³`, `2³ × 5¹`, `πr²`.
Twenty-one fields in the GMAT bundle were written `(a + b)^2` with `x` for
multiplication, which is what a keyboard produces and is not what somebody
preparing for a quantitative exam should be shown in a display serif. The
conversion named every multiplication site explicitly rather than matching ` x `,
because `-1 < x < 0` is a **variable** and a blind replace would have shipped
nonsense that no test reads for sense.

### The second brain, and why it was invisible (ADR-0048)

The plan was to build notes, highlight-to-card and user-drawn links, copying
what Obsidian, Notion and RemNote each do well. **Almost all of it already
existed.**

`projection/notes.rs` answers `backlinks`, `wanted()` (titles linked to that do
not exist), `by_title`, `home(block)`, block order and tags. `markdown.rs`
parses `[[wiki-links]]` and `#tags`. `OpKind` has `NoteCreated`,
`BlockUpserted`, `HighlightAdded`, `EdgeAsserted` and their inverses. Block ids
survive edits to their neighbours (I-7), which is the hard part of anchoring a
card to a paragraph.

And **`Session` had no `notes()` accessor** — so the projection was folded on
every op since the day it was written, unreachable even from Rust, and no
surface could show a note. The fourth instance of this pattern in a week, and
the largest.

The boundary is now open — queries and op builders on wire and FFI, ten tests
holding it — with **no schema change**, because every op already existed. Two
rules are enforced there rather than by a surface: an unrecognised edge kind or
highlight colour is **refused, never defaulted**, because defaulting would put a
prerequisite in somebody's graph they never drew, or file a confusion as
something they already know.

### The editor, and the defect it found (ADR-0050)

Built 6 Sep 2026. Notes, in a sheet, reached from Today and from You: a title, a
markdown field, and under it the tags, the links out and the links in — all four
of them the core's answers.

**Building it found a defect nothing else could have.** `markdown::parse`
removes the marker that identifies a block — that is what makes `# Bayes` a
heading rather than a paragraph starting with a hash — and `BlockUpserted`
carries no kind. So a note stored as its stripped text came back from the log
with every `#`, `- ` and `> ` gone: all the words present, all the blocks
present, the links and tags and backlinks all correct, and the document ruined.
Every test passed, because every test wrote a paragraph, and for a paragraph the
stripped text and the source line are the same string.

Blocks hold their **source line** now, `Page::source()` joins them back into a
document, and the join is a fixpoint: loading a note and saving it untouched
writes zero ops. Without that, every reload would produce an edit
indistinguishable from one the reader made. That is invariant I-46.

The editor makes **one call**: it hands over the text somebody typed and appends
what comes back. It never diffs and never writes a block op, because
`blocks::reconcile` is what keeps a block's id stable across edits to its
neighbours (I-7) — a surface diffing for itself would break every highlight and
card below an inserted paragraph, on the first insert, silently.

Saving is on a five-second pause, on the button, and once more on the way out.
Not per keystroke: every save is real history in a log replayed at launch. An
unchanged save writes nothing, so saving three times over is free.

Still owed: **highlights have a boundary and no gesture**, and a note cannot be
deleted, because there is no `NoteRemoved` op — only `BlockRemoved`.

### The content, and the gap that closed (ADR-0045, ADR-0052)

**51 roadmaps on seven shelves — 460 concepts, 701 edges, 920 cards, every one
of them explained.**

`content/skills.json` added eight and set the standard: it was the first bundle
where every concept carried an `explanation`, against four roadmap bundles that
carried none. That gap — 244 concepts, roughly 12,000 words — was the largest
in the project. **It is closed.** Every concept in every bundle now has a
paragraph, so no sheet opens with a title, a temperature and nothing to read.

`content/hardware.json` then took the syllabus **out of software entirely**: ten
roadmaps for electrical and hardware engineering — circuits, analog, digital
logic, signals and systems, DSP, control, power and machines, radio and
electromagnetics, PCB design, embedded firmware — rewritten from two
open-source EE curricula onto a shelf of their own. 92 concepts serve all ten,
because `circuits` sits under `analog` and `signals` sits under both `dsp` and
`control`; that is ADR-0003 doing for a degree what it does for three exams.

`content/hard-won.json` added three for what is known and rarely assigned:
**Sharp edges** (floating point, money that is not a float, what a character is,
time as a political quantity), **Diagnosing a live system**, and **Information
theory** — which is mostly an *overlay* on the `world/signal/…` concepts in
`curious.json` rather than concepts of its own, because a concept is global.

**Nothing enforces the prose.** A *blank* explanation is refused; a *missing*
one is legal, deliberately, so older bundles keep loading. The gap stays closed
only by writing prose with a bundle rather than after it.

### The roadmap picker (ADR-0041)

The first screen anybody sees, and the widest choice the product asks for:
fifty-one roadmaps on seven shelves (it was twenty-nine when this was decided).

Every row used to read `48 concepts` / `8 concepts` — a fact about the size of a
JSON file, repeated twenty-nine times, that nobody chooses on. Meanwhile every
roadmap ships a **`blurb`** the curator wrote for exactly this moment (*"the
browser, and what it makes you responsible for"*, *"arithmetic-heavy, no data
sufficiency"*), `crates/wire` already deserialized the field, and **no surface
had ever read one**.

The blurb is now the subline, on up to two lines because these sentences are the
content rather than a note about it. The count keeps a place as a figure at the
trailing edge — a 48-concept roadmap is a term and a seven-concept one is a
weekend. Search reaches into the blurb too, because most words only exist there:
"algorithms" finds *Theory of DSA*, whose name contains no such word.

This was the third instance in three days of one pattern — the content and the
core knowing more than the screens ask for. See also ADR-0038 (the diagnosis had
no FFI door) and ADR-0039 (`blockedBy` was parsed and discarded).

### You's controls (ADR-0044)

Six segmented pickers sat under two headings with **no labels at all**, and only
one of them was guessable. *Constellation / Stellar stream* said nothing about
what it applied to; *Plain / Warm / Roast* said nothing about what it changed;
*10 / 25 / 45 min* gave no unit of what.

Every control now carries a caption naming what it sets — including the
guessable one, because labelling five of six leaves the reader working out which
controls explain themselves. Three carry a second line saying what choosing
does, and one of those is load-bearing: *"Only ever changes the wording, never
what gets said"* is the product's promise about tone (ADR-0015), said at the
moment somebody is deciding whether to pick `Roast`.

The sky portrait is also a **door to the Atlas** now rather than a poster, and
shorter — it filled a third of the window and did nothing, while Today's much
smaller band has always opened the map.

### You (ADR-0040)

The screen that measures the reader, and the one where a lesser product would
have grown a level and a badge shelf. It opens with **this reader's own sky** —
full-bleed at 30% of the window, the title over a vignette — because the screen
called You was ninety percent switches and nothing on it was the person.

The `2%` figure is gone. A percentage of a person is a **score**, which this
screen's own header refuses three lines above where it was drawn; it now reads
`1 of 48 held`, from `roadmap`, which is where Path reads the same quantity.

Seven display headings became four groups, by what a thing *is*: the portrait,
**Your rhythm** (routine, the promise measured, exam day — all facts the reader
states about their own life), **Look and voice** (theme, sky style, tone), and
**Your data**.

Two fixes to the sky itself, both of which improve Today's band too: the dust is
drawn **always** rather than only when the sky is empty (four stars in a void
reads as a fault, not a beginning), and the sky **fills its own background**,
because a glow's `MaskFilter.blur` samples the layer and was smearing a ghost of
scrolled-past content across the top in dark.

### The Path (ADR-0039)

The roadmap as **one straight line with a horizon on it**. Solid from the first
stop down through everything slipping and everything ready; dotted from the
first thing that is waiting. The length of the solid part is the route that can
be walked today, and it is readable in one glance without a word of text.

The core's three bands — slipping, ready, blocked — are the structure, each with
a caption and a count, and an empty band is absent rather than shown empty. The
old chapter grouping (derived from concept ids, with an acronym heuristic) is
gone.

Every waiting stop **names what is in its way**: `Needs Decimals`. That turns
thirty-eight grey names into thirty-eight specific unlocks, and it is the same
vocabulary the diagnosis and the Atlas callout use.

Row heights are measured with a `TextPainter` at the reader's own text scale, so
a one-line stop is one line tall. That is what lets fifteen stops fit where nine
did, and it is the only version that cannot overflow.

### The diagnosis (ADR-0038)

**The sentence this product is for**, and until 6 Sep 2026 no screen drew it.

Today, above *Review* — because Review means something different once you know
more repetitions are not the problem:

> **You keep missing Factors and multiples.**
> It stands on something you have not learned yet.
> → **Integers** · Unlit · show on the map

Only `missing_foundation` is ever spoken. One at a time. Absent rather than
empty, which is most days. Tapping the foundation flies the Atlas to it with its
chain traced — and the thing you were failing is sitting in *its* "opens up"
list, which is the same fact from the other end and is the thing a graph can
show that a list cannot.

### The Atlas (ADR-0036)

The Map destination is a **world you move through**, and every concept the
content knows is on it — most of them unlit, because that is what makes it a map
rather than a scrapbook of where you have already been.

**Position is constructed, never simulated.** Three nested placements, all pure
functions of the syllabus:

| | |
|---|---|
| **Inside a district** — concepts sharing the first two id segments | A sunflower, `r ∝ √k` at the golden angle, ordered by prerequisite depth. So **distance from the middle is depth**: foundations at the centre, advanced work at the rim |
| **Districts inside a region**, and **regions on the plane** | Spiral packing, largest first, taking the first spot that touches nothing already placed. The region spiral is squeezed horizontally so the world is roughly the shape of a phone |
| **The land itself** | Five contour lines through a Gaussian density field, cut by marching squares, over a graticule that doubles as the reader pulls back |

> **Superseded in part, 26 Sep 2026 (ADR-0091).** Inside a district the
> sunflower's angle meant nothing, so links were random chords. It is now a
> **radial tree**: each place hangs from the deepest thing it stands on, in its
> foundation's slice. Districts and regions are placed **beside the ones they
> share links with**, not by size, and each district is turned to face them.
> Crossings 1,419 → 420; links beyond nine spacings are drawn faint; and no
> name is drawn across a lit place (I-64).

The layout is built once, cached, and **identical to the last float between two
builds of the same content** (I-43). That is the property the hashed sky bought
by throwing the graph away; here it is kept while the graph is used.

Contour lines rather than filled shapes, and that took three attempts. Filled
discs unioned around each place carry the same information and read as cotton
wool; the eye takes soft overlapping shapes for fog. Isolines stay crisp at
every scale and their *spacing* carries the gradient for nothing. An **unlit
place is drawn hollow** — a ring, not a dot — so the dozen places somebody has
actually been are the only solid marks on the screen.

**Two lenses, one world.**

| Lens | What it is |
|---|---|
| **Terrain** | The plane. Pan, pinch, rubber-band at the coastline, names appearing as you come down. Opens on the reader's own lit neighbourhood, not on the whole planet |
| **Helix** | The same places as a row of double helices, one per region, over a floor grid in perspective. Height up a strand is depth; a strand's *length* is how much is in that domain. Turned by a finger, yaw and pitch both clamped — a row read end-on collapses six domains into one column |

**A tap traces the chain**: everything the place stands on and everything that
stands on it, in ink, with the rest dimmed. That is this product's own sentence
drawn rather than written. A second tap opens the concept sheet.

The **library** — everything saved — moved from the body of the screen into a
sheet reached from the toolbar. Still the same destination and for the same
reason: a capture is saved *about* concepts and a concept is lit *by* captures.

### Voice (built on Android, ADR-0051; the engine is replaceable, ADR-0072)

> **Update, 18 Sep 2026 (ADR-0072).** The recogniser is an implementation
> detail behind `Dictation`, and the reader's own syllabus now travels with
> every dictation as words to expect — a hundred concept titles, which is what
> makes *Thevenin* come back as itself on Android 13 and later.
>
> **Whisper is built on Android**: *Record the room* records at 16 kHz,
> transcribes on the device, deletes the audio as soon as the words exist, and
> hands the transcript to the same `polish` and note-writing path dictation
> uses. Since ADR-0074 it holds a **foreground service of type `microphone`**
> for as long as it runs — without one, Android hands an app that is no longer
> on screen *silence*, and a lecture recorded with the phone face down is a
> correctly-sized file of nothing. The model is 32, 60 or 190 MB, downloaded on request and **refused
> unless it matches a known SHA-256**, never in the APK. It has compiled and is
> tested to the edge of the channel; **it has never run with a real
> microphone.** Not call recording, which neither store permits. On iOS the
> platform's own `SpeechAnalyzer` replaces all of it at no size cost.


The extension captures what you are **reading**. The phone captures what you are
**thinking**.

> **Where capture lives, 18–19 Sep 2026 (ADR-0074, ADR-0076).** A ring at the
> trailing edge of Today's foot, **the same size in the same corner on every
> kind of day**, opening one sheet with the three ways in: say it, record the
> room, write it. It is never the filled object — that is always the reader's
> own queue — because an app that grew louder about capture on a day with
> nothing due would be inventing work. It was four taps and a scroll deep in
> You until this pass.
>
> The same door exists **outside the app**: three launcher shortcuts on a long
> press of the icon, and a Quick Settings tile one swipe from anywhere,
> including the lock screen. The tile opens the sheet and **never the
> microphone** — a tile gets pressed in pockets. So the fastest capture in the
> product is now: long-press the icon, speak, with the app not running.

Hold to talk → release to read it back → tap to commit. Three states, one hand,
no keyboard.

- **Release is not commit.** A recogniser deciding what you said is not an
  explicit user action. The capture is written when you send it.
- **Concepts match on-device while you speak**, against the bundled syllabus, on
  partial text. Watching a concept light up mid-sentence is the moment the
  product explains itself.
- **The audio is never kept.** The transcript is the capture.
- iOS `SFSpeechRecognizer` with `requiresOnDeviceRecognition`; Android
  `SpeechRecognizer` with `EXTRA_PREFER_OFFLINE`.

**Android is built.** `android/…/Speech.kt`, a hundred lines on the same
boundary as the screenshot reader: it produces words and decides nothing about
them. It cannot be done in Flutter and no package would change that — speech
needs a microphone and a recogniser, both the operating system's, and every Dart
package that offers it is this file with a wrapper round it.

From Android 12 the recogniser is `createOnDeviceSpeechRecognizer`, which is a
guarantee that the audio never leaves the phone. Below that the intent asks for
`EXTRA_PREFER_OFFLINE`, and the app calls that a request rather than a promise.

**A spoken thought becomes a note**, not a capture — a capture is something you
*read*, with a url and a hash of the page, and a thought has neither. That is
only possible because the notes half now exists.

The microphone is asked for at the moment it is used, and **a grant does not
open it**: the dialog outlives the finger that raised it, so starting on the
grant opened the microphone with nobody holding the button. Found on a device.
The first press asks, the second one talks.

**iOS is owed.** Until a Swift file exists, `Dictation.available` answers false
there and the surface draws the absence rather than a button that does nothing.

**The shade tile** — Android `TileService`, iOS Control Center `ControlWidget`.
**Tap it and it is already recording**, not a switch that arms a feature: a
thought survives about eight seconds of friction, and unlock-find-open-tap loses
it by step two. Three rules make it safe: off until turned on by one switch in
You; from a locked phone it records and lands in the inbox unread, with no
lock-screen transcript; audio discarded the moment the transcript exists, with a
live glyph and an ongoing notification as the promise that the mic is visible.

**Free recall (rung 14)** is spoken, not typed. The live matcher becomes the
marker: what you cover ticks off as you say it, and **what is left is the honest
part**. On-device first; a model call only if the tier allows.

### The server

Rust, `tiny_http`, append-only files, one per user. Eleven routes:
`/v1/health`, `/v1/signup`, `/v1/login`, `/v1/me`, `/v1/ops`, `/v1/content`,
`/v1/content/<name>`, `/v1/blobs/…`, `/v1/admin/tier`.

- **Accounts:** Argon2id, opaque session tokens stored hashed, user id is a
  random `u_…` so a directory listing leaks no addresses. Signing up logs you
  in. **A wrong password and an unknown email answer identically**, because
  anything else is an oracle for who uses this.
- **Content:** unauthenticated, cached by the sha256 of its own bytes,
  `If-None-Match` answering 304. The app keeps its bundled copy as the offline
  floor. This is how a corrected prerequisite reaches readers **without an app
  store review** — for the part of the product most likely to be wrong, the
  difference between a two-day fix and a two-week one.
- **Entitlement:** a tier per account, changed only through an operator-token
  route that is **off** unless one is configured.

### The client's networking

`app/lib/net/server.dart` speaks HTTP and decides nothing. `app/lib/net/sync.dart`
decides whether to. Two independent halves, and **only one needs an account**:
content is public and fetched with no token; ops are the reader's and do nothing
until there is an account. `dart:io` rather than `package:http` — a dozen
requests against one known server, and a dependency that ships in every release
is a dependency that can break every release.

**Nothing here is ever on the path to a working screen.** Every call starts
after the first frame and every failure is swallowed into a line the account
screen can show. A reader in a tunnel gets the bundled syllabus and a queue
computed on the device, which is the whole app.

---

### The browser and the phone, on one network (ADR-0069)

The extension shares with the phone, and only the phone talks to a server. The
phone listens — an HTTP listener that runs while the app is in front of the
reader, because Android stops background servers and iOS will not accept
connections for a background app. The browser calls it at an eight-character
code the phone shows: its IPv4 address, which of the eight ports from 47310 it
bound, and a five-bit check that turns "it will not connect" into "that code has
a typo in it".

**Pairing is numeric comparison**, the construction Bluetooth pairs with. The
phone commits to a nonce before it has seen the browser's; both screens then show
six digits derived from both public keys and both nonces; each side pins the
other only when a person says they match. Somebody in the middle has to fix both
halves before learning the phone's nonce, so they get one chance in a million and
every attempt shows a person two different numbers. After that every exchange is
XChaCha20-Poly1305 with one key per direction, from X25519 and HKDF-SHA256.

**The exchange is pages of ops both ways**, with a cursor into each log. The
phone merges what the browser sent, leaves exactly those ops out of its reply so
nothing is echoed, and answers with its own. An exchange cut off half way costs
nothing: neither cursor moves until the other side has answered, and merging is
idempotent by op id anyway. Ops fold in the order things happened (ADR-0067), so
both devices end up giving the same answers rather than merely holding the same
rows.

`crates/link` is the pure half — no clock, no randomness, no I/O, secrets and
nonces handed in from the surface. `brain_wire::link` is the half that holds a
`Session`. JavaScript and Dart open sockets, keep two keys and two cursors, and
draw three screens.

What it costs, stated plainly: the phone has to be open, one code per network,
IPv4 only, and **whether Chrome lets an extension dial a private address is not
documented**. A second core in Node proves the protocol; the first real load
answers the browser question, and
`docs/runbooks/pair-the-phone-and-the-browser.md` says what to do either way.

### What is waiting on you (ADR-0068)

One list, computed on both devices from the same ops rather than sent from one to
the other: what is fading, what the reader asked to come back to, what is due,
and saves left a week or more — in that order, worded by the core, with one
sentence for a notification and **none at all when the list is empty**. Today
ends at the reader's own midnight, which is why the query takes their offset and
not just the clock.

The browser delivers it. Reminders speak at their minute; the day's list shares
the companion's single unprompted word per day rather than buying a second
interruption, and a Notice still outranks it. Clicking the notification opens a
page where every row offers Open, Tomorrow, Done and Not today, none louder than
the others. **Tomorrow and Done are ops**, because they are decisions about a
capture; **Not today is delivery state in storage**, because a log that recorded
what somebody waved away this afternoon would stop being worth reading.

The phone shows the same list: Today names what the reader asked to come back to,
and any library row opens the same three times the browser offers, plus done and
no-reminder.

## Part 10 — The design system

> **Two looks, 7 Dec 2026.** What follows is the October design, which the
> older screens and the second half of the sheets still wear. The new look
> (ADR-0191: ink on warm paper, Bricolage for one sentence, Plex for the rest,
> black buttons) is on Today, the + Ask sheet and, since M3 of the
> simple-first plan (ADR-0198), 23 sheets that grow out of what was tapped on
> three templates - list, form, picker. Under a grown sheet the page does not
> recede; the scrim alone says a sheet is up, and it darkens once however
> deep. The tokens are the core's `design::paper`, read by
> `app/lib/design/paper/`.

### Colour

**Colour means a learning temperature and nothing else. There is no brand
accent anywhere.** This is the single hardest rule in the design and the reason
the app is not `MaterialApp` — Material arrives carrying a brand colour.

The stellar sequence, muted a step from full chroma so five can sit together
without any one shouting:

| Token | Light | Meaning |
|---|---|---|
| `--t-unlit` | `#b9bbc1` | never touched |
| `--t-seen` | `#a8502f` | exposure without effort |
| `--t-encoded` | `#946a17` | learned |
| `--t-mastered` | `#0f7a66` | held (teal — ADR-0025) |
| `--t-cooling` | `#874566` | forgetting |

**Graphite, not blue space** (ADR-0054). Neutrals carry almost no hue, so the
five temperatures are unmistakably the only colour on the screen: `--ground
#f0f1f2`, `--surface #ffffff`, `--ink #111214`. Dark is graphite on black —
`--ground #050506`, `--surface #141518` — with the temperatures a step brighter
so they read as light. Until 11 Sep 2026 the neutrals leaned blue, "paper under
a night sky", and the temperatures were a step lighter.

**Colour is never the only thing carrying a meaning** (I-35). The word travels
with the colour, from the one place that draws each. Eight percent of men have a
colour vision deficiency; teal and amber four points across on a phone in
daylight may be the same dot twice.

**Nothing that is not a temperature is drawn in colour** (ADR-0053). A row's
leading tile is a sunk neutral square with an inked glyph, and the temperature
travels as an 8pt pip immediately before its own word on the subline. Tiles used
to carry the fill, which put `encoded` amber on a *Review* row that has no
temperature at all, and spent a real one on a block of colour large enough that
five rows read as five buttons rather than five states.

**On the map, unlit is a ring and everything above it is a disc.** The one
distinction that is not a hue — a difference of shape survives light mode,
greyscale and a colour vision deficiency, which are the three checks hue alone
fails. It is also the truer drawing: something not yet learned is an outline of
a thing rather than a dimmer copy of one.

Stars glow in the sky and do not glow on paper — **a glow on paper is a smudge.**

### The sky is the path (ADR-0058)

Built 12 Sep 2026 from a design review of the app running on an emulator, which
found what no test and no golden had: for a reader's first week the sky was one
star in dust. **The sky now draws every concept on the followed paths**, lit
where the reader has been and a ring everywhere else. **The headline is the most
specific true thing** — something slipping, by name; else the next gateway,
*"Integers next: 38 concepts stand on it"*; else the queue — and the core says
which kind it chose so the capsule states the count exactly once. Choices are
words, the Atlas opens on the path, and every review card starts on the same
line.

**System back works now, and it never had.** The shell guarded it with a
`PopScope`, which only hangs off a Navigator route — and this app has no
Navigator — so back from any sheet, a review included, quit the app while every
test was green. The shell now answers back as a binding observer: the mode on
top (Review takes it as its ✕), else the top sheet, else home to Today, and only
from there the app. `shell_test.dart` presses back the way the platform does.

### The instrument pass (ADR-0054)

**Every new mark is a picture of a number the core already has.** The census is
a ruler of ticks, one per concept, standing on the horizon of the reader's own
sky — which is now the top of Today rather than an 84pt band. The outlook is the
**fade line**: what would still be held on each day to the exam with no more
study, from `Outlook::curve`. A review queue is counted ticks. Every roadmap has
a **sigil** drawn from its own concepts, and every review question sits under
its **neighbourhood** — the concept as a ring, over what it stands on at the
reader's temperatures.

**One filled object per screen**: the ink capsule, at thumb height — *Begin
review*, *Show answer*, *Close*. Everything else is a ledger, rows as type
between hairlines on the ground, with no tiles and no chevrons. Labels and
readouts share one instrument voice, IBM Plex Mono capitals. Writing moved from
Today to You.

### Type

The extension uses **system stacks, deliberately**: MV3 pages cannot load remote
fonts, so naming a webfont would silently fall back and the design would be
describing something no user ever sees. `ui-serif` resolves to New York on macOS
and Georgia on Windows — both real display faces, both already present.

The app ships **Fraunces / IBM Plex Sans / IBM Plex Mono**, with
`fontVariations`.

**One display voice per screen, and it goes to the finding** (ADR-0053). Exactly
one block of Fraunces may appear on a screen, and which sentence receives it is
decided in one widget rather than by convention — on Today, the missing
foundation where the core found one, and the core's own headline where it did
not. Today previously set the queue length as the hero and the diagnosis at 22pt
two hundred points below it, so the screen opened with a card count and buried
the sentence it exists to say.

Section labels are therefore **not serif**: a small sans in capitals, tracked
1.2, in faint ink. The capitals are drawn and never announced — a screen reader
spells out short runs of them — so `Semantics` carries the real words.

**Every screen must survive 85% and 200% text scaling.** Never a fixed height
around text — `minHeight`, never `height`. Row titles and sublines: one line,
then ellipsis. Headlines and questions wrap freely; they are the content. **Do
not scale the sky** — the canvas is a picture, and scaling it would make the map
mean different things to two people. Grade buttons stack 2×2 at 200%.

### Motion

**One curve: `cubic-bezier(.32,.72,0,1)`.** A second curve is a second voice.
Springs appear in exactly one place — something being physically dragged.

Under Reduce Motion the rule is **keep the state change, drop the travel**, not
"make it faster".

| Moment | Duration |
|---|---|
| Row press | 0 in / 120ms out |
| Reveal an answer (grade row 40ms behind the words) | 180ms |
| Grade a card | 220ms |
| A feature arrives (whisper 80ms later) | 340ms |
| Whisper dismissed | 200ms |
| Map style change (staggered 0.4ms/star by distance) | 520ms |
| Census changes | 320ms |
| Session close (moved stars ignite 90ms apart) | ~700ms |
| Voice hold begins (haptic on the fill, not touch-down) | 160ms |
| Voice concept matches | 240ms |
| Switch destination — **cross-fade only** | 140ms |
| Push a sheet (page behind to 0.92, interruptible) | 300–400ms |
| Step along a concept trail (fade-through, 16pt along the travel; the sheet grows once, on the first step; ADR-0088) | 300ms, out in 100 |
| Toast (rises 10pt, holds 2.4s) | 160ms |

Destinations cross-fade because they are four peers; a slide between siblings
implies one is inside the other. Style transitions hold colour and radius
constant — only position may change, which is what makes it read as the same sky
moving.

### Haptics

Three rules: **on the state change, never on touch-down; never on scroll; never
for something the person did not cause.**

Six moments since ADR-0197, one method each on `Feel` and nothing else calls
`HapticFeedback`:

| Moment | `Feel` | Android |
|---|---|---|
| A tick, a keep, a commit | `done()` | `CONFIRM` |
| The core refusing a write | `refused()` | `REJECT` |
| A switch | `toggle(on)` | `TOGGLE_ON`/`TOGGLE_OFF` (API 34+), clock tick on 33 |
| Day/Week, a setup, a picker, a drag lifting or dropping | `step()` | `SEGMENT_TICK` (API 34+), clock tick on 33 |
| A card graded | `graded()` | `selectionClick` |
| The end of a review | `finished()` | `mediumImpact` |

**A feature arrives → nothing** — they did not do it. Settings › Look and voice
› **Vibration** silences all six (a preference in `settings.json`, not an op),
and the phone's own touch-feedback setting still wins.

### Numbers

Base unit 4pt, preferring 8. Frame 390×844 logical. Screen margin 20pt. Block
gap 18pt, **section gap 36** — a labelled block is separated from the one above
it by space rather than by another edge, because a screen that fences every
group in its own card reads as a stack of competing objects. Bottom reserve 96pt
with a navbar, 28–30 without. **Read the safe-area inset; never hardcode 34.**

**Concentric radii: inner = outer − padding**, binding at insets of 8pt or less.
Navbar 24 / pill 19. Panel rows 16. Review card 22. Sheet 26 top only. Tile 9 at
32pt square. Buttons 14. Chip 99. Field 12. **Sky inline: 0** — full-bleed,
never a card. Sky in the Map tab: 18, where it *is* a panel.

Row min-height 60pt. Separator inset **58 with a tile, 15 without** — and it
moves with the tile when type scales. Tile 32×32, glyph 18. Glyph stroke 2.0pt
on a 24 grid. Pip 8pt. Census bar height 8.

**Touch is a different number from everything above: 44×44pt minimum on
everything**, reached with padding inside the gesture detector, never by drawing
something bigger. A star draws at 2.6–4.8pt and hit-tests at **22pt radius,
nearest wins**. A chevron is never a target — it is an affordance drawn *on*
one. The whole row is the target, not the control inside it.

Star radius = `scale × (1.8 + state) × (0.72 + 0.28 × recall)`, state adding 2.4
mastered / 1.5 encoded / 0.7 otherwise.

Sky tunings: Today band 84pt / scale 0.95 / density 900. Map tab fills / 1.40 /
5200. Session close 196pt / 1.05 / 2900. Home widget 170pt / 1.00 / 2600. Party
row 62×34 / 0.55 / 900.

### Layout

**The window decides the layout, never the device** (I-36, ADR-0032). `Zone.of`
reads `MediaQuery.sizeOf` and there is no device check anywhere in `app/lib`. A
portrait tablet keeps the bar at the bottom. **A column of content never grows
past `measure`** (I-37) — checked at 390, 834 and 1194.

**Scroll is `BouncingScrollPhysics` on every platform** (ADR-0024). One scroll
feel, and it is Apple's.

### What a surface may never do

- **No screen computes anything.** Reading time, ordering, what is slipping,
  what to say — all of it arrives already worded from `brain-wire`. A screen
  that computes `words / 200` has made a second source of truth and the
  extension will disagree with it.
- **A screen never patches its own state.** One `_reread()` refreshes every
  projection after any op. A surface that patches state is a surface holding an
  opinion.
- **The op id is minted on the surface**, before the op exists anywhere, which
  is what makes duplicate pushes detectable.

### The camera

`app/test/shots/shots.dart` renders the real screens at real device metrics
against a real core with a real op log, and writes PNGs. Named `shots.dart`, not
`shots_test.dart`, so `flutter test` does not collect it — a camera has no
business failing the suite.

Two phones: `pixel` (412×915) and `small` (360×800) — **the width that breaks
things**, where four grade columns, four navbar labels and a two-line row all run
out of slack. Both themes, three type sizes, twenty-two frames.

Three things make it worth trusting: the log is **written, not faked** (five
weeks of real ops, every number then computed by the core); the frame is the
shell's own; the fonts are the shipped ones.

Fourteen real bugs were found this way, and **none of them broke a test**.
Almost all were *a number transcribed without the rule that produced it* — a pip
aligned to a baseline it does not have, a chevron scaled by width when its box
is not square, a 32pt tile that did not grow with 200% type, a hairline inset
that stayed at 58 while the tile moved. Together they were most of what made the
app look poorly designed.

---

## Part 11 — The party (ADR-0033)

Designed and folded into the core; **built end to end on 26 Sep 2026
(ADR-0096)** and waiting only on the owner to deploy the host
(`docs/runbooks/study-with-someone.md`): sign in with an emailed code, meet by
a QR or an eight-character code (one person, a guardian, a group), a box sealed
on the phone for each partner, their landscape on a sheet you go to, *here
today* and nothing finer. The rules below all still hold.

- **Server-mediated, so there is no `PartnerSeen` op.** An append-only record of
  somebody else's study habits would sit in your archive export forever with no
  way for them to withdraw it.
- **Alphabetical is the only ordering there will ever be** (I-38), pinned at 40
  people, where a cap would have hidden the rule. Any ordering that moves
  because of what somebody did is a rank with the numbers filed off.
- **One switch for the whole party, three grains** — `nothing` / `shape` /
  `warmth` — and **the safe state is the absence of the op** (I-39).
  `wire::sharing_allowed_op` refuses an unrecognised grain rather than
  defaulting either way.
- **No always-on surface may draw another person's knowledge** (I-40). A
  friend's graph is a place you navigate to. A partner row is exactly two
  fields, and the test asserts the *absence* of every field a comparison could
  be built from.
- **Liveness is day-resolution and no finer.** "Showed up today", "last here
  Tuesday", and nothing else expressible. The day *is* the privacy budget.
- **The social image is rendered on device into the share sheet.** No upload, no
  link, no invite code.

---

## Part 12 — The content, which is the actual moat

**A correct, PYQ-weighted prerequisite DAG is far harder to clone than the app.**
Budget curation time accordingly.

| Layer | Source |
|---|---|
| Syllabus skeleton (must be correct) | Official: GMAC, ETS, IIM CAT, UPSC. Published and free. |
| Explanations | Open-licensed: OpenStax (CC-BY), Khan Academy (CC-BY-NC), Wikipedia (CC-BY-SA), NCERT |
| Tone and prioritisation | Reddit (r/GMAT, r/CATpreparation, r/UPSC) — **mined for what people struggle with, never as a source of truth** |
| The rewrite | AI rewrites open-licensed content into our plain-language voice, checked against the official syllabus |

Reddit content is user-owned and licensed to Reddit, which enforces against
scraping. Facts are not copyrightable; expression is. We mine Reddit for pain
points and vocabulary, never as a content source.

### What exists

Eight bundles, concatenated by the app into one graph before the core reads any
of it — **460 concepts, 701 edges, 920 cards, 51 roadmaps and exams**.

**Since ADR-0082 the APK carries only the first of them.** `gmat-quant.json`
is the seed, because it is the audience this was built for and because it is
self-contained — the core validates a bundle as a graph, and a seed leaning on
an absent bundle would be refused. The other seven arrive from the content
site when a reader follows a path that needs them. `content/` at the repo root
is still the whole authored syllabus and is what every test reads:

| File | Holds |
|---|---|
| `gmat-quant.json` | 49 concepts, 66 edges, 92 cards: the arithmetic and algebra spine of GMAT Quant, the part where prerequisite order is uncontroversial. Weighted for **GMAT Focus (41 concepts, no geometry), GRE Quant (48), CAT Quant (48)** — honest bands from how these exams are generally understood, not a paper-by-paper count, and `papers_in_ten` says so |
| `tech-roles.json` | 53 concepts, 4 roadmaps |
| `roadmaps.json` | 56 concepts, 10 more roadmaps — frontend, backend, DevOps, databases, CS fundamentals, ML, security, git, product, data analysis |
| `study.json` | 86 concepts across **twelve roadmaps for things that are neither an exam nor a job title**: Python, JavaScript and TypeScript, Android, iOS and Swift, Cloud and AWS, data engineering, LLM engineering, testing and QA, UX design, statistics, personal finance, writing well. Everything on a roadmap is weighted `core`, deliberately — a roadmap is the shortest honest path, so anything optional was left out rather than weighted down |
| `curious.json` | 33 concepts in eight areas, and **no `exams` block of its own** — which is what makes it the curious half rather than the assigned half. Four of them, the `world/signal/…` set, are weighted by `information` in `hard-won.json`; the overlay lives in the file that wanted it |
| `skills.json` | 70 concepts, 9 roadmaps — Networking, Linux and the shell, Rust, Go, Interviewing, Economics, Speaking to a room, Training and eating, Shipping an Android app. The first bundle where every concept carried an `explanation`, and the first three roadmaps not about a computer |
| `hardware.json` | 92 concepts, **10 roadmaps for electrical and hardware engineering** — circuit analysis, analog electronics, digital logic, signals and systems, DSP, control systems, power and machines, radio and electromagnetics, PCB design, embedded firmware. One shared spine, and the seventh shelf: `Hardware and electronics` |
| `hard-won.json` | 21 concepts, 3 roadmaps for what is known but rarely assigned — Sharp edges, Diagnosing a live system, Information theory. The last is mostly an overlay on `curious.json` |

**Deliberately small and correct rather than large and plausible.**

`cargo test -p brain-wire` loads the real files — `content.rs` for gmat-quant
specifically, `bundles.rs` for **every bundle in the directory, concatenated the
way the app concatenates them**. Between them they require the shipped graph to
be acyclic, to have a learning order, to name no concept it has not declared, to
have no id claimed by two bundles, and to hand back every explanation it carries
through the boundary a surface reads.

**Content is loaded, not logged** (ADR-0021). It is not user data and never
enters the op log. **An explanation is a field on the concept** (ADR-0034), so
no surface holds prose of its own — and adding it did **not** bump `format`,
because the format number is a refusal rather than a changelog: bump only when
an old build reading the new bundle would be *wrong*, not merely *poorer*.

### What does not exist

The rest of quant, all of verbal, all of DILR and data insights, and UPSC
entirely. Prose is no longer among them: **all 460 concepts carry an
`explanation`**, so a Workings page always has a paragraph under the name.

The graph is still lopsided towards `Requires` — 445 of 701 edges — with 139
`PartOf`, 88 `ExampleOf` and 29 `Contradicts`, so a Workings page for a concept
in the thinner regions still renders two of its four sections. The page is
honest about a thin graph; it cannot make it less thin.

---

## Part 13 — The invariants

Forty properties that must hold, each naming the test that proves it. An
invariant with no test is a wish.

| # | Invariant |
|---|---|
| I-1 | Ops are never mutated or deleted once written. |
| I-2 | Every projection can be dropped and rebuilt from the log alone, identically. |
| I-3 | Op sequence numbers are strictly monotonic per user, with no gaps. |
| I-4 | Replaying the same log twice yields identical projections. No clock, no RNG. |
| I-5 | No content is recorded without an explicit user action. **(test still TODO)** |
| I-6 | The concept graph contains no `requires` cycle. |
| I-7 | A Block ID is stable across edits to surrounding blocks. |
| I-8 | Every Syllabus Node references an existing Concept. |
| I-9 | Every surface gives the same answer to the same question about the same log. |
| I-10 | The app functions fully offline except for AI. **(test still TODO)** |
| I-11 | The scheduler matches the reference FSRS implementation on its published vectors. |
| I-12 | Client and server refuse to sync across differing schema versions. |
| I-13 | Projections tolerate ops arriving out of wall-clock order. |
| I-14 | At most one feature is ever volunteered at a time, and never twice. |
| I-15 | Every `OpKind` variant is categorised; a new one cannot compile until it is. |
| I-16 | The migration chain is contiguous and reaches `SCHEMA_VERSION`. |
| I-17 | Every migration step is idempotent. |
| I-18 | Recording an op updates every projection; a replay updates none. |
| I-19 | At most one notice is ever made at a time, and never twice. |
| I-20 | Activity signals are never used without a recorded grant, and it can be withdrawn. |
| I-21 | Tone changes the wording of a notice and never which notice fires. |
| I-22 | Every notice has copy in every tone. |
| I-23 | Every notice gated on rapport is one whose evidence cannot exist for a stranger. |
| I-24 | A fit is a function of the log and the budget alone. |
| I-25 | A fitted curve is never worse calibrated than the population default. |
| I-26 | A session rebuilt from a stored log continues it rather than restarting it. |
| I-27 | Importing an archive never destroys or alters an op the log already holds. |
| I-28 | An archive is readable without any of our code. |
| I-29 | A calibration is silent until its evidence exists. |
| I-30 | The exam outlook assumes no future study, so no number in it predicts the person. |
| I-31 | Nothing a model returns reaches the log without existing ids and explicit confirmation. |
| I-32 | Text from outside the user's own typing cannot become an instruction. |
| I-33 | A brief carries learner state and no captured content or identity. |
| I-34 | A near miss never becomes a match. |
| I-35 | Colour is never the only thing carrying a meaning. |
| I-36 | The layout is decided by the window's width, never by the device. |
| I-37 | A column of content never grows past `measure`. |
| I-38 | The party is ordered alphabetically and by nothing else, at any length. |
| I-39 | Nothing of a reader's graph leaves the device until an op says so. |
| I-40 | No unbidden surface may draw another person's knowledge. |
| I-41 | The content the app ships is byte-identical to the content the tests read. |
| I-42 | A promise is never reported as a chain, and an unfinished day is never a missed one. |

---

## Part 14 — Where it actually stands

Counted 2 Sep 2026 from the files, not from the docs. **This part is the one
that was updated after the surfaces were deleted; everything above it describes
the design, not the directory.**

> **Re-measured 20 Sep 2026.** The table below is that day's count; the rest of
> this part still carries its 2 Sep text except where a row says otherwise. The
> app came back on 2–3 Sep and has grown a great deal since.

### What is on disk now

| | |
|---|---|
| Rust | ~46,800 lines across 7 crates (`core`, `wire`, `store`, `wasm`, `ffi`, `link`, `server`) |
| App | ~33,700 lines of Dart, plus 2,300 of Kotlin and 1,800 of Swift across eight platform channels |
| Extension | ~6,200 lines of its own, no bundler |
| Content | 1,005 concepts, 1,454 edges, 2,557 cards across 16 bundles and 72 roadmaps (28 Sep 2026: UPSC, MBBS pre-clinical, engineering, careers - ADR-0097); 545 concepts carry an example and a hook, 230 a diagram |
| Ops | **schema v17** (18 Oct 2026: `CaptureRead`, a kept page's words, ADR-0115; v16 was `DateHidden`, ADR-0111; v15 was `NotePinned`, `NoteArchived` and `Band::Notes`, ADR-0110; v14 was `TaskSet`, `TaskDone`, `TaskDropped`, `KeywordsSet`, ADR-0103/0104) - 50 op kinds |
| Boundary | **152 exported `brain_*` C functions** (counted in both built `.so` on 18 Oct 2026, not the source; 148 earlier that day, 145 on 17 Oct, 120 on 26 Sep) |
| ADRs | 110 files (0001-0117, seven deleted on 2 Sep and pointed at ADR-0100) |
| Skills | 11 |
| Tests | **19 Nov 2026, after ADR-0185: 1409 Rust across 55 binaries, clippy and fmt clean; `flutter analyze` clean, 558 Flutter passed (20 skipped without a host core); the three real-core walks pass once `walk_exam_test.dart` was taught day one's new first page; all 216 goldens match; both phone cores fresh, the wasm rebuilt without `wasm-opt` (its download refused here); every extension harness passes - `palette` once the extension took the frost build's three colours (9 Nov) and `worker` once its reader chose a path before grading (ADR-0158), both stale since 9 Nov; 40 connector-host and 47 party-host checks. Skipped: `pairing.cjs` (no private IPv4 here). Not run: the app on a device.** **20 Oct 2026, later, with M14 (Review says *From your note*): 1141 Rust, clippy and fmt clean; `flutter analyze` clean, 399 Flutter passed and the same 3 failed; all three compiled cores rebuilt and fresh (wasm without `wasm-opt`); the extension's `vendor`, `wiring`, `ai`, `smoke` and `worker` harnesses pass. Not run: the camera, the other extension harnesses, the app on a device.** **Earlier on 20 Oct 2026, with ADR-0117 (You holds the Desk, Settings behind a gear): 1138 Rust, clippy and fmt clean; `flutter analyze` clean, 397 Flutter passed and the same 3 failed; all three compiled cores fresh (wasm without `wasm-opt`); the debug APK builds. Not run: the camera (no Settings frames yet), the extension harnesses, the app on a device.** **18 Oct 2026, with ADR-0116's intentions: 1137 Rust across 45 binaries (then two lint fixes, after which `brain-core`, `brain-wire` and `brain-ffi` re-ran: 1008 passed), clippy and fmt clean; 392 Flutter passed and the same 3 failed; 15 extension harnesses, 32 connector-host and 44 party-host checks; all three compiled cores fresh (wasm without `wasm-opt`); the debug APK built and carries 152 exports. Not run: the camera, `browser.cjs`, `pairing.cjs`, the app on a device.** **Earlier that day, with ADR-0115's kept pages, search and related: 1120 Rust across 44 binaries, clippy and fmt clean; 385 Flutter passed and the same 3 failed; 15 extension harnesses, 32 connector-host and 44 party-host checks; all three compiled cores fresh (the wasm built without `wasm-opt`, whose download this machine was refused); the debug APK built and carries 148 exports. Not run: the camera, `browser.cjs` and `pairing.cjs` (no Chrome), the app on a device.** **Earlier that day, with ADR-0112's screen tile: 369 Flutter passed and the same 3 failed; the Kotlin compiled by `flutter build apk --debug` and linted; no Rust changed (1104 stands).** **Re-measured 17 Oct 2026, with ADR-0111's found dates: 1104 Rust across 43 binaries, 368 Flutter passed and the same 3 failed, the same harnesses and hosts, every compiled core fresh.** **With ADR-0110's notes, earlier the same day: 1075 Rust across 42 binaries, clippy silent, all three compiled cores fresh; `flutter analyze` clean, 357 Flutter passed and 3 failed - `the world is not much larger than the sunflower drew it`, `districts that share links are drawn near each other` and `the generated site answers the real client`, which fail on master too; 15 extension harnesses, 32 connector-host and 44 party-host checks. Not run: the camera (goldens are rendered on Windows), `browser.cjs` (that machine's Chromium refused to load an extension) and the app on a device.** **5 Oct 2026, after the rename to Nogging (ADR-0105): 1047 Rust, 351 Flutter, 216 goldens, every extension harness, 32 connector-host and 44 party-host checks, 0 failed, all three compiled cores fresh; the release APK built, installed and opened on the emulator, its adaptive icon checked in the launcher.** 4 Oct 2026: 1047 Rust, 343 Flutter, 216 goldens, every extension harness (todo 29), 32 connector-host and 44 party-host checks, 0 failed, all three compiled cores fresh.** 29 Sep 2026: 1010 Rust across 40 binaries, 330 Flutter, 204 goldens, 18 extension harnesses (browser 16, pairing 9, ai 36, scene 114, drift 21), 32 connector-host and 44 party-host checks, 0 failed, all three compiled cores fresh.** 26 Sep 2026, evening: 985 Rust across 38 binaries, 311 Flutter, 172 goldens, 16 extension harnesses (browser 16, pairing 9, ai 36), 32 connector-host and 44 party-host checks, 0 failed, all three compiled cores fresh.** Earlier that day: 959 Rust, 283 Flutter, 150 goldens. Before that: **889 Rust across 34 binaries, 205 Flutter, 122 goldens, 16 extension harnesses (two more files there are a cost measurement and a preview builder, which assert nothing), 0 failed** — measured 22 Sep 2026, every compiled core checked fresh first. The golden count is stated here now because it was the one number nobody was reading: see the camera row below |

### What was deleted on 2 Sep 2026

All of it is in `../constellation-surfaces-removed-2026-09-02.zip` — 214 files,
verified byte-identical against the originals before anything was removed.

| | |
|---|---|
| `app/` | ~9,500 lines of Dart: 9 screens, 5 design files, 2 net files, the FFI binding, the iOS pod and `keep.c`, the Android scaffolding, 74 passing tests, and 22 camera PNGs |
| `design/` | The Claude Design canvas files |
| `docs/prototypes/` | The design book, the How Things Work prototype and its checker |
| `docs/design-system.html`, `docs/phone.md`, `docs/brand/` | |
| 7 ADRs | 0009, 0010, 0024, 0025, 0028, 0032, 0033 |
| 6 skills | `new-screen`, `motion`, `flutter-craft`, `apple-feel`, `run-on-android`, `build-for-ios` |
| 1 Rust test | `every_export_is_held_open_for_ios`, which read the deleted `keep.c`. **Its hazard is still real** — see the note at the top of `crates/ffi/tests/header.rs` |

Kept back from the deletion: the popup preview and its builder, relocated to
`extension/tools/preview/`, because the extension they generate from survives.

**Three invariants lost their test.** I-35, I-36 and I-37 were proved by
`app/test/screens_test.dart`. By this project's own rule they are wishes until a
surface exists again.

### Built and verified on real hardware or over real HTTP

- **Tasks, the day the core plans, and words to listen for** (ADR-0103/0104),
  driven on the `constellation` emulator on 4 Oct 2026 against the rebuilt
  core: a task written and given a deadline, planned for "in an hour", placed
  at that minute on Today's *Your day* with study flowing around it; a typed
  note's line holding *exam* found, turned into *Come back to: "…"* and placed
  at its chosen time; the notification permission asked at that moment;
  screen time switched on, Usage access granted in Android's own screen, and
  the total read back. Both alarms were seen set at the reader's minutes with
  a ten-minute window. **Not seen:** an alarm firing, a recorded room's
  transcript (no voice model on the emulator), a rest before the first block
  after four hours on screens (core-tested only), and any of it on a physical
  phone.

- The whole Rust core, every crate. `cargo test --workspace` re-run 2 Sep 2026
  **after the deletion**: **599 passed, 0 failed**, across 22 test binaries.
  Before the deletion it was 600 Rust and 74 Flutter, all passing.
- `libbrain.so` links for all three Android ABIs against NDK 28.2.13676358; all
  22 `brain_*` symbols exported.
- **The Android app runs on an emulator.** The core loads, answers, and keeps
  its log across a force-stop. `files/ops.jsonl` is real JSON Lines at mode
  0600, sequence numbers assigned by the core.
- Every screen verified on the emulator, screen by screen, and photographed by
  the camera at two device sizes, both themes, three type sizes.
- The server over real HTTP: signup, login, ops push and pull with persistence
  across a restart, content with `If-None-Match` answering 304 (10,649 bytes on
  a miss, 0 on a hit).
- **26 Sep 2026, on the Android emulator against the real core:** a Frontend
  reader's Today on *SAT 26 SEP · AUTUMN EQUINOX* with a new moon; one card
  answered and the moon at an 11% crescent, the legend reading `11% RECALL`
  and TalkBack reading the moon after the date and census; a topic of the
  reader's own declared, a card written and kept (a low tap in the answer box
  took focus), and the review asking that card first; and - after ADR-0093 -
  the first question a Frontend reader is asked being about HTML, not GMAT.
- **I-9 measured: bit-identical.** A fixed five-review chain run natively and
  through WASM, compared to 1e-12. Drift exactly zero — which also proves the
  JSON boundary is lossless for `f64`.

### Written, and never run

- **Ward, the butler (ADR-0138, 25 Oct 2026)** and **Settings as a room, You
  as a greeting (ADR-0139)**: core, wire, both boundaries, the Android nudge
  plumbing (kind, fired, opened) and the screens are written and tested
  (1166 Rust, 414 Flutter), and **the Atlas list (ADR-0140)**. **Never run on a
  device**: no brief or look-back
  has been seen arriving as a notification, and no edge swipe has left a room.

- ~~**iOS has never been compiled.**~~ **It was, on 13 Sep 2026** — macOS 26.6,
  Xcode 26.6, Flutter 3.47.4, running on the Simulator with no signing. The
  core links as two static archives force-loaded by the two Flutter xcconfigs,
  and the recipe is `docs/runbooks/run-on-ios.md`. The podspec-and-xcframework
  arrangement this row describes is gone; it is `-force_load` on a `.a` now.

  **What is still owed on iOS**, as of 20 Sep 2026:

  - **The Swift half of the seven platform channels has been compiled once.**
    All seven are written, all seven are in the Runner target, and every method
    the Dart side calls exists on the Swift side — checked name by name against
    the Kotlin twin on 20 Sep. Two of them (`encrypted`, `show`) are handled
    before the `switch` rather than inside it, so a careless grep says they are
    missing and they are not.
  - **The widget is not a target yet**, and the four steps to make one are in
    the runbook. Its minimum deployment must be **iOS 17.0, not Runner's
    15.0** — `AppIntents` is iOS 16 and `Button(intent:)` and
    `.containerBackground(for:.widget)` are iOS 17, none of them guarded. The
    runbook said "match Runner" until 20 Sep 2026, which is a build that cannot
    compile and an error naming `AppIntents` rather than the setting.
  - **A physical iPhone still needs a signing identity**, which needs the owner
    personally.
- ~~**Nothing has run in a real browser.**~~ **Paid 20 Sep 2026.**
  `extension/test/browser.cjs` loads the extension into a real Chrome over CDP
  and drives it — **16 checks, all passing on Chrome 153**: the manifest
  accepted, the service worker started, WASM instantiated inside it, the
  content script injected into its own isolated world, extraction off a real
  DOM (2,882 words out of a page with nav and footer around it), a save into
  real IndexedDB, dedup answering with the first row on the second save, the
  popup drawn by a real renderer with **no console error**, a card graded,
  an archive built and `URL.createObjectURL`'d and `<a download>`-clicked, and
  every one of those surviving the worker being killed and replaying its log.

  Every item this row listed as untested is now tested. `worker.cjs` stays:
  it is faster, it runs without a browser, and it bites.

  **Two things it still does not prove.** It cannot see what a page *looks*
  like, and it says nothing about a Chrome Web Store review — the
  `<all_urls>` question in Part 16 is untouched by any of this.
- ~~**Chrome might refuse to let an extension reach the phone.**~~ **It does
  not** (20 Sep 2026, Chrome 153). Chrome's Local Network Access work gates
  requests from *web pages* to private addresses and it was never documented
  what it does for an extension holding host permissions - which left the
  transport half of ADR-0069 resting on an assumption.
  `extension/test/pairing.cjs` stands a phone up on a real private LAN address
  (not loopback, which Chrome treats differently), backed by the same WASM core
  the phone runs through C, and drives a real extension through `pairPhone`,
  `confirmPhone` and `reachPhone`. Nine checks: the fetch accepted, both sides
  computing the same six digits independently, the sealed exchange completing,
  the phone's capture arriving in the browser's inbox, and a second exchange
  carrying nothing. **Two different machines are still unproved** - client
  isolation on campus Wi-Fi is real and no test on one machine can see it.

- **Nothing that catches a screenshot has ever caught one** (ADR-0080,
  20 Sep 2026). The whole path is written and the APK builds with it: the op and
  its projection, both boundaries, the two switches in You, `Noticing.kt` with
  its `ContentObserver`, its standing notice and its per-screenshot offer, the
  `specialUse` foreground service and the `READ_MEDIA_IMAGES` dialog. **None of
  it has run**, because an emulator cannot be handed a real screenshot the way a
  phone can and there is no physical device here. What is proved is that it
  compiles, that the consent half behaves (14 checks in
  `app/test/catching_test.dart`), and that nothing reads anything before a tap
  — the last by construction, since the image is never opened on this side.

  **The first run was a debugging session, 21 Sep 2026, and it was none of the
  three things predicted here.** On a real phone with the feature on, the app
  died about a second after launch, every launch: `newest()` asked
  `MediaProvider` for `"${MediaStore.Images.Media._ID} DESC LIMIT 1"`, and from
  Android 11 that provider rejects any SQL token in the `sortOrder` string with
  `IllegalArgumentException: Invalid token LIMIT`. It threw on the main thread
  inside `onStartCommand`, where the only `catch` named `SecurityException`, so
  it took the process down. Because the grant is an op and `_matchWatchers`
  restarts the watcher on every reread, the append-only log turned a crash into
  a brick: it happened again on the next launch, and the next.

  Fixed by moving the limit into the query-arguments `Bundle`
  (`QUERY_ARG_LIMIT`) and widening the catch. **It compiles and it no longer
  crashes by construction, but it still has not caught a screenshot** — there is
  still no physical device here, and the run that found this was somebody
  else's. The three original suspects are all still unproved: the
  `RELATIVE_PATH` word a manufacturer actually uses; whether the first
  `ContentObserver` callback fires for state rather than an event on a given
  Android version; and whether the `specialUse` service survives a Play review,
  which ADR-0080 already lists as a thing to revisit. See `docs/known-traps.md`.
- **The clipboard offer has never been shown to anybody**, on either phone. Same
  reason, and the iOS half additionally depends on `UIPasteboard.hasStrings` not
  raising the system paste banner — true as documented, never watched.
- **No physical phone of either kind.** An emulator is an x86_64 Linux kernel;
  arm64 links and is packaged and has never executed.
- `launchUrl` has never opened anything — every capture on the emulator points
  at `example.test`.
- **Keeping the screen from the tile (ADR-0112) has never kept a screen.**
  `Keeping.kt`, `KeepingScreen.kt` and `ScreenKeeper.kt` compile (`flutter
  build apk --debug`, 18 Oct 2026) and lint finds nothing of theirs but style;
  no emulator was available to the session that wrote them. Unproved: that the
  frame is taken after Android's prompt has gone rather than while it fades
  (`SETTLE_MS`, 450 ms, a guess), that a phone which pads its image rows writes
  a straight picture, and that the transparent activity is allowed to open the
  app on every Android from 13 to 16.
- ***Add to calendar* (ADR-0111) has never opened a calendar app**: compiled
  the same day, and never tapped.
- **Saekhi as the phone's assistant (ADR-0114) has never answered a press.**
  `Assisting.kt` and `Hearing.kt` compile and lint; unproved: that Android
  lists Saekhi under *Digital assistant app*, the order and timing of
  `onHandleAssist` and `onHandleScreenshot` (the session waits 1.5 s at most),
  that the screen's coordinates come out in reading order, and that voice
  typing in other apps still works with `Hearing` as the default recognizer.
- **A kept link's page (ADR-0115) has never been fetched on a phone.** The
  fetch is tested against a socket on the test machine and the reading
  against fixed HTML; unproved: what real pages give a client with no
  cookies (consent walls, script-drawn pages - both stay bookmarks), and
  *Open the page* has never opened a browser.
- **A reminder made from words (ADR-0116) has never rung.** The task it makes
  is in the day plan's nudges in a wire test, and the alarms are ADR-0103's;
  unproved on a phone: that *Say it instead*'s recogniser hands over *remind me
  to...* in a form the reader recognises, and that the alarm fires.

### Known-broken or known-missing

| | |
|---|---|
| ~~No version control, no CI~~ | **Paid 12 Sep 2026 (ADR-0058).** `.github/workflows/check.yml` runs the Rust tests, clippy, rustfmt, the Flutter analyzer and tests, and the extension's wiring and palette checks on every push and pull request. Two things it still cannot enforce: the camera's goldens, which are rendered on Windows and would fail on Linux font rasterisation rather than on a regression, and the device run, which catches what no test does. |
| **No LICENSE** | Decides whether the syllabus DAG — the stated moat — is copyable. Needs an owner decision before anything is published. |
| **No crash reporting, no logging** | The first real user is also the first monitoring. |
| **No billing** | A tier is granted by an operator by hand. When there is a processor, its webhook calls `set_tier` and nothing else moves — the point of building the mechanism first. |
| **Server has no TLS, no rate limiting, no password reset** | `/v1/login` answers as fast as anybody can ask. A forgotten password is a lost account, an email is never verified, a session never expires, there is no logout. The startup banner says so out loud. |
| **Server is one process with no file locking** | Two servers over one directory would interleave writes and corrupt them. A wall the day horizontal scaling matters; needs a design, not a quick `flock`. |
| **Cold replay is ~675ms for 100k ops** — *target is 200ms* | **Halved, and the standing diagnosis was wrong (12 Sep 2026, ADR-0063).** A load no longer builds a `serde_json::Value` of the whole log before decoding it: 100k ops went 1103ms → 675ms, the decode inside that 543ms → 149ms. With the tree gone, **78% of a cold replay is the fold, and two projections are almost all of it**: `search::Index` 219ms and `library::Library` 149ms at 100k, against under 14ms for seven of the other eight. The search index costs more than decoding the entire log, and nothing in the project had said so. Measured natively by `cargo run -p brain-wire --release --example replay_cost`; the WASM curve past 25k is still unmeasured since 30 Aug, because `cost.cjs` needs `wasm-pack` and the checked-in build is three schema versions stale. **The index's share was then explained** (ADR-0064): `erase` walked the whole vocabulary to find one document, so a note save cost 418ms against a 20k-document library and grew from there. Fixed and flat; building the index is unchanged. |
| **A panic in the core kills the host app in release** — *audited and now lint-enforced* | Still structurally true: `panic = "abort"` means `catch_unwind` in `crates/ffi` holds only in debug and test. **The audit was run on 12 Sep 2026 and came back almost empty** — nine calls outside test modules, six of them in `log::conformance` (test code that cannot live behind `cfg(test)`) and three provable from the line above them. Byte-slicing was checked by hand and is boundary-safe; `Page::opening` truncates by `chars()`, which matters for readers writing in Devanagari. The five crates from a boundary to the disk now `deny(clippy::unwrap_used, expect_used, panic, todo, unimplemented)` outside tests, so the audit is kept by CI rather than by somebody remembering (I-49, ADR-0062). What is still owed is `panic = "unwind"` or a crash reporter, and the second decides the first. |
| ~~Two of the Map's three lenses do not draw~~ | **Done 5 Sep 2026** — the Atlas draws Terrain and Helix, both from a constructed layout over the whole content graph (ADR-0036). Verified on the emulator, both lenses, tap-to-trace and pan included. |
| ~~The map parses `edges` on the surface~~ | **Paid 6 Sep 2026** — `brain_map_edges` exists on wire and FFI, and `Territory` reads it (ADR-0038). |
| ~~Nothing surfaces the diagnosis~~ | **Fixed 6 Sep 2026, and it was the worst hole in the project.** `Session::diagnose` computes the sentence this product exists to say, was exported to WASM only, and **had no FFI export at all** — so the phone could not ask. It is now on Today, above Review, and verified on a device from a seeded log (ADR-0038). |
| ~~No goal date~~ | **Stale when read on 12 Sep 2026.** `GoalSet` is asked for by `app/lib/sheets/exam_day.dart`, minted through `brain_goal_set_op`, and read by You and by the fade line; `brain_outlook` answers `has_date: true` once it is set. Nothing about this row was true any more. |
| ~~Duplicate detection unreachable~~ | **Reachable 12 Sep 2026 (ADR-0061).** `duplicates_of_hash` is on both boundaries and the extension asks before it writes, so a re-save is a sentence rather than a second row. `duplicates_of` could never have fixed it: it takes a capture that already exists, which is one capture too late. |
| **Nothing stores the content it hashes** | `CaptureSaved.content_hash` has a store to point at; the extension still throws the extracted text away after hashing it. **Since 26 Sep 2026 it reads it first** - the core files the save against the concepts it names (ADR-0090) - and still keeps none of it. |
| **The phone files no saves** — *26 Sep 2026* | Everything the phone keeps is a note, and notes are read against the syllabus when asked, so nothing is lost today. But the phone writes no `CaptureSaved`, so `Brain.fileCapture` has no caller: the first phone path that saves a link must call it, or its saves are the only ones the syllabus cannot find (ADR-0090). |
| **The extension's popup draws no moon** — *26 Sep 2026* | The core answers `recall` and `season` on `today` for every surface; only the phone draws them (ADR-0092). |
| **The extension's popup still draws the sky, not the scene** — *26 Sep 2026* | Today's hero is a painted landscape (ADR-0094, 0095) and the home-screen widget paints it too; the popup still draws stars. The core answers the scene for any surface |
| **The owner has not seen the new Atlas on a phone** — *26 Sep 2026* | ADR-0091 rearranged every place. The research that morning proposed an HTML prototype first; it was built in Dart instead and checked by measurement and the camera. |
| **Content extraction is a density heuristic, not Readability.js** | Worse on SPAs and heavy comment sections. Readability is Apache-2.0 and safe to vendor when quality starts to matter. |
| **Accessibility: one thing left, and it needs hardware** | `Semantics` exists on the pips, census and map (I-35). Sheets are route scopes with both exclusions and two spoken ways out (I-48, ADR-0059). **This row was wrong for weeks in two directions**: it claimed the popup had no keyboard path, when all three of its overlays take `keydown`, move focus on open, and the markup carries 23 `aria-*` attributes and nine roles; and it claimed the sky ignored Reduce Motion, which `sky.dart` has honoured since it was written. What is genuinely left is the one thing no test here can do: **a real screen reader on a real device.** |
| ~~No empty state has been designed~~ | **Wrong when written, and fixed on the half that was true (12 Sep 2026, ADR-0060).** Every empty state is designed and commented - `arrival.dart` from what the core answers on an empty log, You's honest empty sky, Path's absent band. What was true is that **no camera had ever pointed at day one**: the fixture existed, one key of it was read, and Today, Path and You were shot only as a reader a week in. Day one now has a generator and nine photographs, and the first thing they showed was a duplicated headline nobody had seen. |
| **The design book has no builder and no check** | The popup preview is generated from source and the explainer prototype is asserted against Rust tests. The book is hand-authored and will drift silently. Either give it a generator or demote it in writing to a record of intent. |
| **Every surface carries its own compiled copy of the core, copied by hand** — *now checked, not eliminated* | Three surfaces consume one core (rule 3) and each runs a build artefact somebody made separately: two `libbrain.so`, two `libbrain.a`, one `brain_bg.wasm`. Nothing rebuilds them, and **nothing in the sweep looked at one**. On 20 Sep 2026 the committed `libbrain.so` was seven days behind `crates/` and missing twenty exports `brain.dart` looks up by name, so **the Android app could not start** — for a week, with `cargo test`, `cargo clippy`, `flutter analyze`, `flutter test` and every extension harness green throughout. The schema guard in `brain.dart` only fires when the schema *number* moved; a changed interval or a new export moves nothing it can see. `node tools/core-freshness.cjs` now compares a content fingerprint of `crates/` (not an mtime — a fresh clone has no useful mtimes) against a `.built-from` stamp beside each artefact, and runs in the sweep and in CI, where the `.so` files are committed and so it bites. **The hand copy is still a hand copy.** What would remove the hazard rather than report it is a build that produces all five artefacts in one command. |
| **A mode pushed by the shell owes an opaque ground and a drawn way out, and nothing enforced it** — *one of two was broken* | `showSheet` wraps its child in `Sheet`; `pushSheet` wraps it in nothing and the shell draws it over the live destination. `Curious` returned a bare `CustomScrollView`, so Today showed straight through it — two full screens of text on top of one another — and it could only be left with Android's system back, which iOS does not have. Fixed 20 Sep 2026, and `app/test/modes_test.dart` now asserts both for both modes. **The lesson is about the camera**: 122 goldens shoot each screen *standing on its own*, where there is nothing behind it to show through, so no golden could ever have caught this. |
| ~~The camera had been red for ten days and nobody was reading it~~ | **Found and paid 22 Sep 2026.** 28 of 122 goldens had been failing since **12 Sep** while ten days of features landed — the capture key, the *Bring your own AI* and *Pair a browser* rows on You, Curious becoming lettering. Everybody's working assumption for that kind of failure is drift, and **inside the drift were two real defects**: Today's primary action drew **"Begin re…"** at 200% on a 360pt phone, and the Atlas printed map names straight through its own lettering (*What no syllabus claims* over *The filesystem tree*). Both are fixed, both now have tests that were checked by breaking them (I-56), and all 122 are re-recorded. **Nothing will tell you this is red**: `flutter test` does not collect the camera by design, and CI cannot run it because the goldens are rendered on Windows and Linux font rasterisation would fail them on something that is not a regression. It is the same shape as the stale `libbrain.so` — every other check green, and the one nobody ran holding the answer. |
| **The Atlas title and its lens switch collide at 200% type** — *found 22 Sep 2026, not fixed* | *Atlas* is set in `Typo.hero` and shares a `Row` with the TERRAIN/STARS switch. At 200% on a 360pt phone the word wraps to three lines — *At / la / s* — and the switch draws across the second one. It is **not** new: it is in the 12 Sep golden too, which is the other half of what a camera is for, since a golden records whatever it sees and this had been recorded as correct for ten days. Left alone deliberately, because the fix is a layout decision (does the switch drop below the title at large type, or does the title stop being a display word?) and that is a design call, not a bug fix. The re-recorded `atlas-small-*-200` goldens still show it. |
| **Nothing writes `AiCallMade`** | Because nothing makes a call yet. The meter reads an op nothing produces. |

### The one architectural decision still unresolved in the schema

**`Feature::SuggestedLinks` has no rung.** `readiness::LADDER` holds fourteen
entries for fifteen features; position 11 is deliberately vacant because nobody
has decided what makes two notes look like they are about the same thing.

---

## Part 15 — What is left, and what blocks each

| | Work | Blocked by |
|---|---|---|
| 1 | Voice capture UI — hold to talk, live matching, release to review | a platform channel per OS. The Rust half is done and tested |
| 2 | The shade tile | 1, plus Kotlin `TileService` and a Swift `ControlWidget` |
| 3 | Camera capture into `brain_read_scan` | a platform channel per OS. The Rust half is done and tested |
| 4 | Free recall, spoken | 1 |
| 5 | The party — roster row, friend's graph, share-sheet image | a server that answers liveness for two paired accounts, and the screens. The core is built |
| 6 | Aliases in the content bundle | nothing. The field is read; no bundle uses it yet |
| 7 | Two panes at 840pt | a shell state machine: selection lives in the left pane, the right pane never navigates |
| 8 | The study desk, three panes | 7. ~~plus a core change~~ **`Library` indexes captures by concept since 26 Sep 2026** (`Library::about`, ADR-0090) |
| 9 | The AI route — transport, system prompt, server proxy | nothing in the core. The shape it must fit is built |
| 10 | The remaining twenty FSRS weights | a real optimiser under the same step-budget rule |
| 11 | ~~Roadmap and mindmap map lenses~~ | **Terrain and Helix shipped 5 Sep 2026** (ADR-0036). The roadmap lens is the Path screen and is not owed twice |
| 12 | The rest of the syllabus | curation time. This is the moat |

**Nothing on this list is blocked on a decision.** What remains is hardware, a
server, screens, and content.

---

## Part 16 — Still genuinely open

Do not settle these by assuming an answer.

### Product

- **Who are the patient zeros, concretely?** There is no dogfooding — the owner
  is not preparing for any of these exams. This is the highest-value unknown in
  the project. Do we have access to actual GMAT/CAT candidates?
- **Where exactly is the free/paid line drawn?** And what does Pro unlock?
- **Who builds the Concept DAG** — curated by us, AI-generated then reviewed, or
  crowd-sourced? Leaning: AI-generated from official syllabi, human-reviewed.
- **Who writes the flashcards** — user, AI, or AI-drafts-user-edits?
- **The name.** Working name: Constellation. *(Settled 21 Sep 2026 as **11x**,
  again 5 Oct 2026 as **Nogging**, at `nogg.ing`, its mark a kabuto with 11x
  hidden in it (ADR-0105), and again 28 Oct 2026: the product is **Saekhi**,
  the owner's nickname, said "SAY-khee", its mark a calligraphic S (ADR-0144);
  the code keeps `constellation` as its identifier.)*
- **Three proposals written 23 Sep 2026, awaiting the owner:** the first
  session walks the prerequisite graph and a recalled concept vouches for what
  it stands on (ADR-0085); every word in one catalogue in the core with the
  language passed in like the clock, for Japanese and Korean first (ADR-0086);
  and a visual pass of paper, ink and the 11x seal, every effect bound to a
  moment the reader caused (ADR-0087), which is shown as a prototype before any
  code. Decided and built the same day: ADR-0083 (screenshots by share; Android
  built, iOS extension written) and ADR-0084 (a crash is contained once and
  never repeated). Also built that day: two more home-screen widgets, *Sky*
  and *Say it*, on both platforms (the iOS ones as sources in the widget
  target that is still to be made).
- **The extension, brought level with the phone (23-24 Sep 2026).** A new camera
  (`extension/test/camera.cjs`) found that grading in the popup had never counted
  for a syllabus card - the worker wrote a review every projection drops - and
  that the toolbar showed an unread count the product refuses. Both are fixed,
  with tests. The popup is now on the phone's instrument pass: a ledger, the
  core's own headline or diagnosis, names from the core (a new WASM `titles`),
  the whole followed path as the sky, the phone's words and its three typefaces.
  **Still open, and the owner's call:** the extension asks for `<all_urls>`,
  which ADR-0079's on-by-default page button needs and which puts Chrome's
  broadest install warning in front of every reader.
- **Connectors for AI apps (ADR-0089, built 24-25 Sep 2026).** Two switches on
  You - *What you studied* and *Your notes* - each its own `ConnectorAllowed`
  grant (schema 11). Turning one on makes an address on the phone that the
  reader pastes into Claude (or ChatGPT, Gemini's CLI, anything MCP); their
  assistant then reads a copy the phone publishes on each launch, sealed so the
  host cannot read it (`crates/link/src/lend.rs`). Studied lends names and
  standings and **never the syllabus text** (I-58, searched over every bundle);
  Notes lends notes as typed and saved pages by title only. The host is
  `connect/`, a Cloudflare Worker running the extension's WASM core. **Not
  deployed**: `node connect/stand-up.cjs` needs the owner's Cloudflare login,
  and the app shows the rows only when built with `BRAIN_CONNECT_URL`. Grok
  joined the own-key providers. **Still owed before a store listing:** the
  privacy policy and Play's data-safety form must say a sealed copy goes to our
  server when a connector is on.
- **Diving deeper is one sheet (ADR-0088, built 24 Sep 2026).** A concept opened
  from inside a concept sheet replaces the page and joins a trail across the
  top, instead of stacking another sheet and another scrim. Back steps out one
  concept at a time; one tap behind the panel leaves from any depth. Checked on
  the emulator three deep. **No swipe-back inside the sheet yet** - iOS will
  want one.

### Technical

- **Concept ID scheme** — content-addressed or centrally issued. They are global
  and shared across users, so they must be stable.
- **Sync conflict policy** for the same op arriving twice.
- **Block ID generation strategy** (I-7 has tests; the strategy is not settled).
- **Auth in M1 or M2?** Currently assumed M2.
- **The extension's `<all_urls>` permission.** It injects a content script into
  every page, and both are needed only for the ambient selection button.
  Everything else could run on `activeTab` plus `chrome.scripting.executeScript`.
  This is the hardest part of a Chrome Web Store review and the biggest trust
  cost at install — and the tradeoff is real, because `activeTab` cannot give
  you a button that appears when you select text. Needs a decision, not a patch.
- **The workings surface has no rung**, deliberately for now. It is reached by
  pressing a star and nothing says a star is pressable. Candidates: "has opened
  the Map three times", or the first time a page the reader is already on would
  have more than one lit principle.
- **Nine cross-references cross the boundary; the rest are a count.** Nobody has
  seen a page where the real number is two hundred, because no such page exists
  yet in the data.

### The three that share only a word

- **"In-house voice"** — an owned *product surface* over the platform recogniser
  (designed, ships now), or owned *models* (a departure from ADR-0004, a
  different project entirely).
- **"Our own AI"** — ADR-0004 settled that inference is a hosted API. Training
  models, an owned prompt-and-eval layer, or more on-device matching? These are
  three different projects wearing one phrase.
- **A core that evolves further** — the calibrations are the current answer.

---

## Part 17 — The risks, named honestly

1. **Build and release ops across five platforms plus a Rust dylib requires the
   owner directly** — Apple developer account, code signing, certs, store
   listings. Cannot be delegated.
2. **Debugging dependency.** The owner does not write code and is still learning
   Rust, so Rust-level failures block on external help.
3. **The syllabus content is the moat, not the code.** Budget curation time.
4. **No dogfooding.** Real candidates are needed early and deliberately.
5. **UPSC current affairs is an editorial operation, not a software feature.**
   Do not start it casually.
6. **Artifact URLs are not durable — the files are.** Verified across two
   sessions: seven prototypes for this project were deleted server-side, one
   fifteen minutes after publishing, twice. Everything lives in
   `docs/prototypes/` now. Do not record artifact URLs in a document.

---

## Part 18 — Traps that cost somebody an afternoon

These look like bugs and are deliberate. The full list is `docs/known-traps.md`
— seventy entries. These are the ones most worth carrying into a rewrite.

**Core**

- `OpKind::category()` has no wildcard arm on purpose — that is what makes a new
  variant fail to compile until it is placed.
- `Projections::apply` is a hand-written list of calls, not a loop.
- Migrations patch untyped JSON, not typed values — a typed migration would have
  to compile against a schema that no longer exists.
- `Session` holds a graph and syllabus that never came from the op log. Content
  is loaded, not logged.
- Ops are never updated or deleted, even for obvious mistakes.
- Projections can be deleted entirely and it is not data loss.
- **A widening migration step does nothing at all**, and that is the point.

**FSRS**

- FSRS treats anything under 24 hours as "same day", not just zero elapsed.
- `initial_difficulty` is not clamped, and its caller depends on that.
- Temperature right after a review is the same for every grade.
- `Params::interval` never returns less than a day.
- `interval()` at 90% retention is the same for every curve shape.
- The fit is a grid search in a codebase that could obviously do calculus —
  because determinism across devices beats elegance.
- `refit` returning `Some` twice in a row is not a bug.

**Companion**

- Rapport counts days shown up, not days since install, and there is no way to
  skip it.
- Nothing records which suggestions were *offered*, only which were taken.
- `Notice::say` is recorded on being shown, not on being clicked.
- The companion writes its own sentences instead of asking a model.

**Extension**

- The WASM bundle is deliberately *not* web-accessible.
- `chrome.tabs` does not need the `tabs` permission.
- `getElementById` returns null for a typo, and null waits.
- `worker.cjs` rewrites two import specifiers and will break if you rename.

**Build and platform**

- The pinned GNU toolchain cannot build `windows-sys` 0.53 or newer.
- Two build systems, and neither knows the other exists.
- The Rust target name is not the Android ABI name.
- `minSdk` and the NDK linker's API level are the same number written twice.
- **iOS throws away every export, because nothing references them** — hence
  `keep.c`, which must learn about every new C export in the same change.
- `lipo` cannot merge a device and a simulator slice, and it is right not to.
- A release APK cannot be inspected, so verify storage with the debug one.
- `canLaunchUrl` answers false on Android 11 and true on Android 10.
- **The two status-bar brightness flags are set to opposite values**, because
  the two platforms name the flags after opposite things.

**Flutter**

- There is no `Navigator`, and back is handled by hand.
- A widget test's surface is 800×600, and every screen is a lazy list.
- `flutter test` measures a font the app does not ship.
- An emoji font can break the one rule the palette has.
- A `double` where Dart expected an `int` produces a grey screen.
- `drawScale` is clamped at 1.5 when the type it follows goes to 2.0.
- `SkyBand` ignores text scaling while everything around it obeys it.
- **A screen reading a field the core does not send fails silently, and did** —
  `library['inbox_count']` was never sent, so You said *nothing yet* with five
  unread saves behind it.
- `brain_map_nodes` returns touched concepts only, and that is deliberate.

**Two that are about testing itself**

- **A fake that is wrong in the direction of passing is worse than no fake.**
  Writing the worker harness produced two such faults — firing a transaction's
  `oncomplete` before its requests' `onsuccess`, so a full store read back
  empty; and cache-busting `background.js` while Node reused the same
  `lib/db.js`, so a "fresh install" was quietly the old one.
- **A projection replay that leaves the log empty passes every test.** This was
  the worst bug the project has had: `load_stored` replayed into the projections
  only, so the log came back up empty, the next `record` reissued sequence 1,
  and IndexedDB — keyed by `seq` — overwrote its own oldest op. Every service
  worker wake, roughly every thirty idle seconds. **253 tests passed
  throughout**, because none of them replayed a log and then recorded, which is
  the only thing the real system ever does. Fixed by `MemoryLog::reinstate`,
  pinned by I-26 at both boundaries.

---

## Part 19 — If you are starting over

### Keep, without reconsidering

1. **The append-only op log.** Everything good in this design falls out of it.
2. **The Rust core with surfaces that decide nothing.** The moment logic exists
   in two languages it exists in two versions.
3. **One wire format, two adapters.** Learned the hard way when `brain-wasm`
   owned the DTOs and a second surface meant either duplication or wasm-bindgen
   inside an iOS binary.
4. **Pure replay, enforced by lints rather than by review.** `clippy.toml`
   denying `SystemTime` with the reason in the error message is worth more than
   any amount of documentation.
5. **The glossary.** It is the highest-leverage document in the repository.
6. **The invariant list, where each one names its test.**
7. **ADRs, immutable, for anything that was a real choice.** The *why* is the
   thing that cannot be recovered from reading code later.
8. **`content/gmat-quant.json`.** It is small, it is correct, and it is the only
   part of this that is genuinely hard to reproduce.
9. **The refusals** — no streaks, no badges, no countdown, no locked rows, no
   ambient capture. They are the product's spine, not its decoration.

### Do differently

1. **Put it in git on day one.** No version control is why "start over" is even
   a phrase that came up. Everything else on this list is downstream of it.
2. **Add CI in the first week.** Four commands. Three separate documents claimed
   CI ran them and none did.
3. **Pick the LICENSE before publishing anything.**
4. **Write the empty state first, not last.** It is the screen every single user
   sees and it is the last one anyone drew.
5. **Get one real candidate in front of it before building act two.** No
   dogfooding is the highest-value unknown and it has stayed unknown for the
   entire project.
6. **Test the thing the real system actually does.** The worst bug survived 253
   passing tests because no test replayed a log and then recorded. Write the
   full-cycle test first.
7. **Do not let a design document be the source of truth for a number.**
   Fourteen visual bugs were all *a number transcribed without the rule that
   produced it*. Either generate the surface from the source or accept that the
   book is a record of intent.
8. **Build the camera early.** Every one of those fourteen was invisible to
   assertions and obvious in a screenshot at 360×800 at 200% type.
9. **Do not build a feature the core cannot already answer.** The four unreachable
   plates existed because the design book had screens with no boundary call
   behind them, and `with_graph` went unexposed for the entire project — every
   surface ever built ran on an empty graph, and it looked new rather than broken.

### The order to build in

1. Core: log, ops, projections, migration. Nothing else compiles usefully first.
2. Content: the smallest correct DAG for one exam.
3. One surface, end to end, on real hardware, before a second exists.
4. FSRS pinned against reference vectors **before** anything renders a schedule.
5. Then the second surface, which is what proves the boundary.
6. Server last. It is a relay, and everything works without it.

---

## Part 20 — The documents this replaces, and which still matter

| File | Still worth keeping |
|---|---|
| `docs/glossary.md` | **Yes, first.** The vocabulary is the design. |
| `docs/invariants.md` | Yes — this file lists the invariants, that file names their tests. |
| `docs/known-traps.md` | Yes. Seventy entries; Part 18 is a selection. |
| `docs/adr/` (33 ADRs) | Yes. The reasoning, immutable. |
| `docs/phone.md` | **Deleted.** Its behaviour rules are Part 9 here. |
| `docs/prototypes/design-book.html` | **Deleted.** Its measurements are Part 10 here. It was never regenerated or checked, which is why it was the first thing to go. |
| `docs/architecture.md` | Superseded by Part 4 here, but keep it near the code. |
| `DECISIONS.md` | Superseded by this file for the *what*; keep it as the running open/settled ledger. |
| `AGENTS.md` | Yes — it is the entry point that makes any of the above get read. |

**Precedence when two documents disagree:** the code, then an ADR, then the
design book for appearance, then `phone.md` for behaviour, then everything else.

---

*Written 2 Sep 2026. Every number in Part 14 was counted from the files on that
day. Every claim about what has run somewhere says where.*

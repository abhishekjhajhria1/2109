# Project Decisions

> **2 Sep 2026 — the surfaces were deleted.** The Flutter app, the design
> system, `docs/phone.md`, `docs/prototypes/`, `design/`, the seven app/design
> ADRs (0009, 0010, 0024, 0025, 0028, 0032, 0033) and the six app-only skills
> were removed so the surfaces could be rebuilt from nothing. All of it is in
> `../constellation-surfaces-removed-2026-09-02.zip`.
>
> **What survives:** the Rust core and its two boundaries, the server, the
> browser extension, the content, and
> [`WHAT-WE-ARE-BUILDING.md`](WHAT-WE-ARE-BUILDING.md) — which describes the
> whole product, deleted parts included, and is the thing to rebuild from.
>
> Rows below that describe app screens, phone behaviour or emulator runs are
> **history now, not status.** They were kept because they record what was
> learned and what it cost; they no longer describe anything in this directory.


Living document. Anything under OPEN is not yet decided. Do not relitigate what
is settled; do not assume what is open.

Decisions with real alternatives get an ADR in `docs/adr/`. This file is the
index of current state; ADRs are the reasoning.

---

## Product

**One-line:** A second brain and learning roadmap that models *you*, not just your notes.

**Positioning / GTM:** Second brain + roadmap app that helps users prepare for
exams while keeping everything in one place.

**Audience (v1):** College students preparing for **GMAT / GRE / CAT**. UPSC later.
Specifically people who would benefit from Obsidian but either haven't found it
or find it too heavy.

**The wedge:** Obsidian stores knowledge but has no model of the learner. We
track per-Concept state - seen / encoded / recalled / decaying / blocked. Once
that exists, the graph, roadmap, reminders and review queue all become views of
one underlying number rather than separate features.

**The second life:** the app must not die when the exam does. Once someone stops
preparing, the value moves to the map they built and what can be said across it.
The shape of that is **How Things Work** (ADR-0013), after Macaulay's book:
principles rather than topics, cross-references as the payload, openable
anywhere with no chapter one - and every principle drawn at *this reader's*
temperature, so the same page reads differently to two people. Reading it lights
stars, so curiosity keeps feeding the same second brain. This is also why
storage is not end-to-end encrypted by default (ADR-0011 section 4): an
assistant that cannot read the corpus cannot do any of it.

**Design principle:** Over-engineered substrate, deliberately minimal surface.
Features unlock on *detected need*, not on time or usage milestones (50 notes
with zero links -> offer linking, once, in context). Power users get one switch
to enable everything.

---

## Settled

| Decision | Choice | ADR |
|---|---|---|
| First surface | Browser extension (MV3, TypeScript - forced; Flutter cannot build extensions) | |
| App stack | Rust core + Flutter (Windows/macOS/Linux/iOS/Android) | [0002](docs/adr/0002-rust-core-three-surfaces.md) |
| Rust bridge | `flutter_rust_bridge` v2 | [0002](docs/adr/0002-rust-core-three-surfaces.md) |
| Core targets | WASM (extension) / FFI (Flutter) / native (server) | [0002](docs/adr/0002-rust-core-three-surfaces.md) |
| What ships to a phone | **Per-ABI APKs, never the fat one.** One APK carrying all three architectures is 75.7 MB and two thirds of it is libraries the device cannot run; the arm64 split is 28.9 MB. ML Kit stays *bundled* inside that (11 MB) so a screenshot can be read with no network. See `docs/runbooks/build-for-mobile.md`. | |
| Backend | Rust, `tiny_http`, append-only files. **Not** axum and not Postgres — see ADR-0020 and the note in `crates/server/Cargo.toml`. pgvector when there is something to embed. | [0020](docs/adr/0020-a-file-not-a-database.md) |
| Accounts | Argon2id passwords, opaque session tokens stored hashed, one append-only file. The user id is a random `u_…`, never the email. | [0022](docs/adr/0022-accounts-content-and-entitlement.md) |
| Entitlement | **Server-side, never an op.** The log is client-writable, so a `TierChanged` op would have been a free upgrade for anybody who read the schema. | [0022](docs/adr/0022-accounts-content-and-entitlement.md) |
| Content delivery | Bundled in the app as the offline floor, served from `/v1/content` and cached by the sha256 of its own bytes. A syllabus fix ships without an app store review. | [0022](docs/adr/0022-accounts-content-and-entitlement.md) |
| Explanations, and when the format bumps | Prose about a concept is a field **on the concept** in the content bundle, held by the core and answered on `brain_concept`, so no surface ships prose of its own. Additive optional fields do **not** bump `format`: the number is a refusal, not a changelog, and an old build refuses a newer bundle whole. Bump only when an old build would be *wrong*, not merely *poorer*. | [0034](docs/adr/0034-prose-in-the-content-bundle.md) |
| Graph storage | Adjacency table in Postgres. **Not** a graph DB - per-user graphs are 1k-100k nodes and fit in client memory. Layout computed client-side. | |
| Source of truth | Append-only op log; everything else is a rebuildable projection | [0001](docs/adr/0001-append-only-op-log.md) |
| Sync | Delta pull by sequence number. Local SQLite on every client. **No CRDTs in v1.** | [0001](docs/adr/0001-append-only-op-log.md) |
| Capture posture | **Explicit only.** Nothing captured without user action. Ambient logging is opt-in, per-domain, much later. | |
| Spaced repetition | **FSRS-6** (21 weights), not SM-2 and not FSRS-5. Pinned against `fsrs-rs` reference vectors. FSRS-7 has no fitted production default anywhere yet. | [0008](docs/adr/0008-fsrs-6.md) |
| Op schema | Closed typed `OpKind` enum; Projection/Query split keeps the clock out of replay | [0005](docs/adr/0005-op-schema.md) |
| The party | Server-mediated, so **there is no `PartnerSeen` op** — a fact about somebody else has no business being permanent in your log or your archive export. The roster is ops; liveness is a day-resolution server answer the surface caches. Uncapped, and **alphabetical is the only ordering there will ever be**. | 0033 *(removed — in the zip)* |
| Sharing a graph | One switch for the whole party, three grains — `nothing` / `shape` / `warmth` — and the safe state is the *absence* of the op. A friend's graph is a place you navigate to; the always-on row never draws one. The social image is rendered on device into the share sheet: no upload, no link, no invite code. | 0033 *(removed — in the zip)* |
| Typed edges | Four kinds ship: `Requires`, `PartOf`, `ExampleOf`, `Contradicts`. Only `Requires` constrains learning order. | [0005](docs/adr/0005-op-schema.md) |
| Reading time | Derived from a `words` count on `CaptureSaved` at 220 wpm, not stored | [0006](docs/adr/0006-capture-carries-its-length.md) |
| Sequence numbers | Server assigns all of them; clients hold an outbox of unsequenced ops. Removes seq conflicts entirely. | |
| Concept identity | Curated concepts use namespaced slugs (`quant/arithmetic/ratio-proportion`); user concepts use ULIDs. Interned to dense indices inside graph algorithms only. | [0005](docs/adr/0005-op-schema.md) |
| Exam modelling | Global Concept DAG + per-exam Syllabus Node overlays. GMAT/GRE/CAT together (~1.3x the work of one), UPSC later. | [0003](docs/adr/0003-shared-concept-dag-exam-overlays.md) |
| AI inference | Hosted API. Haiku 4.5 per-user, Opus 5 for one-time content, prompt caching, Batch API for non-interactive. **Not self-hosted** - that is ~20x more expensive at our scale. | [0004](docs/adr/0004-api-inference-not-self-hosted.md) |
| AI business model | Free tier metered off the op log, then paid to go deeper | [0004](docs/adr/0004-api-inference-not-self-hosted.md) |
| Editor | **Tier 1 built, 6 Sep 2026** — and with no `flutter_markdown` either: one `EditableText` over `brain_note_save_ops`, which is the only call it makes. The core parses the markdown, reconciles the blocks and answers the ops, so the surface never decides what a block is. Tier 2 (`appflowy_editor`) only if people ask for block editing; Tier 3 (CodeMirror in a WebView) probably never. `super_editor` still rejected — flat document model, no nesting. | [0050](docs/adr/0050-a-note-is-stored-as-what-was-typed.md) |
| Extensibility seams | `Projections` registry, exhaustive `OpKind::category`, a `migrate` version chain, and the `Session` facade. | [0007](docs/adr/0007-extension-seams.md) |
| Schema evolution | Old logs migrate forward automatically; a log from a newer build is refused rather than guessed at. | [0007](docs/adr/0007-extension-seams.md) |
| Extension build | No bundler, no npm install. Plain ES modules; the only compiled artefact is the WASM core. | |
| Extension storage | IndexedDB holds the op log; the WASM core holds the projections. The service worker replays the log on every wake. | |
| Extension wiring | The manifest is checked against the code by `extension/test/wiring.cjs`, which needs no build and no browser. Permissions, web-accessible resources and import paths all fail silently in Chrome otherwise. | |
| Package naming | The core crate is `brain-core` (lib `brain_core`), not `core` — a package named `core` collides with the built-in the moment anything depends on it. | |
| Pocket/Raindrop/Instapaper import | **Yes.** Simple export formats, ~2-3 days, and Pocket's 2026 shutdown left a large audience with exportable libraries and nowhere to land. | |

| What "next" means | `Roadmap::next` filters on **`is_unlearned`**, not `is_actionable` — *ready* is true of a concept held for a month, and Today's heading says **Next**. `Mastered` is excluded and only `Mastered`: encoded is still being learned. Today additionally drops anything the diagnosis block just named, reconciled **on the surface** because the core cannot know what else the screen is showing. | [0043](docs/adr/0043-next-means-not-yet-learned-and-is-said-once.md) |

| The review card | **Centred in the space it has**, not pinned to the top — a card is three lines on a screen with the grades at the bottom, and pinned it left half the screen empty. The answer *grows* on the reveal curve so the question does not jump. | [0042](docs/adr/0042-the-review-card-is-centred-and-the-maths-is-set.md) |
| Maths in content | **Unicode, not programmer notation**: `(a + b)²`, `2⁻³`, `2³ × 5¹`, `πr²`. Conversion named its multiplication sites explicitly rather than matching ` x `, because `-1 < x < 0` is a variable and a blind replace would have shipped nonsense. **No lint enforces this yet.** | [0042](docs/adr/0042-the-review-card-is-centred-and-the-maths-is-set.md) |

| The second brain | **The boundary is open**: notes, blocks, highlights and user-drawn typed links all have wire functions and FFI exports. Almost none of it was new — `Notes` (backlinks, unresolved `[[links]]`, tags) had been folded on every op since it was written with **no accessor on `Session`**. No schema change. The editor followed on 6 Sep and immediately found that a note did not survive the round trip through the log — markers stripped, silently (I-46). | [0048](docs/adr/0048-the-second-brain-had-no-door.md), [0050](docs/adr/0050-a-note-is-stored-as-what-was-typed.md) |
| Voice | **Android built, 6 Sep 2026.** `Speech.kt`, a `MethodChannel` onto `SpeechRecognizer` — it cannot be done in Flutter, and no package would change that: speech needs a microphone and a recogniser and both are the platform's. On-device from Android 12 (`createOnDeviceSpeechRecognizer`); a request rather than a promise below it. The core already did everything after the words — live concept matching on partials, polish, free-recall marking — and had done for months. iOS is owed. | [0051](docs/adr/0051-speech-is-the-platforms-and-everything-after-the-words-is-ours.md) |
| AI, and what may be kept | **Proposed, not built.** Bring your own key, held in settings and never in the log; calls go direct to the provider. Transcripts for training are **opt-in via a `TrainingAllowed` op** that defaults off and is withdrawable, and they live **server-side, not in the op log** — an append-only log and a right to delete cannot both hold on the same bytes. Blocked on server TLS. | [0049](docs/adr/0049-bring-your-own-key-and-what-may-be-kept.md) |

| Sharing | **The map as a card, rendered on the device and saved as a PNG.** No upload, no invite code, no watermark, no comparison — the refusals from ADR-0033 come with it. It fills the space in You that was grey dust for anybody on a short roadmap, and it is the only organic reach a product refusing streaks and badges is allowed. A system share sheet needs a platform channel and is not built. | [0047](docs/adr/0047-the-empty-space-becomes-a-card-you-can-send.md) |

| When the map arrives | **`ExamsChosen(1)`** — the moment there is a syllabus to draw. It was `ConceptsLit(10)`, then `(3)`, both chosen when the Atlas drew only *touched* concepts; ADR-0036 removed that premise and the gate then hid a complete world from anyone who had just chosen a roadmap. | [0046](docs/adr/0046-the-map-arrives-with-the-roadmap.md) |
| The roadmap list in You | **A row that opens a sheet**, not thirty-seven rows inline at the bottom of a settings page. The sheet reuses the picker's rows so two screens cannot disagree about one set of facts, and adds the thing day one cannot know: which are yours, and the overlap on the rest. | [0046](docs/adr/0046-the-map-arrives-with-the-roadmap.md) |

| Roadmap content | **51 roadmaps, 460 concepts, 920 cards, all explained.** `skills.json` added eight and closed the prose gap in principle; `hardware.json` adds ten for **electrical and hardware engineering** — the first discipline here that is not software, on a shelf of its own — and `hard-won.json` adds three for what is known but never assigned. Every concept in every bundle now carries an `explanation`, so no sheet opens blank. **No test can see a missing one**, so the way that stays true is writing prose with the bundle rather than after it. | [0045](docs/adr/0045-a-roadmap-concept-carries-prose.md), [0052](docs/adr/0052-the-syllabus-leaves-software.md) |

| Today's hierarchy | **One display voice per screen, and it goes to the finding.** Today set `10 cards due.` as the hero and the diagnosis at 22pt two hundred points below it, so the screen opened with a queue length every flashcard app has shown since 2006 and buried the sentence this product exists to say. `_Lead` now allocates the one block of Fraunces — the missing foundation where there is one, the core's own headline where there is not — and the displaced count moves onto the *Review* row so it is still said exactly once. Section labels left the serif for a tracked sans in capitals, drawn but never announced. | [0053](docs/adr/0053-one-voice-per-screen-and-colour-that-only-means-heat.md) |

| Colour on a row | **A tile carries no colour; a pip carries the temperature.** `Tile` lost its `color` parameter outright, so all nineteen call sites had to say what their row actually claims — *Review* had been drawing in `encoded` amber, which is a temperature it does not have. The pip sits inside the subline's own line box as a `WidgetSpan`, immediately before the temperature's word, so colour and word are one phrase and I-35 holds by construction. On the map, **unlit is a ring and everything above it is a disc** — a difference of shape, which survives light mode, greyscale and a colour vision deficiency where hue alone fails all three. | [0053](docs/adr/0053-one-voice-per-screen-and-colour-that-only-means-heat.md) |

| The instrument pass | **Graphite and black, the reader's own sky on Today, and every number drawn.** Neutrals lost their blue bias so the five temperatures are unmistakably the only colour. Today opens on the reader's sky with the census as a ruler of ticks — one per concept — standing on its horizon; the outlook became the **fade line**, drawn from `Outlook::curve`, which the core had computed and no surface read. Every roadmap has a sigil from its own concepts, every review question its neighbourhood. **One filled object per screen**, the ink capsule; everything else is a ledger of rows between hairlines. Writing moved from Today to You. | [0054](docs/adr/0054-the-instrument-pass.md) |

| The sky is the path | **Built from a design review of the app running on a phone.** Today's hero and You's portrait draw every concept on the followed paths — lit at the core's temperature, the rest as rings — so a reader's first week shows the territory rather than one star in dust. The headline is **the most specific true thing**: something slipping by name, then the next gateway ("Integers next: 38 concepts stand on it"), then the queue; `headline_kind` lets the capsule state the count exactly once. Choices on You are words, not pills; the Atlas opens on the path; curiosity is one row on a working day; every review card starts on the same line. A palette test and a CI workflow hold it all. | [0058](docs/adr/0058-the-sky-is-the-path.md) |

| Several paths | **One plan across every followed path, and every screen says so.** Each step knows which paths want it; each path reports its own standing and has its own exam date; every row in the picker toggles, so a path can be dropped as well as added. The database becomes the catalogue (`roadmap_catalog`, `path_bundles`) and the shipped roadmaps stay in the app as the offline floor. Following a server-only path fetches its bundles and loads them at once; offline, its row says *when online*. **Tested against a local HTTP server, not yet against the real database.** | [0055](docs/adr/0055-following-several-paths-and-paths-from-the-server.md) |

| Curated from the log | **Three adaptations, each a fold over the reader's own log, silent until it has evidence, and said in a sentence**: which followed path leads today, whether new concepts wait because this week's intake reached the reader's measured limit, and how long a run of reviews is. Nothing touches a schedule. One switch, *Adapt to how I study*, returns the plain plan — an op, `AdaptingAllowed`, on by default because it is a preference and not a consent. | [0056](docs/adr/0056-curated-from-the-log.md) |

| Observing | **Asked once, at first start; off until yes; forgotten when withdrawn.** The pause before a reveal, where a review is put down, which places are opened, voice or tap — nothing else, nothing off the phone. A separate grant from `WatchingAllowed`, refused at the boundary for anybody who said no (I-47). Schema 7 → 8, a widening. | [0057](docs/adr/0057-observing-behind-a-first-start-ask.md) |

| The census re-flexes | `D.census` had been in the duration table since it was written and **nothing referenced it** — the bar snapped, so a reader who graded a card came back to different proportions with no evidence that what they did was what changed them. Built from fractions of the measured width rather than integer flex, because flex is an `int` and cannot be tweened. The bar moves; **the words below it still never count up.** | [0053](docs/adr/0053-one-voice-per-screen-and-colour-that-only-means-heat.md) |

| A sheet is a route | **The shell has no `Navigator`, so nothing gave a sheet the boundary a modal route is given for free.** It drew over the destination and left it in the semantics tree and the focus order: a TalkBack swipe walked out of the sheet and into rows the reader could not see, behind a scrim that refused the tap. Everything under the sheets is now excluded from both trees while one is up, only the top sheet is reachable, the panel is a route scope, and the scrim and the handle are buttons that say *Dismiss* and *Close* - because the one grip on the panel is a 4pt bar moved by a fling, which no screen reader can do. **Nothing changed on screen; all 113 goldens are byte-identical.** Two of the four gaps Part 14 listed turned out to have been closed for weeks and never written down. | [0059](docs/adr/0059-a-sheet-is-a-route-said-by-hand.md) |

| Day one, photographed | **Every empty state in the app was designed; none had ever been photographed.** The camera loaded `day-one.json` and read one key out of it, so Today, Path and You were only ever shot as a reader a week in. The fixture had also been written when the content held 29 roadmaps - the app ships 51 - so the first screen a reader sees was photographed with twenty-two rows missing, and ADR-0058's `headline_kind` had never reached it. The picker's rows now come off the shipped bundles like the map already did, day one has a generator (`cargo run -p brain-wire --example day_one`), and the three destinations are shot there. | [0060](docs/adr/0060-the-camera-had-never-seen-day-one.md) |

| A headline names its concept | **The photograph found it immediately.** Today led with *"Integers next: 38 concepts stand on it."* and the first row under it was *"Integers - opens 38"*: one fact in the two most expensive places on the screen, for every reader on their first morning. `Session::lead` now returns the concept its sentence is about and Today drops it from `Next`, exactly as it already drops what the diagnosis named. **The core says which, rather than the surface taking `next_to_learn.first()`** - that is right today and silently wrong the first time the two diverge, and reading it out of the prose is what ADR-0058 refused. | [0060](docs/adr/0060-the-camera-had-never-seen-day-one.md) |

| Saving the same thing twice | **Refused before it is written, because an append-only log has nowhere to put a regret.** The library has indexed captures by content hash since it was written and no boundary reached it, so the extension carried a comment saying a re-save makes a second capture and it could do nothing about that - two inbox rows with one title, two reading estimates in the queue's total, two triage decisions. `duplicates_of` could not have helped: it needs a capture that already exists. `with_content_hash` asks from a hash alone, `duplicates_of_hash` is on both boundaries and in the parity test, and the extension asks before building the op. **The duplicate toast offers no undo** - `undoing` archives the capture it is handed, which here is the one the reader saved deliberately last week. | [0061](docs/adr/0061-a-duplicate-is-refused-before-it-is-written.md) |

| A panic on the boundary | **The audit Part 14 asked for, run and then kept by a lint.** `panic = "abort"` means the FFI's `catch_unwind` holds in debug and test and nowhere else, so a panic reachable from a boundary is the app disappearing on a phone. The audit came back almost empty - nine calls outside tests, six of them test helpers that cannot live behind `cfg(test)` and three provable from the line above them - and **a clean audit is worth nothing on its own**, because it is true the day it is run. The five crates from a boundary to the disk now deny `unwrap`, `expect`, `panic`, `todo` and `unimplemented` outside tests; every survivor carries an `#[allow]` and a sentence saying why it cannot fire. Byte-slicing was checked by hand: `Page::opening` truncates by `chars()`, which is what keeps a note written in Devanagari from aborting the process. | [0062](docs/adr/0062-nothing-reachable-from-a-boundary-may-panic.md) |

| Cold replay | **Halved, and the note explaining it was pointing at the wrong half.** A load parsed the whole log into a `serde_json::Value` and then walked that tree into typed ops. A current log - every launch that is not the first after an upgrade - is now deserialised straight from the text: 100k ops went 1103ms to 675ms, the decode inside that 543ms to 149ms. **With the tree gone, 78% of a replay is the fold, and it is two projections**: `search::Index` at 219ms and `library::Library` at 149ms per 100k ops, against under 14ms for seven of the other eight. The search index costs more than decoding the entire log. Still 675ms against ADR-0005's 200ms, and the index is a design question - a thing built to answer searches need not be built before anyone has searched - rather than an optimisation. | [0063](docs/adr/0063-the-tree-was-half-the-replay-and-the-index-is-the-rest.md) |

| A save that got slower as you saved | **Quadratic, invisible to every test, and worst for the readers who use the product most.** `Index::write` erases before it writes, and `erase` found the document by walking the *entire vocabulary* - so every rewrite of a block paid for the whole library. A hundred edits cost 1.6ms against 1,000 documents, 12.7ms against 5,000 and **418ms against 20,000**: twenty times the corpus, two hundred and sixty times the cost. The index now keeps a forward map of the words each document contributed, held as one space-joined string per document rather than a small allocation per word. Measured back to back at 50k documents: **615.9ms to 0.6ms**, and flat as the corpus grows. Building the index is unchanged within noise. | [0064](docs/adr/0064-a-note-save-paid-for-the-whole-library.md) |

| Deleting a note | **The same bug as the row above, found by looking for it.** Every projection's `apply` was read for scans over whole collections: five are bounded by construction, two were the same defect. `BlockRemoved` carries the block and not its note, `HighlightRemoved` the highlight and not its capture, and a `Where` needs both - so the index scanned every document it held, once per removed block. The comment above it said *a removal is rare*, and that was the wrong part: **deleting a note removes every block at once**. 200 removals cost 5.0ms against 5,000 documents and 126.8ms against 50,000; now 0.5ms and 0.7ms, and flat. `projection::notes` already holds a block-to-note map and the old comment named not duplicating it as the reason - but two projections may not read each other (I-2), so the choice was never between duplicating and not, only between duplicating and scanning. | [0065](docs/adr/0065-a-removal-op-carries-only-half-the-address.md) |

| The roadmap picker | Each row says **what the roadmap is**, in the curator's own `blurb`, instead of `N concepts` — twenty-nine authored sentences that shipped in the content and had never reached a screen. The size keeps a place as a figure at the trailing edge. Search reaches into the blurb, because most words only exist there. | [0041](docs/adr/0041-the-picker-says-what-a-roadmap-is.md) |

| You's controls | **Every picker carries a caption naming what it sets**, and the two whose consequence is not obvious carry a second line saying what choosing does. Six anonymous segmented controls sat under two headings; only one of them was guessable. The sky portrait is also a **door to the Atlas** rather than a poster, and shorter. | [0044](docs/adr/0044-every-control-says-what-it-sets.md) |

| You | **Opens with the reader's own sky**, as a portrait rather than a mood — the one place the picture is of the person. The `2%` figure went: a percentage of a person is a score, and it now reads `1 of 48 held`, from the same source Path reads. Seven headings became four groups, by what a thing *is* rather than by which subsystem stores it. | [0040](docs/adr/0040-you-is-a-portrait-and-the-sky-owns-its-ground.md) |
| The sky's dust | Drawn **always**, not only when the sky is empty: it is the ground the map sits on, and four stars in a void reads as a fault rather than as a beginning. The sky also fills its own background, because a `MaskFilter.blur` samples the layer and smeared a ghost of scrolled-past content across it in dark. | [0040](docs/adr/0040-you-is-a-portrait-and-the-sky-owns-its-ground.md) |

| The Path | **One straight line with a horizon.** Solid through what is slipping and what is ready, dotted from the first thing waiting — so the walkable route is readable without a word. The core's three bands are the structure; chapters grouped by concept id are gone, and with them an id-formatting heuristic. Every waiting stop **names its blocker**. Row heights are measured, never assumed. Scale is stated as counts, never a percentage. | [0039](docs/adr/0039-the-path-has-a-horizon.md) |

| The diagnosis | The product's headline sentence — *you are not failing this, you never learned the thing under it* — is **on Today**, above Review, naming the missing prerequisite and offering to show it on the map. Only `missing_foundation` is spoken: `needs_repetition` is what the queue already is, and saying it aloud is telling somebody they are bad at something. One at a time; absent rather than empty. | [0038](docs/adr/0038-the-diagnosis-reaches-a-screen.md) |
| Map edges | `brain_map_edges` answers the curated graph, reusing the **same DTO** the content bundle deserializes into, so a surface never needs two vocabularies for one relation. Asserted edges are deliberately not in it — that is `workings`, at a different size. | [0038](docs/adr/0038-the-diagnosis-reaches-a-screen.md) |
| Seeding a history | `cargo run -p brain-store --example seed_a_log` writes a real `ops.jsonl` with the real core, for states that take days to reach and therefore could never be seen on a device. Every op is one the app would have written. | [0038](docs/adr/0038-the-diagnosis-reaches-a-screen.md) |

| The Atlas | A **map**, not a scatter. Every concept the content knows is on it; position is *constructed* (sunflower by prerequisite depth inside a district, spiral packing between them) so it is deterministic *and* derived from the graph — the property the hashed sky bought by throwing the graph away, kept while using it. The land is drawn as **contour lines through a density field**, never filled shapes: filled blobs carry the same information and read as fog. Two lenses, Terrain and Helix, one layout. A tap traces the prerequisite chain in ink. The hashed sky is kept and is still what Today's band draws. | [0036](docs/adr/0036-the-atlas-is-a-map-not-a-scatter.md) |

| Discipline and follow-through | The promise is joined to the record and reported as a **distribution over four weeks, split by weekday** - never a chain. Nothing is consecutive, nothing resets, today is never counted as missed. The escalation when somebody keeps missing is of **specificity, not cruelty**: soft, then concrete about what is being lost, then an offer to make the promise smaller. Genuine harshness stays `Tone::Roast` - opt-in, chosen while calm. | [0035](docs/adr/0035-the-promise-and-the-refusal-of-the-streak.md) |

| Screenshots arrive by share | **The whole-phone watcher goes; a screenshot reaches Nogging only because the reader shared it.** Android publishes a Sharing Shortcut, *Keep in Nogging*, so the app sits in the share sheet's first row the way a chat does; iOS gets a Share Extension that keeps the image in the App Group inbox without leaving the app it was taken in. `READ_MEDIA_IMAGES`, the `specialUse` service and `Noticing.kt` come out, because Play grants the all-photos permission to photo-core apps only. `CatchingAllowed { Screenshot }` stays in the schema and governs nothing. **Built on Android 23 Sep 2026** (the APK builds; nothing pressed on a phone yet); the iOS extension is sources waiting for its target. | [0083](docs/adr/0083-a-screenshot-arrives-by-share-like-a-message.md) |
| A crash is contained once | **Phones unwind, the browser still aborts** (a `mobile` Cargo profile); a caught panic poisons the handle and the log decides what is true on reopen; **two early deaths in a row start the app safely**, with nothing a grant would start started and no op written; Kotlin catches `Throwable` at every channel and service; a core that cannot open offers the raw log for export. No crash SDK without its own ADR. **Built 23 Sep 2026** - both `libbrain.so` rebuilt with `--profile mobile` and stamped; safe start has never been met on a device. | [0084](docs/adr/0084-a-crash-is-contained-once-and-never-repeated.md) |

| The extension, brought level with the phone | **Found and fixed 23-24 Sep 2026 with a new camera** (`extension/test/camera.cjs`, the real extension in a real Chrome). Grading in the popup had **never counted** for a syllabus card - the worker wrote the bare review op, which every projection drops - and now records what `reviewOps` returns. The toolbar's unread count is gone (refused on every surface). The popup is on the instrument pass the phone took in ADR-0053/0054: a ledger with no tiles in a temperature, the core's own headline (or the diagnosis), names from the core's lexicon (a new `titles` export on the WASM boundary), the whole followed path as the sky with unlit as rings, a census ruler, the phone's temperature words, and the phone's three typefaces packaged. The core's companion sentences now agree in number (*1 minute*), use the em dash, and name a concept by its title. | ADR-0053, ADR-0054, ADR-0058 |

### Content sourcing

| Layer | Source |
|---|---|
| Syllabus skeleton (must be correct) | Official: GMAC, ETS, IIM CAT, UPSC. Published and free. |
| Explanations | Open-licensed: OpenStax (CC-BY), Khan Academy (CC-BY-NC), Wikipedia (CC-BY-SA), NCERT |
| Tone and prioritisation | Reddit (r/GMAT, r/CATpreparation, r/UPSC) - **mined for what people struggle with, not used as a source of truth** |
| The rewrite | AI rewrites open-licensed content into our plain-language voice, checked against the official syllabus |

Reddit content is user-owned and licensed to Reddit, which enforces against
scraping. Facts are not copyrightable; expression is. We mine Reddit for pain
points and vocabulary, never as a content source.

---

## Milestones

**M1 - "Capture" (~4 weeks).** Extension + Rust core (WASM) + local storage +
a minimal web view where the library and graph visibly self-assemble as you save.
Free, no account, no server. Useful standalone. Top of funnel.

**M2 - "Prepare" (~8-10 weeks after M1).** Account + sync + Flutter mobile +
GMAT/GRE/CAT roadmaps + FSRS review. The paid product and the real GTM.

**M3 - later.** UPSC (needs a separate current-affairs pipeline), richer editing,
ambient logging.

Estimates are rough. The ordering is the point.

---

## Known risks

1. **Build and release ops across 5 platforms + a Rust dylib** requires the user
   directly - Apple developer account, code signing, certs, store listings.
   Cannot be delegated.
2. **Debugging dependency** - the user does not write code and is still learning
   Rust, so Rust-level failures block on external help.
3. **The syllabus content is the moat, not the code.** A correct, PYQ-weighted
   prerequisite DAG is far harder to clone than the app. Budget curation time.
4. **No dogfooding.** The user is not preparing for any of these exams, so we
   need real candidate users (patient zeros) early and deliberately.
5. **UPSC current affairs is an editorial operation, not a software feature.**
   Do not start it casually.

---

## Reference

**Artifact URLs are not durable — the files are.** Verified 29 Aug 2026: six
artifacts for this project were deleted server-side inside a single session,
including the design book and including a prototype that vanished fifteen
minutes after publishing, twice. The gallery went from ten entries to six
between two listings minutes apart. Everything was recovered from a
session-scoped temp directory that would itself have been cleaned up.

**It happened again on 2 Sep 2026, and this time the count is eight.** The
design book's third edition was published, and the session's own watch on it
reported *no such artifact for this account* minutes later. Nothing was lost,
because the deliverable was written to `docs/prototypes/design-book.html`
first and published second. **That ordering is the whole mitigation** — write
the file, then publish, and treat the URL as a convenience that may not
outlive the conversation that made it.

**The old prototypes were deleted on 2 Sep 2026** with the rest of the design
material and are in `../constellation-surfaces-removed-2026-09-02.zip` under
`docs/prototypes/`. The popup preview and its builder survived, relocated to
[`extension/tools/preview/`](extension/tools/preview/), because the extension
they generate from is still here.

**`docs/prototypes/design-book.html` is back, and it is a different document** —
the third edition, drawn 2 Sep 2026 after the surfaces were deleted. It is the
current design: the four Rust engine calls, five form factors on one width rule,
hinge-promoted panes, both themes, and a live star field running the real
hashing. Open it by double-clicking; no build, no server.

The table below is a record of the older files.

| What | File | Kept honest by |
|---|---|---|
| **The design book** — every screen, all five surfaces, with the ladder rung, data source and op names on each plate | *removed — zip, `docs/prototypes/design-book.html`* | nothing — which is why it went first |
| **The popup, running** — the shipped `popup.html` / `popup.css` / `popup.js`, service worker answered from a fixture | **kept**: [`extension/tools/preview/`](extension/tools/preview/) | regenerated by `build-popup-preview.py` |
| **How Things Work** — the explainer surface, running `workings()` transcribed | *removed — zip, `docs/prototypes/`* | `check-how-things-work.cjs`, 26 assertions — it checked the prototype, not the core, so it went with it |

**The design book is still the one to distrust**, third edition included.
Nothing regenerates it and nothing checks it, so it drifts silently toward
whatever was true when it was drawn. The
recovered popup preview was already stale by 30 KB against its own builder — the
extension had gained an entire review flow in between — and that was the
*generated* one, which is the only reason anyone noticed. When the book and the
code disagree, the code is right.

Do not record artifact URLs here. They were dead within the hour, twice.

ADR-0009 and ADR-0010 held the reasoning behind the design book and were
removed with the app (they are in the zip); ADR-0013 holds
the reasoning behind the explainer.

---

## The assistant

**Settled by ADR-0004:** hosted Claude API, Haiku for interactive work, Opus for
one-time content generation, batch API for anything non-interactive, prompt
caching for syllabus context. Metering rides on `AiCallMade` ops, so the free
tier is a fold over the log rather than a billing system.

**The assistant is fed the projection, not the corpus.** A prompt is the learner
state - temperature, recall, lapses, prerequisites, verdict - which is about
eighty tokens, is cacheable, and lets it say the one thing a generic chatbot
structurally cannot: *"you are not failing Bayes, you never learned conditional
probability."* That sentence comes from `Session::diagnose`, which already exists.

**The core never calls out.** `brain-core` has a clippy deny-list forbidding
`SystemTime`; a network call would be far worse. The assistant lives behind a
port at the surface layer and the server proxies to the API, so no key ever
ships in a client.

**The companion is the sharpest instance of this and it already exists without
a model at all** (ADR-0015). The core computes the observation and writes the
sentence in three tones; a model's only job would be to make that sentence sound
more like someone. It is the cheapest call in the system, it is purely cosmetic,
and nothing breaks when it does not happen - which is the pattern every other
item below should copy.

Build order:

1. Draft a card from a highlight - batch API, user edits before it saves.
2. Explain something using only concepts already mastered.
3. Grade free recall - on-device match first, model only if the tier allows.
4. Extend the concept DAG - one-time, Opus, human-reviewed, not a per-user cost.

When the free tier runs out the app keeps working. Scheduling, the map, the
roadmap and review are local and always will be.

**13 Nov 2026 - a correction to ADR-0114's context, not its decision (plan
M04).** ADR-0114 says an accessibility service built as ADR-0109 describes
*"does not reach Play"* and that Play *"does not accept"* it. That overstates
Play's rule. Play's Accessibility API policy
(support.google.com/googleplay/android-developer/answer/16585319) keeps the API
first for tools that help people with disabilities; other uses are possible
with a declaration and a prominent disclosure, reviewed case by case; and the
January 2026 update prohibits using it to let an app initiate, plan and execute
actions on its own. So ADR-0109's reader would have needed a declaration and
might have been refused - not certainly refused. **ADR-0114 stands**: the
assistant role reaches the screen only on a press the reader makes, needs no
declaration, and is the gesture they already know from Gemini.

---

## OPEN

*Added 29 Aug 2026 by a full audit pass: every check green (253 tests, clippy
clean at -D warnings, fmt clean, wiring and smoke ALL PASS), and these are what
the audit found that the tests cannot.*

- [x] ~~**There is no way to get your data out.**~~ Built 29 Aug 2026: ADR-0018,
      `crates/core/src/archive.rs`, `export`/`import` on the boundary, and two
      buttons in the companion setup panel. Plain JSON, readable without our
      code (I-28). Import merges and never replaces (I-27), so restore,
      cross-device merge and re-importing the same file are one code path.
      **Still open underneath it:** no automatic backup - a user who never
      presses the button still has one copy - and export is a single-shot call
      linear in the size of the log, so a very large log will be felt.
- [x] ~~**Data loss on every service-worker wake.**~~ Found 29 Aug 2026 while
      building the above, and it had nothing to do with it. `load_stored`
      replayed into the projections only, so the log came back up empty, the
      next `record` reissued sequence 1, and IndexedDB - keyed by `seq` -
      overwrote its own oldest op. Every wake, roughly every thirty idle
      seconds. Fixed with `MemoryLog::reinstate`; pinned by I-26 at both the
      core and the WASM boundary. **253 tests passed throughout**, because none
      of them replayed a log and then recorded, which is the only thing the
      real system ever does. See ADR-0018 and known-traps.
- [ ] **The extension asks for `<all_urls>` host permissions and injects a
      content script into every page.** Both are needed only for the ambient
      selection button. Everything else could run on `activeTab` plus
      `chrome.scripting.executeScript` from the action or the command, which
      would drop the broadest permission in the manifest. This is the hardest
      part of a Chrome Web Store review and the biggest trust cost at install.
      The tradeoff is real - `activeTab` cannot give you a button that appears
      when you select text - so it needs a decision, not a patch.
- [x] ~~**No CI, and the repo is not under version control.**~~ **Paid 12 Sep
      2026 (ADR-0058)**: git, and `.github/workflows/check.yml` on every push.
      The original entry, kept as history: Four commands must
      pass before a change lands and nothing enforces that but a person
      remembering. Three docs claimed CI ran them; corrected 29 Aug 2026.
- [ ] **No LICENSE file.** Not a technical question - it decides whether the
      syllabus DAG, which is the stated moat, is copyable. Needs an owner
      decision before anything is published anywhere.
- [~] **Nothing meters AI, and nothing enforces a tier.** Half closed 1 Sep 2026
      (ADR-0030): `projection::meter::Meter` folds `AiCallMade` into calls and
      tokens, per purpose, over a rolling 31 days, and `Session::may_call`
      answers whether another one is inside an allowance. **The allowance is an
      argument, not an op** - the log is client-writable by design, so a
      `TierChanged` op would be a free upgrade for anybody who read the schema.
      **Still open underneath it:** nothing *writes* `AiCallMade` yet, because
      nothing makes a call yet, and the server does not enforce the number the
      client is counting against. The client's count is a courtesy so a surface
      can grey out a button; the server is the enforcement point.
- [x] ~~**Saved page text is untrusted input that will become a prompt.**~~
      Designed in before the route, 1 Sep 2026 (ADR-0030), which is what the
      trap asked for. `brief::Untrusted` is a type with no `Display`, no
      `Deref` and no `AsRef<str>`: the characters are reachable only through
      `fenced`, which truncates against displacement and defuses the characters
      that would close the tag. **The layer that actually holds is
      `Proposed::check`**, which does not care what the model was persuaded to
      say - a concept id absent from the graph is refused whether it was
      hallucinated, injected or simply wrong. Pinned by I-31 and I-32.
      **Still open underneath it:** the system prompt that names the fence tags
      does not exist, because no client makes a call. The fence has been tested
      against a fixture written to attack it, not against a real page.
- [~] **Nothing has ever run in a browser.** Partly closed 29 Aug 2026:
      `extension/test/worker.cjs` executes the real `background.js` against a
      fake `chrome` and a fake IndexedDB, covering the module graph, top-level
      listener registration, every message handler, and the
      save-persist-restart-replay cycle. Verified to bite: reintroduce the
      sequence bug and ten checks fail, one of them reporting four stored rows
      after five saves.

      **What the fakes still stand in for, and nobody has tested:** WASM
      instantiation inside a real service worker, content-script injection,
      real IndexedDB, `URL.createObjectURL` and the `<a download>` click in the
      export path, and Chrome's actual worker lifecycle. A green harness lowers
      the odds of a bad first load; it does not replace one.

      Writing the harness found two faults *in the harness* that are worth
      knowing about, because both made a broken thing look correct: firing a
      transaction's `oncomplete` before its requests' `onsuccess` (so a full
      store read back empty), and cache-busting only `background.js` while Node
      reused the same `lib/db.js` instance (so a "fresh install" was quietly the
      old one). A fake that is wrong in the direction of passing is worse than
      no fake.
- [ ] **No crash reporting, no logging, no way to know the app is broken.** The
      first real user is also the first monitoring.
- [~] **Accessibility has never been checked.** Partly closed 1 Sep 2026: the
      app had **zero** `Semantics` widgets in it, so the census bar, every
      temperature pip and the whole map were empty boxes to a screen reader -
      and to the eight percent of men with a colour vision deficiency reading it
      on a phone in daylight, teal and amber at four points across may be the
      same dot twice. The word now travels with the colour, from the one place
      that draws each: `Pip`, `Census` (which also excludes its own legend, so
      the fact is announced once rather than twice) and `SkyField`. Pinned by
      I-35.
      **Still open underneath it:** no keyboard path through the popup, no focus
      management on the overlays, no reduced-motion handling for the sky, and
      nothing has ever been run under a real screen reader on a real device.
- [ ] **A guardian is asked for and is blocked on the first network call.** An
      accountability partner - somebody the reader chooses, who sees *that they
      showed up* and never how they are doing - is the strongest commitment
      device there is, and ADR-0035 names it as the answer if the mirror turns
      out not to be enough. The party is built in the core (`PartnerPinned`,
      three sharing grains). **The server has no route about another person** -
      its eleven are accounts, content, ops and blobs - and no client in this
      project has ever made an HTTP request, so this wants a server half as well
      as a client one. I-40 constrains the shape: what a guardian sees must not
      be comparable.
      **Decided 17 Sep 2026:** somebody the learner chooses and can remove, *and*
      groups people can form; they see the **shape** grain (which concepts, how
      they connect), not warmth; and they see it **in the app**, everyone
      installing it - which makes accounts part of this feature rather than
      optional. Proposed and unobjected: no invisible observer, the guardian told
      when it ends, and no automatic alert about somebody's absence. Still open:
      how people find each other, whether a group is mutual or one-way, and the
      sign-in method.
- [ ] **"Add anything you want to do, and we break it down" has no home.** The
      product models concepts and cards, not tasks. A user-stated goal
      decomposed into steps is a small DAG the reader owns, which this codebase
      is built to hold - but the decomposition itself wants a model call.
      ADR-0030's rails now have one (ADR-0070, the reader's own key), so what is
      left is the two decisions: whether
      the product takes on arbitrary goals at all, and whether a model may
      *create* concepts rather than only choose from existing ones, which is a
      widening of `Proposed::check`.
- [ ] **Free-time reminders want a signal the platforms will not give.** Screen
      time on Android needs `PACKAGE_USAGE_STATS` - a special permission granted
      in system settings and restricted by Play policy - and iOS gives third
      parties nothing comparable. The grant mechanism exists (`WatchingAllowed`,
      `brain_may_watch`, rule 4). The portable half - the routine plus the
      rhythm the core already learns - needs no permission at all and should
      ship first.
- [ ] **No empty state has been designed.** Every screen has been looked at with
      a seeded log. Day one is the screen every user sees and nobody has drawn
      it.

- [x] ~~**There is no review flow.**~~ Built 29 Aug 2026: `Knowledge::due_cards`,
      the `dueCards` / `cardReviewedOp` boundary, and the popup's review mode.
      Verified end to end through the real WASM build in `smoke.cjs`.
- [ ] **The design book has no builder and no check.** It is in the repo now
      (`docs/prototypes/design-book.html`), which solves losing it, not it being
      wrong. The popup preview is generated from `extension/src` and the
      explainer prototype is asserted against the Rust tests; the book is
      hand-authored and will drift silently. Either give it a generator or
      demote it in writing to a record of intent.
- [x] ~~**`brain-server` keeps logs in memory.**~~ Fixed 29 Aug 2026 (ADR-0020):
      one append-only file per user under `root/logs` via `brain-store`.
      `what_was_pushed_is_still_there_after_a_restart` builds two `App`s over
      one root and proves it. Postgres remains the answer when one process is
      not enough, and the conformance suite is how it gets proved equivalent.
- [ ] **The server is one process, with no file locking.** Two servers over one
      directory would interleave writes and corrupt them. Fine today; a wall the
      day horizontal scaling matters. Needs a design, not a quick `flock`.
- [x] **Accounts exist.** Argon2id passwords, opaque session tokens stored
      hashed, one append-only file. The user id is a random `u_…` rather than
      the email, so a directory listing leaks no addresses. Signing up logs you
      in. A wrong password and an unknown email answer identically, because
      anything else is an oracle for who uses this. See ADR-0022.
- [x] **Content is served, and cached by its own hash.** `GET /v1/content` and
      `/v1/content/<name>`, unauthenticated, with `If-None-Match` answering 304.
      Verified over real HTTP: 10,649 bytes on a miss, 0 on a hit.

      The app keeps its bundled copy as the offline floor. The server is how a
      corrected prerequisite reaches readers **without an app store review**,
      which for the part of the product most likely to be wrong is the
      difference between a two-day fix and a two-week one.
- [x] **Entitlement has a mechanism.** A tier per account, server-side,
      changed only through an operator-token route that is **off** unless one
      is configured. Survives a restart; can be revoked.

      **Deliberately not an op**, correcting an earlier sketch: the log is
      client-writable by design, so a `TierChanged` op would have been a free
      upgrade for anybody who read the schema. Entitlement is the one fact
      about a reader the reader must not be able to assert.
- [ ] **No client has ever made a network call.** The protocol exists, the
      routes exist, accounts exist - and the extension and the app both still
      make exactly zero HTTP requests. Sync is now blocked on client work
      alone, which is the first time that has been true.
- [ ] **No billing.** There is no payment processor, so a tier is granted by
      an operator by hand. When there is one, its webhook calls `set_tier` and
      nothing else in the system moves - the point of building the mechanism
      first. Pricing, what Pro actually unlocks, and the metering that would
      justify it are all still undecided.
- [ ] **The server has no TLS, no rate limiting and no password reset.** TLS
      terminates in front. Rate limiting belongs in front too, and `/v1/login`
      will currently answer as fast as anybody can ask. A forgotten password
      is a lost account, an email address is never verified, a session never
      expires, and there is no logout. The startup banner says so out loud.
- [ ] **Content updates need a restart.** Bundles are read once at startup and
      held in memory. Watching the directory is a background thread and an
      invalidation bug waiting to be written; a restart is honest and cheap.
- [ ] **Nothing stores the content it hashes.** `CaptureSaved.content_hash` now
      has a store to point at, but the extension still throws the extracted text
      away after hashing it.
- [x] ~~**"How Things Work" has core support and no surface.**~~ Built
      29 Aug 2026: the `workings` boundary query, `conceptReadOp`, and the
      extension's workings surface - a mode, reached by pressing any star on the
      Map or any name on a page. Verified end to end through the real WASM build
      in `smoke.cjs`, including the claim the feature exists for: the same page
      arrives different for a reader who has been somewhere before.
      **The four sections held.** Drawing it did not change them, which is the
      first evidence they were the right four rather than a guess.
      **What drawing it did change:** a variant had to be added to `TouchSource`
      so a page could light a star honestly, and that exposed a hole in the
      migration rules - see ADR-0014.
- [ ] **`ExampleOf` and `PartOf` edges barely exist in the data.** The cutaway
      and the cross-reference both read them, and the DAG is almost entirely
      `Requires` today. One Opus pass, not a per-user cost. **Now visible:**
      the workings surface omits an empty section rather than showing it empty,
      so today most pages render two sections where the design has four. The
      page is honest about a thin graph; it cannot make it less thin.
- [ ] **The companion's repertoire is eleven entries and its ordering is still a
      guess.** ADR-0015, ADR-0016. Precedence in `REPERTOIRE` is judgement, not
      evidence. `SuggestionFollowed` now measures which *plan steps* land, but
      nothing measures which *notices* do — deliberately, since a "was this
      helpful?" prompt is its own kind of nagging, and it leaves the ordering
      the least-defended thing in the tier.
- [ ] **Rapport is a global gate, not a per-notice one.** Someone with 300
      reviews over 5 active days stays `New`, so `BestHour` says nothing even
      though the reviews would support it. Accepted for now — showing up is part
      of what makes a pattern real, and the alternative is a per-notice
      sufficiency rule nobody can read in one screen. Revisit if a real user
      hits it.
- [ ] **The expression layer is a seam with nothing behind it.**
      `AiPurpose::Companion` meters the call and the sentences are already
      written, so making a notice sound like someone is one prompt away — but
      the call has to go through a server proxy so no key ships in a client
      (ADR-0004), and `brain-server` has accounts now but still no AI route. The
      companion is complete without it; this is the upgrade, not the feature.
- [ ] **Nothing has ever run this in a browser.** The alarm, the notification,
      the idle listener and the whole companion pane are unproven against real
      Chrome — see the extension README. The MV3 constraints are all handled as
      documented, which is not the same as verified.
- [x] ~~**A per-user FSRS fit is still the biggest single win available.**~~
      Built 29 Aug 2026 for the one weight FSRS-6 added for it (`w[20]`, the
      curve shape): `Params::fit_shape`, `Session::refit`, ADR-0017. The design
      fork resolved as **neither** option in the note below — no `ParamsFitted`
      op, and no cache. The observations are collected during the fold, the fit
      is a query, and applying it is a rebuild, which is what projections are
      for. Nothing derived went into the log. **The other twenty weights are
      still the population average** and need a real optimiser under the same
      step-budget rule.
- [ ] **Cold replay is linear to about 25k ops and then climbs.**
      Measured in `extension/test/cost.cjs`: ~4µs/op to 25k, then 577ms at 37k.
      ADR-0005 targets 200ms for 100k ops, so this is a real gap. Suspect is
      WASM linear-memory growth with the parsed JSON tree and the decoded ops
      both alive at once; the direction is to decode in chunks rather than
      parsing the whole log first. Two regressions have already been fixed here
      (a quadratic `Vec::remove(0)`, and `migrate` cloning the log when there
      was nothing to migrate) - this is what remains.
- [~] **`crates/ffi` exists.** Built 29 Aug 2026 (ADR-0019): a plain C ABI over
      a new `crates/wire`, with a hand-written `include/brain.h`, 8 unit tests
      covering the whole hostile surface (null handles, null strings, panic
      containment, a full round trip) and 2 tests keeping the header honest.
      `cargo check` passes for `aarch64-apple-ios` and `aarch64-linux-android`,
      which proves nothing host-specific leaked into core, wire or ffi.

      Writing it forced a bigger change, and the bigger change was the point:
      **`brain-wasm` owned the wire format**, so a second surface meant either
      duplicating every DTO or putting wasm-bindgen inside an iOS binary. The
      format moved to `crates/wire`; both boundaries are now adapters that
      decide nothing, and `the_c_and_wasm_boundaries_return_identical_bytes`
      compares the actual bytes out of each. I-9 stopped being a promise.

      **Nothing has been linked or run on a device.** No `.a`, no `.so`, no
      NDK or Xcode here, and iOS cannot be built from Windows at all. Type
      checking is not running. See `docs/runbooks/build-for-mobile.md`, which
      documents what the toolchains say rather than what anyone watched work.
- [x] **There is an Android app, and it runs.** Built 29 Aug 2026 in `app/`:
      Flutter, with `lib/core/brain.dart` the only file touching `dart:ffi`
      and `main.dart` a single Today screen that renders what the core says
      and decides nothing.

      Verified on this machine: `libbrain.so` links for all three ABIs
      (arm64-v8a 957 KB, armeabi-v7a 615 KB, x86_64 1174 KB) against NDK
      28.2.13676358, `llvm-nm` shows all 22 `brain_*` symbols exported, and 9
      Dart tests exercise the binding against the real library on the host -
      the FFI signatures, the three memory rules, persistence across a
      relaunch, and the archive round trip.

      Then run on an emulator (Medium_Phone_API_36.1, x86_64, API 36) the
      same day. The core loaded, reported schema 5 through FFI, and three
      taps of the save button produced three ops. Force-stopping the app and
      reopening it kept all three - the durability claim in ADR-0020, on a
      device rather than in a test. `files/ops.jsonl` on the device is 774
      bytes of JSON Lines at mode 0600, one op per line, `seq` 1 to 3
      assigned by the core, and 3 x 600 words rendered as the 9 minutes of
      reading the screen showed.

      **Not run on physical hardware.** An emulator is an x86_64 Linux
      kernel; arm64-v8a and armeabi-v7a link and are packaged, and nothing
      has executed them.
- [~] **iOS is written but has never been compiled.** Everything that does
      not need Apple's linker is done and in the repo: `app/ios/` generated,
      the Podfile carrying one added line for a local `brain` pod,
      `ios/brain/brain.podspec` vendoring an xcframework, and
      `ios/brain/keep.c` holding all 22 exports open. All three iOS targets
      type-check from Windows.

      `app/tool/build-core-ios.cjs` is the remaining command. It refuses to
      run off macOS rather than emit a confusing linker error, and it reads
      `IPHONEOS_DEPLOYMENT_TARGET` out of `Runner.xcodeproj` rather than
      trusting a number written twice - which is the trap Android has and
      iOS now cannot.

      **Nobody has watched any of it link.** The xcframework layout, the
      podspec, and whether `keep.c` really is enough to survive the linker
      are all reasoned, not observed. First build on a Mac is a debugging
      session.
- [x] **The app has its four screens and the design system on them.** Today,
      Map, Library and Review, drawn from `docs/design-system.html` and
      sharing `extension/src/popup.css`'s exact palette so two surfaces never
      show one person's knowledge in two different colours. `lib/design/`
      holds the tokens and the parts; no screen names a colour.

      The rules that are not style preferences, and are enforced by the
      structure rather than by review: colour means a learning temperature
      and nothing else, so there is no brand accent anywhere; and no screen
      computes anything - reading times, orderings and the companion's
      sentences all arrive from the core already worded.

      Verified on the emulator, screen by screen. 12 widget tests build each
      screen from a literal core answer.
- [x] **The four plates that were drawn and unreachable.** Built 30 Aug 2026,
      each because the design book had a screen with no boundary call behind
      it:

      - **An empty sky** — first launch, one question, one tap. Writes
        `ExamChosen`; the picker's *shares 40* is a set intersection over
        syllabi, so it is either true or the content is wrong.
      - **The concept sheet** — a star opens the recall dial, what it is built
        on with each prerequisite's own temperature, and the verdict. When the
        core says `MissingFoundation` the button changes from *review* to
        *learn the prerequisite first*: telling somebody to try harder at
        something they are not ready for is how people quit.
      - **The library, in three states.** `inbox` answered one. Everything a
        reader deliberately deferred was in the log and unreachable from the
        phone, which makes *later* indistinguishable from *deleted*.
      - **Unlocked** — the whole of `readiness::LADDER`, every rung named,
        every locked one saying what would unlock it, every one switchable on
        early. The screen says plainly that this build hides nothing yet;
        the alternative is a list that looks like it is doing something it is
        not.

      New boundary calls: `brain_exams`, `brain_exam_chosen_op`,
      `brain_exam_dropped_op`, `brain_concept`, `brain_library`,
      `brain_ladder`, `brain_feature_enabled_op`, `brain_feature_dismissed_op`.
      All four verified on the emulator.

      Two real bugs on the way: the verdict panel forced an infinite height
      (`stretch` in an unbounded `Column`) — a grey rectangle on a phone, and
      the reason the widget tests exist; and the navbar painted over the
      concept sheet, leaving a live-looking control on top of a modal.

- [x] **Workings has a screen, and the map leads to it.** Built 29 Aug 2026:
      kin sections drawn at the reader's own temperature, gaps named at the
      bottom rather than gating the page, `Leads to` for the foundations that
      have nothing underneath them, and opening one records a `ConceptTouched`
      at `Seen` - the shallowest depth, because exposure without effort is
      what reading an explainer is (ADR-0013).

      Verified on the emulator: opening "Integers" lists the six things built
      on it and lights the concept on the map.
- [x] **Content reaches the core.** `brain_load_content` and
      `Brain.load_content`, over one `brain_wire::load_content`. See ADR-0021.

      `Session` had `with_graph` from the beginning and **neither boundary
      exposed it**, so every surface ever built ran on an empty graph: no map
      beyond what the reader had touched, nothing to suggest learning next, no
      prerequisites to diagnose against. The missing door was invisible
      because each surface looked new rather than broken.

      Found while wiring it: `Knowledge::workings` read edges **only from the
      projection**, which is folded from the reader's own `EdgeAsserted` ops.
      Nobody has any on their first day, so every explainer was empty for
      exactly the readers it was written for - and no test caught it, because
      every test wrote its edges as ops first. `workings` now lives on
      `Session` and unions both stores.
- [~] **There is a starter syllabus.** `content/gmat-quant.json`: 49 concepts
      and 66 edges covering the arithmetic and algebra spine of GMAT Quant -
      the part where prerequisite order is uncontroversial. Deliberately small
      and correct rather than large and plausible.

      `cargo test -p brain-wire` loads the real file: it must be acyclic, have
      a learning order, name no concept it has not declared, and give a reader
      with no history a page with something on it.

      Three exams are now weighted over that spine — GMAT Focus (41 concepts,
      no geometry), GRE Quant (48) and CAT Quant (48) — so `ExamChosen` fills
      a scope and Path has something to rank. The weights are honest bands
      taken from how these exams are generally understood, not a paper-by-paper
      count, and `papers_in_ten` says so.

      **Explainer prose is now written — all of it, 6 Sep 2026.** Six bundles,
      347 concepts, 38 roadmaps: every concept carries an explanation
      (19,445 words) and every concept carries aliases. Before this, 244 of the
      347 had a title and nothing else, and **none of the 347 had a single
      alias** — which mattered far past the concept sheet, because the lexicon
      (ADR-0026) matches prose against titles *and* aliases. One name per
      concept was the ceiling on voice matching, on reading a screenshot, and
      on joining a `[[wikilink]]` to the thing it names.

      Edges went 322 → 541. The 219 added are all non-ordering — `part_of` 130,
      `example_of` 68, `contradicts` 25 — because `requires` was already
      carrying the order and the graph had no other shape. `contradicts` is
      pointed deliberately at the pairs a learner conflates: struct against
      class, Compose against SwiftUI, coverage against what a test is for.

      Still not written: the rest of quant, and all of verbal, DILR and data
      insights. `DECISIONS.md` says the syllabus is the moat; this is a good
      deal more than the first few metres of it.
- [ ] **Two of the Map's three lenses do not draw.** Roadmap and mindmap are
      the same DAG under a hierarchical and a collapsible layout. The content
      to lay out now exists; the layouts do not. `ConceptGraph` already
      answers `learning_order`, `roots` and `downstream`, so both are a
      rendering job rather than a modelling one.
- [x] **Choosing an exam fills the map.** The content format carries an
      `exams` block (ADR-0023), `load_content` builds the `SyllabusSet`, and
      `Session::exams()` reads `ExamChosen` back out of the log — the accessor
      that did not exist, and the reason `scope()` was empty for every reader
      who was not constructed in a test.

      First launch is one question and one tap. Verified on the emulator:
      picking CAT took Path from blank to 48 ranked steps in three bands, and
      the census bar from measuring the whole graph to measuring the syllabus.
      `ExamDropped` narrows it again without un-lighting anything.

      **Not done:** a goal date. `GoalSet` is in the schema and has a wire
      builder, and nothing asks for it, so the companion's exam-pace notice
      can never fire.
- [x] **A capture opens.** A Library row leads to the thing itself: title,
      kind, length, host, and three actions - open it, read later, archive.
      Triage writes `CaptureTriaged`; verified on the emulator, where
      archiving took the inbox from 6 to 5.

      **There is no reader, deliberately.** A capture carries a url and a
      word count, never the article text (ADR-0006), so "open it" hands the
      page to the platform browser - which is also the one place the
      extension can see what you are reading and go on capturing from it.
      Storing bodies would make the log unbounded, the archive enormous, and
      the app a worse browser than the browser.
- [ ] **`launchUrl` has never actually opened anything.** The manifest
      declares the `<queries>` intent and the failure path is written and
      shown rather than swallowed, but every capture on the emulator points
      at `example.test`, which no browser will resolve. Untested.
- [ ] **A panic in the core kills the host app in release.** The workspace sets
      `panic = "abort"` to keep the WASM bundle small, so the `catch_unwind` in
      `crates/ffi` cannot catch anything in a shipped build - it holds only in
      debug and test. Options, none chosen: a per-profile `panic = "unwind"`
      for the ffi target, or an audit of every `expect`/`unwrap` reachable from
      the boundary. The second is the real fix. See ADR-0019.
- [ ] **The workings surface has no rung, deliberately for now.** It is reached
      by pressing a star, which nothing tells you is pressable except the cursor
      changing. A rung would need a `Feature` variant - another widening bump
      (ADR-0014) - and a trigger nobody has chosen yet. The honest candidates:
      "has opened the Map three times", or the first time a page the user is
      already on would have more than one lit principle on it.
- [ ] **Nine cross-references cross the boundary; the rest are a count.**
      `SAME_PRINCIPLES_SHOWN` in `crates/wasm`. The core sorts most-recognisable
      first so the head is the good part, but nobody has seen a page where the
      real number is two hundred, because no such page exists yet in the data.
- [ ] **`Feature::SuggestedLinks` has no rung.** `readiness::LADDER` holds
      fourteen entries for fifteen features; position 11 is deliberately vacant
      because nobody has decided what makes two notes look like they are about
      the same thing. See ADR-0009.
- [ ] **Linking (rung 10) and overlap view (rung 15) have no design.** Both
      wait on the editor, which does not exist on either surface.
- [ ] **The extension needs two manifest additions** for designed-but-unbuilt
      surfaces: `sidePanel` (Chrome 114+) and `chrome_url_overrides.newtab`.
      `extension/test/wiring.cjs` will reject both as unused until their code lands.
- [ ] **Who are the patient zeros, concretely?** No dogfooding means this is now
      the highest-value unknown. Do we have access to actual GMAT/CAT candidates?
- [ ] Who builds the Concept DAG - curated by us, AI-generated then reviewed, or
      crowd-sourced? (Leaning: AI-generated from official syllabi, human-reviewed.)
- [ ] Block ID generation and stability strategy. Blocks invariant I-7.
- [ ] Auth in M1 or M2? (Currently assumed M2.)
- [ ] Where exactly is the free/paid line drawn?
- [ ] Who writes the flashcards - user, AI, or AI-drafts-user-edits?
- [ ] Duplicate detection is not reachable from the extension. The library
      projection matches on content hash, but the WASM boundary has no
      `duplicatesOfHash` query, so re-saving an article creates a second capture.
- [ ] Content extraction is a density heuristic, not Readability.js. Worse on
      single-page apps and heavy comment sections. Readability is Apache-2.0 and
      safe to vendor when quality starts to matter.
- [ ] **Reminders have no home yet, and MV3 constrains where one can be.**
      Reminding a user to watch a saved video was one of the original asks for
      the extension, and nothing in the current build can do it. The constraints
      found while auditing the manifest, so nobody has to rediscover them:
      - Chrome kills the service worker after **30 seconds** idle. `setTimeout`
        and `setInterval` do not survive it, so neither can hold a reminder.
      - `chrome.alarms` is the only timer that does, and it will not fire more
        often than **once every 30 seconds**. That is fine — reminders are
        measured in hours — but it rules out anything finer.
      - Alarm listeners must be registered **synchronously at the top level** of
        the worker. Registering after an `await` misses the event on a cold
        start, which is most of them.
      - Firing one needs a `notifications` permission we do not currently hold,
        and `wiring.cjs` will fail on an unused permission, so the manifest
        change and the implementation have to land together.

      The natural shape given the architecture: a `ReminderSet` op in the log,
      a projection that answers "what is due", and a single repeating alarm that
      asks it — no per-reminder alarms, since the log already holds the state and
      the worker rebuilds from it on every wake anyway.

      **Built 29 Aug 2026, and the shape above is what shipped** — as part of
      the companion (ADR-0015) rather than as a reminder feature. There is no
      `ReminderSet` op in the end: what a user wants reminding *of* turned out
      to be answerable from the log already, so the op records when they are
      willing to be spoken to (`RoutineSet`) instead of what to say. One
      repeating alarm, registered synchronously at the top level, asking the
      core what is due. Every MV3 constraint above held exactly as written.
- [x] Name. **Saekhi** (said "SAY-khee", the owner's nickname), chosen by the
      owner on 28 Oct 2026, and its mark a calligraphic S, ink on warm paper
      (ADR-0144); the butler is called Saekhi too until the reader renames it.
      `saekhi.com` and `saekhi.in` were free and are not yet bought. Say Saekhi
      in anything a reader sees; the code keeps `constellation`, `11x` and, for
      the butler, `Ward`.
- [x] Name, before. **Nogging**, at `nogg.ing`, chosen by the owner on 5 Oct 2026, and
      its mark a kabuto with 11x hidden in it (ADR-0105). Before it, **11x**
      (21 Sep 2026, `c0999f9`). The code, the Dart package and the Android
      application id still say `constellation`, deliberately: renaming an
      application id makes a different app to the Play Store. Say Nogging in
      anything a reader sees; leave identifiers alone - above all the sealing
      labels `11x/party/v1` and `11x/lend/v1`, which must never change.
- [x] **Three proposals of 5 Oct 2026, accepted the same day** (*"build
      whatever we can ... build the roadmaps and material and share them on
      our cloudflare thing"*) - the owner's ask for a roadmap to be a polymath (an
      inventor's breadth with a detective's discipline), How things work
      grown deep, a core that knows what led to what, and a second brain
      that can act on the phone. Each needs the owner's yes before code:
      **ADR-0106** (the Polymath shelf: twelve roadmaps and an overlay,
      ~1,600 concepts in three waves, every How things work page a door
      into a deep concept), **ADR-0107** (`districts`, `when`, `sources`,
      `facet` and `lineage` as keys today's loader already ignores; eight
      queries), **ADR-0108** (calendar, Study mode and screen time by kind,
      each behind its own consent op; the refusals overruled by ADR-0109).
      The names stand, content first, published wave by wave, and
      `richer-map` reached `master` with the first wave.
- [x] **Notes kept like Keep - ADR-0110, accepted and built 17 Oct 2026.** The
      owner asked for Google Keep's and OnePlus Plus Mind's features and chose,
      the same day: all three parts in order, notes **on Today**, **labels not
      colours**, and a **Quick Settings tile** for keeping the screen. Part 1
      is built: `NotePinned` and `NoteArchived` (schema 14 → 15),
      `Band::Notes`, the shelf (`note_shelf`) with labels from `#tags`, a box
      ticked by rewriting its own line. It supersedes ADR-0054 §6's *writing
      left Today*. Parts 2 and 3 are ADR-0111 and ADR-0112, below.
- [x] **Dates found in what you keep - ADR-0111, accepted and built 17 Oct
      2026.** Part 2 of the owner's three. The core reads dates, times and
      places out of a note's words (`dates.rs`: English, day first, a
      four-digit year for a numeric date), relative words against when the line
      was written; nothing found is stored, and `DateHidden` (schema 15 → 16)
      is the one op. *Add to calendar* is Android's insert intent, which needs
      no permission - so it did **not** need ADR-0108's `CalendarAllowed`,
      which is for reading the calendar and is still not built. A reminder is
      a task. Shown as *Coming up* in the notes sheet and *Dates in this note*;
      nothing on Today. Open: iOS's calendar editor (EventKitUI), and dates in
      a link's page, whose words are not in the log.
- [x] **Keep the screen from a Quick Settings tile - ADR-0112, accepted and
      built 18 Oct 2026.** Part 3 of the owner's three. A second tile; a tap
      starts nothing but Android's own MediaProjection prompt; one frame, and
      the projection stops; the frame takes a shared screenshot's pipeline
      (ADR-0083), so it is read to show the review and written only on
      *Keep*. Rule 4 holds because it is asked for twice, as a share is - it
      is not a *caught* thing (ADR-0080 §1). No op. Open: **it has never run
      on a device**; iOS (a broadcast extension, its own decision); and a
      capture with no prompt, which would be ADR-0109's `ScreenAllowed`.
- [x] **What leaves the phone through Android's backup - ADR-0113, 18 Oct
      2026.** The owner chose: the log travels. Settings with it; the
      Keystore keyring, pairing key, this phone's own state and the content
      cache stay. Cloud backup only when Android can encrypt it end to end.
- [ ] **The second brain as a butler - the plan of 18 Oct 2026, each step its
      own ADR before code.** The owner asked for more second-brain features,
      improving every one already here and dropping none, that pass Play and
      *do tasks*; they chose all four groups, and for the four powers Play
      would refuse (ADR-0109's screen reader, notification reader, photo
      watcher, background listening), *"like it happens in a OnePlus Plus
      Mind ... an assistant, a second brain, a butler"*. So each is delivered
      the way Play allows: **Nogging as the phone's assistant** (the Assist
      API's screen text on a long press, not an accessibility service - Play
      prohibits accessibility-driven autonomous actions since Jan 2026), the
      tile, share and the photo picker in place of watching the library, the
      recorder started by the gesture, and an opt-in notification catch with
      Play's prominent disclosure. In order: store readiness (done, 18 Oct);
      the assistant; a link's words, related things and one search; actions
      found in notes and *remind me to...* tasks; Study mode, notification
      actions, imports, the widget, alarms; ask your second brain (with an
      in-app report, which Play's AI policy requires), resurfacing, a Sunday
      review; the notification catch. **Built so far:** store readiness
      (ADR-0113), the assistant (ADR-0114), a link's words, related things and
      one search (ADR-0115), and what the reader said they would do becoming
      a task (ADR-0116) - all compiled, none run on a device. **Open for the owner:** the application
      id before the first upload (`ship-it.md`, stage 2½), and the contact
      address the drafts in `docs/store/` leave blank.
- [ ] **The butler: a whole-life assistant (decided by the owner 20 Oct 2026;
      new plan being written).** After installing the release APK the owner
      asked for the app to work *"like more of an assistant like alfred or
      Jarvis"*, and answered three rounds of questions. Decided: a whole-life
      assistant that makes people smarter from day one; every signal in scope,
      each off until the reader turns it on (per-app screen time, which
      supersedes ADR-0103 §4 once its ADR is accepted; Health Connect sleep,
      movement and heart; a one-tap mood; calendar and focus); a morning brief
      plus nudges whenever they help, with a limit that learns; connectors to
      Google, YouTube, Spotify, Notion, Todoist, Obsidian and the fitness apps;
      on-device AI by default (a downloaded model, like Pixel Screenshots) with
      an optional hosted tier paid for later; a named butler the reader can
      rename and give a voice; **optional Google sign-in** (asked to confirm
      "required", the owner chose optional: the app works without an account,
      signing in adds sync, connectors and the hosted tier - needs its own
      ADR); a calm, soft look; a redo of the
      top of You, Settings as its own screen, and a readable Atlas; Android
      first; all tracks in parallel. **Every answer, with the owner's words,
      is in the memory graph**: `node tools/memory.cjs list decision decided`
      and `list question open`.
- [ ] **The Desk, the look, and the next 34 steps (planned 18-19 Oct 2026;
      started 20 Oct on the owner's "Continue with development").** **Built
      20 Oct: ADR-0117** - You holds the Desk, Settings behind a gear, Today's
      rows open You, the notes and library sheets and the Atlas's *Saved* word
      gone, the Notes band off Today's default (M02, and the core of M10-M13;
      the rest of those steps is listed in the ADR). **Then M14**: a card made
      from a note says *From your note …* on Review's answer side and opens
      the note. Not run on a device. The owner asked for the second brain to have its own tab
      ("it can't be set in Today"), a minimal theme with liquid glass, and the
      phone's own features used openly. The plan, its three scored designs and
      a store-policy review are in `docs/plans/2026-10-19-the-plan.md` (one
      file, rewritten on 19 Oct with every change below and every fix the
      store review asked for; the page `2026-10-19-the-desk-plan.html` is
      generated from it).
      **Decided by the owner, 19 Oct:**
      - ~~the second brain becomes a fifth destination, **Desk**: Today · Path ·
        Atlas · Desk · You~~ - **changed by the owner later on 19 Oct**:
        *"move desk into you and the current you section will become ... a
        tab / button "setting" ... on top right corner in you section with a
        gear logo"*. The bar stays at four (Today · Path · Atlas · You). You
        becomes a short sky, *"cool minimal more detailed"*, with the held count, then the
        Desk (Coming up, Notes, Saved; one search and the capture key in the
        foot). Every switch on today's You, with *Share your map*, the study
        group and the roadmaps, moves into a full-height **Settings** sheet
        behind a gear at the top right. To be recorded as ADR-0117; the
        detail, the changed steps and the tests are in the plan, Part 2;
      - asked the same day whether the app can see *"a part of gallery ...
        screenshot folder"*: **yes on Android, planned in M22** - the reader
        links one folder through the system folder picker (no photo
        permission), new screenshots are offered only while the app is open,
        and nothing is read until Keep. A new consent value, `Catch::Folder`,
        schema 18; ADR-0126 supersedes one sentence of ADR-0083. Not on iOS,
        which has no folder grant for Photos;
      - asked the same day for *"all the features"* of Google's Pixel Screenshots
        app: planned as M33 (facts and quick actions read from a kept
        screenshot by core rules, notes and `#tag` labels as collections, a
        suggested label from the concept it matches, reminders, the page link
        from the assistant press) and M34 (titles, summaries, descriptions and
        Ask from the phone's own Gemini Nano through ML Kit GenAI, offered as
        suggestions and kept only on a tap; absent on phones without it). The
        one feature left out is reading every screenshot without a tap;
      - glass **"everywhere we can have it"**, which goes further than ADR-0053
        and ADR-0054 allow; the ADR that supersedes them must quote this and
        keep the accessibility fallbacks (Reduce Transparency, battery saver,
        high contrast turn glass solid);
      - the opt-in notification catch is built last, off by default, the reader
        choosing the apps, behind Play's prominent disclosure.
      **Still open for the owner:** a possible new app name, then the domain
      and the application id derived from it; personal or organisation Play
      account; the AI-report host Play requires; whether the party and
      connector hosts are live at launch; the privacy-policy blanks (name,
      contact, deletion days, minimum age); keeping or dropping Health Connect
      sleep in the first build. Policy problems the review found in what is
      already built (undeclared ML Kit telemetry, the Hugging Face model host,
      the iOS encryption answer, report/block for the party, consent before
      sending to the reader's own AI provider) are fixed before any upload; each is now a work item in the step that fixes it, and the
      review's order fixes are applied (M05 before M04, schema steps 18-22
      reserved by number, Play production no longer waiting on iOS or on
      Google's AppFunctions access, which is now its own step, M32).
- [ ] **Three proposals from the 23 Sep 2026 review, written as ADRs and not
      yet accepted.** Each needs the owner's yes before code:
      - **The first session walks the graph** (ADR-0085): day one's review picks
        its cards by bisecting the path's prerequisite graph (ten questions at
        most, each an ordinary `CardReviewed`), and a recalled concept
        *vouches* for what it stands on - which reorders "next" and never
        lights a star, counts as held, or silences a diagnosis. Adds the word
        *vouched*, which the glossary must define before a surface draws it.
      - **A language is an argument** (ADR-0086): every word the product says
        in one catalogue in the core, the locale passed in like `Now`, type per
        script fetched from the content host, and a guard so a half-typed
        Japanese or Korean word never reaches the log. Syllabus translation is
        deferred by the owner.
      - **Ink, paper and the seal** (ADR-0087): the visual and interaction pass
        for Japanese and Korean readers - every effect bound to a moment the
        reader caused, three new moments (peek, depth by temperature, the solar
        term in the date). **Proposed until the owner has felt a prototype.**
        **One of the three is built**: the solar term in the date, on the
        owner's request on 26 Sep 2026 for the top of Today, with a moon whose
        lit share is what the reader could recall (ADR-0092). The peek and
        depth by temperature are still only proposed.

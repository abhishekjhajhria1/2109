# ADR-0038: The diagnosis reaches a screen, and the map stops parsing content

- **Status:** Accepted
- **Date:** 2026-09-06
- **Deciders:** the user, giving open latitude to build whatever was most worth
  building
- **Builds on:** [ADR-0036](0036-the-atlas-is-a-map-not-a-scatter.md),
  [ADR-0037](0037-the-second-lens-is-a-constellation-you-walk-through.md)

## Context

`WHAT-WE-ARE-BUILDING.md` opens with the sentence the whole product is for:

> Neither can say that you are not failing Bayes' Theorem — you never learned
> conditional probability. **That sentence is the product.**

`Session::diagnose` has computed exactly that since early on. It returns
`Verdict::MissingFoundation` with the missing prerequisites **named**, it reads
both edge stores, it is covered by core tests, and `crates/wire` exposes it.

**It was exported to WASM and never put on the FFI at all.** The FFI is what the
app speaks. So the phone — which *is* the product — could not ask the question
this project exists to answer, and no surface drew it. Nothing was broken;
nothing was missing from the model; there was simply no door, and no test could
notice the absence of one.

Alongside it, ADR-0036 had left a stated debt: the Atlas parses `edges` out of
the content bundle itself, because `brain_map_nodes` deliberately answers only
touched concepts and nothing answered the shape of the world.

Both are the same shape of fault — **the core knows something and the boundary
has no verb for it** — so they are settled together.

## Decision

### Two new boundary calls

| Call | Answers |
|---|---|
| `brain_diagnose(handle, now_ms)` | Why the repeatedly-failed cards are being failed, with the missing prerequisites named |
| `brain_map_edges(handle)` | Every curated edge, as `{from, kind, to}` |

`brain_map_edges` **takes no clock**, and the asymmetry is the honest one: the
shape of a syllabus is not a fact about a moment.

`wire::map_edges` reuses the **same `EdgeDto`** the content bundle is
deserialized into. That is the point rather than a saving: the call exists
because a surface had started parsing bundles itself, and handing that surface a
differently-shaped answer would have recreated the problem somewhere nobody
would look for it.

The surface now builds its `Territory` from `brain_map_edges` after
`loadContent`, and the second parser is gone.

### The diagnosis on Today, above the actions

It sits directly above *Review*, for the reason the companion's notice already
sits there: **Review means something different once you know that more
repetitions are not the problem.**

Three rules govern what it may say:

- **Only `missing_foundation`.** The other two verdicts are real and are
  deliberately silent. `needs_repetition` is what the review queue already is,
  and saying it out loud is telling somebody they are bad at something the app
  has no plan about. A missing foundation is different in kind: it names a
  specific thing to go and learn, and there is somewhere to send them.
- **One at a time.** Somebody failing four cards for four different reasons does
  not need a report, they need somewhere to start.
- **Absent, not empty.** Most days nothing has been failed enough times to
  explain. A heading with nothing under it is a hole advertised.

The sentence is composed on the surface, which is a **stated exception** to
I-9 and not a precedent: every *name* in it is the core's, the shape is fixed so
it cannot drift into a judgement about the person, and when `Companion` grows a
notice for this it moves there and the screen reads `said` like everything else.

### Tapping the foundation flies the map to it

`MapTarget` is a one-field channel — a nullable concept id — that any screen can
aim and the Atlas consumes exactly once. It exists because the shell builds a
destination lazily and then *keeps* it, so a value passed through `build` would
only ever reach a destination being constructed for the first time.

The payoff is that the product's sentence becomes a place you can go. Today says
*you keep missing Factors and multiples, it stands on Integers*; one tap puts
Integers in the middle of the map with its chain traced, and **Factors and
multiples is sitting in its "opens up" list, cooling** — the same fact from the
other end, which is the thing a graph can show and a list cannot.

Before the map arrives (rung 4) the row opens the concept's own sheet instead. A
row offering a journey it cannot make is the same fault as a greyed-out tab.

### A log seeder, because some states take days

`crates/store/examples/seed_a_log.rs` builds a reader's history with the real
core against the real shipped content and writes the `ops.jsonl` the app reads.

This exists because **the diagnosis cannot be reached by tapping.** Failing a
card schedules it a day out, so four lapses is four days, and the screen could
never have been seen on a device — only asserted about in tests, which this
project's own runbook says is not the same thing. Every op it writes is one the
app itself would have written, through the same `Session` and the same
`FileLog`, so it is a fast-forward and not a fake. It asserts the state it was
built to produce before writing anything, so it can never quietly emit a fixture
without the thing in it.

## Consequences

- **The product's headline claim is on a screen, verified on a device**, from a
  real accumulated log: *"You keep missing Factors and multiples. It stands on
  something you have not learned yet. → Integers."*
- The ADR-0036 debt is paid and `Territory` no longer parses content.
- `libbrain.so` was rebuilt for all three Android ABIs; 59 `brain_*` symbols,
  up from 57. **Anything reading the old header is stale** — see
  `docs/runbooks/build-for-mobile.md`, which is the step people forget.
- `brain-store` gains a `dev-dependency` on `brain-wire` for the example. No
  cycle: `brain-wire` depends on `brain-core` and not on `brain-store`, and
  nothing shipping carries it.
- The `_Themed` widget became stateful, to own the channel's notifier. An
  `InheritedNotifier` handed a fresh notifier on every rebuild notifies nobody,
  which is a channel that silently never delivers — and the palette rebuilds on
  every brightness flip.
- Still owed: **asserted edges are not in `map_edges`.** A prerequisite the
  reader drew themselves is an op in the knowledge projection; this call answers
  the curated graph. Joining them is what `workings` does, at a different size,
  for a different screen. The map has never shown asserted edges, so nothing
  regressed — but it is now a boundary decision rather than an accident.

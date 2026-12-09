# core

The brain. Compiles three ways - WASM (extension), FFI (Flutter), native
(server) - so all three surfaces necessarily agree. See ADR-0002.

## Owns

Every decision in the product: what an op is, where ops go, what is derived from
them, and how forgetting is modelled.

## Does NOT own

- **Storage.** No files, no SQLite, no network. `crates/store` will own that.
- **Presentation.** No formatting, no strings meant for humans, no colours. A
  surface decides that a `Temperature::Cooling` node is drawn dim red.
- **Id generation.** Minting a ULID needs randomness, which breaks replay
  purity. Ids arrive from the edge inside ops.
- **The clock.** See `time.rs`.
- **Syllabus content.** The curated concept DAG is authored content living in
  files, not code.

## Public surface

| Module | Purpose |
|---|---|
| `ids` | Typed identifiers. A `CardId` cannot be passed where a `ConceptId` belongs. |
| `time` | `Timestamp` and `Now`. The only way time enters the core. |
| `op` | The op schema - what can happen. ADR-0005, ADR-0006. |
| `migrate` | Bringing old ops forward, and the two kinds of version bump. ADR-0014. |
| `archive` | Getting the log out of the app and back in. ADR-0018. |
| `log` | `OpLog` trait, `MemoryLog`, and a conformance suite every implementation must pass. |
| `sync` | Cursor, delta, push/pull. The server assigns every sequence number. |
| `fsrs` | The memory model: stability, difficulty, retrievability, and fitting the curve to one person. ADR-0008, ADR-0017. |
| `graph` | The concept DAG: typed edges, cycle refusal, learning order. |
| `syllabus` | Per-exam overlays, weighting, cross-exam overlap. |
| `roadmap` | What to study next. Where graph, syllabus and knowledge meet. |
| `season` | Which of the twenty-four solar terms an instant is in, from a generated table checked against Japan's observatory - never a formula, `None` outside it. ADR-0092. |
| `projection::knowledge` | The five temperatures, the review queue, prerequisite diagnosis, and `workings` - one thing explained at this reader's warmth. **`recall` answers 1.0 for a concept with nothing answered; `recalled` answers `None`** - ask `recalled` for anything that shows how much is remembered (I-61, known-traps). |
| `projection::library` | Captures, triage, highlights, queue time - and which saves speak of which concept, folded from `ConceptTouched { via: Capture }` (ADR-0090). |
| `projection::yours` | The concepts a reader named for themselves, under `yours/` only. `Session` merges them into its graph and lexicon, so everything downstream treats them as concepts (ADR-0090). |
| `projection::readiness` | The disclosure ladder, as a rule table rather than control flow. |
| `projection::companion` | What is worth saying and when, plus what to do with the next N minutes. Writes its own sentences, and calibrates to the user. ADR-0015, ADR-0016. |
| `day` | The day's plan: blocks by the clock, and since ADR-0191 the day's sentence for each stretch (`said_from`), the free stretches of at least `FREE_MINUTES` (75) before quiet hours (`free`), and what was done earlier today (`earlier`) - every one worded here, so the phone builds no sentence. Since ADR-0193 also the two derived rings for a deadline with no reminder of its own (`deadline_reminders`): 20:00 the evening before, moved past today's blocks and work, and 9:00 or waking on the day. Today's **Due soon** list is `life::due_soon`, its sheet's ring line `life::reminds_said`. |
| `get_back` | People to get back to (ADR-0194): a task whose source is `TaskSource::Reply` - who, which app, when they wrote and how it came (`busy`, `told`, `shared`, `said`), never the message's words. `aim` decides each one's single ring - when the class, the gym or a busy calendar hour it was added in ends, else an hour after it was added, never in the sleep hours (next morning instead), and a time the reader chose is the one ring; `reminders` makes them nudges, people on the same minute sharing one ring that opens Today; `rows` words Today's **Get back to** group and the person's sheet. Replies are never placed as homework and are left out of Due soon and the deadline rings. |
| `today` | Today's sections (ADR-0195): which setup is in force and whether the reader changed it (`in_force`, from `TodayComposed` or, until the reader picks, from what fills their days), and each section built from the queries that already exist - its name, a few lines and its **tile** (one figure, a line, at most one button: §6). Only the wanted sections are computed; an empty one is left out. `Session::sections` fills `Plan.sections` in the reader's order and sets each one's look. The presets and default looks are `projection::shape`'s (`preset`, `tile_by_default`). |
| `design` | The new look's tokens (ADR-0191): `paper` holds the light and dark colours, the Pastel fills and `fill_of(kind, due_today)`, the type sizes, spacing, radii, durations and springs; `fence` holds `oklch()` and `contrast()`, and the tests that every token stays out of the purple band and every ink reads on every ground. The app's `Paper` is a copy held to this by `app/test/paper_test.dart`. |

## Invariants

| Global | Proven by |
|---|---|
| I-1 ops never mutated | `log::tests::ops_are_never_mutated_once_written` |
| I-2 rebuilds are deterministic | `projection::knowledge::tests::rebuilding_twice_gives_the_same_answer` |
| I-3 sequence monotonic, no gaps | `log::conformance::assert_conforms` |
| I-4 replay is pure | `fsrs::tests::scheduling_is_deterministic` + the `Now` type |
| I-6 no prerequisite cycle | `graph::tests::a_cycle_is_refused_at_build_time_and_names_its_members` |
| I-12 schema mismatch refused | `sync::tests::a_schema_mismatch_is_refused_loudly_in_both_directions` |
| I-13 out-of-order ops tolerated | `projection::knowledge::tests::reviews_arriving_out_of_order_do_not_corrupt_memory` |
| I-14 one offer at a time, once | `projection::readiness::tests::only_one_feature_is_ever_offered_at_once` |
| I-17 migration steps idempotent; widening steps touch nothing | `migrate::tests::a_widening_step_never_touches_an_op` |
| I-26 a reloaded session continues its log | `session::tests::a_reloaded_session_keeps_counting_where_the_stored_log_stopped` |
| I-27 import never destroys | `session::tests::importing_into_a_used_session_merges_rather_than_replaces` |
| I-28 an archive needs none of our code | `archive::tests::an_archive_is_readable_without_our_code` |
| I-19 one notice at a time, once | `projection::companion::tests::only_one_notice_is_ever_offered_at_once` |
| I-20 activity signals need a recorded grant | `projection::companion::tests::watching_is_never_granted_by_default` |
| I-21 tone changes words, never the finding | `projection::companion::tests::tone_changes_the_words_and_never_the_finding` |
| I-22 every notice has copy in every tone | `projection::companion::tests::every_notice_in_the_repertoire_can_be_said_in_every_tone` |
| I-23 a gated notice is one a stranger could not prove | `projection::companion::tests::every_beat_that_needs_rapport_is_one_a_stranger_could_not_prove` |
| I-24 a fit depends only on the log and the budget | `fsrs::tests::a_fit_is_identical_on_every_device_given_the_same_budget` |
| I-25 a fitted curve is never worse than the default | `fsrs::tests::a_fit_finds_the_curve_the_history_was_generated_from` |

Local to this crate: a deeper `TouchDepth` is never downgraded by a later
shallow one; a lapse never raises stability; difficulty stays within 1..10 under
any sequence of grades.

## Traps

- **A card nobody has answered has no memory state, so `Knowledge::due` cannot
  see it.** Curated cards enter the log together with their first answer, so for
  them this never mattered; a card the *reader* wrote enters alone and, until
  ADR-0090, was written and never asked. `Session::fresh` now offers
  `Knowledge::unasked` first. Anything new that writes a `CardCreated` without a
  review is relying on that path.
- **`Knowledge::apply` ends in a wildcard arm.** Deliberate - most ops belong to
  other projections. The compiler still catches renamed fields in the arms above.
- **`due()` sorts with `total_cmp`, not `partial_cmp`.** A NaN under
  `partial_cmp` makes sort order depend on input order, which is a
  nondeterministic projection wearing a disguise.
- **Reads extend the caller's buffer rather than clearing it.** Lets a sync loop
  reuse one allocation. Passing a dirty buffer is the caller's bug.
- **The FSRS weights are unverified.** They are transcribed from the published
  algorithm and must be pinned against `open-spaced-repetition/fsrs-rs` test
  vectors before shipping. A wrong constant produces plausible, quietly worse
  schedules.

## Tests

```
cargo test -p brain-core   # 228 tests + 1 doc-test
cargo clippy -p brain-core --all-targets -- -D warnings
```

`clippy.toml` at the workspace root denies `SystemTime`, `Instant`, `HashMap`
and `HashSet` inside the core, each with the reason in the error message.

## Related

ADR-0001 (op log), ADR-0002 (three surfaces), ADR-0005 (op schema),
ADR-0008 (FSRS-6), ADR-0014 (widening the schema), ADR-0015 (the companion),
ADR-0016 (character and self-learning), ADR-0017 (the fitted model),
ADR-0018 (the archive).

Downstream: `crates/wire` shapes every reply; `crates/wasm`, `crates/ffi` and
`crates/server` adapt it; `crates/store` persists the log for the last two.

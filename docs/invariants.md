# Invariants

Properties that must hold at all times. Each one names the test that proves it.

**If your change breaks an invariant, you are either wrong or you need an ADR.**
There is no third option and no "just this once".

`cargo test --workspace` runs every test listed here. An invariant with no
test is a wish, not an invariant - if you add one, add the test in the same
change.

| # | Invariant | Proven by |
|---|---|---|
| I-1 | Ops are never mutated or deleted once written. | `core::log::tests::ops_are_never_mutated_once_written` — and structurally: `OpLog` exposes no update or delete |
| I-2 | Every projection can be dropped and rebuilt from the op log alone, producing identical output. | `core::projection::knowledge::tests::rebuilding_twice_gives_the_same_answer` |
| I-3 | Op sequence numbers are strictly monotonic per user, with no gaps. | `core::log::conformance::assert_conforms` |
| I-4 | Replaying the same log twice yields identical projections (no wall-clock or RNG dependence). | `core::fsrs::tests::scheduling_is_deterministic` — and structurally: `Projection::apply` receives no time, and `Now` is constructible only at a surface |
| I-5 | No content is recorded without an explicit user action. | TODO `extension::tests::no_implicit_capture` |
| I-6 | The Concept graph contains no `requires` cycle. | `core::graph::tests::a_cycle_is_refused_at_build_time_and_names_its_members` — and structurally: `ConceptGraphBuilder::build` refuses to return a cyclic graph |
| I-7 | A Block ID is stable across edits to surrounding blocks. | `core::blocks::tests::inserting_at_the_top_does_not_move_any_other_id`, `::deleting_a_block_leaves_its_neighbours_alone`, `::an_edited_block_does_not_steal_an_id_from_across_the_note` - and structurally: `reconcile` matches identical text **forward only**, so a match can never cross an anchor. See ADR-0027. |
| I-8 | Every Syllabus Node references an existing Concept. | Structural: a `SyllabusNode` cannot be built without a `ConceptId`. A node naming a concept absent from the graph is legal and handled — see `roadmap::tests::unlock_counts_stay_inside_the_scope` |
| I-9 | Every surface gives the same answer to the same question about the same log. | `ffi::tests::the_c_and_wasm_boundaries_return_identical_bytes` compares the actual bytes out of both boundaries; `core::session::tests::cross_target_parity_fixture` and the parity check in `extension/test/smoke.cjs` pin wasm32 against native arithmetic. **Structurally: one wire format, two adapters that decide nothing (ADR-0019).** Still unproven on real phone hardware. |
| I-10 | The app functions fully offline except for AI features. | TODO integration test, airplane mode |
| I-15 | Every `OpKind` variant is categorised; a new one cannot compile until it is. | Structural: `OpKind::category` matches with no wildcard arm |
| I-16 | The migration chain is contiguous and reaches `SCHEMA_VERSION`. | `core::migrate::tests::the_chain_is_contiguous_and_reaches_the_current_version` |
| I-17 | Every migration step is idempotent. A **rewriting** step is load-bearing; a **widening** step touches nothing. See ADR-0014. | `core::migrate::tests::migrating_is_idempotent`, `::a_v1_log_would_not_decode_without_migrating`, `::a_widening_step_never_touches_an_op` |
| I-18 | Recording an op updates every projection, and a replay updates none. | `core::session::tests::recording_updates_every_projection_at_once`, `::a_replayed_op_does_not_move_projections_twice` |
| I-11 | The scheduler matches the reference FSRS implementation on its published test vectors. | `core::fsrs::tests::reference_vectors` — eight vectors across two parameter sets |
| I-12 | Client and server refuse to sync across differing op schema versions. | `core::sync::tests::a_schema_mismatch_is_refused_loudly_in_both_directions` |
| I-13 | Projections tolerate ops arriving out of wall-clock order. **No longer the promise:** tolerating is not converging, and I-50 replaces it (ADR-0067). The test stays. | `core::projection::knowledge::tests::reviews_arriving_out_of_order_do_not_corrupt_memory` |
| I-14 | At most one feature is ever volunteered at a time, and never twice. | `core::projection::readiness::tests::only_one_feature_is_ever_offered_at_once`, `::an_offer_is_never_repeated` |
| I-19 | At most one notice is ever made at a time, and never twice. | `core::projection::companion::tests::only_one_notice_is_ever_offered_at_once`, `::a_notice_is_never_said_twice` |
| I-20 | Activity signals are never used without a recorded grant, and the grant can be withdrawn. | `core::projection::companion::tests::watching_is_never_granted_by_default` — and structurally: `Companion::may_watch` is the only reader, and defaults to false |
| I-21 | Tone changes the wording of a notice and never which notice fires. | `core::projection::companion::tests::tone_changes_the_words_and_never_the_finding` — and structurally: `Tone` reaches only `Notice::say`, never `Companion::notice` |
| I-22 | Every notice the companion can make has copy in every tone. | `core::projection::companion::tests::every_notice_in_the_repertoire_can_be_said_in_every_tone` — which also proves the app speaks with no model involved |
| I-23 | Every notice gated on rapport is one whose evidence cannot exist for a stranger. | `core::projection::companion::tests::every_beat_that_needs_rapport_is_one_a_stranger_could_not_prove` — runs every gated cue against a nearly-empty log and requires silence |
| I-24 | A fit is a function of the log and the budget alone, so two devices given the same both reach the same curve. | `core::fsrs::tests::a_fit_is_identical_on_every_device_given_the_same_budget`, `core::session::tests::a_refit_is_deterministic_across_two_sessions_of_the_same_log` — and structurally: [`Budget`] counts steps, never milliseconds |
| I-25 | A fitted curve is never worse calibrated than the population default, and still pins `R = 0.9` at `elapsed == stability`. | `core::fsrs::tests::a_fit_finds_the_curve_the_history_was_generated_from`, `::a_fitted_curve_still_pins_retrievability_at_the_definition_of_stability` |
| I-26 | A session rebuilt from a stored log continues that log rather than restarting it, so a new op can never reuse a position storage already holds. | `core::session::tests::a_reloaded_session_keeps_counting_where_the_stored_log_stopped`, `wasm::tests::recording_after_a_reload_does_not_reuse_a_stored_position` - and structurally: `MemoryLog::reinstate` restores positions, `append` mints them, and nothing else writes |
| I-27 | Importing an archive never destroys or alters an op the log already holds. | `core::session::tests::importing_into_a_used_session_merges_rather_than_replaces`, `::importing_the_same_archive_twice_adds_nothing_the_second_time`, `::a_refused_archive_leaves_the_session_exactly_as_it_was` |
| I-28 | An archive is readable without any of our code. | `core::archive::tests::an_archive_is_readable_without_our_code` - decodes with `serde_json` alone and reads a title out |
| I-29 | A calibration is silent until its evidence exists; the caller then uses the population default. | `core::projection::calibrate::tests::nothing_is_offered_before_there_is_enough_to_offer`, `::a_reader_who_never_degrades_has_no_session_length`, `::a_reader_who_eventually_cracks_everything_never_loses_a_card` — the last two assert the *absence of a finding*, which is the half a threshold gets wrong dangerously |
| I-30 | The exam outlook assumes no future study, so no number in it is a prediction about the person. | Structural: `Session::outlook` reads only `Knowledge::recall` at two instants and the syllabus scope, and `OutlookDto` has no score field. `core::session::tests::an_outlook_counts_what_is_held_now_and_cold_by_the_day`, `::an_exam_already_sat_stops_generating_bad_news` |
| I-31 | Nothing a model returns reaches the op log without existing ids and an explicit confirmation. | `core::brief::tests::a_proposed_card_for_a_concept_that_does_not_exist_is_refused`, `::a_proposed_link_that_would_cycle_the_graph_is_refused`, `::a_grade_for_a_card_that_was_never_asked_is_refused` — and structurally: `Proposed::into_op` requires a `Confirmed` and returns an `OpKind`, never an `Op`, so `Session::record` still mints the position |
| I-32 | Text from outside the user's own typing cannot become an instruction. | `core::brief::tests::material_cannot_close_its_own_fence`, `::a_very_long_page_cannot_push_the_instructions_out_of_the_window` — and structurally: `Untrusted` has no `Display`, no `Deref` and no `AsRef<str>`, so the characters are reachable only through `fenced` |
| I-33 | A brief carries learner state and no captured content or identity. | `core::brief::tests::a_brief_carries_no_text_and_no_identity` — searches the serialised brief for the fields deliberately left out of it. One function, `Session::brief`, decides what leaves the device |
| I-34 | A near miss never becomes a match. | `core::lexicon::tests::near_misses_never_produce_a_mention`, `::a_phrase_that_matched_is_never_also_a_near_miss` — and structurally: a separate return type from a separate call |
| I-35 | Colour is never the only thing carrying a meaning. | **UNPROVEN** since 2 Sep 2026 — proved by `app/test/screens_test.dart`, deleted with the app. A wish until a surface exists again. |
| I-36 | The layout is decided by the window's width, never by the device. | **UNPROVEN** since 2 Sep 2026 — proved by `app/test/screens_test.dart`, deleted with the app. A wish until a surface exists again. |
| I-37 | A column of content never grows past `measure`. | **UNPROVEN** since 2 Sep 2026 — proved by `app/test/screens_test.dart`, deleted with the app. A wish until a surface exists again. |
| I-38 | The party is ordered alphabetically and by nothing else, at any length. | `core::projection::party::tests::the_roster_is_alphabetical_and_nothing_else`, `::two_people_with_the_same_name_still_come_out_in_a_stable_order`, and `wire/tests/the_party.rs::a_large_party_is_allowed_and_still_has_no_ordering_but_the_alphabet` — which pins the rule at 40 people, where a cap would have hidden it. Any ordering that moves because of what somebody did is a rank with the numbers filed off (ADR-0033 §5) |
| I-39 | Nothing of a reader's graph leaves the device until an op says so, and the grant can be withdrawn. | `core::projection::party::tests::nothing_is_shared_before_anybody_says_so`, `::a_grant_can_be_taken_back` — and structurally: `ShareGrain::default()` is `Nothing`, so the safe state is the *absence* of a `SharingAllowed` op rather than a written one, and `wire::sharing_allowed_op` refuses an unrecognised grain rather than defaulting either way |
| I-40 | No surface that appears without being asked for may draw another person's knowledge, and no reply about a partner carries anything comparable. | `wire/tests/the_party.rs::the_reply_carries_no_liveness_and_nothing_that_could_be_compared` — asserts the *absence* of every field a comparison could be built from, and pins a partner row at exactly two fields. ADR-0033 §4 |
| I-41 | The seed the app ships is a byte-identical subset of the content the tests read, and is never empty. | `wire/tests/bundles.rs::the_seed_the_app_ships_is_the_content_these_tests_read` — `app/content/` is hand-copied from `content/`, because Flutter will not take an asset directory above the package, and every other test in the repo reads the copy nobody installs. Without this, a corrected prerequisite goes green in CI and ships as the old file. A *subset* since ADR-0082: the APK carries one seed and the rest arrive from the content site. Never empty, because an APK with no syllabus opens on an empty screen for anybody installing out of range. |
| I-42 | Every bundle in `content/` is published to the content site, in the four shapes the phone asks for. | `node tools/build-content-site.cjs --check`, in the sweep and in CI — it rebuilds into memory and compares against `site/content/`. This is the half of I-41 that left the APK in ADR-0082: seven of the eight bundles are no longer checked by shipping them, so they are checked by publishing them. It also refuses a concept living in two bundles and a path id that is not a safe file name, both of which would otherwise reach a phone. |
| I-42 | A promise is never reported as a chain: nothing consecutive, nothing that resets, and a day that is not over is never counted as missed. | `core::projection::companion::tests::today_is_never_counted_as_a_day_they_missed`, `::a_promise_is_measured_from_the_day_after_it_was_made`, `::the_window_is_whole_weeks_so_no_weekday_gets_more_chances_than_another` — and structurally: `Kept` has no field a consecutive count could be drawn from. ADR-0035 |
| I-43 | The Atlas layout is a pure function of the content: built twice from the same bundle it is identical to the last float. | `app/test/atlas_test.dart::the layout is the same world twice` — every coordinate of both lenses compared exactly, not to a tolerance. The whole argument for a spatial view is that it can be *remembered*; a layout that moves between launches has to be relearnt every morning and **nothing about the drawing would show it**. ADR-0036 |
| I-44 | On the map, a prerequisite always sits closer to the middle of its district than the thing that stands on it. | `app/test/atlas_test.dart::a prerequisite is always shallower than what stands on it`, `::depth grows outward from the middle of a district` — checked against every `requires` edge in the shipped content. This is the one fact the picture claims and the only one a reader has to learn; if the sort comes apart the map keeps drawing and starts lying. ADR-0036 |
| I-45 | Every `#[no_mangle] pub extern "C"` function in `crates/ffi` is declared in `include/brain.h`, and vice versa. | `ffi/tests/header.rs::the_header_and_the_crate_agree` — the header is hand-written, so it is a second source of truth that drifts silently: Swift and Kotlin believe it, and a declaration for a symbol that no longer exists is a link error at best. **This is what would have caught `brain_diagnose` never being exported** if anybody had written the header entry first. ADR-0038 |
| I-46 | A note that goes through the log comes back as the markdown that was typed, and re-saving it writes nothing. | `wire/tests/the_second_brain.rs::a_note_comes_back_as_it_was_typed`, `::reloading_a_note_and_saving_it_untouched_writes_nothing`, and `app/test/notes_test.dart::an opened note comes back as the markdown that was typed`. **`markdown::parse` strips the marker that identifies a block and `BlockUpserted` carries no kind**, so a note stored as its stripped text loses every `#`, `- ` and `> ` on the first reload - with every word still present, every block still there, and nothing failing. The fixpoint half is not a nicety: without it every reload produces an edit indistinguishable from one the reader made. ADR-0050 |
| I-47 | No observing op enters the log before the reader allowed it, and none after they withdrew it. | `wire/tests/observing.rs::a_review_carries_no_observation_until_the_reader_allowed_it`, `::a_visit_is_refused_before_it_can_enter_the_log_and_again_once_withdrawn`, and `core::projection::usage::tests::nothing_is_counted_that_arrived_before_the_reader_allowed_it`, `::withdrawing_forgets_what_was_concluded_and_stops_counting`. **Held at the boundary, because an op cannot be taken back out of an append-only log**: `place_visited_op` and `review_left_op` refuse, and `review_ops_observed` drops the pause and the answer mode. The fold holds the line a second time, so a merged log from a device that got it wrong cannot smuggle an observation in. ADR-0057 |
| I-48 | Nothing behind a sheet is reachable by assistive technology, and every sheet offers a way out that is not a drag. | `app/test/shell_test.dart::a sheet takes the screen behind it out of reach`, `::a sheet says how to leave it without a drag`. **The shell has no `Navigator`, so a sheet is a widget in a stack**: it draws over the destination and leaves it in the semantics tree and in the focus order, where a TalkBack swipe walks straight out of the sheet into rows the reader cannot see and the scrim will not let them tap. The panel's only grip is a 4pt bar moved by a vertical fling, which is not an affordance a screen reader has at all. Both tests read `tester.semantics.simulatedAccessibilityTraversal()` rather than `find.bySemanticsLabel` - that reads a *cached* node and passed against the unfixed shell. ADR-0059 |
| I-49 | Nothing on the path from a boundary to the disk may panic on data. | Mechanical: `brain-core`, `brain-wire`, `brain-ffi`, `brain-wasm` and `brain-store` each `deny(clippy::unwrap_used, clippy::expect_used, clippy::panic, clippy::todo, clippy::unimplemented)` outside `cfg(test)`, and clippy runs with `-D warnings` in CI. **The release profile sets `panic = "abort"`**, so `catch_unwind` in `crates/ffi` holds in debug and test and nowhere else: a panic here is not an error a surface can show, it is the host application disappearing on somebody's phone with no crash reporter to say why. Every surviving call carries an `#[allow]` and a sentence proving it cannot fire. Verified by introducing a violation and watching the build fail. ADR-0062 |
| I-50 | Two sessions holding the same ops reach identical projections, whatever order those ops arrived in. Projections fold in `(at, rank, id)` order - creations first within a millisecond; log positions stay arrival order. A refold keeps the fitted curve, and `refit` folds in the same order. ADR-0067 | `core::session::tests::sessions_holding_the_same_ops_agree_whatever_order_they_arrived_in` (every merge order of three devices, and one op at a time newest first, compared as whole projections), `::the_orders_in_that_test_really_do_arrive_out_of_order`, `::a_late_grant_does_not_overturn_a_newer_revocation_on_either_device`, `::a_log_recorded_in_time_order_folds_exactly_as_it_did_before`, `::a_session_reloaded_after_an_out_of_order_merge_gives_the_same_answers`, `::a_card_created_and_answered_in_one_instant_keeps_its_answer_through_a_refold`, `core::op::tests::a_thing_folds_before_what_is_done_to_it_when_both_share_a_millisecond`, `wire/tests/review_loop.rs`, `::a_merge_that_refolds_keeps_the_readers_fitted_curve`, `::a_refit_after_an_out_of_order_merge_lands_where_one_in_order_does` |
| I-51 | Nothing enters the log from a device the reader has not paired, and nothing sealed for one device opens on another. Pairing is numeric comparison: six digits from both public keys and both nonces, with the listener committing to its nonce before it sees the caller's, and a key is pinned only after a person says the two screens match. ADR-0069 | `wire/tests/link.rs::a_device_nobody_paired_can_neither_call_nor_read_an_answer` (an unpaired call is refused whole and merges nothing; an answer sealed for the browser does not open elsewhere), `::both_screens_show_the_same_digits_and_a_broken_promise_is_refused`, `link::tests::somebody_in_the_middle_puts_different_digits_on_the_two_screens`, `::a_request_sealed_by_the_browser_opens_on_the_phone_and_nowhere_else`, `::one_changed_byte_and_the_whole_message_is_refused`, `extension/test/worker.cjs` (nothing is paired until the reader says the digits match) |
| I-52 | No function on any boundary takes a provider key, and a call the core builds carries none - only the name of the header one goes in. ADR-0070 | `wire/tests/your_own_key.rs::nothing_the_core_builds_has_a_place_for_a_key_but_the_one_it_names` - and structurally: `brain_wire::ai`, the six `brain_ai_*` exports and the WASM `ai*` functions have no key parameter, so there is no path by which a key reaches the log, an archive or an error message through the core. `::a_refused_key_says_so_and_repeats_nothing_the_provider_said` closes the one way a key comes *back*: providers echo a rejected one, and a surface would log that sentence |
| I-53 | A key is never sent over plain http to a host outside this computer or a private network, nor to an address carrying a name or password. ADR-0070 | `wire/tests/your_own_key.rs::a_key_never_crosses_the_internet_unencrypted` - eight addresses refused, eight allowed, and mutation-checked: letting every host through turns it red. The address is refused before a request exists, because a surface has no way to know better |
| I-54 | Nothing the reader made elsewhere on the phone is read before a recorded grant, and allowing one source never allows the other. ADR-0080 | `core::projection::shape::tests::a_grant_nobody_gave_is_no`, `::each_source_is_granted_on_its_own`, `::a_grant_can_be_withdrawn`, and `app/test/catching_test.dart::the clipboard is not read at all on a phone that cannot` (the channel is not even reached), `::asking the phone a source this phone cannot do is never asked about`, `::the grant, as the core answers it one source granted does not grant the other`. **Since ADR-0083 screenshots are not caught at all** - they arrive by share, which is the reader's own act - so the clipboard is the only source this invariant still governs, and it is read only when the app comes to the front with the grant in the log. A change that reads a caught item before the reader's tap breaks the invariant *and* rule 4, and would pass every test here |
| I-55 | Today draws exactly the bands the core answers, in that order, and a band name this build does not know is skipped rather than fatal. ADR-0081 | `core::projection::shape::tests::today_with_no_op_is_the_default_composition`, `::a_composition_supersedes_entirely_rather_than_merging`, `::order_is_the_readers_and_is_kept`, `::a_band_whose_feature_has_not_arrived_is_not_drawn`, `::it_appears_once_its_feature_arrives_without_being_chosen_again`, and `app/test/compose_test.dart::a band the reader dropped is not in the tree at all`, `::the order is the core list, not the order of the switch`, `::a band this build has never heard of is skipped, not fatal`, `::the empty composition still leaves the lead and the key`. The unknown-band case is the one that matters on a downgrade: an op written by a newer build names a band an older one has never heard of, and **a crash on Today would be unrecoverable without wiping the log** |
| I-56 | A screen's primary action shows its whole verb at every type size, and the list above it can always be scrolled clear of it. | `app/test/foot_test.dart::the verb keeps its last letters at every size` (the rendered word against the capsule it is drawn in, at 85/100/200% on a 360pt phone, with a 4pt margin), `::the last row comes clear of the foot at every size`. **Two halves of one fault and only one of them is photographable**: the capture key is a square of the capsule's height, so at 200% it left about 160 points for *Begin review* and the capsule drew "Begin re…"; stacking to fix that makes the foot twice as tall, and the list's reservation was a constant for one object, so the last row sat under the foot with nowhere left to scroll. A camera catches the first and cannot catch the second, because a photograph does not scroll. Both tests were checked by breaking the code and watching them fail. ADR-0074 |
| I-57 | Nothing leaves through a connector without that connector's own recorded grant, neither grant opens the other, and a withdrawn grant closes it on the very next answer. ADR-0089 | `core::projection::shape::tests::no_connector_is_open_until_the_reader_opens_it`, `::what_was_studied_and_what_was_written_are_granted_apart`, `::a_connector_closes_the_moment_it_is_withdrawn`, and over the bytes `wire/tests/what_leaves_through_a_connector.rs::a_reader_who_never_said_yes_lends_nothing`, `::each_connector_opens_only_itself`, `::withdrawing_closes_the_connector_on_the_next_answer`. **The grant is the only door**: `connect::studied` and `connect::written` ask it first, and they are the only functions that assemble what a connector lends. |
| I-58 | No syllabus prose leaves through a connector, and the host that keeps a connector's copy can neither read it nor learn its address. ADR-0089 | `wire/tests/what_leaves_through_a_connector.rs::no_syllabus_prose_leaves_with_what_was_studied` and `::what_was_written_is_the_readers_own_words_and_where_things_were_saved` search both answers, over **every bundle shipped**, for every explanation, every explanation's first forty characters and every card prompt and answer; `::a_sealed_copy_opens_to_exactly_what_was_studied_and_shows_the_host_nothing`; `link::lend::tests` (five); and end to end `connect/test/host.cjs` (the stored records contain no name and no secret; the app's answers contain no prose). The syllabus is the moat (`DECISIONS.md`), and prose that crept into a connector would fail no screen. |
| I-59 | A concept opened from inside a concept sheet never stands a second sheet on the first; back steps out one concept at a time and only back from the first closes it. ADR-0088 | `app/test/trail_test.dart` (eight, through the real shell): `a neighbour opens in the same sheet, under a trail home` asserts one `Sheet` at depth two, `back steps out one concept at a time, and only the first closes it` presses back the way the platform does, `each concept is on the trail once`. **A golden could never see this**: the camera shoots each depth standing alone. |
| I-60 | A card the reader wrote is asked, before anything curated is introduced; a concept of their own exists only under `yours/`, and a declaration of any other id changes nothing. ADR-0090 | `core::session::tests::a_card_the_reader_wrote_is_asked`, `::a_card_the_reader_wrote_comes_before_curated_first_sights`, `::a_declaration_outside_the_prefix_changes_nothing`, `core::projection::yours::tests::a_curated_concept_cannot_be_renamed_through_the_log`, and end to end `wire/tests/what_the_reader_adds.rs::a_topic_of_your_own_holds_a_card_and_the_card_is_asked`. **The defect it closes shipped silently:** a `CardCreated` nobody had answered had no memory state, so `Knowledge::due` could not see it, and a reader's card would have been written and never asked with every test green. Checked on the emulator 26 Sep 2026 |
| I-61 | Nothing only seen counts as recalled or held: a concept counts toward the moon and the exam outlook only once a card about it has been answered. ADR-0092 | `core::session::tests::a_saved_page_or_an_opened_page_does_not_light_the_moon`, `::a_saved_page_is_not_held_now_or_on_the_day`, `::the_moon_waxes_with_an_answer_wanes_with_time_and_weighs_by_the_exam`, `wire/tests/the_sky_over_today.rs::the_moon_is_new_on_day_one_and_waxes_with_the_first_answer`. Mutation-checked: counting through `Knowledge::recall`, which answers 1.0 for a concept with nothing answered, turns two saved pages into an 80% moon and the first test red |
| I-62 | A season on screen is the verified table's answer for that instant, or nothing; and it never reaches the screen cut short. ADR-0092 | `core::season::tests::every_2026_date_is_the_one_the_observatory_published` (the observatory's own dates), `::the_equinox_began_at_its_instant_not_on_its_day`, `::outside_the_table_there_is_no_season_rather_than_a_guess`, `::the_table_is_every_term_in_order_and_nothing_else`, `wire/tests/the_sky_over_today.rs::the_term_changes_at_its_instant_whatever_the_time_zone`, and `app/test/moon_test.dart::whichever it draws, the season is never cut short` (drawn whole at 85%, absent at 200%, never truncated). `tools/solar-terms.py` reproduces the table byte for byte |
| I-63 | Nothing is introduced from a path the reader does not follow: a new question is about a concept on a followed path or one already met, and with no path chosen, anything. ADR-0093 | `core::session::tests::a_path_is_never_introduced_to_questions_from_a_path_nobody_chose`, `::something_already_met_off_the_path_is_still_asked_after_the_path`, `::with_no_path_chosen_the_whole_deck_is_still_askable`, and over the shipped bundles `wire/tests/exam_scope.rs::a_reader_following_frontend_is_asked_frontend_and_nothing_from_gmat` - mutation-checked: without the rule the first card a Frontend reader gets is `tech/backend/http`. Found on the emulator: GMAT arithmetic, ten times over |
| I-64 | No name on the Atlas is drawn across a place the reader knows. ADR-0091 | `app/test/atlas_test.dart::no name is drawn across a star the reader knows`, at four zooms onto a knot of lit places, with a guard that places were named at all so the check cannot pass empty. Mutation-checked: without the pins' reservation, *name 2 crosses lit place 0*. The camera caught it first, once, at one zoom |

## Three invariants currently have no test

I-35, I-36 and I-37 were proved by `app/test/screens_test.dart`, deleted with
the app on 2 Sep 2026. By this file's own rule they are **wishes, not
invariants**, until a surface exists again.

They are kept in the table rather than removed because all three are design
constraints the next surface must satisfy from its first screen - colour never
carrying a meaning alone, the window rather than the device deciding the
layout, and a column that stops growing. Restore a test for each in the same
change as the surface.

I-5 and I-10 have never had a test at all, which is a different and older
problem.

## Why I-4 matters more than it looks

If replay is not pure - if a projection depends on `now()` or on iteration order
of a hash map - then rebuilding an index gives a different answer than the one
the user had before, and mastery scores drift silently.

Two mechanisms enforce it rather than requesting it:

- `Projection::apply` takes no time. Ops carry their own timestamps, so elapsed
  time is derived from the log rather than observed. Anything needing "now" takes
  `Now`, which makes it a Query and forbids it during replay.
- `clippy.toml` denies `SystemTime`, `Instant`, `HashMap` and `HashSet` inside
  the core, each with the reason in the error message.

## What I-9 has actually been measured on

The worry is concrete: `exp`, `ln` and `powf` are libm calls, and libm differs
between targets. If the WASM build and the native build disagree even in the
last bits, the extension and the Flutter app disagree about a user's review
queue, and nothing else in the suite would notice.

A fixed five-review chain now runs natively and through the WASM build, and the
two are compared to `1e-12` - far tighter than any scheduling decision needs,
because the question is whether they agree *at all*, and a loose tolerance would
hide exactly what the test exists to find.

**Measured drift: exactly zero.** Bit-identical. That also incidentally proves
the JSON boundary is lossless for `f64`, since the comparison happens after a
round trip through `serde_json` and `JSON.parse`.

**What it does not cover.** One chain, on one host, between `wasm32-unknown-unknown`
and `x86_64-pc-windows-gnu`. The Flutter surfaces - `aarch64` on Android and iOS
- link against a *system* libm rather than the one Rust compiles in, and those
are the targets most likely to differ. Extend the fixture when the FFI build
exists; the Rust half is already written and the constant is already pinned.

## Why I-11 was blocking, and what closed it

The weights and formulas in `crates/core/src/fsrs.rs` used to be transcribed
from a prose description of the algorithm rather than from a verified source.
The structural tests around them - a lapse must not raise stability, difficulty
must stay in range, replay must be deterministic - cannot catch a wrong
constant. A mistyped weight yields schedules that look entirely plausible and
are quietly worse, and no user would ever report it.

Pinning it against `open-spaced-repetition/fsrs-rs` found **three divergences
and one missing formula**, none of which any existing test could see:

| What was wrong | Effect |
|---|---|
| Post-lapse stability capped at `S` rather than `S / e^(w17·w18)` | Forgetting a card could cost nothing at all |
| Mean reversion pulled towards a *clamped* `D0(Easy)` | With the fitted defaults `D0(Easy)` is about **-4.8**; clamping it to 1.0 weakened every difficulty update in the system |
| `w[17]` and `w[18]` were declared and never read | The two weights above were dead, which is what hid the first bug |
| No same-day formula at all | See below |

The last is the one that mattered most. Under the long-term formula alone, a
review at zero elapsed time has retrievability 1, so the spacing term
`e^(w10·(1-R)) - 1` collapses to zero and stability comes out **exactly
unchanged**. Failing a card and then relearning it in the same sitting taught
the model nothing - and for exam preparation that is not an edge case, it is the
main path.

### Reading vectors from the right oracle

The first attempt at this pinning failed in a way worth recording: `fsrs-rs`'s
`test_next_states` and `test_memo_state` build their scheduler from a test-local
`PARAMETERS` constant, **not** from `DEFAULT_PARAMETERS`. Checking FSRS-6
defaults against numbers produced by an FSRS-5 parameter set looks like a
transcription bug in your own code and is not one.

Those vectors are kept, run against the FSRS-5 set they came from, and are more
valuable for it: two differently-shaped curves now run through every formula, so
a weight index that happens to look right under one set has to be right under
both. See ADR-0008.

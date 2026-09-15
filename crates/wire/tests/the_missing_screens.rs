//! The three boundary calls the design book's plates needed and did not have.
//!
//! # Why this file exists
//!
//! Each of these was a screen drawn in `docs/prototypes/design-book.html` with
//! no way to ask the core for what it shows:
//!
//! - **The concept sheet.** A star on the map opened the explainer page,
//!   because there was no call that answered "how well do I know this, what is
//!   it built on, and is something underneath it missing".
//! - **The library.** `inbox` answers one triage state. Everything a reader
//!   deliberately deferred was written to the log and unreachable from the
//!   phone forever, which makes *later* indistinguishable from *deleted*.
//! - **The ladder.** `LADDER` is the whole disclosure policy and no surface
//!   could read it, so a product that decides what you can see could not show
//!   you the list.
//!
//! Two more were added on 6 Sep 2026, and the second is the worst omission this
//! project has found in itself:
//!
//! - **The map's edges.** `map_nodes` answers only touched concepts, so a
//!   surface drawing the whole world had begun parsing the content bundle
//!   itself - a second parser of a format this crate owns.
//! - **The diagnosis.** `Session::diagnose` has computed the sentence this
//!   entire product exists to say since the beginning, was exported to WASM,
//!   and **was never put on the FFI at all** - so the phone, which is the
//!   product, could not ask why a card kept being failed.

use brain_core::ids::{CardId, ConceptId};
use brain_core::session::Session;
use serde_json::Value;

const AT: f64 = 1_700_000_000_000.0;
const DAY: f64 = 86_400_000.0;

fn json(raw: &str) -> Value {
    serde_json::from_str(raw).expect("json")
}

fn record(session: &mut Session, op_json: &str) {
    brain_wire::append(session, op_json).expect("the op records");
}

/// A tiny graph: `basics` under `bayes`, one card on each.
fn taught() -> Session {
    let mut session = Session::new();
    brain_wire::load_content(
        &mut session,
        r#"{"format":1,
            "concepts":[{"id":"basics"},{"id":"bayes"},{"id":"updating"}],
            "edges":[{"from":"basics","kind":"requires","to":"bayes"},
                     {"from":"bayes","kind":"requires","to":"updating"}],
            "cards":[{"id":"k-bayes","concept":"bayes","prompt":"q","answer":"a"},
                     {"id":"k-basics","concept":"basics","prompt":"q","answer":"a"}],
            "exams":[{"id":"gmat","name":"GMAT","concepts":[
                {"concept":"bayes","weight":"core","papers_in_ten":9},
                {"concept":"basics","weight":"common","papers_in_ten":7}]}]}"#,
    )
    .expect("content loads");
    session
}

/// Answers one card `grade`, at `at`.
fn answer(session: &mut Session, card: &str, grade: u8, at: f64) {
    let built =
        brain_wire::review_ops(session, &format!("op-{card}-{at}"), at, card, grade, 4_000)
            .expect("ops");
    for op in serde_json::from_str::<Vec<Value>>(&built).expect("array") {
        record(session, &op.to_string());
    }
}

// ---- the map ----

#[test]
fn the_map_can_ask_for_the_shape_of_the_world() {
    // The surface used to get this by parsing the content bundle a second time.
    // What matters here is not that the edges come back, but that they come
    // back **in the bundle's own vocabulary** - same field names, same spelling
    // of each kind - because the whole point of the call is that a surface
    // stops needing to know two of them.
    let session = taught();
    let edges = json(&brain_wire::map_edges(&session).expect("edges"));

    let rows = edges.as_array().expect("an array");
    assert_eq!(rows.len(), 2, "both curated edges: {edges}");

    let first = &rows[0];
    assert_eq!(first["from"], "basics");
    assert_eq!(first["kind"], "requires");
    assert_eq!(first["to"], "bayes");
}

#[test]
fn an_edge_points_from_the_foundation_to_what_stands_on_it() {
    // The direction is the one thing a caller cannot check for itself and the
    // one thing that reads backwards in English: `basics requires bayes` means
    // basics comes FIRST. A surface that flips this draws every prerequisite
    // arrow the wrong way and the map quietly teaches the syllabus in reverse.
    let session = taught();
    let edges = json(&brain_wire::map_edges(&session).expect("edges"));

    for row in edges.as_array().expect("an array") {
        let from = row["from"].as_str().expect("from");
        let to = row["to"].as_str().expect("to");
        assert!(
            session
                .graph()
                .prerequisites_of(&ConceptId::new(to))
                .iter()
                .any(|prerequisite| prerequisite.as_str() == from),
            "{from} -> {to} disagrees with prerequisites_of"
        );
    }
}

#[test]
fn a_world_with_no_content_has_no_edges_rather_than_no_answer() {
    let session = Session::new();
    assert_eq!(brain_wire::map_edges(&session).expect("edges"), "[]");
}

// ---- the diagnosis ----

#[test]
fn the_diagnosis_names_the_thing_underneath() {
    // **The product's own sentence.** Not "you are failing Bayes" - "you never
    // learned what Bayes stands on, and it is called basics". Nothing else in
    // this codebase can say it, and no surface could ask for it until the FFI
    // grew a door.
    let mut session = taught();
    for day in 0..4 {
        answer(&mut session, "k-bayes", 1, AT + DAY * f64::from(day));
    }

    let found = json(&brain_wire::diagnose(&session, AT + DAY * 4.0).expect("diagnosis"));
    let rows = found.as_array().expect("an array");
    assert_eq!(rows.len(), 1, "one card is being failed: {found}");

    assert_eq!(rows[0]["verdict"], "missing_foundation");
    assert_eq!(rows[0]["concept"], "bayes");
    assert_eq!(rows[0]["missing"][0], "basics");
    assert!(rows[0]["lapses"].as_u64().expect("lapses") >= 3);
}

#[test]
fn a_reader_who_is_not_struggling_is_told_nothing() {
    // The empty answer is the usual one, and it has to be *empty* rather than a
    // row saying everything is fine. A screen that always has something to say
    // about you is a screen that is inventing things to say.
    let mut session = taught();
    for day in 0..4 {
        answer(&mut session, "k-bayes", 4, AT + DAY * f64::from(day));
    }

    assert_eq!(brain_wire::diagnose(&session, AT + DAY * 4.0).expect("diagnosis"), "[]");
}

// ---- the concept sheet ----

#[test]
fn a_sheet_answers_for_a_concept_nobody_has_touched() {
    // An empty sheet is a truthful sheet. Refusing would put a gate on
    // curiosity, and arriving at an idea from outside the syllabus is
    // something this product deliberately allows.
    let session = taught();
    let sheet = json(&brain_wire::concept(&session, "bayes", AT).expect("a sheet"));

    assert_eq!(sheet["state"], "unlit");
    // Null, not 1.0. `Knowledge::recall` answers "nothing is being lost" for
    // a concept with no cards, and a dial captioned *chance you could recall
    // this right now* would render that as 100% about something never met.
    assert_eq!(sheet["recall"], Value::Null);
    assert_eq!(sheet["days_since_seen"], Value::Null);
    assert_eq!(sheet["verdict"], Value::Null);
    assert_eq!(sheet["cards"], 0, "no card exists in the log until one is answered");
}

#[test]
fn a_sheet_answers_for_a_concept_the_graph_never_heard_of() {
    let session = taught();
    let sheet = json(&brain_wire::concept(&session, "astrology", AT).expect("a sheet"));

    assert_eq!(sheet["concept"], "astrology");
    assert_eq!(sheet["state"], "unlit");
    assert!(sheet["built_on"].as_array().expect("built_on").is_empty());
}

#[test]
fn the_prerequisites_carry_their_own_temperatures() {
    // The diagnosis, visible before anything says a word: a cold row underneath
    // a warm one. A sheet that listed prerequisites without their state would
    // be a list of words.
    let mut session = taught();
    answer(&mut session, "k-bayes", 3, AT);

    let sheet = json(&brain_wire::concept(&session, "bayes", AT).expect("a sheet"));
    let built_on = sheet["built_on"].as_array().expect("built_on");

    assert_eq!(built_on.len(), 1);
    assert_eq!(built_on[0]["concept"], "basics");
    assert_eq!(built_on[0]["state"], "unlit", "learned on top of nothing");
    assert_eq!(sheet["missing"][0], "basics");
}

#[test]
fn a_card_failed_enough_times_turns_the_sheet_into_a_diagnosis() {
    // The most valuable thing this product can say. Three failures with a cold
    // prerequisite underneath is not "try again", it is "you are not ready for
    // this yet, and here is what is missing".
    let mut session = taught();
    for day in 0..4 {
        answer(&mut session, "k-bayes", 1, AT + DAY * f64::from(day));
    }

    let sheet = json(&brain_wire::concept(&session, "bayes", AT + DAY * 4.0).expect("sheet"));

    assert_eq!(sheet["verdict"], "missing_foundation");
    assert_eq!(sheet["missing"][0], "basics");
}

#[test]
fn a_warm_foundation_changes_the_verdict_rather_than_the_advice() {
    let mut session = taught();
    // The prerequisite, answered well and often enough to be warm.
    for day in 0..3 {
        answer(&mut session, "k-basics", 4, AT + DAY * f64::from(day));
    }
    for day in 0..4 {
        answer(&mut session, "k-bayes", 1, AT + DAY * f64::from(day));
    }

    let sheet = json(&brain_wire::concept(&session, "bayes", AT + DAY * 4.0).expect("sheet"));

    assert_eq!(
        sheet["verdict"], "needs_repetition",
        "nothing underneath is missing, so repetition is the honest advice: {sheet}"
    );
}

#[test]
fn the_sheet_says_which_exams_test_it_and_how_heavily() {
    let mut session = taught();
    let chosen = brain_wire::exam_chosen_op("op-1", AT, "gmat").expect("an op");
    record(&mut session, &chosen);

    let sheet = json(&brain_wire::concept(&session, "bayes", AT).expect("a sheet"));

    assert_eq!(sheet["examined_by"][0]["exam"], "gmat");
    assert_eq!(sheet["examined_by"][0]["weight"], "core");
    assert_eq!(sheet["unlocks"], 1, "updating is built on it");
}

#[test]
fn the_dial_and_the_queue_agree_with_the_rest_of_the_app() {
    // A sheet reporting a card as due while the review screen does not offer
    // it, or the other way round, is two answers to one question.
    let mut session = taught();
    answer(&mut session, "k-bayes", 1, AT);

    let sheet = json(&brain_wire::concept(&session, "bayes", AT + 60_000.0).expect("sheet"));
    let due = session
        .due_cards(brain_core::time::Now::at(brain_core::time::Timestamp::from_millis(
            (AT + 60_000.0) as i64,
        )))
        .into_iter()
        .filter(|card| card.card == CardId::new("k-bayes"))
        .count();

    assert_eq!(sheet["due"].as_u64().expect("a count") as usize, due);
    assert!(sheet["recall"].as_f64().expect("a number") > 0.0, "answered once");
}

// ---- the library ----

#[test]
fn the_library_answers_all_three_states() {
    let mut session = Session::new();
    for n in 0..3 {
        let op = brain_wire::capture_saved_op(
            &format!("op-{n}"),
            AT + f64::from(n),
            &format!("cap-{n}"),
            &format!("https://example.test/{n}"),
            "Something saved",
            "article",
            &format!("hash-{n}"),
            600,
            None,
        )
        .expect("a capture op");
        record(&mut session, &op);
    }

    let triaged = brain_wire::append(
        &mut session,
        &serde_json::json!({
            "id": "op-t", "at": (AT as i64) + 10,
            "kind": {"op": "capture_triaged", "capture": "cap-1", "state": "later"}
        })
        .to_string(),
    );
    triaged.expect("the triage records");

    let library = json(&brain_wire::library(&session).expect("a library"));

    assert_eq!(library["inbox"].as_array().expect("inbox").len(), 2);
    assert_eq!(library["later"].as_array().expect("later").len(), 1);
    assert_eq!(library["archived"].as_array().expect("archived").len(), 0);
    assert_eq!(library["later"][0]["id"], "cap-1", "and it is the one that moved");
}

/// The counts and the lists are one answer, not two.
///
/// **The phone read `inbox_count` off the library for a year and got null every
/// time**, so its fourth destination never became the library and **You** said
/// *nothing yet* while five things sat unread. The screenshot that caught it is
/// the reason this test exists: nothing failed, and the app was simply wrong.
#[test]
fn the_counts_and_the_lists_are_the_same_answer() {
    let mut session = Session::new();
    for n in 0..3 {
        let op = brain_wire::capture_saved_op(
            &format!("op-{n}"),
            AT + f64::from(n),
            &format!("cap-{n}"),
            &format!("https://example.test/{n}"),
            "Something saved",
            "article",
            &format!("hash-{n}"),
            600,
            None,
        )
        .expect("a capture op");
        record(&mut session, &op);
    }
    record(
        &mut session,
        &serde_json::json!({
            "id": "op-t", "at": (AT as i64) + 10,
            "kind": {"op": "capture_triaged", "capture": "cap-1", "state": "later"}
        })
        .to_string(),
    );

    let library = json(&brain_wire::library(&session).expect("a library"));
    for (list, count) in
        [("inbox", "inbox_count"), ("later", "later_count"), ("archived", "archived_count")]
    {
        assert_eq!(
            library[count].as_u64().unwrap_or_else(|| panic!("{count} is a number")),
            library[list].as_array().expect(list).len() as u64,
            "{count} has to be {list}'s length"
        );
    }

    // And the same number the agenda carries, because the standing row that
    // says *5 saved, unread* and the destination the tap lands on read it from
    // two different calls.
    let today = json(&brain_wire::today(&session, AT + DAY).expect("an agenda"));
    assert_eq!(today["inbox_count"], library["inbox_count"]);
}

#[test]
fn an_empty_library_is_three_empty_lists_not_an_error() {
    let library = json(&brain_wire::library(&Session::new()).expect("a library"));

    for state in ["inbox", "later", "archived"] {
        assert!(library[state].as_array().expect(state).is_empty());
        assert_eq!(library[format!("{state}_count")], 0);
    }
}

// ---- the ladder ----

#[test]
fn the_ladder_is_the_whole_policy_in_ladder_order() {
    let ladder = json(&brain_wire::ladder(&Session::new(), AT).expect("a ladder"));
    let rungs = ladder.as_array().expect("rungs");

    assert_eq!(rungs.len(), brain_core::projection::LADDER.len());

    let mut previous = 0;
    for rung in rungs {
        let position = rung["position"].as_u64().expect("a position");
        assert!(position >= previous, "out of order at {rung}");
        previous = position;

        assert!(!rung["feature"].as_str().expect("a name").is_empty());
        assert_eq!(rung["met"], false, "an empty log has met nothing");
        assert_eq!(rung["enabled"], false);
    }
}

#[test]
fn every_rung_says_what_would_unlock_it() {
    // The half that makes the screen honest. A locked row with no condition on
    // it is a product saying "not yet" and refusing to say when.
    let ladder = json(&brain_wire::ladder(&Session::new(), AT).expect("a ladder"));

    for rung in ladder.as_array().expect("rungs") {
        let needs = rung["needs"].as_str().expect("a trigger name");
        assert_ne!(needs, "", "{rung}");
        assert!(
            needs == "something_cooling" || rung["count"].as_u64().expect("a count") > 0,
            "a counted trigger with no number cannot be phrased: {rung}"
        );
    }
}

#[test]
fn doing_the_thing_marks_the_rung_met() {
    let mut session = taught();
    answer(&mut session, "k-bayes", 3, AT);

    let ladder = json(&brain_wire::ladder(&session, AT).expect("a ladder"));
    let review = ladder
        .as_array()
        .expect("rungs")
        .iter()
        .find(|rung| rung["feature"] == "review_queue")
        .expect("the review queue is on the ladder");

    assert_eq!(review["met"], true, "one card answered: {review}");
    assert_eq!(review["enabled"], false, "met is not the same as switched on");
}

#[test]
fn a_feature_can_be_switched_on_early() {
    // Nothing is held back as a reward. A policy that cannot be overridden by
    // the person it applies to is a gate, not disclosure.
    let mut session = Session::new();
    let op = brain_wire::feature_enabled_op("op-1", AT, "free_recall").expect("an op");
    record(&mut session, &op);

    let ladder = json(&brain_wire::ladder(&session, AT).expect("a ladder"));
    let recall = ladder
        .as_array()
        .expect("rungs")
        .iter()
        .find(|rung| rung["feature"] == "free_recall")
        .expect("free recall is on the ladder");

    assert_eq!(recall["enabled"], true);
    assert_eq!(recall["met"], false, "the condition is still not true, and says so");
}

#[test]
fn a_misspelled_feature_is_refused_rather_than_defaulted() {
    // Silently enabling the wrong feature would be indistinguishable from the
    // reader having asked for it.
    let why = brain_wire::feature_enabled_op("op-1", AT, "freerecall").expect_err("refused");
    assert!(why.contains("freerecall"), "{why}");
}

#[test]
fn every_feature_name_survives_the_round_trip() {
    // `feature_from` is the inverse of `feature_name`, and the two are written
    // out by hand in different places. A feature added to one and not the other
    // would be un-enableable with no error until somebody tapped it.
    let ladder = json(&brain_wire::ladder(&Session::new(), AT).expect("a ladder"));

    for rung in ladder.as_array().expect("rungs") {
        let name = rung["feature"].as_str().expect("a name");
        brain_wire::feature_enabled_op("op-1", AT, name)
            .unwrap_or_else(|why| panic!("{name} is named but cannot be enabled: {why}"));
    }
}

/// The query the extension asks before it writes anything.
///
/// The library has matched on content hash since it was written and **no
/// boundary could reach that**, so the extension carried a comment saying a
/// re-save makes a second capture and there was nothing it could do about it.
/// A capture cannot be taken back out of an append-only log, so the refusal has
/// to happen before the op exists — which means the question has to be askable
/// from a hash alone, with no capture to hang it on.
#[test]
fn what_is_already_saved_is_askable_from_a_hash_alone() {
    let mut session = Session::new();
    record(
        &mut session,
        &brain_wire::capture_saved_op(
            "op-1",
            AT,
            "cap-1",
            "https://a.test/x?utm=news",
            "Ratio shortcuts",
            "article",
            "shared-hash",
            800,
            None,
        )
        .expect("op"),
    );

    let held =
        json(&brain_wire::duplicates_of_hash(&session, "shared-hash").expect("answered"));
    let rows = held.as_array().expect("an array");
    assert_eq!(rows.len(), 1);

    // **The field names, pinned.** The extension reads `id` to name the capture
    // it already holds and `title` to say which one. A rename here is a toast
    // that says "undefined" and a test that never noticed.
    assert_eq!(rows[0]["id"], "cap-1");
    assert_eq!(rows[0]["title"], "Ratio shortcuts");
    assert_eq!(rows[0]["url"], "https://a.test/x?utm=news");

    // And the half that decides whether anything is ever saved again: a hash
    // nobody holds answers nothing.
    let none = json(&brain_wire::duplicates_of_hash(&session, "never-seen").expect("answered"));
    assert!(none.as_array().expect("an array").is_empty());
}

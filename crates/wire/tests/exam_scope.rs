//! Choosing an exam, and the screens it fills.
//!
//! # Why this file exists
//!
//! `ExamChosen` has been in the op schema since the first version. It was
//! written by nothing, read by one ladder counter, and never reached the
//! scope - so `Session::scope` was empty for every real reader and every screen
//! built on it was correct and permanently blank: no roadmap, a census measured
//! against the whole graph, and a Path tab with nothing in it.
//!
//! These tests pin the whole chain, from the op a picker writes to the bands a
//! surface draws, because each link was individually fine and the chain did not
//! exist.

use brain_core::ids::{ConceptId, ExamId};
use brain_core::session::Session;
use brain_core::syllabus::Weight;
use brain_core::time::{Now, Timestamp};
use serde_json::Value;

const AT: f64 = 1_700_000_000_000.0;

fn bundle() -> String {
    std::fs::read_to_string(concat!(
        env!("CARGO_MANIFEST_DIR"),
        "/../../content/gmat-quant.json"
    ))
    .expect("content/gmat-quant.json exists")
}

fn loaded() -> Session {
    let mut session = Session::new();
    brain_wire::load_content(&mut session, &bundle()).expect("the shipped content loads");
    session
}

fn choose(session: &mut Session, exam: &str) {
    let op = brain_wire::exam_chosen_op(&format!("op-{exam}"), AT, exam).expect("an op");
    brain_wire::append(session, &op).expect("it records");
}

fn json(raw: &str) -> Value {
    serde_json::from_str(raw).expect("json")
}

fn now() -> Now {
    Now::at(Timestamp::from_millis(AT as i64))
}

#[test]
fn the_shipped_bundle_carries_a_syllabus_for_every_exam_it_offers() {
    let session = loaded();
    let listed = json(&brain_wire::exams(&session).expect("a list"));
    let offers = listed.as_array().expect("an array");

    assert_eq!(offers.len(), 3, "gmat, gre and cat: {offers:#?}");
    for offer in offers {
        assert!(
            offer["concepts"].as_u64().expect("a count") > 0,
            "an exam with no concepts is an exam nobody can pick: {offer}"
        );
        assert_eq!(offer["chosen"], false, "nothing is chosen before anything is chosen");
        assert_eq!(offer["shares"], 0, "and nothing overlaps with nothing");
    }
}

#[test]
fn every_weighted_concept_is_one_the_graph_actually_has() {
    // The failure this catches: a concept renamed in `concepts` and not in
    // `exams`. The syllabus would still load, the roadmap would rank a concept
    // no edge mentions, and it would sit on Path forever with nothing behind
    // it.
    let session = loaded();
    for exam in session.syllabus().exams() {
        let syllabus = session.syllabus().get(exam).expect("the syllabus just listed");
        for concept in syllabus.concepts() {
            assert!(
                session.graph().contains(concept),
                "{exam:?} weights {concept:?}, which is not in the graph"
            );
        }
    }
}

#[test]
fn choosing_an_exam_fills_the_scope() {
    let mut session = loaded();
    assert!(session.scope().is_empty(), "nothing is in scope before a choice");

    choose(&mut session, "gmat");

    assert_eq!(session.exams().len(), 1);
    assert_eq!(session.scope().len(), 41, "GMAT Focus, which has no geometry");
}

#[test]
fn choosing_an_exam_fills_the_path() {
    // The screen. Three bands over a real syllabus, from one op.
    let mut session = loaded();

    let before = json(&brain_wire::roadmap(&session, AT).expect("a roadmap"));
    assert_eq!(before["total"], 0, "no exam, no plan");

    choose(&mut session, "cat");

    let after = json(&brain_wire::roadmap(&session, AT).expect("a roadmap"));
    assert_eq!(after["total"], 48);
    assert_eq!(after["exams"][0], "cat");

    let counted: usize = ["slipping", "ready", "blocked"]
        .iter()
        .map(|band| after[band].as_array().expect("a band").len())
        .sum();
    assert_eq!(counted, 48, "every step lands in exactly one band");

    // On day one nothing is warm, so nothing is slipping and everything with a
    // prerequisite is blocked. What must not be true is that all of it is
    // blocked: a plan you cannot start is not a plan.
    assert!(
        !after["ready"].as_array().expect("ready").is_empty(),
        "something has to be startable on the first day"
    );
}

#[test]
fn a_step_carries_the_weight_the_content_gave_it() {
    let mut session = loaded();
    choose(&mut session, "gmat");

    let roadmap = json(&brain_wire::roadmap(&session, AT).expect("a roadmap"));
    let steps: Vec<&Value> = ["slipping", "ready", "blocked"]
        .iter()
        .flat_map(|band| roadmap[band].as_array().expect("a band"))
        .collect();

    let integers = steps
        .iter()
        .find(|step| step["concept"] == "quant/arithmetic/integers")
        .expect("integers is on every quant plan");
    assert_eq!(integers["weight"], "core");

    for step in &steps {
        assert!(
            ["rare", "occasional", "common", "core"]
                .contains(&step["weight"].as_str().expect("a word")),
            "unrecognised weight: {step}"
        );
    }
}

#[test]
fn today_says_what_is_being_prepared_for() {
    let mut session = loaded();
    let before = json(&brain_wire::today(&session, AT).expect("today"));
    assert!(
        before["exams"].as_array().expect("exams").is_empty(),
        "an empty sky is how a surface knows to ask the question"
    );

    choose(&mut session, "gre");
    let after = json(&brain_wire::today(&session, AT).expect("today"));
    assert_eq!(after["exams"][0], "gre");
}

#[test]
fn the_census_is_measured_against_the_chosen_exam() {
    // Not against the whole graph. GMAT Focus tests no geometry, and counting
    // eight geometry concepts as untouched syllabus would tell a GMAT reader
    // they are further behind than they are, permanently.
    let mut session = loaded();
    choose(&mut session, "gmat");

    let today = json(&brain_wire::today(&session, AT).expect("today"));
    let total: u64 = today["census"]
        .as_object()
        .expect("a census")
        .values()
        .map(|count| count.as_u64().expect("a count"))
        .sum();

    assert_eq!(total, 41);
}

#[test]
fn a_second_exam_reports_the_head_start_the_first_one_gave() {
    let mut session = loaded();
    choose(&mut session, "cat");

    let listed = json(&brain_wire::exams(&session).expect("a list"));
    let offers = listed.as_array().expect("an array");

    let cat = offers.iter().find(|offer| offer["id"] == "cat").expect("cat");
    assert_eq!(cat["chosen"], true);

    let gre = offers.iter().find(|offer| offer["id"] == "gre").expect("gre");
    assert_eq!(gre["chosen"], false);
    assert_eq!(gre["shares"], 48, "GRE and CAT differ only in data sufficiency: {gre}");

    let gmat = offers.iter().find(|offer| offer["id"] == "gmat").expect("gmat");
    assert_eq!(gmat["shares"], 40, "GMAT, minus its geometry-free difference: {gmat}");
}

#[test]
fn two_exams_merge_into_one_plan() {
    // Not two plans. Somebody sitting CAT and GMAT has one evening.
    let mut session = loaded();
    choose(&mut session, "cat");
    choose(&mut session, "gmat");

    assert_eq!(session.exams().len(), 2);
    assert_eq!(session.scope().len(), 49, "the union, not either one");

    // And where they disagree the heavier opinion wins, because understating a
    // concept is the more damaging error.
    let scope = session.scope();
    let remainders =
        scope.get(&ConceptId::new("quant/arithmetic/remainders")).expect("in scope");
    assert_eq!(*remainders, Weight::Core, "core for CAT, occasional for GMAT");
}

#[test]
fn dropping_an_exam_narrows_the_scope_and_keeps_what_was_learned() {
    let mut session = loaded();
    choose(&mut session, "cat");
    choose(&mut session, "gmat");
    assert_eq!(session.scope().len(), 49);

    let dropped = brain_wire::exam_dropped_op("op-drop", AT + 2.0, "gmat").expect("an op");
    brain_wire::append(&mut session, &dropped).expect("it records");

    assert_eq!(session.exams(), vec![ExamId::new("cat")]);
    assert_eq!(session.scope().len(), 48);
    assert_eq!(session.op_count(), 3, "and all three ops are still in the log");
}

#[test]
fn dropping_something_never_chosen_changes_nothing() {
    let mut session = loaded();
    choose(&mut session, "cat");

    let dropped = brain_wire::exam_dropped_op("op-drop", AT + 1.0, "gre").expect("an op");
    brain_wire::append(&mut session, &dropped).expect("it records");

    assert_eq!(session.exams().len(), 1);
    assert_eq!(session.scope().len(), 48);
}

#[test]
fn an_exam_op_without_an_exam_is_refused() {
    let why = brain_wire::exam_chosen_op("op-1", AT, "").expect_err("refused");
    assert!(why.contains("id"), "{why}");
}

#[test]
fn a_bundle_with_a_misspelled_weight_says_which_one() {
    let mut session = Session::new();
    let why = brain_wire::load_content(
        &mut session,
        r#"{"format":1,"concepts":[{"id":"c"}],
            "exams":[{"id":"gmat","concepts":[{"concept":"c","weight":"critical"}]}]}"#,
    )
    .expect_err("refused");

    assert!(why.contains("critical"), "{why}");
    assert!(why.contains("core"), "and says what was expected: {why}");
}

#[test]
fn a_bundle_with_no_exams_still_loads() {
    // Every bundle published before this block existed. A reader on one has no
    // exam to pick, which is exactly where they already were.
    let mut session = Session::new();
    let summary =
        brain_wire::load_content(&mut session, r#"{"format":1,"concepts":[{"id":"c"}]}"#)
            .expect("it loads");

    assert!(summary.contains("\"exams\":0"), "{summary}");
    assert!(session.scope().is_empty());
    assert_eq!(brain_wire::exams(&session).expect("a list"), "[]");
}

#[test]
fn the_plan_a_reader_is_given_survives_a_reload_of_the_content() {
    // A syllabus update must not disturb what somebody chose. The choice is an
    // op; the syllabus is not - ADR-0021.
    let mut session = loaded();
    choose(&mut session, "gmat");
    let before = session.scope().len();

    brain_wire::load_content(&mut session, &bundle()).expect("the same content again");

    assert_eq!(session.exams().len(), 1);
    assert_eq!(session.scope().len(), before);
    assert!(!session.roadmap(now()).is_empty());
}

#[test]
fn a_reader_following_frontend_is_asked_frontend_and_nothing_from_gmat() {
    // Reproduced from the phone on 26 Sep 2026 (ADR-0093). Every phone carries
    // the GMAT bundle as its seed; a Frontend reader also has the roadmaps
    // bundle. The intake ranked both decks together, and `quant/...` sorts
    // ahead of `tech/...`, so the first ten questions were GMAT arithmetic.
    let mut session = loaded();
    let roadmaps = std::fs::read_to_string(concat!(
        env!("CARGO_MANIFEST_DIR"),
        "/../../content/roadmaps.json"
    ))
    .expect("content/roadmaps.json exists");
    brain_wire::load_content(&mut session, &roadmaps).expect("the roadmaps bundle loads");
    choose(&mut session, "frontend");

    let scope = session.scope();
    let queue = json(&brain_wire::due_cards(&session, AT).expect("a queue"));
    let asked = queue.as_array().expect("an array");
    assert!(!asked.is_empty(), "frontend ships cards, so something is asked");
    for card in asked {
        let concept = ConceptId::new(card["concept"].as_str().expect("a concept"));
        assert!(scope.contains_key(&concept), "{concept:?} is not on the Frontend path");
    }
}

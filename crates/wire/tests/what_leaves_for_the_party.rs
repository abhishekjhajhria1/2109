//! What a guardian actually receives (ADR-0077).
//!
//! `projection::party` proves who may look and at what grain. `core::shared`
//! proves the payload is built right. This file asserts the thing neither of
//! those can: **what the serialised bytes do and do not contain**, on the way
//! out of the device.
//!
//! Almost every check here is an absence, and that is the design rather than a
//! shortage of ideas. A number that crept into this payload would not fail a
//! screen, would not fail the core's tests, and would turn a picture somebody
//! agreed to share into a score somebody can be behind on.

use brain_core::session::Session;
use serde_json::Value;

/// Three concepts in a chain, with titles and explanations the payload must
/// never carry.
const CONTENT: &str = r#"{
  "format": 1,
  "about": "A chain of three.",
  "concepts": [
    {"id": "prob/conditional", "title": "Conditional probability", "aliases": [],
     "explanation": "The chance of one thing, given that another has happened."},
    {"id": "prob/bayes", "title": "Bayes' theorem", "aliases": ["bayes"],
     "explanation": "Turns the chance of the evidence into the chance of the cause."},
    {"id": "prob/priors", "title": "Prior odds", "aliases": [],
     "explanation": "What you believed before the evidence arrived."}
  ],
  "edges": [
    {"from": "prob/conditional", "to": "prob/bayes", "kind": "requires"},
    {"from": "prob/bayes", "to": "prob/priors", "kind": "requires"}
  ],
  "cards": [],
  "exams": []
}"#;

const NOW: f64 = 1_700_000_000_000.0;

fn json(text: &str) -> Value {
    serde_json::from_str(text).expect("valid JSON")
}

/// A reader who has met two of the three, saved a page, and told the app who
/// they are — none of which may travel.
fn reader() -> Session {
    let mut session = Session::new();
    brain_wire::load_content(&mut session, CONTENT).expect("the fixture loads");

    let saved = brain_wire::capture_saved_op(
        "op-save",
        1_000.0,
        "cap-1",
        "https://example.test/a-very-private-url",
        "Something the reader was reading",
        "article",
        "hash-1",
        400,
        None,
    )
    .expect("a capture builds");
    brain_wire::append(&mut session, &saved).expect("it records");

    for (n, concept) in ["prob/conditional", "prob/bayes"].iter().enumerate() {
        let touched =
            brain_wire::concept_read_op(&format!("op-touch-{n}"), 2_000.0 + n as f64, concept)
                .expect("a touch builds");
        brain_wire::append(&mut session, &touched).expect("it records");
    }

    let pinned =
        brain_wire::partner_pinned_op("op-pin", 3_000.0, "u_guardian", "Mum").expect("pins");
    brain_wire::append(&mut session, &pinned).expect("it records");

    session
}

fn allowing(grain: &str) -> Session {
    let mut session = reader();
    let allowed =
        brain_wire::sharing_allowed_op("op-share", 4_000.0, grain).expect("a grain builds");
    brain_wire::append(&mut session, &allowed).expect("it records");
    session
}

#[test]
fn a_reader_who_never_said_yes_sends_the_json_literal_null() {
    let out = brain_wire::shared(&reader(), NOW).expect("answers");
    assert_eq!(out.trim(), "null", "the safe state needs no op to establish it");
}

#[test]
fn a_grant_taken_back_stops_the_payload_at_the_core() {
    let mut session = allowing("warmth");
    let withdrawn =
        brain_wire::sharing_allowed_op("op-stop", 5_000.0, "nothing").expect("builds");
    brain_wire::append(&mut session, &withdrawn).expect("it records");

    assert_eq!(
        brain_wire::shared(&session, NOW).expect("answers").trim(),
        "null",
        "withdrawing has to actually withdraw, with no cache anywhere to clear"
    );
}

#[test]
fn nothing_measurable_about_a_person_leaves_with_their_shape() {
    // The whole anti-comparison rule, asserted against the bytes rather than
    // against the struct — because the struct is not what travels.
    let out = brain_wire::shared(&allowing("warmth"), NOW).expect("answers");

    for forbidden in [
        "count", "total", "of 3", "percent", "recall", "streak", "rank", "score", "days",
        "minutes", "since", "at_ms", "when", "date",
    ] {
        assert!(
            !out.contains(forbidden),
            "`{forbidden}` has no business in what a person sees about another person: {out}"
        );
    }
}

#[test]
fn no_captured_content_and_no_identity_travel_with_it() {
    let out = brain_wire::shared(&allowing("warmth"), NOW).expect("answers");

    for forbidden in [
        // What they were reading.
        "a-very-private-url",
        "Something the reader was reading",
        "cap-1",
        // Who is watching, and what they are called.
        "u_guardian",
        "Mum",
        // The syllabus's own words, which the receiver already holds.
        "Bayes' theorem",
        "Turns the chance",
    ] {
        assert!(!out.contains(forbidden), "`{forbidden}` must not leave the device: {out}");
    }
}

#[test]
fn a_shape_has_no_temperature_field_at_all() {
    // Not present-and-null. **Absent.** A field that exists in the bytes is a
    // field somebody will eventually fill in.
    let out = brain_wire::shared(&allowing("shape"), NOW).expect("answers");
    let parsed = json(&out);

    assert_eq!(parsed["grain"], "shape");
    let concepts = parsed["concepts"].as_array().expect("an array");
    assert_eq!(concepts.len(), 2, "two met, one never touched");
    for one in concepts {
        assert!(
            one.get("state").is_none(),
            "a shape that quietly carried warmth looks exactly like a shape: {one}"
        );
    }
    assert!(!out.contains("state"), "and the word is nowhere in the bytes: {out}");
}

#[test]
fn warmth_carries_the_word_the_map_draws_and_never_the_number_under_it() {
    let out = brain_wire::shared(&allowing("warmth"), NOW).expect("answers");
    let parsed = json(&out);

    assert_eq!(parsed["grain"], "warmth");
    for one in parsed["concepts"].as_array().expect("an array") {
        let state = one["state"].as_str().expect("warmth carries a state");
        assert!(
            ["unlit", "seen", "encoded", "mastered", "cooling"].contains(&state),
            "one of the five words the map draws, never a figure: {state}"
        );
    }
}

#[test]
fn an_edge_into_a_concept_they_have_never_met_does_not_travel() {
    let out = brain_wire::shared(&allowing("shape"), NOW).expect("answers");
    let parsed = json(&out);

    // `prob/priors` was never touched, so the edge into it says nothing.
    assert!(!out.contains("prob/priors"), "one step from the dark is still the dark: {out}");

    let edges = parsed["edges"].as_array().expect("an array");
    assert_eq!(edges.len(), 1, "the one edge with both ends met");
    assert_eq!(edges[0][0], "prob/conditional");
    assert_eq!(edges[0][1], "prob/bayes");
}

#[test]
fn the_kind_of_an_edge_is_the_syllabus_s_business() {
    // The receiver has the same syllabus and can look it up. Sending it would
    // be a second copy of a fact that is already on both sides.
    let out = brain_wire::shared(&allowing("shape"), NOW).expect("answers");
    assert!(!out.contains("requires"), "no edge kind travels: {out}");
}

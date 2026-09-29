//! A concept's page, as the phone and the browser ask for it (ADR-0097): what
//! it is, a daily-life example, one line to remember it by, its diagram laid
//! out, and questions to try right there - and a bundle whose diagram cannot
//! be drawn refused whole, naming the concept, before any reader meets it.

use brain_core::session::Session;
use serde_json::Value;

const NOW: f64 = 1_790_380_800_000.0;

fn bundle(diagram: &str, hook: &str) -> String {
    format!(
        r#"{{
  "format": 1,
  "concepts": [
    {{"id": "upsc/polity/parliament", "title": "Parliament", "aliases": [],
      "explanation": "The law-making body."}},
    {{"id": "upsc/polity/bill-to-act", "title": "How a bill becomes an Act", "aliases": ["legislative procedure"],
      "explanation": "A bill is a proposed law. It becomes an Act after both houses pass it and the President assents.",
      "example": "Like a group plan that needs two friends to agree and then the host to say yes before it happens.",
      "hook": {hook},
      "diagram": {diagram}}}
  ],
  "edges": [{{"from": "upsc/polity/parliament", "kind": "requires", "to": "upsc/polity/bill-to-act"}}],
  "cards": [
    {{"id": "t-1", "concept": "upsc/polity/bill-to-act", "prompt": "Who gives the final assent?", "answer": "The President."}},
    {{"id": "t-2", "concept": "upsc/polity/bill-to-act", "prompt": "How many houses must pass an ordinary bill?", "answer": "Both."}}
  ],
  "exams": []
}}"#
    )
}

const FLOW: &str = r#"{"kind": "flow", "caption": "From bill to Act",
  "nodes": [{"id": "intro", "label": "Introduced"}, {"id": "lok", "label": "Passed by Lok Sabha"},
            {"id": "rajya", "label": "Passed by Rajya Sabha"}, {"id": "assent", "label": "President's assent"}],
  "edges": [{"from": "intro", "to": "lok"}, {"from": "lok", "to": "rajya"},
            {"from": "rajya", "to": "assent", "label": "both houses"}]}"#;

fn page(session: &Session, id: &str) -> Value {
    serde_json::from_str(&brain_wire::concept(session, id, NOW).expect("a page")).expect("json")
}

#[test]
fn the_page_carries_the_example_the_hook_the_diagram_and_questions_to_try() {
    let mut session = Session::new();
    brain_wire::load_content(
        &mut session,
        &bundle(FLOW, r#""Two houses, then one signature.""#),
    )
    .expect("loads");
    let page = page(&session, "upsc/polity/bill-to-act");
    assert!(page["example"].as_str().expect("an example").starts_with("Like a group plan"));
    assert_eq!(page["hook"], "Two houses, then one signature.");

    let diagram = &page["diagram"];
    assert_eq!(diagram["kind"], "flow");
    assert_eq!(diagram["caption"], "From bill to Act");
    assert_eq!(diagram["layers"], 4);
    let y: Vec<f64> = diagram["nodes"]
        .as_array()
        .expect("boxes")
        .iter()
        .map(|n| n["y"].as_f64().expect("y"))
        .collect();
    assert!(y.windows(2).all(|w| w[0] < w[1]), "laid top to bottom by the core: {y:?}");
    assert_eq!(diagram["edges"][2]["label"], "both houses");

    let questions = page["questions"].as_array().expect("questions");
    assert_eq!(questions.len(), 2);
    assert_eq!(questions[0]["prompt"], "Who gives the final assent?");
    assert_eq!(questions[0]["mine"], false);
}

#[test]
fn a_concept_with_none_of_it_says_null_rather_than_an_empty_page() {
    let mut session = Session::new();
    brain_wire::load_content(
        &mut session,
        &bundle(FLOW, r#""Two houses, then one signature.""#),
    )
    .expect("loads");
    let page = page(&session, "upsc/polity/parliament");
    assert!(page["example"].is_null());
    assert!(page["hook"].is_null());
    assert!(page["diagram"].is_null());
    assert_eq!(page["questions"].as_array().map(Vec::len), Some(0));
}

#[test]
fn the_readers_own_question_comes_first() {
    let mut session = Session::new();
    brain_wire::load_content(
        &mut session,
        &bundle(FLOW, r#""Two houses, then one signature.""#),
    )
    .expect("loads");
    let op = brain_wire::card_created_op(
        "op-mine",
        NOW,
        "mine-1",
        "upsc/polity/bill-to-act",
        "What does a money bill skip?",
        "The Rajya Sabha's veto.",
    )
    .expect("an op");
    brain_wire::append(&mut session, &op).expect("records");
    let questions = page(&session, "upsc/polity/bill-to-act")["questions"].clone();
    assert_eq!(questions[0]["mine"], true);
    assert_eq!(questions[0]["prompt"], "What does a money bill skip?");
    assert_eq!(questions.as_array().map(Vec::len), Some(3));
}

#[test]
fn a_diagram_that_cannot_be_drawn_is_refused_and_names_the_concept() {
    let looped = r#"{"kind": "flow",
      "nodes": [{"id": "a", "label": "A"}, {"id": "b", "label": "B"}],
      "edges": [{"from": "a", "to": "b"}, {"from": "b", "to": "a"}]}"#;
    let error = brain_wire::load_content(&mut Session::new(), &bundle(looped, r#""x""#))
        .expect_err("a loop in a flow is refused");
    assert!(error.contains("upsc/polity/bill-to-act") && error.contains("loops"), "{error}");

    let odd = r#"{"kind": "venn", "nodes": []}"#;
    let error = brain_wire::load_content(&mut Session::new(), &bundle(odd, r#""x""#))
        .expect_err("an unknown kind is refused");
    assert!(error.contains("venn"), "{error}");
}

#[test]
fn a_blank_hook_is_refused_like_a_blank_explanation() {
    let error = brain_wire::load_content(&mut Session::new(), &bundle(FLOW, r#""   ""#))
        .expect_err("blank");
    assert!(error.contains("hook") && error.contains("blank"), "{error}");
}

//! The Atlas's search, across the wire (ADR-0140): a reader types half a
//! word of a topic and the core answers which concepts, best first, each
//! with its temperature - so no surface keeps a second index of names.

use brain_core::session::Session;
use serde_json::Value;

const NOW: f64 = 1_792_384_200_000.0;

fn loaded() -> Session {
    let bundle = std::fs::read_to_string(concat!(
        env!("CARGO_MANIFEST_DIR"),
        "/../../content/gmat-quant.json"
    ))
    .expect("content/gmat-quant.json exists");
    let mut session = Session::new();
    brain_wire::load_content(&mut session, &bundle).expect("the shipped content loads");
    session
}

fn find(session: &Session, query: &str) -> Vec<Value> {
    let raw = brain_wire::find_concepts(session, NOW, query, 0).expect("answered");
    serde_json::from_str::<Vec<Value>>(&raw).expect("json")
}

#[test]
fn half_a_word_finds_the_shipped_topic_and_says_how_it_is_held() {
    let session = loaded();
    let found = find(&session, "rati");
    assert!(!found.is_empty(), "the GMAT bundle names ratios");
    let first = &found[0];
    assert!(
        first["title"].as_str().expect("title").to_lowercase().contains("ratio"),
        "{first}"
    );
    assert_eq!(first["state"], "unlit", "nothing reviewed yet");
    assert!(found.len() <= 10, "ten at most by default");
}

#[test]
fn nothing_typed_finds_nothing() {
    let session = loaded();
    assert!(find(&session, "").is_empty());
    assert!(find(&session, "  !! ").is_empty());
}

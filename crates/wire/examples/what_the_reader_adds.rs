//! Prints the boundary's answers for what a reader adds, verbatim (ADR-0090).
//!
//! A topic of their own with a card on it, a saved page filed against the
//! syllabus, and a note that names a concept - then every new answer a screen
//! draws from. Paste what this prints into `app/test/yours_test.dart`, for the
//! reason `a_note.rs` gives: the bug these fixtures catch is the surface and
//! the core disagreeing about a field name, which looks like an empty screen.
//!
//! ```text
//! cargo run -p brain-wire --example what_the_reader_adds
//! ```

use brain_core::session::Session;

const AT: f64 = 1_757_000_000_000.0;

const CONTENT: &str = r#"{
  "format": 1,
  "about": "Two concepts, one resting on the other.",
  "concepts": [
    {"id": "prob/conditional", "title": "Conditional probability", "aliases": [],
     "explanation": "The chance of one thing, given that another has happened."},
    {"id": "prob/bayes", "title": "Bayes' theorem", "aliases": ["bayes"],
     "explanation": "Turns the chance of the evidence given a cause into the chance of the cause given the evidence."}
  ],
  "edges": [{"from": "prob/conditional", "to": "prob/bayes", "kind": "requires"}],
  "cards": [],
  "exams": []
}"#;

fn record(session: &mut Session, op_json: &str) {
    brain_wire::append(session, op_json).expect("the op records");
}

fn record_all(session: &mut Session, ops_json: &str) {
    for op in serde_json::from_str::<Vec<serde_json::Value>>(ops_json).expect("array") {
        record(session, &op.to_string());
    }
}

fn main() {
    let mut session = Session::new();
    brain_wire::load_content(&mut session, CONTENT).expect("loads");

    let own = "yours/topics/three-set-venn-k1";
    record(
        &mut session,
        &brain_wire::sources::concept_declared_op("op-d", AT, own, "Three-set Venn")
            .expect("op"),
    );
    record(
        &mut session,
        &brain_wire::card_created_op(
            "op-c",
            AT,
            "mine-1",
            own,
            "Where do all three circles overlap?",
            "The triple intersection.",
        )
        .expect("op"),
    );

    record(
        &mut session,
        &brain_wire::capture_saved_op(
            "op-s",
            AT,
            "cap-1",
            "https://betterexplained.com/articles/bayes",
            "An intuitive guide to Bayes",
            "article",
            "h1",
            1_800,
            None,
        )
        .expect("op"),
    );
    let filed = brain_wire::sources::capture_touched_ops(
        &session,
        "op-f",
        AT,
        "cap-1",
        "An intuitive guide to Bayes. Conditional probability first.",
    )
    .expect("ops");
    record_all(&mut session, &filed);

    record(&mut session, &brain_wire::note_created_op("op-n", AT, "note-1").expect("op"));
    let fresh: Vec<String> = (0..8).map(|n| format!("b-{n}")).collect();
    let saved = brain_wire::note_save_ops(
        &session,
        "save",
        AT,
        "note-1",
        "Bayes flips a likelihood. Three-set Venn next.",
        &fresh,
    )
    .expect("ops");
    record_all(&mut session, &saved);

    println!("-- brain_sources_of prob/bayes");
    println!("{}", brain_wire::sources::sources_of(&session, "prob/bayes").expect("answers"));
    println!("-- brain_source_counts");
    println!("{}", brain_wire::sources::source_counts(&session).expect("answers"));
    println!("-- brain_yours");
    println!("{}", brain_wire::sources::yours(&session, AT).expect("answers"));
    println!("-- brain_concepts_in_note note-1");
    println!("{}", brain_wire::sources::concepts_in_note(&session, "note-1").expect("answers"));
    println!("-- brain_ai_drafts");
    let reply = serde_json::json!({
        "content": [{ "type": "text", "text": "[{\"prompt\":\"Why does Bayes need a prior?\",\"answer\":\"The evidence alone says how likely it is under each cause.\"}]" }],
        "usage": { "input_tokens": 120, "output_tokens": 40 }
    });
    println!(
        "{}",
        brain_wire::ai::drafts(&session, "prob/bayes", "anthropic", 200, &reply.to_string())
            .expect("answers")
    );
}

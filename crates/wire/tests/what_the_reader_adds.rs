//! What a reader adds, end to end across the wire (ADR-0090).
//!
//! A concept of their own, a card they wrote about it, cards their own AI
//! drafted from a note, and a saved page filed against the syllabus - each one
//! going in through the same builders a surface calls, and each one coming back
//! out of the queries a screen draws from. The failure these guard against is
//! the one that shipped before them: every piece built and tested, and a card a
//! reader wrote never once asked.

use brain_core::op::PendingOp;
use brain_core::session::Session;
use serde_json::Value;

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

const CLAUDE: &str = r#"{"dialect":"anthropic","base_url":"https://api.anthropic.com","model":"claude-haiku-4-5-20251001"}"#;

fn loaded() -> Session {
    let mut session = Session::new();
    brain_wire::load_content(&mut session, CONTENT).expect("the fixture loads");
    session
}

fn json(text: &str) -> Value {
    serde_json::from_str(text).expect("valid JSON")
}

fn record(session: &mut Session, op: &str) {
    let pending: PendingOp = serde_json::from_str(op).expect("an op");
    session.record(pending).expect("records");
}

fn record_all(session: &mut Session, ops: &str) {
    for op in json(ops).as_array().expect("an array") {
        record(session, &op.to_string());
    }
}

fn write_note(session: &mut Session, note: &str, text: &str) {
    record(
        session,
        &format!(
            r#"{{"id":"make-{note}","at":1,"kind":{{"op":"note_created","note":"{note}"}}}}"#
        ),
    );
    let fresh: Vec<String> = (0..8).map(|n| format!("{note}-b{n}")).collect();
    let ops =
        brain_wire::note_save_ops(session, &format!("save-{note}"), 2.0, note, text, &fresh)
            .expect("saves");
    record_all(session, &ops);
}

/// What Anthropic would send back, carrying `text`.
fn anthropic_reply(text: &str) -> String {
    serde_json::json!({
        "content": [{ "type": "text", "text": text }],
        "usage": { "input_tokens": 120, "output_tokens": 80 }
    })
    .to_string()
}

#[test]
fn a_topic_of_your_own_holds_a_card_and_the_card_is_asked() {
    let mut session = loaded();
    record(
        &mut session,
        &brain_wire::sources::concept_declared_op(
            "d",
            10.0,
            "yours/topics/venn-k1",
            "Three-set Venn",
        )
        .expect("declares"),
    );
    record(
        &mut session,
        &brain_wire::card_created_op(
            "c",
            10.0,
            "mine-10-a",
            "yours/topics/venn-k1",
            "Where do all three circles overlap?",
            "In the region counted by the triple intersection.",
        )
        .expect("a card"),
    );

    let due = json(&brain_wire::due_cards(&session, 20.0).expect("due"));
    let first = &due.as_array().expect("an array")[0];
    assert_eq!(first["card"], "mine-10-a", "{due}");
    assert_eq!(first["prompt"], "Where do all three circles overlap?");

    let titles = json(&brain_wire::titles(&session).expect("titles"));
    assert_eq!(titles["yours/topics/venn-k1"], "Three-set Venn");

    let yours = json(&brain_wire::sources::yours(&session, 20.0).expect("yours"));
    assert_eq!(yours[0]["title"], "Three-set Venn");
    assert_eq!(yours[0]["cards"], 1);

    // Answering it goes through the same call every review makes, and the card
    // the reader wrote is not written a second time.
    let answered =
        json(&brain_wire::review_ops(&session, "r", 30.0, "mine-10-a", 3, 4_000).expect("ops"));
    assert_eq!(answered.as_array().map(Vec::len), Some(1), "only the review: {answered}");
}

#[test]
fn a_card_made_from_a_note_says_which_note_even_after_the_line_is_rewritten() {
    // ADR-0117 §6: Review says *From your note Ratios* and opens it.
    let mut session = loaded();
    write_note(&mut session, "n-1", "Bayes turns it round.\n\nPriors matter.");
    record(
        &mut session,
        &brain_wire::note_titled_op("t", 3.0, "n-1", "Bayes, plainly").expect("titles"),
    );
    let card = brain_wire::card_from_note_op(
        &session,
        "c",
        10.0,
        "mine-10-n",
        "prob/bayes",
        "n-1",
        "What does Bayes turn round?",
        "The chance of the evidence given the cause.",
    )
    .expect("a card");
    record(&mut session, &card);
    record(
        &mut session,
        &brain_wire::card_created_op("k", 10.0, "mine-10-k", "prob/bayes", "Plain?", "Yes.")
            .expect("a card"),
    );

    let from = |session: &Session, card: &str| -> Value {
        let due = json(&brain_wire::due_cards(session, 20.0).expect("due"));
        due.as_array()
            .expect("an array")
            .iter()
            .find(|row| row["card"] == card)
            .map(|row| row["from_note"].clone())
            .unwrap_or_else(|| panic!("{card} is not due: {due}"))
    };
    assert_eq!(from(&session, "mine-10-n")["note"], "n-1");
    assert_eq!(from(&session, "mine-10-n")["title"], "Bayes, plainly");
    // **Null, not absent and not a guess**: a card typed with no note behind it.
    assert_eq!(from(&session, "mine-10-k"), Value::Null);

    // The first line goes; the card still knows its note.
    let fresh: Vec<String> = (0..4).map(|n| format!("n-1-c{n}")).collect();
    let ops = brain_wire::note_save_ops(
        &session,
        "save-again",
        30.0,
        "n-1",
        "Priors matter.",
        &fresh,
    )
    .expect("saves");
    assert!(ops.contains("block_removed"), "the first line was not removed: {ops}");
    record_all(&mut session, &ops);
    assert_eq!(from(&session, "mine-10-n")["note"], "n-1");
}

#[test]
fn a_card_from_a_note_with_no_words_is_made_with_no_source() {
    let mut session = loaded();
    record(
        &mut session,
        r#"{"id":"make","at":1,"kind":{"op":"note_created","note":"n-empty"}}"#,
    );
    let op = brain_wire::card_from_note_op(
        &session,
        "c",
        10.0,
        "mine-1",
        "prob/bayes",
        "n-empty",
        "Q?",
        "A.",
    )
    .expect("made, not refused");
    assert!(op.contains("\"source\":null"), "{op}");
}

#[test]
fn drafting_from_a_note_sends_the_note_fenced_and_never_the_key() {
    let mut session = loaded();
    write_note(&mut session, "note-1", "Bayes flips a likelihood into a posterior.");

    let call = json(
        &brain_wire::ai::draft_cards(&session, "prob/bayes", Some("note-1"), CLAUDE, 50.0)
            .expect("builds"),
    );
    assert_eq!(call["purpose"], "generate_cards");
    let body = json(call["request"]["body"].as_str().expect("a body"));
    let said = body["messages"][0]["content"].as_str().expect("one user turn");
    assert!(said.contains("<reader_note"), "the note is fenced as material: {said}");
    assert!(said.contains("flips a likelihood"), "{said}");
    assert!(!call.to_string().contains("sk-"), "no key anywhere in what the core built");
}

#[test]
fn drafting_with_nothing_to_draw_on_is_refused_before_a_request_exists() {
    let mut session = loaded();
    record(
        &mut session,
        &brain_wire::sources::concept_declared_op(
            "d",
            10.0,
            "yours/topics/x-k1",
            "Something new",
        )
        .expect("declares"),
    );
    let refused =
        brain_wire::ai::draft_cards(&session, "yours/topics/x-k1", None, CLAUDE, 50.0);
    assert!(refused.is_err(), "a model asked to invent a syllabus: {refused:?}");
}

#[test]
fn drafts_come_back_checked_and_at_most_four() {
    let session = loaded();
    let text = r#"Here are your cards:
```json
[
 {"prompt": "Why does Bayes need a prior?", "answer": "Because the evidence alone says how likely it is under each cause, not how likely each cause was."},
 {"question": "What does the posterior combine?", "answer": "The prior and the likelihood."},
 {"prompt": "", "answer": "An empty side is dropped."},
 {"prompt": "Three", "answer": "a"},
 {"prompt": "Four", "answer": "b"},
 {"prompt": "Five", "answer": "c"}
]
```"#;
    let drafts = json(
        &brain_wire::ai::drafts(
            &session,
            "prob/bayes",
            "anthropic",
            200,
            &anthropic_reply(text),
        )
        .expect("reads"),
    );
    let cards = drafts["cards"].as_array().expect("cards");
    assert_eq!(cards.len(), 4, "{drafts}");
    assert_eq!(cards[1]["prompt"], "What does the posterior combine?", "question is a prompt");
    assert!(cards.iter().all(|c| !c["prompt"].as_str().unwrap_or_default().is_empty()));
    assert_eq!(drafts["tokens_out"], 80);
}

#[test]
fn a_reply_with_no_usable_pair_is_a_sentence_not_an_empty_list() {
    let session = loaded();
    let refused = brain_wire::ai::drafts(
        &session,
        "prob/bayes",
        "anthropic",
        200,
        &anthropic_reply("I'd be happy to help you study Bayes!"),
    );
    assert!(refused.is_err());
}

#[test]
fn a_saved_page_is_filed_against_the_syllabus_and_found_from_it() {
    let mut session = loaded();
    record(
        &mut session,
        &brain_wire::capture_saved_op(
            "s",
            5.0,
            "cap-1",
            "https://example.com/bayes",
            "Bayes, visually",
            "article",
            "h1",
            800,
            None,
        )
        .expect("a capture"),
    );
    let filed = brain_wire::sources::capture_touched_ops(
        &session,
        "s",
        5.0,
        "cap-1",
        "Bayes, visually. Conditional probability first, then Bayes.",
    )
    .expect("filed");
    record_all(&mut session, &filed);

    let bayes =
        json(&brain_wire::sources::sources_of(&session, "prob/bayes").expect("sources"));
    assert_eq!(bayes["saved"][0]["title"], "Bayes, visually");
    let counts = json(&brain_wire::sources::source_counts(&session).expect("counts"));
    assert_eq!(counts["prob/conditional"]["saved"], 1);

    // Seen, not more: saving a page about something is exposure, and the map
    // may say so, but nothing about having kept it says it can be recalled.
    let nodes = json(&brain_wire::map_nodes(&session, 6.0).expect("nodes"));
    let bayes_node = nodes
        .as_array()
        .and_then(|n| n.iter().find(|node| node["id"] == "prob/bayes"))
        .expect("on the map");
    assert_eq!(bayes_node["state"], "seen");
}

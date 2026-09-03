//! Speech, photographs and captured pages, arriving at the same door.
//!
//! Three sources of text, one pipeline after the first step. These tests pin
//! the boundary rather than the internals - `brain_core::lexicon`,
//! `::voice` and `::ingest` have their own unit tests - because what a surface
//! actually depends on is the JSON, and because a phone and a browser reading
//! the same sentence must get the same concepts out of it (I-9).
//!
//! The other thing pinned here is ADR-0026: a concept is called one thing, and
//! the core is what says so. Two surfaces used to work it out separately and
//! disagreed about anything the syllabus had not titled.

use brain_core::session::Session;
use serde_json::Value;

fn json(raw: &str) -> Value {
    serde_json::from_str(raw).expect("json")
}

/// A tiny bundle in the real content format, titles and aliases included.
const BUNDLE: &str = r#"{
  "format": 1,
  "concepts": [
    { "id": "quant/probability/bayes", "title": "Bayes' theorem",
      "aliases": ["bayes rule"] },
    { "id": "quant/probability/base-rates", "title": "Base rates" },
    { "id": "quant/arithmetic/gcd-lcm" }
  ],
  "edges": [],
  "cards": [
    { "id": "b1", "concept": "quant/probability/bayes",
      "prompt": "Where do you start?",
      "answer": "Start from base rates before anything else." }
  ],
  "exams": []
}"#;

fn loaded() -> Session {
    let mut session = Session::new();
    brain_wire::load_content(&mut session, BUNDLE).expect("the bundle loads");
    session
}

#[test]
fn loading_reports_how_much_of_the_bundle_had_names() {
    let mut session = Session::new();
    let report = json(&brain_wire::load_content(&mut session, BUNDLE).expect("loads"));

    assert_eq!(report["concepts"], 3);
    assert_eq!(report["named"], 2, "one concept in the bundle has no title");
    assert_eq!(report["ambiguous"], 0, "no phrase names two concepts");
}

#[test]
fn the_core_is_the_one_place_that_says_what_a_concept_is_called() {
    let titles = json(&brain_wire::titles(&loaded()).expect("titles"));

    assert_eq!(titles["quant/probability/bayes"], "Bayes' theorem");
    // Untitled in the bundle, and still never blank: the id, made readable.
    assert_eq!(titles["quant/arithmetic/gcd-lcm"], "Gcd lcm");
}

#[test]
fn a_sentence_names_concepts_and_says_which_are_new() {
    let session = loaded();

    let first = json(
        &brain_wire::heard(&session, "the thing about bayes rule is", &[]).expect("heard"),
    );
    assert_eq!(first["named"][0]["id"], "quant/probability/bayes");
    assert_eq!(first["named"][0]["title"], "Bayes' theorem", "named, not just identified");
    assert_eq!(first["fresh"].as_array().expect("fresh").len(), 1);

    // The same sentence, with the caller saying what it has already lit.
    let again = json(
        &brain_wire::heard(
            &session,
            "the thing about bayes rule is the base rate",
            &["quant/probability/bayes".to_owned()],
        )
        .expect("heard"),
    );
    assert_eq!(again["named"].as_array().expect("named").len(), 2);
    assert_eq!(again["fresh"].as_array().expect("fresh").len(), 1, "only the new one");
    assert_eq!(again["fresh"][0]["id"], "quant/probability/base-rates");
}

#[test]
fn a_transcript_comes_back_readable_without_being_rewritten() {
    let session = loaded();
    let said = "um the base rate is what I keep um forgetting about bayes theorem";

    let polished: String =
        serde_json::from_str(&brain_wire::polish(&session, said).expect("polish"))
            .expect("string");

    assert_eq!(
        polished, "The base rate is what I keep forgetting about Bayes' theorem.",
        "fillers out, apostrophe restored, and `base rate` left as it was said"
    );
}

#[test]
fn a_photograph_of_a_page_reads_in_order_and_lands_in_the_graph() {
    let session = loaded();
    // Two columns. The recogniser reports them interleaved, as they do.
    let scan = r#"[
      { "text": "Bayes' theorem starts", "left": 0,   "top": 0,  "right": 100, "bottom": 8 },
      { "text": "A second column here",  "left": 200, "top": 0,  "right": 300, "bottom": 8 },
      { "text": "from base rates.",      "left": 0,   "top": 10, "right": 100, "bottom": 18 },
      { "text": "about something else.", "left": 200, "top": 10, "right": 300, "bottom": 18 }
    ]"#;

    let page = json(&brain_wire::read_scan(&session, scan).expect("scan reads"));

    assert_eq!(
        page["paragraphs"][0], "Bayes' theorem starts from base rates.",
        "down the left column, not across the gutter"
    );
    assert_eq!(page["paragraphs"][1], "A second column here about something else.");

    let touched = page["touched"].as_array().expect("touched");
    assert_eq!(touched.len(), 2);
    assert_eq!(touched[0]["title"], "Bayes' theorem");
    assert!(page["words"].as_u64().expect("words") > 0, "a capture needs a word count");
}

/// A phone screenshot of a question, as a recogniser reports it: a status bar,
/// the question, and a tab bar along the bottom.
const SHOT: &str = r#"[
  { "text": "9:41",  "left": 0,   "top": 0,   "right": 30,  "bottom": 8 },
  { "text": "5G",    "left": 250, "top": 0,   "right": 275, "bottom": 8 },
  { "text": "87%",   "left": 285, "top": 0,   "right": 320, "bottom": 8 },
  { "text": "Bayes' theorem asks you to start from the",
    "left": 0, "top": 80, "right": 300, "bottom": 88 },
  { "text": "base rates, whatever the test says. Why is",
    "left": 0, "top": 90, "right": 300, "bottom": 98 },
  { "text": "that the right place to begin?",
    "left": 0, "top": 100, "right": 220, "bottom": 108 },
  { "text": "Home",    "left": 0,   "top": 190, "right": 40,  "bottom": 198 },
  { "text": "Search",  "left": 80,  "top": 190, "right": 130, "bottom": 198 },
  { "text": "Library", "left": 170, "top": 190, "right": 220, "bottom": 198 },
  { "text": "You",     "left": 270, "top": 190, "right": 300, "bottom": 198 }
]"#;

#[test]
fn a_screenshot_arrives_as_the_page_without_the_phone_around_it() {
    let session = loaded();
    let read = json(&brain_wire::read_shot(&session, SHOT, 0.0).expect("shot reads"));

    let text = read["text"].as_str().expect("text");
    assert!(text.starts_with("Bayes' theorem asks"), "the clock is not the first line");
    for furniture in ["9:41", "87%", "Home", "Library"] {
        assert!(!text.contains(furniture), "{furniture} is the app, not the page");
    }

    assert_eq!(read["sort"], "question");
    assert_eq!(read["about"]["title"], "Bayes' theorem");
    assert_eq!(
        read["furniture"].as_array().expect("furniture").len(),
        7,
        "three of status bar and four of tab bar, kept so they can be shown"
    );
}

#[test]
fn the_same_screenshot_read_as_a_page_carries_the_app_into_the_note() {
    // Why `read_shot` exists at all, stated as a difference. Read as a page,
    // the tab bar is prose and `Library` is a word in the user's note.
    let session = loaded();
    let page = json(&brain_wire::read_scan(&session, SHOT).expect("scan reads"));

    assert!(page["text"].as_str().expect("text").contains("Library"));
    assert!(!json(&brain_wire::read_shot(&session, SHOT, 0.0).expect("shot"))["text"]
        .as_str()
        .expect("text")
        .contains("Library"));
}

#[test]
fn a_screenshot_is_placed_against_what_the_reader_knows() {
    let session = loaded();
    let read = json(&brain_wire::read_shot(&session, SHOT, 0.0).expect("shot reads"));

    // Never studied: the temperature says so and the recall number is absent
    // rather than zero, because zero would be drawn as forgetting.
    assert_eq!(read["temperature"], "unlit");
    assert!(read["recall"].is_null(), "never met is not the same as forgotten");
    assert_eq!(read["note"], "A question on Bayes' theorem, which you have not started.");
}

#[test]
fn a_screenshot_with_nothing_on_it_is_answered_rather_than_refused() {
    let session = loaded();
    let read = json(&brain_wire::read_shot(&session, "[]", 0.0).expect("empty shot"));

    assert_eq!(read["words"], 0);
    assert_eq!(read["note"], "Nothing readable in that.");
    assert!(read["about"].is_null());
}

#[test]
fn a_malformed_shot_is_refused_the_same_way_a_malformed_scan_is() {
    let session = loaded();
    let error = brain_wire::read_shot(&session, "{\"nope\":true}", 0.0).expect_err("refused");
    assert!(error.contains("scanned lines"), "the message says what was expected: {error}");
}

#[test]
fn a_malformed_scan_is_refused_rather_than_read_as_an_empty_page() {
    let session = loaded();
    let error = brain_wire::read_scan(&session, "{\"nope\":true}").expect_err("refused");
    assert!(error.contains("scanned lines"), "the message says what was expected: {error}");
}

#[test]
fn free_recall_expects_what_the_cards_expect_and_never_the_target() {
    let session = loaded();
    let prompt =
        json(&brain_wire::recall_prompt(&session, "quant/probability/bayes").expect("prompt"));

    assert_eq!(prompt["title"], "Bayes' theorem");
    assert_eq!(prompt["expects"], 1, "the card's answer names base rates and nothing else");
}

#[test]
fn marking_a_spoken_answer_returns_the_miss_list_and_a_grade_to_record() {
    let session = loaded();

    let missed = json(
        &brain_wire::mark_recall(&session, "quant/probability/bayes", "you multiply things")
            .expect("marked"),
    );
    assert_eq!(missed["missed"][0]["title"], "Base rates");
    assert_eq!(missed["grade"], 1, "nothing covered is Again");

    let covered = json(
        &brain_wire::mark_recall(
            &session,
            "quant/probability/bayes",
            "you start from the base rate every time",
        )
        .expect("marked"),
    );
    assert!(covered["missed"].as_array().expect("missed").is_empty());
    assert_eq!(covered["grade"], 4, "all of it is Easy");
    // The number is the one `card_reviewed_op` takes, not a word.
    assert!(covered["grade"].is_number());
}

#[test]
fn none_of_this_writes_an_op() {
    // Matching is a question, not an event. What somebody decided to keep is
    // recorded by an explicit act, separately - rule 4 of AGENTS.md.
    let session = loaded();
    let before = brain_wire::op_count(&session);

    brain_wire::heard(&session, "bayes rule and base rates", &[]).expect("heard");
    brain_wire::polish(&session, "um bayes theorem").expect("polish");
    brain_wire::recall_prompt(&session, "quant/probability/bayes").expect("prompt");
    brain_wire::mark_recall(&session, "quant/probability/bayes", "base rates").expect("marked");
    brain_wire::read_scan(&session, "[]").expect("scan");
    brain_wire::read_shot(&session, "[]", 0.0).expect("shot");

    assert_eq!(brain_wire::op_count(&session), before);
}

#[test]
fn a_session_with_no_content_still_answers_every_one_of_these() {
    // A surface calls these before the bundle has loaded, on first launch and
    // after a reinstall. None of them may fail because the syllabus is absent.
    let session = Session::new();

    assert!(brain_wire::titles(&session).is_ok());
    assert!(brain_wire::heard(&session, "anything at all", &[]).is_ok());
    assert!(brain_wire::polish(&session, "um anything").is_ok());
    assert!(brain_wire::read_scan(&session, "[]").is_ok());
    assert!(brain_wire::read_shot(&session, "[]", 0.0).is_ok());
    assert!(brain_wire::recall_prompt(&session, "nothing/here").is_ok());
    assert!(brain_wire::mark_recall(&session, "nothing/here", "").is_ok());
}

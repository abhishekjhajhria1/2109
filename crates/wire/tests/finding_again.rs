//! Finding things again, over the boundary (ADR-0115).
//!
//! A link shared to the phone keeps its words; the words are searched and give
//! the link a length; and every note and page can say what else is about the
//! same thing, and why.

use brain_core::session::Session;
use serde_json::Value;

const AT: f64 = 1_792_384_200_000.0;

fn json(raw: &str) -> Value {
    serde_json::from_str(raw).expect("json")
}

fn record(session: &mut Session, op_json: &str) {
    brain_wire::append(session, op_json).expect("the op records");
}

/// A link kept as the phone keeps one: a bookmark, no length.
fn bookmark(session: &mut Session, id: &str, title: &str) {
    let op = brain_wire::capture_saved_op(
        &format!("op-{id}"),
        AT,
        id,
        &format!("https://example.test/{id}"),
        title,
        "bookmark",
        &format!("hash-{id}"),
        0,
        None,
    )
    .expect("op");
    record(session, &op);
}

/// Its words, read from its HTML.
fn read_page(session: &mut Session, id: &str, html: &str) -> Value {
    let answer = json(
        &brain_wire::finding::capture_read_op(&format!("op-{id}-read"), AT + 1.0, id, html)
            .expect("a page with words"),
    );
    record(session, &answer["op"].to_string());
    answer
}

fn note(session: &mut Session, id: &str, title: &str, text: &str) {
    record(session, &brain_wire::note_created_op(&format!("op-{id}"), AT, id).expect("op"));
    record(
        session,
        &brain_wire::note_titled_op(&format!("op-{id}-t"), AT, id, title).expect("op"),
    );
    let op = brain_wire::block_upserted_op(
        &format!("op-{id}-b"),
        AT,
        id,
        &format!("{id}-b"),
        None,
        0,
        text,
    )
    .expect("op");
    record(session, &op);
}

fn search(session: &Session, query: &str) -> Value {
    json(
        &brain_wire::finding::search(session, query, false, false, false, 0, AT)
            .expect("search"),
    )
}

const BAYES_PAGE: &str = "<html><head><title>Bayes, plainly</title></head><body>\
    <nav>Home Blog</nav><article><h1>Bayes, plainly</h1>\
    <p>A positive test for a rare disease is usually a false alarm, because the base \
    rate matters more than the accuracy of the test. Posterior odds are prior odds \
    times the likelihood ratio. Medical screening is the classic example: with a \
    prevalence of one in a thousand, even a test that is ninety-nine percent accurate \
    produces far more false positives than true ones.</p></article>\
    <footer>Copyright</footer></body></html>";

#[test]
fn a_kept_page_keeps_its_words_and_is_found_by_them() {
    let mut session = Session::new();
    bookmark(&mut session, "cap-1", "Bayes, plainly");
    let read = read_page(&mut session, "cap-1", BAYES_PAGE);
    assert!(read["words"].as_u64().unwrap() > 50, "{read}");
    assert_eq!(read["title"], "Bayes, plainly");
    let text = read["op"]["kind"]["text"].as_str().unwrap_or_default();
    assert!(!text.contains("Home Blog") && !text.contains("Copyright"), "{text}");

    let found = search(&session, "prevalence");
    let hit = &found["hits"][0];
    assert_eq!(hit["kind"], "capture");
    assert_eq!(hit["capture"], "cap-1");
    assert_eq!(hit["in_page"], true);
    assert_eq!(hit["url"], "https://example.test/cap-1");
    assert!(hit["excerpt"].as_str().unwrap().contains("prevalence"), "{hit}");
}

#[test]
fn a_link_kept_without_a_length_gains_one_when_its_words_are_read() {
    let mut session = Session::new();
    bookmark(&mut session, "cap-1", "Bayes, plainly");
    let before = json(&brain_wire::inbox(&session).expect("inbox"));
    assert!(before[0]["minutes"].is_null(), "a bookmark has no length: {before}");
    read_page(&mut session, "cap-1", BAYES_PAGE);
    let after = json(&brain_wire::inbox(&session).expect("inbox"));
    assert_eq!(after[0]["minutes"], 1, "{after}");
}

#[test]
fn a_title_still_ranks_above_a_word_inside_a_page() {
    let mut session = Session::new();
    bookmark(&mut session, "cap-1", "Bayes, plainly");
    read_page(&mut session, "cap-1", BAYES_PAGE);
    bookmark(&mut session, "cap-2", "Screening, and why it misleads");
    let found = search(&session, "screening");
    assert_eq!(found["hits"][0]["capture"], "cap-2", "{found}");
    assert_eq!(found["hits"][0]["in_page"], false);
    assert_eq!(found["hits"][1]["capture"], "cap-1");
}

#[test]
fn a_page_with_no_words_stays_a_bookmark() {
    let empty = brain_wire::finding::capture_read_op(
        "op",
        AT,
        "cap-1",
        "<html><script>x()</script></html>",
    );
    assert!(empty.is_err());
    assert!(brain_wire::finding::capture_read_op("op", AT, "", "<p>words</p>").is_err());
}

#[test]
fn search_reaches_notes_and_marked_passages_and_is_scoped_by_its_flags() {
    let mut session = Session::new();
    note(&mut session, "n-1", "Base rates", "Ignore the base rate and the test lies to you.");
    bookmark(&mut session, "cap-1", "Bayes, plainly");
    read_page(&mut session, "cap-1", BAYES_PAGE);

    let everywhere = search(&session, "base rate");
    let kinds: Vec<&str> = everywhere["hits"]
        .as_array()
        .unwrap()
        .iter()
        .map(|hit| hit["kind"].as_str().unwrap())
        .collect();
    assert!(kinds.contains(&"note") && kinds.contains(&"capture"), "{everywhere}");

    let notes_only = json(
        &brain_wire::finding::search(&session, "base rate", false, true, false, 0, AT)
            .expect("search"),
    );
    assert!(notes_only["hits"].as_array().unwrap().iter().all(|hit| hit["kind"] == "note"));
}

#[test]
fn a_note_knows_the_page_about_the_same_thing_and_says_why() {
    let mut session = Session::new();
    note(
        &mut session,
        "n-1",
        "Screening",
        "A rare disease, a positive test: the prevalence and the base rate decide, not accuracy.",
    );
    note(&mut session, "n-2", "Groceries", "Milk, eggs, bread.");
    bookmark(&mut session, "cap-1", "Bayes, plainly");
    read_page(&mut session, "cap-1", BAYES_PAGE);

    let related =
        json(&brain_wire::finding::related(&session, "note", "n-1", 0).expect("related"));
    let rows = related["related"].as_array().expect("rows");
    assert_eq!(rows[0]["kind"], "capture", "{related}");
    assert_eq!(rows[0]["id"], "cap-1");
    assert_eq!(rows[0]["title"], "Bayes, plainly");
    assert_eq!(rows[0]["url"], "https://example.test/cap-1");
    assert!(rows[0]["why"].as_str().unwrap().starts_with("Both mention"), "{related}");
    assert!(rows.iter().all(|row| row["id"] != "n-1"), "never itself");
    assert!(rows.iter().all(|row| row["id"] != "n-2"), "groceries are not screening");
}

#[test]
fn notes_with_a_label_in_common_are_related_by_it() {
    let mut session = Session::new();
    note(&mut session, "n-1", "Mock one", "Quant section timing went badly #exam");
    note(&mut session, "n-2", "Mock two", "Verbal section timing better #exam");
    let related =
        json(&brain_wire::finding::related(&session, "note", "n-1", 3).expect("related"));
    assert_eq!(related["related"][0]["id"], "n-2", "{related}");
    assert_eq!(related["related"][0]["why"], "Both tagged #exam");
    assert!(related["related"][0]["url"].is_null(), "a note has no address");
    assert!(brain_wire::finding::related(&session, "shelf", "n-1", 3).is_err());
}

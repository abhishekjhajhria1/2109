//! Prints the boundary's answers for finding things again (ADR-0115),
//! verbatim: a kept page's words, one search, and what is related.
//!
//! Every fixture in `app/test/` is a literal answer from the real core rather
//! than JSON somebody typed - see `a_note.rs` for why. Run this, and paste what
//! it prints into `app/test/finding_test.dart`.
//!
//! ```text
//! cargo run -p brain-wire --example finding_again
//! ```

use brain_core::session::Session;

const AT: f64 = 1_792_384_200_000.0;

fn record(session: &mut Session, op_json: &str) {
    brain_wire::append(session, op_json).expect("the op records");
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

const BAYES_PAGE: &str = "<html><head><title>Bayes, plainly</title></head><body>\
    <nav>Home Blog</nav><article><h1>Bayes, plainly</h1>\
    <p>A positive test for a rare disease is usually a false alarm, because the base \
    rate matters more than the accuracy of the test. Posterior odds are prior odds \
    times the likelihood ratio. Medical screening is the classic example: with a \
    prevalence of one in a thousand, even a test that is ninety-nine percent accurate \
    produces far more false positives than true ones.</p></article>\
    <footer>Copyright</footer></body></html>";

fn main() {
    let mut session = Session::new();
    note(
        &mut session,
        "note-1",
        "Screening",
        "A rare disease, a positive test: the prevalence and the base rate decide, not \
         accuracy. #stats",
    );
    note(&mut session, "note-2", "Groceries", "Milk, eggs, bread.");
    let saved = brain_wire::capture_saved_op(
        "op-cap-1",
        AT,
        "cap-1",
        "https://www.example.test/bayes",
        "Bayes, plainly",
        "bookmark",
        "hash-cap-1",
        0,
        None,
    )
    .expect("op");
    record(&mut session, &saved);

    let read =
        brain_wire::finding::capture_read_op("op-cap-1-read", AT + 1.0, "cap-1", BAYES_PAGE)
            .expect("a page with words");
    let op = serde_json::from_str::<serde_json::Value>(&read).expect("json")["op"].to_string();
    record(&mut session, &op);

    println!("---- brain_capture_read_op cap-1 (its words, its title) ----");
    let mut answer: serde_json::Value = serde_json::from_str(&read).expect("json");
    answer["op"] = serde_json::Value::String("…".to_owned());
    println!("{answer}");
    println!();
    println!("---- brain_search \"prevalence\" ----");
    println!(
        "{}",
        brain_wire::finding::search(&session, "prevalence", false, false, false, 0, AT)
            .expect("search")
    );
    println!();
    println!("---- brain_search \"zebra\" ----");
    println!(
        "{}",
        brain_wire::finding::search(&session, "zebra", false, false, false, 0, AT)
            .expect("search")
    );
    println!();
    println!("---- brain_related note note-1 ----");
    println!(
        "{}",
        brain_wire::finding::related(&session, "note", "note-1", 0).expect("related")
    );
    println!();
    println!("---- brain_related capture cap-1 ----");
    println!(
        "{}",
        brain_wire::finding::related(&session, "capture", "cap-1", 0).expect("related")
    );
}

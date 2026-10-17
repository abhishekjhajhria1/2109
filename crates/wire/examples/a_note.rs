//! Prints the boundary's answers for a written note, verbatim.
//!
//! # Why this exists
//!
//! Every fixture in `app/test/` is a literal answer from the real core rather
//! than JSON somebody typed, because the bug class these tests exist to catch is
//! **the surface and the core disagreeing about a field name** — which does not
//! look like a bug. It looks like a screen that is simply always empty, and it
//! has cost this project a whole feature twice (ADR-0038, ADR-0041).
//!
//! So: run this, and paste what it prints.
//!
//! ```text
//! cargo run -p brain-wire --example a_note
//! ```

use brain_core::session::Session;

const AT: f64 = 1_757_000_000_000.0;
const MINUTE: f64 = 60_000.0;

fn record(session: &mut Session, op_json: &str) {
    brain_wire::append(session, op_json).expect("the op records");
}

/// Writes `text` as the whole of note `n`, through the same call an editor makes.
fn write(session: &mut Session, n: u32, title: &str, text: &str) {
    let note = format!("note-{n}");
    record(session, &brain_wire::note_created_op(&format!("op-n{n}"), AT, &note).expect("op"));
    record(
        session,
        &brain_wire::note_titled_op(&format!("op-t{n}"), AT + MINUTE, &note, title)
            .expect("op"),
    );

    let fresh: Vec<String> = (0..40).map(|at| format!("b-{n}-{at}")).collect();
    let built = brain_wire::note_save_ops(
        session,
        &format!("save-{n}"),
        AT + MINUTE * 2.0,
        &note,
        text,
        &fresh,
    )
    .expect("ops");
    for op in serde_json::from_str::<Vec<serde_json::Value>>(&built).expect("array") {
        record(session, &op.to_string());
    }
}

fn main() {
    let mut session = Session::new();

    write(
        &mut session,
        1,
        "Bayes",
        "# Bayes\n\nConditional probability, but backwards.\n\n- prior\n- likelihood\n\n\
         Worth revisiting #stats",
    );
    write(
        &mut session,
        2,
        "Medical testing",
        "Base rates matter here more than the test does. See [[Bayes]] and [[Base rate]].",
    );

    println!("---- brain_notes ----");
    println!("{}", brain_wire::notes(&session).expect("notes"));
    println!();
    println!("---- brain_note_page note-1 ----");
    println!("{}", brain_wire::note_page(&session, "note-1").expect("page"));
    println!();
    println!("---- brain_note_page note-2 ----");
    println!("{}", brain_wire::note_page(&session, "note-2").expect("page"));
    println!();
    println!("---- brain_wanted_notes ----");
    println!("{}", brain_wire::wanted_notes(&session).expect("wanted"));

    // ADR-0110: a pinned list beside an ordinary note, as Today and the grid
    // each ask for them. A second session so the answers above stay the ones
    // `notes_test.dart` pasted.
    let mut kept = Session::new();
    write(&mut kept, 1, "Bayes", "Conditional probability, but backwards. #stats");
    write(&mut kept, 3, "Packing", "- [x] passport\n- [ ] charger\n- [ ] adapter #trip");
    record(
        &mut kept,
        &brain_wire::note_pinned_op("op-p3", AT + MINUTE * 9.0, "note-3", true).expect("op"),
    );

    println!();
    println!("---- brain_note_shelf false \"\" 4 3 (Today) ----");
    println!("{}", brain_wire::note_shelf(&kept, false, "", 4, 3).expect("shelf"));
    println!();
    println!("---- brain_note_shelf false \"\" 0 6 (the grid) ----");
    println!("{}", brain_wire::note_shelf(&kept, false, "", 0, 6).expect("shelf"));
    println!();
    println!("---- brain_note_page note-3 ----");
    println!("{}", brain_wire::note_page(&kept, "note-3").expect("page"));
}

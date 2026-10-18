//! Prints the boundary's answer for dates found in kept notes, verbatim
//! (ADR-0111).
//!
//! The fixture `app/test/dates_test.dart` parses, for the reason
//! `a_note.rs` gives: a literal answer from the real core is the only thing
//! that catches the surface and the core disagreeing about a field name.
//!
//! ```text
//! cargo run -p brain-wire --example dates
//! ```

use brain_core::session::Session;

/// Monday 19 October 2026, ten in the morning in India.
const MONDAY: f64 = 1_792_384_200_000.0;
const IST: i16 = 330;

fn record(session: &mut Session, op_json: &str) {
    brain_wire::append(session, op_json).expect("the op records");
}

/// A note of these lines, one block each, as a kept screenshot arrives.
fn kept(session: &mut Session, note: &str, title: &str, lines: &[&str]) {
    record(
        session,
        &brain_wire::note_created_op(&format!("op-{note}"), MONDAY, note).expect("op"),
    );
    record(
        session,
        &brain_wire::note_titled_op(&format!("op-{note}-t"), MONDAY, note, title).expect("op"),
    );
    for (index, line) in lines.iter().enumerate() {
        let op = brain_wire::block_upserted_op(
            &format!("op-{note}-{index}"),
            MONDAY,
            note,
            &format!("{note}-b{index}"),
            None,
            index as u32,
            line,
        )
        .expect("op");
        record(session, &op);
    }
}

fn main() {
    let mut session = Session::new();
    kept(
        &mut session,
        "poster",
        "Screenshot",
        &["GMAT info session", "Date: Fri 23 Oct 2026", "Time: 6 pm", "Venue: British Council"],
    );
    kept(&mut session, "forms", "Forms", &["Apply by 31 Oct", "Fest 24-26 Oct"]);

    println!("---- brain_found_dates (every note) ----");
    println!(
        "{}",
        brain_wire::found_dates::found_dates(&session, MONDAY, IST, "", 0).expect("dates")
    );
}

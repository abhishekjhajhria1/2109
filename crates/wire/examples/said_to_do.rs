//! Prints the boundary's answers for what the reader said they would do
//! (ADR-0116), verbatim, for `app/test/intentions_test.dart` - see
//! `a_note.rs` for why every app fixture is the real core's.
//!
//! ```text
//! cargo run -p brain-wire --example said_to_do
//! ```

use brain_core::session::Session;

/// Monday 19 October 2026, ten in the morning in India.
const MONDAY: f64 = 1_792_384_200_000.0;
const IST: i16 = 330;

fn record(session: &mut Session, op_json: &str) {
    brain_wire::append(session, op_json).expect("the op records");
}

fn main() {
    println!("---- brain_intention_read \"remind me to call Mum tomorrow at 6 pm\" ----");
    println!(
        "{}",
        brain_wire::intentions::intention_read(
            "remind me to call Mum tomorrow at 6 pm",
            MONDAY,
            IST
        )
        .expect("read")
    );
    println!();
    println!("---- brain_intention_read \"submit the form by Friday\" ----");
    println!(
        "{}",
        brain_wire::intentions::intention_read("submit the form by Friday", MONDAY, IST)
            .expect("read")
    );
    println!();
    println!("---- brain_intention_read \"remind me tomorrow\" ----");
    println!(
        "{}",
        brain_wire::intentions::intention_read("remind me tomorrow", MONDAY, IST)
            .expect("read")
    );

    let mut session = Session::new();
    record(&mut session, &brain_wire::note_created_op("op-n", MONDAY, "note-1").expect("op"));
    record(
        &mut session,
        &brain_wire::note_titled_op("op-t", MONDAY, "note-1", "Lecture 4").expect("op"),
    );
    for (index, line) in [
        "Remember to email Prof. Rao by Friday",
        "- [ ] passport",
        "need to renew the library card",
    ]
    .iter()
    .enumerate()
    {
        let op = brain_wire::block_upserted_op(
            &format!("op-b{index}"),
            MONDAY + 1.0,
            "note-1",
            &format!("b-{index}"),
            None,
            index as u32,
            line,
        )
        .expect("op");
        record(&mut session, &op);
    }
    let task = brain_wire::intentions::note_intention_task_op(
        &session,
        "op-task",
        MONDAY,
        "task-1",
        "note-1",
        "b-2",
        "need to renew the library card",
        IST,
    )
    .expect("op");
    record(&mut session, &task);

    println!();
    println!("---- brain_note_intentions \"\" (the task list) ----");
    println!(
        "{}",
        brain_wire::intentions::note_intentions(&session, MONDAY, IST, "", 0).expect("list")
    );
    println!();
    println!("---- brain_note_intentions note-1 ----");
    println!(
        "{}",
        brain_wire::intentions::note_intentions(&session, MONDAY, IST, "note-1", 0)
            .expect("note")
    );
}

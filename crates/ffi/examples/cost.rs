//! What the core costs on a log, read off the meter (ADR-0160).
//!
//! ```text
//! cargo run -p brain-ffi --release --example cost -- /tmp/year/files/ops.jsonl
//! ```
//!
//! Opens a copy of the log (the replay), makes one write of each kind the way
//! a tap does, and prints what each cost. The app's own table - every answer a refresh
//! asks for - is `app/test/cost_test.dart`; this is the quick look from Rust.
#![allow(clippy::disallowed_types, clippy::disallowed_methods, missing_docs)]

use std::ffi::{CStr, CString};

fn main() {
    let path = std::env::args().nth(1).expect("a path to ops.jsonl");
    let copy = format!("{path}.cost");
    std::fs::copy(&path, &copy).expect("a copy to write into");
    let c_path = CString::new(copy.clone()).expect("no NUL");
    // SAFETY: a valid NUL-terminated path; the handle is freed below.
    let handle = unsafe { brain::brain_open(c_path.as_ptr()) };
    assert!(!handle.is_null(), "the log would not open");

    // One write of each kind a day is made of, each timed on its own: a
    // write that folds slowly is a tap that answers slowly.
    let at = 1_800_000_000_000.0;
    let read = brain_wire::finding::capture_read_op(
        "cost-read",
        at + 5.0,
        "cost-cap",
        &format!(
            "Notice\n\nThe fee is due 14 Dec. {}",
            "Bring the receipt to room 14. ".repeat(40)
        ),
    )
    .and_then(|json| {
        let value: serde_json::Value =
            serde_json::from_str(&json).map_err(|e| e.to_string())?;
        Ok(value["op"].to_string())
    });
    let writes: Vec<(&str, Result<String, String>)> = vec![
        ("a review", brain_wire::card_reviewed_op("cost-review", at, "card-1-0", 3, 4000)),
        ("a note made", brain_wire::note_created_op("cost-note", at + 1.0, "cost-note")),
        (
            "a line written",
            brain_wire::block_upserted_op(
                "cost-line",
                at + 2.0,
                "cost-note",
                "cost-b0",
                None,
                0,
                "Submit the lab report by 12 Dec and check the units first.",
            ),
        ),
        (
            "a thing kept",
            brain_wire::capture_saved_op(
                "cost-kept",
                at + 4.0,
                "cost-cap",
                "https://example.test/cost",
                "Fee notice for Physics",
                "pdf",
                "hash-cost",
                320,
                None,
            ),
        ),
        ("its words read", read),
        (
            "a task set",
            brain_wire::tasks::task_set_op(
                "cost-task",
                at + 6.0,
                "cost-task",
                "Revise for Physics",
                at + 9e7,
                0.0,
                30,
                "",
                "",
                "",
                "",
                "",
                -1.0,
                "",
            ),
        ),
        (
            "a task done",
            brain_wire::tasks::task_done_op("cost-done", at + 7.0, "cost-task", true),
        ),
        (
            "practice logged",
            brain_wire::life::life_op(
                "cost-practice",
                at + 8.0,
                "practised",
                r#"{"skill":"g","minutes":25,"focus":"Chord changes","next":"The bridge"}"#,
            ),
        ),
        (
            "a class marked",
            brain_wire::life::life_op(
                "cost-class",
                at + 9.0,
                "class_marked",
                r#"{"course":"c0","attended":true}"#,
            ),
        ),
    ];
    println!("{:<28} {:>10}", "one write", "ms");
    // SAFETY: the handle is live; strings from the library are freed once.
    unsafe {
        let open = brain::brain_costs(handle);
        let said = CStr::from_ptr(open).to_string_lossy().into_owned();
        brain::brain_string_free(open);
        let rows: Vec<serde_json::Value> = serde_json::from_str(&said).expect("json");
        println!(
            "{:<28} {:>10.2}",
            "opening (the replay)",
            rows[0]["total_us"].as_f64().unwrap_or(0.0) / 1000.0
        );
    }
    for (name, op) in writes {
        let json = CString::new(op.expect("an op")).expect("no NUL");
        // SAFETY: as above.
        unsafe {
            brain::brain_costs_reset(handle);
            let out = brain::brain_append(handle, json.as_ptr());
            assert!(!out.is_null(), "{name} was refused");
            brain::brain_string_free(out);
            let table = brain::brain_costs(handle);
            let said = CStr::from_ptr(table).to_string_lossy().into_owned();
            brain::brain_string_free(table);
            let rows: Vec<serde_json::Value> = serde_json::from_str(&said).expect("json");
            println!(
                "{:<28} {:>10.2}",
                name,
                rows[0]["total_us"].as_f64().unwrap_or(0.0) / 1000.0
            );
        }
    }
    // SAFETY: the handle is freed exactly once.
    unsafe { brain::brain_free(handle) };
    let _ = std::fs::remove_file(&copy);
}

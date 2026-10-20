//! Notes kept like Keep, over the boundary (ADR-0110).
//!
//! On Today, pinned at the top, put away and brought back, filtered by a
//! label, and ticked - every one of them answered by the core and sent across
//! as a shape a surface draws without deciding anything.

use brain_core::session::Session;
use serde_json::Value;

const AT: f64 = 1_700_000_000_000.0;
const MINUTE: f64 = 60_000.0;

fn json(raw: &str) -> Value {
    serde_json::from_str(raw).expect("json")
}

fn record(session: &mut Session, op_json: &str) {
    brain_wire::append(session, op_json).expect("the op records");
}

/// Appends every op in a JSON array, as a surface appends a save.
fn record_all(session: &mut Session, ops_json: &str) {
    for op in json(ops_json).as_array().expect("an array of ops") {
        record(session, &op.to_string());
    }
}

/// A note with one block, written `n` minutes in so later notes are newer.
fn write(session: &mut Session, n: u32, title: &str, text: &str) -> String {
    let note = format!("note-{n}");
    let at = AT + MINUTE * f64::from(n) * 10.0;
    record(session, &brain_wire::note_created_op(&format!("op-n{n}"), at, &note).expect("op"));
    record(
        session,
        &brain_wire::note_titled_op(&format!("op-t{n}"), at + 1.0, &note, title).expect("op"),
    );
    record(
        session,
        &brain_wire::block_upserted_op(
            &format!("op-b{n}"),
            at + 2.0,
            &note,
            &format!("block-{n}"),
            None,
            0,
            text,
        )
        .expect("op"),
    );
    note
}

fn shelf(session: &Session, archived: bool, label: &str, limit: u32) -> Value {
    json(&brain_wire::note_shelf(session, archived, label, limit, 3).expect("shelf"))
}

fn order(answer: &Value) -> Vec<String> {
    answer["notes"]
        .as_array()
        .expect("shelf")
        .iter()
        .map(|note| note["note"].as_str().expect("a note id").to_owned())
        .collect()
}

#[test]
fn notes_leave_the_default_today_and_stay_offered_after_the_inbox() {
    // ADR-0117: the notes live on You; a reader who never composed Today does
    // not see the band, and the composer still lists it straight after the
    // inbox, so turning it on is one switch.
    let session = Session::new();
    let composition = json(&brain_wire::composition(&session).expect("composition"));
    let bands: Vec<&str> = composition["bands"]
        .as_array()
        .expect("bands")
        .iter()
        .filter_map(Value::as_str)
        .collect();
    assert!(!bands.contains(&"notes"), "{bands:?}");
    let offered: Vec<(&str, bool)> = composition["offerable"]
        .as_array()
        .expect("offerable")
        .iter()
        .map(|o| (o["band"].as_str().expect("band"), o["wanted"].as_bool().expect("wanted")))
        .collect();
    assert!(offered.contains(&("notes", false)), "{offered:?}");
    let at = |band: &str| offered.iter().position(|(b, _)| *b == band);
    assert_eq!(at("notes"), at("waiting").map(|waiting| waiting + 1), "{offered:?}");
}

#[test]
fn a_reader_can_compose_today_with_notes_and_without() {
    let mut session = Session::new();
    record(
        &mut session,
        &brain_wire::today_composed_op("op-c", AT, "notes,waiting").expect("notes is a band"),
    );
    let composition = json(&brain_wire::composition(&session).expect("composition"));
    assert_eq!(composition["bands"], serde_json::json!(["notes", "waiting"]));
}

#[test]
fn a_pinned_note_leads_the_shelf_and_today_takes_the_first_four() {
    let mut session = Session::new();
    let oldest = write(&mut session, 1, "Oldest", "first");
    for n in 2..=6 {
        write(&mut session, n, &format!("Note {n}"), "words");
    }
    record(
        &mut session,
        &brain_wire::note_pinned_op("op-p", AT + 1e6, &oldest, true).expect("op"),
    );

    let today = shelf(&session, false, "", 4);
    assert_eq!(order(&today), vec![oldest.as_str(), "note-6", "note-5", "note-4"]);
    assert_eq!(today["total"], 6, "Today says how many the grid holds");
    assert_eq!(today["notes"][0]["pinned"], true);
    assert_eq!(today["archived"], 0);

    // Letting go puts it back in its place by when it was written.
    record(
        &mut session,
        &brain_wire::note_pinned_op("op-u", AT + 2e6, &oldest, false).expect("op"),
    );
    assert_eq!(
        order(&shelf(&session, false, "", 0)).last().map(String::as_str),
        Some("note-1")
    );
}

#[test]
fn an_archived_note_is_on_its_own_shelf_and_comes_back_whole() {
    let mut session = Session::new();
    let kept = write(&mut session, 1, "Kept", "stays");
    let away = write(&mut session, 2, "Away", "goes #exam");
    let before = brain_wire::note_page(&session, &away).expect("page");

    record(
        &mut session,
        &brain_wire::note_archived_op("op-a", AT + 1e6, &away, true).expect("op"),
    );
    assert_eq!(order(&shelf(&session, false, "", 0)), vec![kept.as_str()]);
    assert_eq!(order(&shelf(&session, true, "", 0)), vec![away.as_str()]);
    assert_eq!(shelf(&session, false, "", 0)["archived"], 1);

    // I-81: what the note holds is untouched, and only the flag says it moved.
    let page = json(&brain_wire::note_page(&session, &away).expect("page"));
    assert_eq!(page["archived"], true);
    let mut was = json(&before);
    was["archived"] = Value::Bool(true);
    assert_eq!(page, was);

    record(
        &mut session,
        &brain_wire::note_archived_op("op-b", AT + 2e6, &away, false).expect("op"),
    );
    assert_eq!(order(&shelf(&session, false, "", 0)), vec![away.as_str(), kept.as_str()]);
    assert_eq!(json(&brain_wire::note_page(&session, &away).expect("page")), json(&before));
}

#[test]
fn a_label_is_a_tag_and_filters_the_shelf() {
    let mut session = Session::new();
    write(&mut session, 1, "Ratios", "practice #exam");
    let trip = write(&mut session, 2, "Trip", "pack #Travel #exam");
    write(&mut session, 3, "Loose", "no label");

    let all = shelf(&session, false, "", 0);
    assert_eq!(
        all["labels"],
        serde_json::json!([{ "label": "exam", "notes": 2 }, { "label": "Travel", "notes": 1 }])
    );
    // With or without the hash, any case.
    assert_eq!(order(&shelf(&session, false, "#travel", 0)), vec![trip.as_str()]);
    assert_eq!(order(&shelf(&session, false, "EXAM", 0)).len(), 2);
    assert_eq!(shelf(&session, false, "EXAM", 0)["total"], 2);
}

#[test]
fn a_glimpse_shows_boxes_as_boxes_and_counts_them() {
    let mut session = Session::new();
    let list = write(&mut session, 1, "Packing", "- [x] passport");
    record(
        &mut session,
        &brain_wire::block_upserted_op("op-2", AT + 1e6, &list, "b2", None, 1, "- [ ] charger")
            .expect("op"),
    );

    let note = &shelf(&session, false, "", 0)["notes"][0];
    assert_eq!(note["title"], "Packing");
    assert_eq!(
        note["glimpse"],
        serde_json::json!([
            { "look": "box", "done": true, "text": "passport" },
            { "look": "box", "done": false, "text": "charger" }
        ])
    );
    assert_eq!((note["boxes_done"].as_u64(), note["boxes"].as_u64()), (Some(1), Some(2)));
    assert!(note.get("percent").is_none(), "two counts and never a percentage");
}

#[test]
fn a_tick_rewrites_its_own_line_and_keeps_its_block() {
    let mut session = Session::new();
    let note = write(&mut session, 1, "Revision", "- [ ] past papers **2024**");

    let page = json(&brain_wire::note_page(&session, &note).expect("page"));
    assert_eq!(page["boxes"][0]["block"], "block-1");
    assert_eq!(page["boxes"][0]["done"], false);
    assert_eq!(page["boxes"][0]["text"], "past papers 2024");

    let ops = brain_wire::note_check_ops(&session, "op-x", AT + 1e6, &note, "block-1", true)
        .expect("a box ticks");
    let written = json(&ops);
    assert_eq!(written.as_array().map(Vec::len), Some(1));
    assert_eq!(written[0]["kind"]["block"], "block-1", "the same block, so I-7 holds");
    assert_eq!(written[0]["kind"]["text"], "- [x] past papers **2024**");
    record_all(&mut session, &ops);

    let page = json(&brain_wire::note_page(&session, &note).expect("page"));
    assert_eq!(page["boxes"][0]["done"], true);
    assert_eq!(page["source"], "- [x] past papers **2024**");

    // Ticking a ticked box writes nothing, as an unchanged save writes nothing.
    let again = brain_wire::note_check_ops(&session, "op-y", AT + 2e6, &note, "block-1", true)
        .expect("still a box");
    assert_eq!(again, "[]");
}

#[test]
fn a_line_that_is_not_a_box_is_never_ticked() {
    let mut session = Session::new();
    let note = write(&mut session, 1, "Prose", "Just a sentence.");
    assert!(brain_wire::note_check_ops(&session, "op", AT, &note, "block-1", true).is_err());
    assert!(brain_wire::note_check_ops(&session, "op", AT, &note, "missing", true).is_err());
    assert!(brain_wire::note_check_ops(&session, "op", AT, "no-note", "block-1", true).is_err());
}

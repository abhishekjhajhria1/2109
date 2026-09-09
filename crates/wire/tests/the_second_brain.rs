//! Notes, links and highlights, over the boundary.
//!
//! # Why this file exists
//!
//! The `Notes` projection has been folded on every op since it was written. It
//! answers backlinks, unresolved `[[links]]`, lookup by title, block order and
//! tags — the entire second-brain half of this product — and until 6 Sep 2026
//! **`Session` had no accessor for it**, so no wire function could exist, so no
//! surface could show a note. Nothing failed; there was simply no door.
//!
//! That is the fourth time this pattern has been found (ADR-0038, 0039, 0041,
//! 0045) and by far the largest. These tests are the door being held open.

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

/// A note with one block of markdown in it.
fn write(session: &mut Session, n: u32, title: &str, text: &str) -> String {
    let note = format!("note-{n}");
    record(session, &brain_wire::note_created_op(&format!("op-n{n}"), AT, &note).expect("op"));
    record(
        session,
        &brain_wire::note_titled_op(&format!("op-t{n}"), AT + MINUTE, &note, title)
            .expect("op"),
    );
    record(
        session,
        &brain_wire::block_upserted_op(
            &format!("op-b{n}"),
            AT + MINUTE * 2.0,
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

#[test]
fn a_note_can_be_written_and_read_back() {
    let mut session = Session::new();
    write(&mut session, 1, "Bayes", "Conditional probability, but backwards.");

    let notes = json(&brain_wire::notes(&session).expect("notes"));
    let rows = notes.as_array().expect("an array");
    assert_eq!(rows.len(), 1);
    assert_eq!(rows[0]["title"], "Bayes");
    assert_eq!(rows[0]["blocks"], 1);
    assert!(rows[0]["words"].as_u64().expect("words") >= 4);
    assert!(
        rows[0]["opening"].as_str().expect("opening").contains("Conditional"),
        "the row carries enough to recognise the note: {rows:?}"
    );
}

#[test]
fn a_block_is_upserted_rather_than_created_twice() {
    // The whole reason the op is an upsert: a surface saving an edit should not
    // have to know whether the block already exists.
    let mut session = Session::new();
    write(&mut session, 1, "Bayes", "First draft.");
    record(
        &mut session,
        &brain_wire::block_upserted_op(
            "op-b1-again",
            AT + MINUTE * 5.0,
            "note-1",
            "block-1",
            None,
            0,
            "Second draft, same block.",
        )
        .expect("op"),
    );

    let page = json(&brain_wire::note_page(&session, "note-1").expect("page"));
    let blocks = page["blocks"].as_array().expect("blocks");
    assert_eq!(blocks.len(), 1, "one block, rewritten: {page}");
    assert_eq!(blocks[0]["text"], "Second draft, same block.");
}

#[test]
fn a_wiki_link_becomes_a_backlink_the_other_way() {
    // **Obsidian's headline feature**, and it was already built. Writing
    // `[[Bayes]]` in one note has to show up as a backlink on Bayes without
    // anybody editing Bayes.
    let mut session = Session::new();
    write(&mut session, 1, "Bayes", "Conditional probability, but backwards.");
    write(&mut session, 2, "Medical testing", "Base rates matter — see [[Bayes]].");

    let page = json(&brain_wire::note_page(&session, "note-1").expect("page"));
    let back = page["backlinks"].as_array().expect("backlinks");
    assert_eq!(back.len(), 1, "one note points at Bayes: {page}");
    assert_eq!(back[0]["title"], "Medical testing");

    let other = json(&brain_wire::note_page(&session, "note-2").expect("page"));
    assert_eq!(other["links"][0], "Bayes", "and the link is named going out");
}

#[test]
fn a_link_to_a_note_nobody_wrote_is_wanted() {
    // The other famous one: an unresolved link. Here it doubles as a writing
    // prompt - a name somebody reached for is a note they think should exist.
    let mut session = Session::new();
    write(&mut session, 1, "Medical testing", "See [[Bayes]] and [[Base rate]].");

    let wanted = json(&brain_wire::wanted_notes(&session).expect("wanted"));
    let names: Vec<&str> =
        wanted.as_array().expect("array").iter().filter_map(|v| v.as_str()).collect();
    assert!(names.contains(&"Bayes"), "{names:?}");
    assert!(names.contains(&"Base rate"), "{names:?}");

    // And once it is written, it stops being wanted.
    write(&mut session, 2, "Bayes", "Conditional probability, but backwards.");
    let wanted = json(&brain_wire::wanted_notes(&session).expect("wanted"));
    let names: Vec<&str> =
        wanted.as_array().expect("array").iter().filter_map(|v| v.as_str()).collect();
    assert!(!names.contains(&"Bayes"), "written, so no longer wanted: {names:?}");
}

#[test]
fn tags_come_out_of_the_prose() {
    let mut session = Session::new();
    write(&mut session, 1, "Bayes", "Worth revisiting #stats #exam");

    let page = json(&brain_wire::note_page(&session, "note-1").expect("page"));
    let tags: Vec<&str> =
        page["tags"].as_array().expect("tags").iter().filter_map(|v| v.as_str()).collect();
    assert!(tags.contains(&"stats"), "{tags:?}");
    assert!(tags.contains(&"exam"), "{tags:?}");
}

#[test]
fn a_note_that_does_not_exist_is_null_rather_than_an_error() {
    let session = Session::new();
    assert_eq!(brain_wire::note_page(&session, "nope").expect("answers"), "null");
}

// ---- links the reader draws ----

#[test]
fn an_asserted_edge_is_typed_and_an_unknown_kind_is_refused() {
    // **There is no untyped option, and that is the point.** An untyped
    // "these are related" link is what makes a knowledge graph decorative, and
    // defaulting an unrecognised kind to `requires` would put a prerequisite in
    // somebody's graph that they never drew.
    assert!(brain_wire::edge_asserted_op("op-1", AT, "a", "requires", "b").is_ok());
    assert!(brain_wire::edge_asserted_op("op-2", AT, "a", "part_of", "b").is_ok());

    let refused = brain_wire::edge_asserted_op("op-3", AT, "a", "related", "b")
        .expect_err("an unknown kind must be refused");
    assert!(refused.contains("related"), "the message names it: {refused}");
}

#[test]
fn a_concept_cannot_stand_on_itself() {
    let refused = brain_wire::edge_asserted_op("op-1", AT, "a", "requires", "a")
        .expect_err("a self edge must be refused");
    assert!(!refused.is_empty());
}

// ---- highlights ----

#[test]
fn a_highlight_anchors_on_text_rather_than_an_offset() {
    // The anchor carries the marked text and a little either side. A character
    // range breaks the moment the extractor changes by one word, and the
    // extractor is a density heuristic that changes often.
    let built = brain_wire::highlight_added_op(
        "op-1",
        AT,
        "h-1",
        "cap-1",
        "the middle term is what gets dropped",
        "expanding it, ",
        " when people rush",
        420,
        "confusing",
        Some("come back to this"),
    )
    .expect("op");

    let op = json(&built);
    let anchor = &op["kind"]["anchor"];
    assert_eq!(anchor["exact"], "the middle term is what gets dropped");
    assert_eq!(anchor["prefix"], "expanding it, ");
    assert_eq!(anchor["start_hint"], 420);
    assert_eq!(op["kind"]["colour"], "confusing");
}

#[test]
fn a_highlight_colour_carries_meaning_and_is_refused_when_unknown() {
    // The colours are *important*, *confusing* and *known* - a vocabulary that
    // can drive scheduling later. Defaulting an unknown one would file a
    // confusion as something the reader already knows.
    let refused = brain_wire::highlight_added_op(
        "op-1", AT, "h-1", "cap-1", "x", "", "", 0, "yellow", None,
    )
    .expect_err("an unknown colour must be refused");
    assert!(refused.contains("yellow"), "{refused}");
}

// ---- the editor's one call ----

/// Saves `text` as the whole note and appends whatever ops that takes.
fn save(session: &mut Session, note: &str, round: u32, text: &str) -> usize {
    let fresh: Vec<String> = (0..20).map(|n| format!("b-{note}-{round}-{n}")).collect();
    let built = brain_wire::note_save_ops(
        session,
        &format!("save-{note}-{round}"),
        AT + MINUTE * f64::from(round),
        note,
        text,
        &fresh,
    )
    .expect("ops");
    let ops: Vec<Value> = serde_json::from_str(&built).expect("array");
    for op in &ops {
        record(session, &op.to_string());
    }
    ops.len()
}

#[test]
fn editing_one_paragraph_leaves_the_others_ids_alone() {
    // **Invariant I-7, through the boundary an editor actually uses.** A card
    // or a highlight anchored to the third paragraph has to survive somebody
    // rewriting the first, and inserting a new one above it.
    let mut session = Session::new();
    record(&mut session, &brain_wire::note_created_op("op-n", AT, "n1").expect("op"));
    save(
        &mut session,
        "n1",
        1,
        "Alpha

Beta

Gamma",
    );

    let before = json(&brain_wire::note_page(&session, "n1").expect("page"));
    let ids = |page: &Value| -> Vec<String> {
        page["blocks"]
            .as_array()
            .expect("blocks")
            .iter()
            .map(|b| b["block"].as_str().expect("id").to_owned())
            .collect()
    };
    let was = ids(&before);
    assert_eq!(was.len(), 3);

    // Rewrite the first, insert a new one above it, leave the rest alone.
    save(
        &mut session,
        "n1",
        2,
        "New opening

Alpha, rewritten

Beta

Gamma",
    );
    let after = json(&brain_wire::note_page(&session, "n1").expect("page"));
    let now = ids(&after);

    assert_eq!(now.len(), 4);
    assert!(
        now.contains(&was[1]) && now.contains(&was[2]),
        "Beta and Gamma keep their ids: {was:?} -> {now:?}"
    );
}

/// A note with every kind of block in it, typed the way somebody types.
const TYPED: &str = "# Bayes

Conditional probability, but backwards.

- prior
- likelihood
  - one per hypothesis

> The middle term is what gets dropped.

See [[Base rate]] #stats";

#[test]
fn a_note_comes_back_as_it_was_typed() {
    // **The defect only an editor could find.** `markdown::parse` strips the
    // marker that identified a block - that is what makes `# Bayes` a heading
    // rather than a paragraph beginning with a hash - and the op carries no
    // kind. So a note saved as stripped text came back with every `#`, `- `
    // and `> ` gone, and nothing in the core could notice: the blocks were all
    // there, the words were all there, and the document was ruined.
    //
    // Blocks are stored as their source line now, and this is the test that
    // says so.
    let mut session = Session::new();
    record(&mut session, &brain_wire::note_created_op("op-n", AT, "n1").expect("op"));
    save(&mut session, "n1", 1, TYPED);

    let page = json(&brain_wire::note_page(&session, "n1").expect("page"));
    assert_eq!(page["source"], TYPED, "the note is handed back as it was typed");
}

#[test]
fn reloading_a_note_and_saving_it_untouched_writes_nothing() {
    // The other half, and the reason the join has to be a fixpoint. If putting
    // the blocks back together drifted by so much as a newline, every reload of
    // every note would produce an edit - one that looks exactly like an edit the
    // reader made, in a log that is meant to be the record of what they did.
    let mut session = Session::new();
    record(&mut session, &brain_wire::note_created_op("op-n", AT, "n1").expect("op"));
    save(&mut session, "n1", 1, TYPED);

    let page = json(&brain_wire::note_page(&session, "n1").expect("page"));
    let reloaded = page["source"].as_str().expect("source").to_owned();
    assert_eq!(save(&mut session, "n1", 2, &reloaded), 0);
}

#[test]
fn the_structure_a_heading_gives_a_note_survives_being_stored() {
    // Nesting is not decoration: a heading owns its section, so a card anchored
    // to a paragraph under "Bayes" can say which section it came from. That
    // only works if the parent chain survives the round trip.
    let mut session = Session::new();
    record(&mut session, &brain_wire::note_created_op("op-n", AT, "n1").expect("op"));
    save(&mut session, "n1", 1, TYPED);

    let page = json(&brain_wire::note_page(&session, "n1").expect("page"));
    let blocks = page["blocks"].as_array().expect("blocks");
    assert_eq!(blocks[0]["text"], "# Bayes");
    assert!(blocks[0]["parent"].is_null(), "the heading is at the top level");
    let heading = blocks[0]["block"].as_str().expect("id");
    assert_eq!(
        blocks[1]["parent"].as_str(),
        Some(heading),
        "and the paragraph under it belongs to it: {page}"
    );
}

#[test]
fn saving_an_unchanged_note_writes_nothing() {
    // A save that changes nothing must produce no ops. Writing one would grow
    // the log for no reason and make "what did I edit last Tuesday"
    // unanswerable.
    let mut session = Session::new();
    record(&mut session, &brain_wire::note_created_op("op-n", AT, "n1").expect("op"));
    save(
        &mut session,
        "n1",
        1,
        "Alpha

Beta",
    );

    assert_eq!(
        save(
            &mut session,
            "n1",
            2,
            "Alpha

Beta"
        ),
        0
    );
}

#[test]
fn running_out_of_minted_ids_says_how_many_were_short() {
    // Ids are minted at the edge (ADR-0005). Running out has to be a loud error
    // rather than a silently truncated note.
    let mut session = Session::new();
    record(&mut session, &brain_wire::note_created_op("op-n", AT, "n1").expect("op"));

    let refused = brain_wire::note_save_ops(
        &session,
        "save-1",
        AT,
        "n1",
        "One

Two

Three",
        &["only-one".to_owned()],
    )
    .expect_err("not enough ids must be refused");
    assert!(refused.contains("more block ids"), "{refused}");
}

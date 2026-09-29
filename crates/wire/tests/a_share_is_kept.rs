//! A link or words shared to 11x from another app (ADR-0102).
//!
//! The phone could only ever be handed a screenshot. This is the path a link
//! from a browser or a video app takes: the core reads the share, builds the
//! capture, refuses a second copy of the same address, and files it against
//! the concepts its words name - the same filing a page saved in the browser
//! gets (ADR-0090).

use brain_core::session::Session;
use serde_json::Value;

const GMAT: &str = include_str!("../../../content/gmat-quant.json");
const T0: f64 = 1_700_000_000_000.0;

fn json(text: &str) -> Value {
    serde_json::from_str(text).expect("valid JSON")
}

fn session() -> Session {
    let mut session = Session::new();
    brain_wire::load_content(&mut session, GMAT).expect("the seed loads");
    session
}

#[test]
fn a_shared_link_is_kept_once_and_filed_against_what_it_names() {
    let mut session = session();
    let kept = json(
        &brain_wire::keep_shared(
            &session,
            "op-1",
            T0,
            "cap-1",
            "Compound interest explained https://example.test/interest",
            "",
        )
        .expect("reads"),
    );
    assert_eq!(kept["kind"], "link");
    assert_eq!(kept["title"], "Compound interest explained");
    assert_eq!(kept["video"], false);
    brain_wire::append(&mut session, &kept["op"].to_string()).expect("the op records");

    let library = json(&brain_wire::library(&session).expect("library"));
    let found =
        library["inbox"].as_array().expect("an inbox").iter().any(|item| {
            item["id"] == "cap-1" && item["url"] == "https://example.test/interest"
        });
    assert!(found, "kept in the inbox: {library}");

    // Filed the way a page saved in the browser is: the words name concepts.
    let filed = json(
        &brain_wire::sources::capture_touched_ops(
            &session,
            "op-2",
            T0 + 1.0,
            "cap-1",
            "Compound interest explained: percentages and percent change",
        )
        .expect("files"),
    );
    assert!(
        filed.as_array().is_some_and(|ops| !ops.is_empty()),
        "percentages is a concept the seed knows: {filed}"
    );

    // A second share of the same address adds nothing.
    let again = json(
        &brain_wire::keep_shared(
            &session,
            "op-3",
            T0 + 2.0,
            "cap-2",
            "https://example.test/interest",
            "Something else",
        )
        .expect("reads"),
    );
    assert_eq!(again["kind"], "duplicate");
    assert_eq!(again["capture"], "cap-1");
}

#[test]
fn a_video_words_and_nothing_are_told_apart() {
    let session = session();
    let video = json(
        &brain_wire::keep_shared(
            &session,
            "op",
            T0,
            "cap",
            "https://youtu.be/abc",
            "A lecture",
        )
        .expect("reads"),
    );
    assert_eq!(video["video"], true);
    assert_eq!(video["op"]["kind"]["kind"], "video");

    let words = json(
        &brain_wire::keep_shared(&session, "op", T0, "cap", "Ratio is part to part.", "")
            .expect("reads"),
    );
    assert_eq!(words["kind"], "text");
    assert_eq!(words["text"], "Ratio is part to part.");

    let nothing =
        json(&brain_wire::keep_shared(&session, "op", T0, "cap", "  ", "").expect("reads"));
    assert_eq!(nothing["kind"], "nothing");
}

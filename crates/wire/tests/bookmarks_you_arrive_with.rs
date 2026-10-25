//! The bookmark exports readers arrive with (ADR-0127): a Pocket file becomes
//! one saved link per row, a second import of the same file adds nothing, and
//! nothing is fetched to do it.

use brain_core::session::Session;
use serde_json::Value;

const NOW: f64 = 1_792_384_200_000.0;

const POCKET: &str = "title,url,time_added,tags,status\n\
    \"Ratios, explained\",https://example.com/ratios,1700000000,gmat,unread\n\
    A talk,https://www.youtube.com/watch?v=abc,1700000001,,unread\n\
    Broken,ftp://example.com/x,1700000002,,unread\n";

fn import(session: &Session, prefix: &str) -> Value {
    serde_json::from_str(
        &brain_wire::bookmark_import(session, POCKET, prefix, &format!("cap-{prefix}"), NOW)
            .expect("reads"),
    )
    .expect("json")
}

#[test]
fn a_pocket_export_is_kept_once_and_again_is_nothing() {
    let mut session = Session::new();
    let first = import(&session, "a");
    assert_eq!(first["format"], "pocket");
    assert_eq!(first["new"], 2);
    assert_eq!(first["unreadable"], 1);
    for op in first["ops"].as_array().expect("ops") {
        brain_wire::append(&mut session, &op.to_string()).expect("appends");
    }
    let inbox = session.library().inbox();
    let titles: Vec<&str> = inbox.iter().map(|item| item.title.as_str()).collect();
    assert!(titles.contains(&"Ratios, explained"), "{titles:?}");
    assert!(
        inbox.iter().all(|item| item.page.is_none() && item.words == 0),
        "nothing was fetched: each page is read when it is opened"
    );
    assert!(
        inbox.iter().any(|item| item.kind == brain_core::op::CaptureKind::Video),
        "a video is a video"
    );

    let again = import(&session, "b");
    assert_eq!(again["new"], 0);
    assert_eq!(again["already"], 2);
    assert!(again["ops"].as_array().expect("ops").is_empty());
}

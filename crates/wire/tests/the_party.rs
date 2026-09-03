//! The party, end to end through the wire.
//!
//! The core's own tests prove the fold. These prove the three things a *surface*
//! could get wrong, and each one is a rule from ADR-0033 rather than a detail:
//!
//! - **The order is alphabetical and the surface must not re-sort.** Any
//!   ordering that moves because of what somebody did is a rank with the
//!   numbers filed off, so the wire hands over a finished list.
//! - **Nothing is shared until an op says so**, and the default is the absence
//!   of the op rather than a written one.
//! - **The reply carries no liveness and nothing countable.** Whether somebody
//!   showed up today is a day-resolution answer from the server, cached by the
//!   surface; a total, a rank or a count has no home in this payload at all.

use brain_core::session::Session;
use serde_json::Value;

const AT: f64 = 1_700_000_000_000.0;

fn json(raw: &str) -> Value {
    serde_json::from_str(raw).expect("json")
}

fn record(session: &mut Session, op_json: &str) {
    brain_wire::append(session, op_json).expect("the op records");
}

fn pin(session: &mut Session, n: u32, partner: &str, name: &str) {
    let op =
        brain_wire::partner_pinned_op(&format!("op-{n}"), AT + f64::from(n), partner, name)
            .expect("builds");
    record(session, &op);
}

fn party(session: &Session) -> Value {
    json(&brain_wire::party(session).expect("the party answers"))
}

#[test]
fn a_fresh_reader_has_no_party_and_shares_nothing() {
    let reply = party(&Session::new());

    assert_eq!(reply["any"], false, "no party means the block is not drawn at all");
    assert_eq!(reply["shares"], false);
    assert_eq!(reply["grain"], "nothing");
    assert_eq!(reply["partners"].as_array().expect("a list").len(), 0);
}

#[test]
fn the_wire_hands_over_an_alphabetical_list_so_no_surface_has_to_choose_an_order() {
    let mut session = Session::new();
    // Pinned in an order that disagrees with the answer, and with ids that
    // disagree too - so neither insertion order nor id order can pass by luck.
    pin(&mut session, 1, "u_c", "Zubin");
    pin(&mut session, 2, "u_a", "ayush");
    pin(&mut session, 3, "u_b", "Nandini");

    let reply = party(&session);
    let names: Vec<&str> = reply["partners"]
        .as_array()
        .expect("a list")
        .iter()
        .map(|p| p["name"].as_str().expect("a name"))
        .collect();

    assert_eq!(names, vec!["ayush", "Nandini", "Zubin"]);
    assert_eq!(reply["any"], true);
}

#[test]
fn releasing_somebody_takes_their_row_away() {
    let mut session = Session::new();
    pin(&mut session, 1, "u_a", "Ayush");
    pin(&mut session, 2, "u_b", "Nandini");

    let op = brain_wire::partner_released_op("op-3", AT + 3.0, "u_a").expect("builds");
    record(&mut session, &op);

    let reply = party(&session);
    let names: Vec<&str> = reply["partners"]
        .as_array()
        .expect("a list")
        .iter()
        .map(|p| p["name"].as_str().expect("a name"))
        .collect();
    assert_eq!(names, vec!["Nandini"]);
}

#[test]
fn sharing_can_be_turned_up_and_taken_all_the_way_back() {
    let mut session = Session::new();

    for (n, grain, shares) in [(1, "shape", true), (2, "warmth", true), (3, "nothing", false)] {
        let op = brain_wire::sharing_allowed_op(&format!("op-{n}"), AT + f64::from(n), grain)
            .expect("builds");
        record(&mut session, &op);

        let reply = party(&session);
        assert_eq!(reply["grain"], grain);
        assert_eq!(reply["shares"], shares, "grain {grain} should share: {shares}");
    }
}

/// The two plausible defaults for an unrecognised grain sit on opposite sides
/// of a consent decision - one silently ignores somebody turning sharing on,
/// the other shares a graph nobody asked to share. So there is no default.
#[test]
fn an_unrecognised_grain_is_refused_rather_than_defaulted() {
    let error = brain_wire::sharing_allowed_op("op-1", AT, "everything").expect_err("refuses");
    assert!(error.contains("everything"), "the error should name what was asked for: {error}");

    assert!(brain_wire::sharing_allowed_op("op-1", AT, "").is_err(), "empty is not a grain");
    assert!(brain_wire::sharing_allowed_op("op-1", AT, "Warmth").is_err(), "and it is not lax");
}

#[test]
fn a_partner_without_a_name_is_refused_because_the_roster_sorts_by_name() {
    assert!(brain_wire::partner_pinned_op("op-1", AT, "u_a", "").is_err());
    assert!(
        brain_wire::partner_pinned_op("op-1", AT, "u_a", "   ").is_err(),
        "whitespace is not a name, and it would sort first forever"
    );
    assert!(
        brain_wire::partner_pinned_op("op-1", AT, "", "Ayush").is_err(),
        "and an id is needed"
    );
}

#[test]
fn a_name_is_trimmed_on_the_way_in_so_the_ordering_is_not_decided_by_a_stray_space() {
    let mut session = Session::new();
    let op = brain_wire::partner_pinned_op("op-1", AT, "u_a", "  Ayush  ").expect("builds");
    record(&mut session, &op);

    assert_eq!(party(&session)["partners"][0]["name"], "Ayush");
}

/// ADR-0033 section 1 and section 4, asserted as an absence - which is the half
/// a payload gets wrong quietly. If somebody adds a field here, this fails and
/// they have to go and read why it is not allowed.
#[test]
fn the_reply_carries_no_liveness_and_nothing_that_could_be_compared() {
    let mut session = Session::new();
    pin(&mut session, 1, "u_a", "Ayush");
    pin(&mut session, 2, "u_b", "Nandini");

    let reply = party(&session);
    let row = &reply["partners"][0];

    for forbidden in ["seen", "last_seen", "active", "today", "streak", "since"] {
        assert!(row.get(forbidden).is_none(), "a row must not carry `{forbidden}`");
    }
    for forbidden in ["count", "total", "rank", "size", "cards", "concepts", "mastered"] {
        assert!(row.get(forbidden).is_none(), "a row must not carry `{forbidden}`");
        assert!(reply.get(forbidden).is_none(), "the party must not carry `{forbidden}`");
    }

    assert_eq!(
        row.as_object().expect("an object").len(),
        2,
        "a row is an id and a name. Adding a third field is an ADR, not a patch"
    );
}

/// Uncapped is a decision, not an oversight (ADR-0033 section 2), and the thing
/// that keeps it safe is that length never buys an ordering.
#[test]
fn a_large_party_is_allowed_and_still_has_no_ordering_but_the_alphabet() {
    let mut session = Session::new();
    // Pinned in reverse, so insertion order is exactly wrong.
    for n in (0..40u32).rev() {
        pin(&mut session, n, &format!("u_{n:02}"), &format!("Person {n:02}"));
    }

    let reply = party(&session);
    let names: Vec<String> = reply["partners"]
        .as_array()
        .expect("a list")
        .iter()
        .map(|p| p["name"].as_str().expect("a name").to_owned())
        .collect();

    assert_eq!(names.len(), 40, "there is no cap");
    let mut sorted = names.clone();
    sorted.sort();
    assert_eq!(names, sorted, "and no cap does not buy a rank");
}

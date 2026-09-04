//! The promise, joined to the record.
//!
//! `RoutineSet` has been in the schema since the companion was built and it is
//! a statement of **intent**: the days somebody means to work, the hour, and
//! how long they can give it. The op log is a **record** of what they actually
//! did. Until `kept` existed the two had never been in the same function, so
//! the app could show you your wish and could show you your history and could
//! not tell you whether one had anything to do with the other.
//!
//! This walks the whole path a surface walks - build the op, append it, ask -
//! because the interesting failures are at the joins: a weekday that is local
//! to the reader, a promise that predates the evidence, and a day that is not
//! over yet.

use brain_core::session::Session;
use serde_json::Value;

/// Thursday 1 January 1970 is day 0, so day 4 is a Monday. Working in raw
/// epoch days keeps the weekday arithmetic checkable by hand.
const DAY: f64 = 86_400_000.0;

fn json(raw: &str) -> Value {
    serde_json::from_str(raw).expect("json")
}

fn record(session: &mut Session, op_json: &str) {
    brain_wire::append(session, op_json).expect("the op records");
}

/// A promise, made at midnight on `day`.
fn promise(session: &mut Session, day: f64, days: &str) {
    let op = brain_wire::routine_set_op("op-routine", day * DAY, days, 19, 20)
        .expect("a routine builds");
    record(session, &op);
}

/// Something done at `hours` past midnight UTC on `day`.
fn worked(session: &mut Session, id: &str, day: f64, hours: f64) {
    let at = day * DAY + hours * 3_600_000.0;
    record(
        session,
        &format!(
            r#"{{"id":"op-{id}","at":{at},"kind":{{"op":"capture_saved","capture":"{id}",
               "url":"https://example.com/{id}","title":"Something","kind":"article",
               "content_hash":"","words":900}}}}"#
        ),
    );
}

fn kept(session: &Session, day: f64, offset: i16) -> Value {
    json(&brain_wire::kept(session, day * DAY, offset).expect("the mirror answers"))
}

#[test]
fn nothing_promised_answers_null_rather_than_zero_of_zero() {
    let mut session = Session::new();
    worked(&mut session, "a", 3.0, 12.0);

    assert_eq!(kept(&session, 40.0, 0), Value::Null, "a stranger has broken no promises");

    // And a routine with no days in it cannot be written at all: the boundary
    // refuses it, so "never speak first" stays the *absence* of a routine
    // rather than a promise of nothing that could then be scored.
    let refused = brain_wire::routine_set_op("op-empty", 4.0 * DAY, "", 19, 20)
        .expect_err("a routine with no days must be refused");
    assert!(refused.contains("at least one day"), "unhelpful message: {refused}");
}

#[test]
fn the_weekday_they_never_manage_is_named_so_it_can_be_dropped() {
    let mut session = Session::new();
    promise(&mut session, 0.0, "mon,wed");
    for (n, monday) in [18.0, 25.0, 32.0, 39.0].into_iter().enumerate() {
        worked(&mut session, &format!("m{n}"), monday, 19.0);
    }

    let mirror = kept(&session, 40.0, 0);

    assert_eq!(mirror["asked"], 8, "four Mondays and four Wednesdays");
    assert_eq!(mirror["kept"], 4);
    assert_eq!(mirror["never"], json(r#"["wed"]"#), "the half a reader can act on");

    // The split, not the total. "9 of 15" is a scold; "and never once on a
    // Wednesday" is a fact with an obvious next move.
    assert_eq!(
        mirror["by_day"],
        json(
            r#"[{"day":"mon","asked":4,"kept":4},
                {"day":"wed","asked":4,"kept":0}]"#
        )
    );
}

#[test]
fn a_reader_west_of_utc_is_not_told_they_missed_every_monday() {
    // Seven in the evening at -08:00 is three in the morning on the following
    // UTC day. Against UTC day numbers, every kept Monday scores as a missed
    // one - for everybody in the Americas, silently, forever.
    const OFFSET: i16 = -480;

    let mut session = Session::new();
    promise(&mut session, 0.0, "mon");
    for (n, monday) in [11.0, 18.0, 25.0, 32.0].into_iter().enumerate() {
        worked(&mut session, &format!("m{n}"), monday, 27.0);
    }

    let mirror = kept(&session, 40.0, OFFSET);
    assert_eq!(mirror["asked"], 4);
    assert_eq!(mirror["kept"], 4, "they kept every one of them");
    assert_eq!(mirror["never"], json("[]"));
}

#[test]
fn a_promise_is_not_judged_on_the_day_it_was_made_or_on_a_day_that_is_not_over() {
    // Day 4 is a Monday. Promise "Mondays" on it, in the evening, and the
    // Monday it names has already gone; day 39 is the next Monday and asking
    // at nine in the morning on it must not report a failure.
    let mut session = Session::new();
    promise(&mut session, 4.0, "mon");

    let same_week = kept(&session, 6.0, 0);
    assert_eq!(same_week["asked"], 0, "the Monday it was set on is not one it was missed on");
    assert_eq!(same_week["never"], json("[]"), "and nothing is 'never' after no chances");

    // Day 39 is itself a Monday. Asked at nine in the morning on it, with the
    // evening still ahead, the four Mondays behind it are the only ones that
    // can be judged - counting today would make this five and would tell
    // somebody they had failed at something they still have all day to do.
    let mid_monday = json(
        &brain_wire::kept(&session, 39.0 * DAY + 9.0 * 3_600_000.0, 0)
            .expect("the mirror answers"),
    );
    assert_eq!(mid_monday["asked"], 4, "days 11, 18, 25 and 32 - not the one in progress");
}

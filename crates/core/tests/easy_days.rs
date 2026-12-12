//! Easy days for reviews (ADR-0214), through the public session.
//!
//! A day off said in + Ask carries the offset it was said in, and the review
//! queue keeps reviews off it: what would fall on it is asked the day before.
//! A day off written before that offset existed moves nothing, and the same
//! log gives the same queue on every rebuild.

use brain_core::fsrs::Grade;
use brain_core::ids::{CardId, ConceptId, OpId};
use brain_core::op::{OpKind, PendingOp};
use brain_core::session::Session;
use brain_core::time::{Now, Timestamp};

/// India: a half-hour offset is where local-day arithmetic goes wrong.
const IST: i16 = 330;
const DAY: i64 = 86_400_000;
const MINUTE: i64 = 60_000;

/// Monday 2 November 2026, as days since the epoch.
const MONDAY: i64 = 20_759;

fn at(day: i64, hour: i64, minute: i64) -> Timestamp {
    Timestamp::from_millis(day * DAY + (hour * 60 + minute) * MINUTE - i64::from(IST) * MINUTE)
}

fn card(n: usize) -> CardId {
    CardId::new(format!("card-{n}"))
}

struct Reader {
    session: Session,
    next: u64,
}

impl Reader {
    fn new() -> Self {
        Self { session: Session::new(), next: 0 }
    }

    fn on(&mut self, when: Timestamp, kind: OpKind) {
        self.next += 1;
        self.session
            .record(PendingOp::new(OpId::new(format!("op-{}", self.next)), when, kind))
            .expect("records");
    }

    /// `cards` cards, each first answered *Good* at 8 on Monday morning.
    fn studied(cards: usize) -> Self {
        let mut reader = Self::new();
        for n in 0..cards {
            reader.on(
                at(MONDAY, 7, 0),
                OpKind::CardCreated {
                    card: card(n),
                    concept: ConceptId::new("quant/arithmetic/ratio-proportion"),
                    source: None,
                    prompt: format!("Question {n}"),
                    answer: format!("Answer {n}"),
                },
            );
            reader.on(
                at(MONDAY, 8, 0),
                OpKind::CardReviewed {
                    card: card(n),
                    grade: Grade::Good,
                    took_ms: 4_000,
                    revealed_ms: None,
                    via: None,
                },
            );
        }
        reader
    }

    /// Takes a day off the way + Ask does: the reader's words, read by the
    /// core, and the op it offers written on the tap.
    fn says_off(&mut self, words: &str, now: Timestamp) {
        let offer = self.session.deed(words, Now::at(now), IST).expect("a day off is offered");
        assert!(offer.said.contains("off?"), "{}", offer.said);
        self.on(now, offer.kind);
    }

    /// Every card answered *Good* again on Thursday morning, once it has
    /// come due: a second interval, long enough to be spread.
    fn again(mut self, cards: usize) -> Self {
        for n in 0..cards {
            self.on(
                at(MONDAY + 3, 9, 0),
                OpKind::CardReviewed {
                    card: card(n),
                    grade: Grade::Good,
                    took_ms: 4_000,
                    revealed_ms: None,
                    via: None,
                },
            );
        }
        self
    }

    fn due(&self, now: Timestamp) -> Vec<CardId> {
        self.session
            .due_cards(Now::at(now))
            .into_iter()
            .filter(|c| !c.is_new)
            .map(|c| c.card)
            .collect()
    }

    /// The local day each card first comes due, looked at every hour for
    /// sixty days.
    fn first_due_days(&self, cards: usize) -> Vec<i64> {
        self.first_due_days_from(at(MONDAY, 8, 0), cards)
    }

    fn first_due_days_from(&self, from: Timestamp, cards: usize) -> Vec<i64> {
        (0..cards)
            .map(|n| {
                (0..60 * 24)
                    .map(|h| from.as_millis() + h * 60 * MINUTE)
                    .find(|ms| self.due(Timestamp::from_millis(*ms)).contains(&card(n)))
                    .map(|ms| (ms + i64::from(IST) * MINUTE).div_euclid(DAY))
                    .expect("due within sixty days")
            })
            .collect()
    }
}

#[test]
fn reviews_that_would_fall_on_a_day_off_are_asked_the_day_before() {
    const CARDS: usize = 40;
    let plain = Reader::studied(CARDS);
    let days = plain.first_due_days(CARDS);
    // The model's first interval for Good is a few days: find the day most
    // of them land on, and take it off.
    let busiest = *days
        .iter()
        .max_by_key(|d| (days.iter().filter(|x| x == d).count(), -**d))
        .expect("a day");
    let on_it = days.iter().filter(|d| **d == busiest).count();
    assert!(on_it > 0);

    let mut reader = Reader::studied(CARDS);
    let weekday =
        ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
            [((busiest - MONDAY).rem_euclid(7)) as usize];
    reader.says_off(&format!("I'm off on {weekday}"), at(MONDAY, 9, 0));

    let moved = reader.first_due_days(CARDS);
    assert!(!moved.contains(&busiest), "nothing lands on the day off: {moved:?}");
    for (before, after) in days.iter().zip(&moved) {
        if *before == busiest {
            assert_eq!(*after, busiest - 1, "asked the day before");
        } else {
            assert_eq!(before, after, "a card not on the day off is left where it was");
        }
    }
}

#[test]
fn reviews_due_together_are_spread_over_the_days_around() {
    const CARDS: usize = 120;
    let reader = Reader::studied(CARDS).again(CARDS);
    let days = reader.first_due_days_from(at(MONDAY + 3, 9, 1), CARDS);
    let mut distinct = days.clone();
    distinct.sort_unstable();
    distinct.dedup();
    assert!(distinct.len() >= 3, "one pile, not spread: {distinct:?}");
    for day in &distinct {
        let count = days.iter().filter(|d| *d == day).count();
        assert!(count < CARDS * 2 / 3, "{count} of {CARDS} on day {day}");
    }
}

#[test]
fn a_day_off_written_without_its_offset_moves_no_review() {
    const CARDS: usize = 40;
    let plain = Reader::studied(CARDS).first_due_days(CARDS);
    let mut reader = Reader::studied(CARDS);
    for day in MONDAY..MONDAY + 14 {
        reader.on(
            at(MONDAY, 9, 0),
            OpKind::DayOffSet { date: day, off: true, utc_offset_minutes: None },
        );
    }
    assert_eq!(reader.first_due_days(CARDS), plain);
}

#[test]
fn a_day_off_taken_back_puts_its_reviews_back() {
    const CARDS: usize = 40;
    let plain = Reader::studied(CARDS).first_due_days(CARDS);
    let mut reader = Reader::studied(CARDS);
    reader.says_off("I'm off on Thursday", at(MONDAY, 9, 0));
    reader.on(
        at(MONDAY, 10, 0),
        OpKind::DayOffSet { date: MONDAY + 3, off: false, utc_offset_minutes: Some(IST) },
    );
    assert_eq!(reader.first_due_days(CARDS), plain);
}

#[test]
fn the_same_log_gives_the_same_queue_on_every_rebuild() {
    let mut reader = Reader::studied(60);
    reader.says_off("I'm off on Wednesday", at(MONDAY, 9, 0));
    let ops: Vec<_> = reader.session.log().iter().cloned().collect();
    let mut again = Session::new();
    again.absorb(ops).expect("replays");
    for hour in (0..10 * 24).step_by(5) {
        let now =
            Now::at(Timestamp::from_millis(at(MONDAY, 8, 0).as_millis() + hour * 60 * MINUTE));
        let first: Vec<CardId> =
            reader.session.due_cards(now).into_iter().map(|c| c.card).collect();
        let second: Vec<CardId> = again.due_cards(now).into_iter().map(|c| c.card).collect();
        assert_eq!(first, second, "hour {hour}");
    }
}

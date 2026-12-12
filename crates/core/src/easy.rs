//! Easy days for reviews (ADR-0214): a step after the model, never inside it.
//!
//! FSRS says when a card's recall falls to the target. Two things move that
//! moment by whole days, and nothing else does:
//!
//! - **A spread.** Cards reviewed together with the same interval would all
//!   fall due together and pile onto one day. Each is moved a few days either
//!   way, by its own id and when it was last reviewed - the same day on every
//!   rebuild and every device, and never moved again by anything another card
//!   does. None under three days.
//! - **A day off** (ADR-0203). A review that would fall on a day the reader
//!   took off is asked on the last day before it instead, or the first day
//!   after when the day before has already gone by.
//!
//! The memory model is untouched: a review asked a day early or late is
//! scored by FSRS with the days that really passed (I-11, the reference
//! vectors, still pass). A card whose interval is under two days is never
//! moved.

use std::collections::BTreeMap;

use crate::butler::{local_day, local_instant};
use crate::ids::CardId;
use crate::time::Timestamp;

const DAY_MS: i64 = 86_400_000;

/// An interval shorter than this is never moved, by a spread or a day off: a
/// card still being learned is the one a day matters most to.
const NEVER_MOVED_UNDER: f64 = 2.0;

/// How many days either side of its own day a review may be spread.
///
/// None under three days; one under twenty; then about 5% of the interval,
/// and at least two. Under a month that is two days at most, the plan's
/// limit (2026-12-11, *Easy days for reviews*); Anki's own spread is wider
/// at every length, so this is the cautious end of a well-used range.
pub fn reach(interval_days: f64) -> i64 {
    if interval_days < 3.0 {
        0
    } else if interval_days < 20.0 {
        1
    } else {
        ((interval_days * 0.05).round() as i64).max(2)
    }
}

/// The days a review is spread by: from `-reach` to `reach`, chosen by the
/// card's id and the instant it was last reviewed.
///
/// Its own two facts only, deliberately: a spread that weighed how many
/// other cards fall on each day would move a card already in today's queue
/// as soon as another card was answered.
pub fn spread(card: &CardId, last: Timestamp, reach: i64) -> i64 {
    if reach <= 0 {
        return 0;
    }
    // FNV-1a over the id, the review's instant folded in, then splitmix64's
    // finaliser so neighbouring ids do not land on neighbouring days.
    let mut h: u64 = 0xcbf2_9ce4_8422_2325;
    for byte in card.as_str().bytes() {
        h ^= u64::from(byte);
        h = h.wrapping_mul(0x0100_0000_01b3);
    }
    h ^= last.as_millis() as u64;
    h = (h ^ (h >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
    h = (h ^ (h >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
    h ^= h >> 31;
    let width = 2 * reach as u64 + 1;
    (h % width) as i64 - reach
}

/// When a card is due once easy days have moved it, or `None` when they
/// leave it where the model put it.
///
/// - `natural`: the instant its recall reaches the target, from the model.
/// - `interval`: the model's interval in days, as the review buttons show it.
/// - `off`: the days the reader took off, each with the offset from UTC it
///   was said in, which is what says when that day begins.
pub fn due_at(
    card: &CardId,
    last: Timestamp,
    natural: Timestamp,
    interval: f64,
    off: &BTreeMap<i64, i16>,
) -> Option<Timestamp> {
    if interval < NEVER_MOVED_UNDER {
        return None;
    }
    let days = spread(card, last, reach(interval));
    let spread = Timestamp::from_millis(natural.as_millis() + days * DAY_MS);
    match kept_off(spread, last, off) {
        Some(moved) => Some(moved),
        None if days == 0 => None,
        None => Some(spread),
    }
}

/// When a review due at `due` is asked instead, if `due` falls on a day off:
/// from the start of the last day before the days off, or of the first day
/// after them, whichever is nearer - the day before when they are as near,
/// since a review asked early costs less than one asked late. The day before
/// is not chosen when the card was last reviewed on or after it begins.
fn kept_off(due: Timestamp, last: Timestamp, off: &BTreeMap<i64, i16>) -> Option<Timestamp> {
    let (&day, &offset) = off.iter().find(|(day, offset)| local_day(due, **offset) == **day)?;
    let mut first = day;
    while off.contains_key(&(first - 1)) {
        first -= 1;
    }
    let mut end = day;
    while off.contains_key(&(end + 1)) {
        end += 1;
    }
    let before = local_instant(first - 1, 0, offset);
    let after = local_instant(end + 1, 0, offset);
    let early = day - (first - 1);
    let late = end + 1 - day;
    if before > last && early <= late {
        Some(before)
    } else {
        Some(after)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const IST: i16 = 330;

    /// Monday 14 December 2026.
    fn monday() -> i64 {
        crate::dates::civil_day(2026, 12, 14).expect("a day")
    }

    fn at(day: i64, minutes: i64) -> Timestamp {
        local_instant(day, minutes, IST)
    }

    fn card(n: usize) -> CardId {
        CardId::new(format!("card-{n}"))
    }

    fn off(days: &[i64]) -> BTreeMap<i64, i16> {
        days.iter().map(|d| (*d, IST)).collect()
    }

    fn plus_days(t: Timestamp, days: f64) -> Timestamp {
        Timestamp::from_millis(t.as_millis() + (days * DAY_MS as f64) as i64)
    }

    /// Where a card lands, as a local day: moved, or the model's own.
    fn lands(n: usize, last: Timestamp, interval: f64, off: &BTreeMap<i64, i16>) -> i64 {
        let natural = plus_days(last, interval);
        local_day(due_at(&card(n), last, natural, interval, off).unwrap_or(natural), IST)
    }

    #[test]
    fn the_reach_is_none_under_three_days_and_two_at_most_under_a_month() {
        assert_eq!(reach(1.0), 0);
        assert_eq!(reach(2.9), 0);
        assert_eq!(reach(3.0), 1);
        assert_eq!(reach(19.9), 1);
        assert_eq!(reach(20.0), 2);
        assert_eq!(reach(29.9), 2);
        assert_eq!(reach(60.0), 3);
        assert_eq!(reach(365.0), 18);
        for n in 0..500 {
            for interval in [3.0, 10.0, 25.0, 100.0] {
                let r = reach(interval);
                let days = spread(&card(n), at(monday(), 600), r);
                assert!((-r..=r).contains(&days), "{days} outside {r}");
            }
        }
    }

    #[test]
    fn a_short_interval_is_never_moved_not_even_off_a_day_off() {
        let last = at(monday(), 20 * 60);
        // Due Tuesday evening, and Tuesday is off: still Tuesday.
        let off = off(&[monday() + 1]);
        for n in 0..200 {
            let natural = plus_days(last, 1.0);
            assert_eq!(due_at(&card(n), last, natural, 1.0, &off), None);
            assert_eq!(due_at(&card(n), last, plus_days(last, 1.9), 1.9, &off), None);
        }
    }

    #[test]
    fn reviews_due_together_spread_over_the_days_around_theirs() {
        let last = at(monday(), 9 * 60);
        let none = BTreeMap::new();
        let mut days: BTreeMap<i64, usize> = BTreeMap::new();
        for n in 0..600 {
            *days.entry(lands(n, last, 10.0, &none)).or_default() += 1;
        }
        let ten = monday() + 10;
        assert_eq!(days.keys().copied().collect::<Vec<_>>(), vec![ten - 1, ten, ten + 1]);
        for (day, count) in &days {
            assert!(*count > 150, "day {day} has {count} of 600: not spread");
        }
    }

    #[test]
    fn no_review_lands_on_a_day_off() {
        // Saturday and Sunday off, and the Friday after.
        let sat = monday() + 5;
        let days_off = off(&[sat, sat + 1, monday() + 11]);
        for n in 0..400 {
            for interval in [2.0, 3.0, 4.5, 6.0, 9.0, 12.0, 26.0] {
                for hour in [0, 7, 13, 23] {
                    let last = at(monday() + (n % 4) as i64, hour * 60 + 10);
                    let day = lands(n, last, interval, &days_off);
                    assert!(!days_off.contains_key(&day), "card {n}, {interval} days: {day}");
                }
            }
        }
    }

    #[test]
    fn a_review_due_on_a_day_off_comes_the_day_before_from_its_start() {
        let last = at(monday(), 18 * 60);
        // Two days on: Wednesday 6 pm, and Wednesday is off.
        let natural = plus_days(last, 2.0);
        let moved = due_at(&card(1), last, natural, 2.0, &off(&[monday() + 2]));
        assert_eq!(moved, Some(at(monday() + 1, 0)), "from the start of Tuesday");
    }

    #[test]
    fn when_the_day_before_has_gone_by_it_comes_the_day_after() {
        // Reviewed Friday night, due Sunday; Saturday and Sunday are off, and
        // the day before them is the Friday it was reviewed on.
        let fri = monday() + 4;
        let last = at(fri, 22 * 60);
        let natural = plus_days(last, 2.0);
        let moved = due_at(&card(1), last, natural, 2.0, &off(&[fri + 1, fri + 2]));
        assert_eq!(moved, Some(at(fri + 3, 0)), "Monday, first thing");
    }

    #[test]
    fn a_long_holiday_sends_each_review_to_its_nearer_edge() {
        // A week off, Monday 21 to Sunday 27; reviews were done on the 14th.
        let start = monday() + 7;
        let week: Vec<i64> = (start..start + 7).collect();
        let off = off(&week);
        let last = at(monday(), 600);
        // Due Tuesday the 22nd: two days in, so the Sunday before.
        let tue = due_at(&card(1), last, at(start + 1, 600), 2.0, &off);
        assert_eq!(tue, Some(at(start - 1, 0)));
        // Due Saturday the 26th: nearer the Monday after.
        let sat = due_at(&card(1), last, at(start + 5, 600), 2.0, &off);
        assert_eq!(sat, Some(at(start + 7, 0)));
    }

    #[test]
    fn the_same_card_lands_on_the_same_day_every_time() {
        let off = off(&[monday() + 9]);
        let last = at(monday(), 7 * 60 + 3);
        let first: Vec<i64> = (0..300).map(|n| lands(n, last, 9.3, &off)).collect();
        let again: Vec<i64> = (0..300).map(|n| lands(n, last, 9.3, &off)).collect();
        assert_eq!(first, again);
        // Reviewed again, the same card spreads afresh.
        let later = at(monday(), 7 * 60 + 4);
        let moved: Vec<i64> = (0..300).map(|n| lands(n, later, 9.3, &off)).collect();
        assert_ne!(first, moved);
    }

    #[test]
    fn a_day_off_said_before_it_carried_its_zone_moves_nothing() {
        // The queue is given only days off with a zone; with none, a spread
        // still applies and a day off does not.
        let last = at(monday(), 600);
        let none = BTreeMap::new();
        assert_eq!(due_at(&card(1), last, plus_days(last, 2.0), 2.0, &none), None);
    }
}

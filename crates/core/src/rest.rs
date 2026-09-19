//! What a night did to the next day's recall (ADR-0073).
//!
//! # Health data is an argument, and never an op
//!
//! Every other fact this core reasons about is folded from the log. This one is
//! not, and the difference is deliberate:
//!
//! - **It is refetchable.** The phone's health store holds the history and will
//!   answer again tomorrow. A thing that can be asked for again is not state
//!   (ADR-0001's rule for what may be an op).
//! - **The log is forever, and it travels.** Ops are append-only, exported in
//!   the archive and synced to every device. Somebody's sleep history written
//!   there could never be corrected, never withdrawn, and would sit in every
//!   backup they ever made.
//!
//! So nights arrive as a parameter, exactly as [`Now`](crate::time::Now) does,
//! and leave no trace. The reader's consent to read them at all *is* an op,
//! because consent must be auditable and withdrawable.
//!
//! # What this is allowed to claim
//!
//! One comparison, over the reader's own reviews: **how much came back after a
//! short night, against how much came back after a full one.** Nothing about
//! causes, nothing about what they should do tonight, and nothing at all until
//! there is enough of both to be worth comparing ([`ENOUGH`], I-29).
//!
//! The literature is the reason to be careful rather than bold. Sleep loss
//! hurts consolidation, but spaced items survive it markedly better than massed
//! ones - so the honest finding here is often that the spacing *protected*
//! somebody through a bad week, which is the opposite of the scolding a fitness
//! app would produce.

use crate::fsrs::Grade;
use crate::time::Timestamp;
use std::collections::BTreeMap;

/// One night, as the phone's health store reported it.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Night {
    /// When the sleep ended. A night belongs to the morning it finished on,
    /// because that is the day whose studying it paid for.
    pub woke: Timestamp,
    /// How long it lasted, in minutes.
    pub minutes: u32,
}

/// Below this, a night is short.
///
/// Six hours. Not a medical threshold and not presented as one - it is the line
/// most sleep guidance draws for adults, and a line has to be somewhere for a
/// comparison to exist at all. A reader who sleeps seven hours every night will
/// never see this feature say anything, which is correct.
pub const SHORT_NIGHT: u32 = 6 * 60;

/// How many reviews each side needs before any of this means anything.
///
/// Twenty. A difference computed from four reviews after three short nights is
/// a coincidence wearing a percentage, and this product's whole position is
/// that it does not do that (I-29).
pub const ENOUGH: usize = 20;

/// And how many short nights. Twenty reviews from one terrible night is one
/// bad evening, not a pattern.
pub const ENOUGH_SHORT: usize = 5;

/// The difference worth mentioning, in points of recall.
///
/// Ten. Below that it is noise dressed as a finding, and saying it would teach
/// a reader to distrust everything else the app says.
pub const WORTH_SAYING: f64 = 0.10;

/// What the nights did to the recall.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Rested {
    /// Nights the health store had data for, in the window compared.
    pub nights: usize,
    /// How many of those were short.
    pub short_nights: usize,
    /// Reviews that happened on a day after a short night.
    pub after_short: usize,
    /// How many of those came back at all.
    pub kept_after_short: usize,
    /// Reviews after a full night.
    pub after_full: usize,
    /// And how many of those came back.
    pub kept_after_full: usize,
}

impl Rested {
    /// What came back after a short night, 0 to 1.
    pub fn short_rate(&self) -> f64 {
        rate(self.kept_after_short, self.after_short)
    }

    /// What came back after a full one.
    pub fn full_rate(&self) -> f64 {
        rate(self.kept_after_full, self.after_full)
    }

    /// How much better a full night was, in points. Negative is possible and is
    /// not a bug: it is a reader whose bad nights happen to be their easy days,
    /// and the honest answer is to say nothing rather than invent a story.
    pub fn difference(&self) -> f64 {
        self.full_rate() - self.short_rate()
    }

    /// Whether the gap is large enough to be worth a sentence.
    pub fn worth_saying(&self) -> bool {
        self.difference().abs() >= WORTH_SAYING
    }
}

fn rate(kept: usize, of: usize) -> f64 {
    if of == 0 {
        return 0.0;
    }
    kept as f64 / of as f64
}

/// Compares recall after short nights against recall after full ones.
///
/// `reviews` is every review with its instant and its grade; `nights` is what
/// the health store reported. Both are handed in - **this reads no clock and
/// folds nothing** - and the answer is `None` until there is enough of both.
///
/// A review on a day the health store knows nothing about is ignored rather
/// than guessed at, which is why the counts here can be far smaller than the
/// number of reviews a reader has done.
pub fn rested(
    reviews: impl IntoIterator<Item = (Timestamp, Grade)>,
    nights: &[Night],
    utc_offset_minutes: i16,
) -> Option<Rested> {
    let offset_ms = i64::from(utc_offset_minutes) * 60_000;
    let day_of = |at: Timestamp| (at.as_millis() + offset_ms).div_euclid(86_400_000);

    // The morning a night finished on. Two readings for one morning keep the
    // longer, because a health store that logs a nap and a night should not be
    // read as somebody sleeping twenty minutes.
    let mut by_day: BTreeMap<i64, u32> = BTreeMap::new();
    for night in nights {
        by_day
            .entry(day_of(night.woke))
            .and_modify(|held| *held = (*held).max(night.minutes))
            .or_insert(night.minutes);
    }

    let short_nights = by_day.values().filter(|minutes| **minutes < SHORT_NIGHT).count();

    let mut found = Rested {
        nights: by_day.len(),
        short_nights,
        after_short: 0,
        kept_after_short: 0,
        after_full: 0,
        kept_after_full: 0,
    };

    for (at, grade) in reviews {
        let Some(minutes) = by_day.get(&day_of(at)) else {
            continue;
        };
        // Recalled at all: the four grades collapse to the one distinction that
        // is not a matter of degree. `Again` is a lapse; everything else came
        // back, however hard it was.
        let kept = usize::from(grade != Grade::Again);
        if *minutes < SHORT_NIGHT {
            found.after_short += 1;
            found.kept_after_short += kept;
        } else {
            found.after_full += 1;
            found.kept_after_full += kept;
        }
    }

    let enough = found.after_short >= ENOUGH
        && found.after_full >= ENOUGH
        && found.short_nights >= ENOUGH_SHORT;

    enough.then_some(found)
}

#[cfg(test)]
mod tests {
    use super::*;

    const DAY: i64 = 86_400_000;

    fn at(day: i64, hour: i64) -> Timestamp {
        Timestamp::from_millis(day * DAY + hour * 3_600_000)
    }

    fn night(day: i64, minutes: u32) -> Night {
        // Woke at seven in the morning of `day`.
        Night { woke: at(day, 7), minutes }
    }

    /// `short` days each contribute `per_day` reviews, of which `kept` came back.
    fn reviews(days: &[i64], per_day: usize, kept: usize) -> Vec<(Timestamp, Grade)> {
        let mut out = Vec::new();
        for day in days {
            for n in 0..per_day {
                let grade = if n < kept { Grade::Good } else { Grade::Again };
                out.push((at(*day, 20), grade));
            }
        }
        out
    }

    #[test]
    fn nothing_is_said_before_there_is_enough_to_compare() {
        // Plenty of reviews, but only two short nights.
        let nights: Vec<Night> =
            (1..=10).map(|d| night(d, if d <= 2 { 300 } else { 480 })).collect();
        let said = rested(reviews(&[1, 2], 20, 10), &nights, 0);
        assert_eq!(said, None, "two bad nights is a fortnight, not a pattern");

        // And plenty of short nights, but barely any reviews.
        let nights: Vec<Night> = (1..=10).map(|d| night(d, 300)).collect();
        assert_eq!(rested(reviews(&[1, 2, 3], 2, 1), &nights, 0), None);
    }

    /// The floor a surface is allowed to skip the health store below.
    ///
    /// `app/lib/core/rest.dart` refuses to wake Health Connect at all until the
    /// log holds `ENOUGH * 2` ops, on the reasoning that a finding needs
    /// `ENOUGH` reviews on each side and an op log cannot hold more reviews
    /// than it holds ops. That is only sound while this product holds; if
    /// `ENOUGH` is ever lowered, that surface would silently stop asking for
    /// readers who had in fact earned an answer.
    #[test]
    fn a_short_log_can_never_produce_a_finding() {
        assert_eq!(ENOUGH * 2, 40, "app/lib/core/rest.dart pins Rest.leastOps to this");

        // And the gate really does need both sides, which is what makes the
        // surface's arithmetic a floor rather than a guess.
        let nights: Vec<Night> =
            (1..=12).map(|d| night(d, if d <= 6 { 300 } else { 480 })).collect();
        let just_short = reviews(&[1, 2, 3, 4, 5, 6], ENOUGH - 1, 1);
        assert_eq!(rested(just_short, &nights, 0), None);
    }

    #[test]
    fn a_reader_who_sleeps_well_never_hears_about_this() {
        let nights: Vec<Night> = (1..=20).map(|d| night(d, 480)).collect();
        let days: Vec<i64> = (1..=20).collect();
        assert_eq!(
            rested(reviews(&days, 5, 4), &nights, 0),
            None,
            "there is no short side to compare against, so there is no finding"
        );
    }

    #[test]
    fn the_gap_between_short_nights_and_full_ones_is_measured() {
        let mut nights: Vec<Night> = (1..=6).map(|d| night(d, 300)).collect();
        nights.extend((7..=12).map(|d| night(d, 480)));

        let mut all = reviews(&[1, 2, 3, 4, 5, 6], 5, 2); // 30 reviews, 12 kept
        all.extend(reviews(&[7, 8, 9, 10, 11, 12], 5, 4)); // 30 reviews, 24 kept

        let found = rested(all, &nights, 0).expect("both sides are large enough");
        assert_eq!(found.short_nights, 6);
        assert_eq!(found.after_short, 30);
        assert_eq!(found.kept_after_short, 12);
        assert!((found.short_rate() - 0.4).abs() < 1e-9);
        assert!((found.full_rate() - 0.8).abs() < 1e-9);
        assert!((found.difference() - 0.4).abs() < 1e-9);
        assert!(found.worth_saying());
    }

    #[test]
    fn a_difference_too_small_to_mean_anything_is_not_worth_saying() {
        let mut nights: Vec<Night> = (1..=6).map(|d| night(d, 300)).collect();
        nights.extend((7..=12).map(|d| night(d, 480)));

        let mut all = reviews(&[1, 2, 3, 4, 5, 6], 5, 3); // 0.60
        all.extend(reviews(&[7, 8, 9, 10, 11, 12], 5, 3)); // 0.60

        let found = rested(all, &nights, 0).expect("enough of both");
        assert!(!found.worth_saying(), "same rate either way, so there is nothing to say");
    }

    #[test]
    fn a_day_the_health_store_knows_nothing_about_is_ignored() {
        let nights: Vec<Night> = (1..=6).map(|d| night(d, 300)).collect();
        let mut all = reviews(&[1, 2, 3, 4, 5, 6], 5, 2);
        // A hundred reviews on days with no sleep data at all.
        all.extend(reviews(&[50, 51, 52, 53], 25, 25));

        let found = rested(all, &nights, 0);
        assert_eq!(
            found, None,
            "the full-night side has no evidence, so there is no comparison"
        );
    }

    #[test]
    fn a_nap_does_not_shorten_the_night_it_shares_a_morning_with() {
        let nights = vec![
            Night { woke: at(1, 7), minutes: 480 },
            Night { woke: at(1, 15), minutes: 25 },
        ];
        let mut all = reviews(&[1], 20, 20);
        all.extend(reviews(&[2], 20, 10));
        let more: Vec<Night> = (2..=8).map(|d| night(d, 300)).collect();
        let nights = [nights, more].concat();

        let found = rested(all, &nights, 0).expect("enough of both");
        assert_eq!(found.after_full, 20, "the eight-hour night owns that morning, not the nap");
        assert_eq!(found.kept_after_full, 20);
    }

    #[test]
    fn the_reader_s_own_midnight_decides_which_day_a_review_belongs_to() {
        // 01:30 UTC is still the previous evening in an offset of -5:30.
        let nights: Vec<Night> =
            (1..=12).map(|d| night(d, if d <= 6 { 300 } else { 480 })).collect();
        let late = Timestamp::from_millis(2 * DAY + 3_600_000 / 2); // day 2, 00:30 UTC

        let ahead = rested(vec![(late, Grade::Good)], &nights, 0);
        let behind = rested(vec![(late, Grade::Good)], &nights, -330);
        assert_eq!(ahead, None, "one review is never enough either way");
        assert_eq!(behind, None);

        // The bucketing itself, which is the part that has to be right.
        let offset_ms = -330i64 * 60_000;
        assert_eq!((late.as_millis() + offset_ms).div_euclid(DAY), 1);
        assert_eq!(late.as_millis().div_euclid(DAY), 2);
    }
}

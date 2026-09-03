//! Metering - what has been spent, so a tier can mean something.
//!
//! `AiCallMade` has been in the schema since v1 and nothing has ever written
//! it, read it, or checked a quota against it. This is the reader. It is a
//! plain fold: calls and tokens, by purpose, by day, over a rolling window.
//!
//! # Why the allowance is an argument and not an op
//!
//! **The op log is client-writable by design.** Every surface appends to it and
//! the server merges what it is given, which is what makes the whole thing work
//! offline and sync without a coordinator. It also means a `TierChanged` op
//! would be a free upgrade for anybody who read the schema, so entitlement is
//! the one fact about a reader the reader must not be able to assert - it lives
//! server-side and is checked there (ADR-0022).
//!
//! So this projection counts and never judges. [`Meter::spent`] is a fold over
//! the log; [`Meter::within`] takes the allowance as an argument, because the
//! allowance comes from somewhere this crate cannot see.
//!
//! # What it is honestly for
//!
//! Not billing. The server is the enforcement point and always will be, because
//! a client that meters itself is a client that can be patched. This is here so
//! that the *app* can tell somebody where they are before it makes a call that
//! will be refused - which is the difference between "that did not work" and
//! "you have used your twenty explanations this month".
//!
//! See ADR-0030.

use crate::op::{AiPurpose, Op, OpKind};
use crate::projection::Projection;
use crate::time::{Now, Timestamp};
use std::collections::BTreeMap;

/// Milliseconds in a day.
const DAY_MS: i64 = 86_400_000;

/// How many days of history are kept.
///
/// Thirty-one, so a calendar month's window always fits whichever month it is.
/// Older days are dropped on the fold rather than kept and filtered, so a log
/// spanning years costs thirty-one entries per purpose rather than growing
/// without limit - the same shape the companion's hour-of-day tally uses.
pub const WINDOW_DAYS: i64 = 31;

/// What one purpose cost on one day.
#[derive(Clone, Copy, Default, PartialEq, Eq, Debug)]
pub struct Spend {
    /// How many calls.
    pub calls: u32,
    /// Tokens sent.
    pub tokens_in: u64,
    /// Tokens returned.
    pub tokens_out: u64,
}

impl Spend {
    fn plus(mut self, other: Spend) -> Spend {
        self.calls = self.calls.saturating_add(other.calls);
        self.tokens_in = self.tokens_in.saturating_add(other.tokens_in);
        self.tokens_out = self.tokens_out.saturating_add(other.tokens_out);
        self
    }

    /// Every token, either direction.
    pub fn tokens(self) -> u64 {
        self.tokens_in.saturating_add(self.tokens_out)
    }
}

/// What has been spent on models, by purpose, over a rolling month.
#[derive(Clone, Default, Debug)]
pub struct Meter {
    /// (day number, purpose) -> spend. Trimmed to [`WINDOW_DAYS`] on the fold.
    by_day: BTreeMap<(i64, AiPurpose), Spend>,
    /// Calls ever made, for a surface that wants a lifetime figure without
    /// keeping a lifetime of days.
    ever: u32,
    /// The newest day seen, so trimming has something to trim against without
    /// a clock. A projection may not read one (I-4).
    newest: Option<i64>,
}

impl Projection for Meter {
    fn apply(&mut self, op: &Op) {
        let OpKind::AiCallMade { purpose, tokens_in, tokens_out } = &op.kind else {
            return;
        };

        let day = op.at.as_millis().div_euclid(DAY_MS);
        self.ever = self.ever.saturating_add(1);
        let entry = self.by_day.entry((day, *purpose)).or_default();
        *entry = entry.plus(Spend {
            calls: 1,
            tokens_in: u64::from(*tokens_in),
            tokens_out: u64::from(*tokens_out),
        });

        // Trim against the newest day in the log rather than against `now`,
        // which a projection cannot see. Ops may arrive out of wall-clock order
        // (I-13), so the horizon only ever moves forward - an old op arriving
        // late must not throw away a month of newer history.
        let newest = self.newest.map_or(day, |seen| seen.max(day));
        self.newest = Some(newest);
        self.by_day.retain(|(held, _), _| *held > newest - WINDOW_DAYS);
    }
}

impl Meter {
    /// What has been spent on `purpose` in the `days` before `now`.
    pub fn spent(&self, purpose: AiPurpose, now: Now, days: i64) -> Spend {
        let today = now.instant().as_millis().div_euclid(DAY_MS);
        self.by_day
            .iter()
            .filter(|((day, held), _)| *held == purpose && *day > today - days)
            .fold(Spend::default(), |sum, (_, spend)| sum.plus(*spend))
    }

    /// What has been spent across every purpose in the `days` before `now`.
    pub fn spent_overall(&self, now: Now, days: i64) -> Spend {
        let today = now.instant().as_millis().div_euclid(DAY_MS);
        self.by_day
            .iter()
            .filter(|((day, _), _)| *day > today - days)
            .fold(Spend::default(), |sum, (_, spend)| sum.plus(*spend))
    }

    /// Whether another call of this purpose would stay inside `allowance`.
    ///
    /// `allowance` is a number of calls per [`WINDOW_DAYS`], and it comes from
    /// the server. `None` means unmetered, which is what every purpose is for a
    /// paid account and what the on-device half of the product is for
    /// everybody - **nothing about the learning is metered**, because nothing
    /// about the learning costs anything per user (ADR-0017 §6).
    pub fn within(&self, purpose: AiPurpose, now: Now, allowance: Option<u32>) -> bool {
        let Some(cap) = allowance else {
            return true;
        };
        self.spent(purpose, now, WINDOW_DAYS).calls < cap
    }

    /// How many calls of this purpose are left, for a surface that would rather
    /// say so before somebody presses the button.
    pub fn remaining(
        &self,
        purpose: AiPurpose,
        now: Now,
        allowance: Option<u32>,
    ) -> Option<u32> {
        allowance.map(|cap| cap.saturating_sub(self.spent(purpose, now, WINDOW_DAYS).calls))
    }

    /// Calls ever made, across every purpose and every day, including days that
    /// have fallen out of the window.
    pub fn ever(&self) -> u32 {
        self.ever
    }

    /// The op to write when a call has been made.
    ///
    /// Here rather than at a call site so that the shape of a metering op is
    /// decided once. A surface that forgot to write one would meter nothing and
    /// nothing would fail, which is the quietest kind of bug this system can
    /// have - so the constructor lives next to the reader that depends on it.
    pub fn record(purpose: AiPurpose, tokens_in: u32, tokens_out: u32) -> OpKind {
        OpKind::AiCallMade { purpose, tokens_in, tokens_out }
    }

    /// When the oldest day still held began, for a surface showing a window.
    pub fn window_opened(&self) -> Option<Timestamp> {
        self.by_day.keys().next().map(|(day, _)| Timestamp::from_millis(day * DAY_MS))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::PendingOp;

    fn op(day: i64, purpose: AiPurpose, n: u64) -> Op {
        PendingOp::new(
            OpId::new(format!("op-{n}")),
            Timestamp::from_millis(day * DAY_MS),
            OpKind::AiCallMade { purpose, tokens_in: 100, tokens_out: 50 },
        )
        .commit(Seq::new(n))
    }

    fn now(day: i64) -> Now {
        Now::at(Timestamp::from_millis(day * DAY_MS))
    }

    #[test]
    fn an_empty_log_has_spent_nothing_and_is_inside_every_allowance() {
        let meter = Meter::default();
        assert_eq!(meter.spent(AiPurpose::ExplainDeeper, now(0), 31), Spend::default());
        assert!(meter.within(AiPurpose::ExplainDeeper, now(0), Some(1)));
        assert_eq!(meter.remaining(AiPurpose::ExplainDeeper, now(0), Some(20)), Some(20));
    }

    #[test]
    fn calls_are_counted_by_purpose_and_never_pooled() {
        // A free tier is per purpose. Twenty explanations and twenty card
        // drafts are two allowances, and pooling them would let one exhaust
        // the other.
        let ops = [
            op(0, AiPurpose::ExplainDeeper, 1),
            op(0, AiPurpose::ExplainDeeper, 2),
            op(0, AiPurpose::GenerateCards, 3),
        ];
        let meter = Meter::rebuild(ops.iter());

        assert_eq!(meter.spent(AiPurpose::ExplainDeeper, now(0), 31).calls, 2);
        assert_eq!(meter.spent(AiPurpose::GenerateCards, now(0), 31).calls, 1);
        assert_eq!(meter.spent(AiPurpose::Summarise, now(0), 31).calls, 0);
        assert_eq!(meter.spent_overall(now(0), 31).calls, 3);
        assert_eq!(meter.spent_overall(now(0), 31).tokens(), 450);
    }

    #[test]
    fn an_allowance_of_none_is_unmetered() {
        // The on-device half of the product, and every purpose on a paid
        // account. Nothing about the learning is metered because nothing about
        // it costs anything per user.
        let ops: Vec<Op> = (1..500).map(|n| op(0, AiPurpose::Companion, n)).collect();
        let meter = Meter::rebuild(ops.iter());

        assert!(meter.within(AiPurpose::Companion, now(0), None));
        assert_eq!(meter.remaining(AiPurpose::Companion, now(0), None), None);
    }

    #[test]
    fn a_cap_is_reached_and_then_holds() {
        let ops: Vec<Op> = (1..=5).map(|n| op(0, AiPurpose::ExplainDeeper, n)).collect();
        let meter = Meter::rebuild(ops.iter());

        assert!(!meter.within(AiPurpose::ExplainDeeper, now(0), Some(5)));
        assert!(meter.within(AiPurpose::ExplainDeeper, now(0), Some(6)));
        assert_eq!(meter.remaining(AiPurpose::ExplainDeeper, now(0), Some(5)), Some(0));
    }

    #[test]
    fn spending_falls_out_of_the_window_as_the_month_moves() {
        let ops: Vec<Op> = (1..=5).map(|n| op(0, AiPurpose::ExplainDeeper, n)).collect();
        let meter = Meter::rebuild(ops.iter());

        assert_eq!(meter.spent(AiPurpose::ExplainDeeper, now(0), WINDOW_DAYS).calls, 5);
        assert_eq!(meter.spent(AiPurpose::ExplainDeeper, now(40), WINDOW_DAYS).calls, 0);
        assert!(meter.within(AiPurpose::ExplainDeeper, now(40), Some(1)));
    }

    #[test]
    fn the_window_does_not_grow_with_the_log() {
        // Five years of daily calls. The fold trims as it goes, so this is
        // thirty-one entries and not eighteen hundred.
        let ops: Vec<Op> =
            (0..1_800).map(|n| op(n, AiPurpose::Companion, n as u64 + 1)).collect();
        let meter = Meter::rebuild(ops.iter());

        assert!(meter.by_day.len() <= WINDOW_DAYS as usize, "held {}", meter.by_day.len());
        assert_eq!(meter.ever(), 1_800, "the lifetime count survives the trimming");
    }

    #[test]
    fn an_old_op_arriving_late_does_not_throw_away_newer_history() {
        // I-13. Ops may arrive out of wall-clock order after a merge, and a
        // trim against the *arriving* op rather than the newest one seen would
        // wipe a month of spending every time a stale device synced.
        let mut ops: Vec<Op> = (1..=5).map(|n| op(100, AiPurpose::ExplainDeeper, n)).collect();
        ops.push(op(0, AiPurpose::ExplainDeeper, 6));
        let meter = Meter::rebuild(ops.iter());

        assert_eq!(meter.spent(AiPurpose::ExplainDeeper, now(100), WINDOW_DAYS).calls, 5);
    }

    #[test]
    fn rebuilding_twice_gives_the_same_answer() {
        // I-2.
        let ops: Vec<Op> = (1..=40).map(|n| op(n as i64, AiPurpose::Tag, n)).collect();
        let once = Meter::rebuild(ops.iter());
        let twice = Meter::rebuild(ops.iter());

        assert_eq!(once.spent_overall(now(40), 31), twice.spent_overall(now(40), 31));
        assert_eq!(once.ever(), twice.ever());
    }
}

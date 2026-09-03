//! Time, held at arm's length.
//!
//! The core never reads a clock. `SystemTime` and `Instant` are denied by
//! `clippy.toml`, and this module is the only sanctioned way time enters.
//!
//! The reason is invariant I-4: replaying the same op log twice must produce
//! byte-identical projections. A single `SystemTime::now()` inside a projection
//! makes that false, and the symptom - mastery scores that drift between
//! rebuilds - shows up weeks after the mistake, far from its cause.
//!
//! So the split is:
//!
//! - A **Projection** folds ops. It cannot observe time; ops carry their own.
//! - A **Query** reads a projection and takes [`Now`] as an argument.
//!
//! Because [`Now`] can only be built by a surface calling [`Now::at`], time
//! cannot leak into a projection by accident. See ADR-0005.

use serde::{Deserialize, Serialize};
use std::fmt;

/// Milliseconds since the Unix epoch, UTC.
///
/// Signed, so pre-epoch values are representable rather than wrapping. Chosen
/// over floating seconds because equality and ordering need to be exact for
/// replay determinism.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash, Debug, Serialize, Deserialize)]
#[serde(transparent)]
pub struct Timestamp(i64);

impl Timestamp {
    /// The Unix epoch.
    pub const EPOCH: Timestamp = Timestamp(0);

    /// Wraps a millisecond count.
    pub const fn from_millis(millis: i64) -> Self {
        Self(millis)
    }

    /// The millisecond count.
    pub const fn as_millis(self) -> i64 {
        self.0
    }

    /// Whole and fractional days from `self` to `later`.
    ///
    /// Negative when `later` precedes `self`. Scheduling works in days because
    /// that is the unit the memory model is fitted in.
    pub fn days_until(self, later: Timestamp) -> f64 {
        const MILLIS_PER_DAY: f64 = 86_400_000.0;
        (later.0 - self.0) as f64 / MILLIS_PER_DAY
    }

    /// The instant `days` after `self`, rounded to the nearest millisecond.
    ///
    /// Saturates rather than wrapping, so an absurd interval produces a date
    /// far in the future instead of one in the past.
    pub fn plus_days(self, days: f64) -> Timestamp {
        const MILLIS_PER_DAY: f64 = 86_400_000.0;
        let delta = (days * MILLIS_PER_DAY).round();
        if !delta.is_finite() {
            return Timestamp(i64::MAX);
        }
        Timestamp(self.0.saturating_add(delta as i64))
    }
}

impl fmt::Display for Timestamp {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}ms", self.0)
    }
}

/// The current instant, supplied by a surface.
///
/// This type exists so that "needs the clock" is visible in a function
/// signature. A function taking [`Now`] is a Query and may not be called during
/// replay; a function without it is a Projection and is pure.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug)]
pub struct Now(Timestamp);

impl Now {
    /// Builds a `Now` from a timestamp read at the edge of the system.
    ///
    /// Only surfaces call this - the extension, the app, the server request
    /// handler. Never a projection, and never anything under `projection/`.
    pub const fn at(instant: Timestamp) -> Self {
        Self(instant)
    }

    /// The instant this represents.
    pub const fn instant(self) -> Timestamp {
        self.0
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn days_between_timestamps_is_exact_for_whole_days() {
        let start = Timestamp::from_millis(0);
        let later = Timestamp::from_millis(86_400_000 * 3);
        assert_eq!(start.days_until(later), 3.0);
    }

    #[test]
    fn days_until_is_negative_going_backwards() {
        let start = Timestamp::from_millis(86_400_000);
        assert_eq!(start.days_until(Timestamp::EPOCH), -1.0);
    }

    #[test]
    fn plus_days_round_trips() {
        let start = Timestamp::from_millis(1_700_000_000_000);
        let later = start.plus_days(12.5);
        assert!((start.days_until(later) - 12.5).abs() < 1e-6);
    }

    #[test]
    fn plus_days_saturates_instead_of_wrapping() {
        let start = Timestamp::from_millis(i64::MAX - 10);
        assert_eq!(start.plus_days(365.0), Timestamp::from_millis(i64::MAX));
    }

    #[test]
    fn plus_days_survives_non_finite_input() {
        let start = Timestamp::from_millis(0);
        assert_eq!(start.plus_days(f64::INFINITY), Timestamp::from_millis(i64::MAX));
        assert_eq!(start.plus_days(f64::NAN), Timestamp::from_millis(i64::MAX));
    }
}

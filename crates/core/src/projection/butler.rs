//! Ward, the butler: how the reader wants it to be, what they told it, and
//! what it sent (ADR-0138).
//!
//! A fold of three ops and of the reviews, so the look-back can name what was
//! reviewed today. What Ward *says* is a Query (`crate::butler`), because it
//! needs the clock; this keeps only what the log says.

use crate::ids::CardId;
use crate::op::{Mood, NudgeKind, Op, OpKind};
use crate::projection::Projection;
use crate::time::Timestamp;

/// What the butler is called until the reader renames it: the product's own
/// name, Saekhi (ADR-0144). It was `Ward` from 25 to 28 Oct 2026.
pub const DEFAULT_NAME: &str = "Saekhi";

/// The default before ADR-0144. The settings sheet wrote it whenever the name
/// field was left empty, so in the log it means "no name chosen", and it is
/// read as [`DEFAULT_NAME`] rather than kept as a choice.
const FORMER_DEFAULT: &str = "Ward";

/// The longest name kept. A name is a word or two, and a notification title
/// that runs off the screen is no name.
pub const LONGEST_NAME: usize = 24;

/// Reviews kept for the look-back. A day of reviews is well under this; the
/// fold forgets the oldest so it does not grow with the years.
const RECENT_REVIEWS: usize = 400;

/// Nudges heard, kept for the limit. Only the last few of each kind are ever
/// counted.
const RECENT_HEARD: usize = 200;

/// The reader's setting, as the last `ButlerSet` left it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Setting {
    /// What the reader calls it.
    pub name: String,
    /// Whether it may speak first.
    pub speaks: bool,
    /// The morning brief, local minutes past midnight.
    pub morning: Option<u16>,
    /// The evening look-back, likewise.
    pub evening: Option<u16>,
    /// When this setting was made. A pause counts only what was heard after.
    pub at: Timestamp,
}

/// One nudge, heard.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Heard {
    /// Which kind.
    pub kind: NudgeKind,
    /// When it fired.
    pub sent: Timestamp,
    /// Whether the reader came.
    pub opened: bool,
}

/// Everything Ward knows from the log.
#[derive(Clone, Default, PartialEq, Debug)]
pub struct Butler {
    setting: Option<Setting>,
    /// Every mood noted, oldest first, with when.
    moods: Vec<(Timestamp, Mood)>,
    /// Recent reviews, oldest first.
    reviews: Vec<(Timestamp, CardId)>,
    /// Recent nudges heard, in the order reported.
    heard: Vec<Heard>,
}

impl Projection for Butler {
    fn apply(&mut self, op: &Op) {
        match &op.kind {
            OpKind::ButlerSet { name, speaks, morning, evening } => {
                let name: String = name.trim().chars().take(LONGEST_NAME).collect();
                self.setting = Some(Setting {
                    name: if name.is_empty() || name == FORMER_DEFAULT {
                        DEFAULT_NAME.to_owned()
                    } else {
                        name
                    },
                    speaks: *speaks,
                    // A minute past the end of a day is no minute; an op that
                    // says one came from somewhere that did not check.
                    morning: morning.filter(|m| *m < 24 * 60),
                    evening: evening.filter(|m| *m < 24 * 60),
                    at: op.at,
                });
            }
            OpKind::MoodNoted { mood } => self.moods.push((op.at, *mood)),
            OpKind::CardReviewed { card, .. } => {
                self.reviews.push((op.at, card.clone()));
                if self.reviews.len() > RECENT_REVIEWS {
                    self.reviews.remove(0);
                }
            }
            OpKind::NudgeHeard { kind, sent, opened } => {
                // Reported once per nudge; a second report of the same firing
                // (two devices, a retried write) is the same fact.
                if self.heard.iter().any(|h| h.kind == *kind && h.sent == *sent) {
                    return;
                }
                self.heard.push(Heard { kind: *kind, sent: *sent, opened: *opened });
                if self.heard.len() > RECENT_HEARD {
                    self.heard.remove(0);
                }
            }
            _ => {}
        }
    }
}

impl Butler {
    /// The reader's setting, if they ever made one. `None` means Ward has
    /// never been asked to speak first, and does not.
    pub fn setting(&self) -> Option<&Setting> {
        self.setting.as_ref()
    }

    /// What the reader calls it.
    pub fn name(&self) -> &str {
        self.setting.as_ref().map_or(DEFAULT_NAME, |s| s.name.as_str())
    }

    /// The last mood noted at or after `since`, if any.
    pub fn mood_since(&self, since: Timestamp) -> Option<Mood> {
        self.moods.iter().rev().find(|(at, _)| *at >= since).map(|(_, mood)| *mood)
    }

    /// The last mood noted in `[from, until)`.
    pub fn mood_between(&self, from: Timestamp, until: Timestamp) -> Option<Mood> {
        self.moods
            .iter()
            .rev()
            .find(|(at, _)| *at >= from && *at < until)
            .map(|(_, mood)| *mood)
    }

    /// The cards reviewed in `[from, until)`, each once, in the order first
    /// reviewed.
    pub fn reviewed_between(&self, from: Timestamp, until: Timestamp) -> Vec<&CardId> {
        let mut cards: Vec<&CardId> = Vec::new();
        for (at, card) in &self.reviews {
            if *at >= from && *at < until && !cards.contains(&card) {
                cards.push(card);
            }
        }
        cards
    }

    /// The nudges of `kind` heard since the reader last set Ward up, oldest
    /// first. A new `ButlerSet` is how a paused kind is resumed, so nothing
    /// heard before it counts against a kind.
    pub fn heard_of(&self, kind: NudgeKind) -> Vec<&Heard> {
        let since = self.setting.as_ref().map_or(Timestamp::EPOCH, |s| s.at);
        self.heard.iter().filter(|h| h.kind == kind && h.sent >= since).collect()
    }

    /// The helpful nudges heard since the last setting, oldest first.
    pub fn heard_helpful(&self) -> Vec<&Heard> {
        let since = self.setting.as_ref().map_or(Timestamp::EPOCH, |s| s.at);
        self.heard
            .iter()
            .filter(|h| matches!(h.kind, NudgeKind::Study | NudgeKind::Fading))
            .filter(|h| h.sent >= since)
            .collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::fsrs::Grade;
    use crate::ids::{OpId, Seq};
    use crate::op::PendingOp;

    fn op(at: i64, kind: OpKind) -> Op {
        PendingOp::new(OpId::new(format!("op-{at}")), Timestamp::from_millis(at), kind)
            .commit(Seq::new(at as u64))
    }

    fn set(at: i64, name: &str) -> Op {
        op(
            at,
            OpKind::ButlerSet {
                name: name.to_owned(),
                speaks: true,
                morning: Some(450),
                evening: Some(21 * 60),
            },
        )
    }

    fn heard(at: i64, kind: NudgeKind, opened: bool) -> Op {
        op(at, OpKind::NudgeHeard { kind, sent: Timestamp::from_millis(at), opened })
    }

    #[test]
    fn saekhi_is_the_name_until_the_reader_gives_another() {
        let mut butler = Butler::default();
        assert_eq!(butler.name(), "Saekhi");
        assert!(butler.setting().is_none(), "never set up, so never speaks first");
        butler.apply(&set(1, "  Alfred  "));
        assert_eq!(butler.name(), "Alfred");
        butler.apply(&set(2, "   "));
        assert_eq!(butler.name(), "Saekhi", "an empty name is no name");
    }

    #[test]
    fn the_former_default_in_the_log_reads_as_no_name_chosen() {
        let mut butler = Butler::default();
        butler.apply(&set(1, "Ward"));
        assert_eq!(butler.name(), "Saekhi", "the sheet wrote Ward for an empty field");
        assert!(butler.setting().is_some(), "the setting itself still stands");
        butler.apply(&set(2, "Wardrobe"));
        assert_eq!(butler.name(), "Wardrobe", "only the exact old default");
    }

    #[test]
    fn a_minute_past_the_day_is_not_kept() {
        let mut butler = Butler::default();
        butler.apply(&op(
            1,
            OpKind::ButlerSet {
                name: "Ward".to_owned(),
                speaks: true,
                morning: Some(24 * 60),
                evening: Some(1_000),
            },
        ));
        let setting = butler.setting().expect("set");
        assert_eq!(setting.morning, None);
        assert_eq!(setting.evening, Some(1_000));
    }

    #[test]
    fn the_same_firing_reported_twice_is_one_fact() {
        let mut butler = Butler::default();
        butler.apply(&heard(10, NudgeKind::Study, false));
        butler.apply(&heard(10, NudgeKind::Study, false));
        assert_eq!(butler.heard_of(NudgeKind::Study).len(), 1);
    }

    #[test]
    fn a_new_setting_starts_the_count_again() {
        let mut butler = Butler::default();
        butler.apply(&heard(10, NudgeKind::Morning, false));
        butler.apply(&heard(20, NudgeKind::Morning, false));
        assert_eq!(butler.heard_of(NudgeKind::Morning).len(), 2);
        butler.apply(&set(30, "Ward"));
        assert!(butler.heard_of(NudgeKind::Morning).is_empty());
        assert!(butler.heard_helpful().is_empty());
    }

    #[test]
    fn a_card_reviewed_twice_in_a_day_is_named_once() {
        let mut butler = Butler::default();
        let review = |at: i64, card: &str| {
            op(
                at,
                OpKind::CardReviewed {
                    card: CardId::new(card),
                    grade: Grade::Good,
                    took_ms: 1_000,
                    revealed_ms: None,
                    via: None,
                },
            )
        };
        butler.apply(&review(10, "a"));
        butler.apply(&review(20, "b"));
        butler.apply(&review(30, "a"));
        let cards =
            butler.reviewed_between(Timestamp::from_millis(0), Timestamp::from_millis(31));
        assert_eq!(cards, vec![&CardId::new("a"), &CardId::new("b")]);
    }

    #[test]
    fn rebuilt_twice_it_is_the_same() {
        let ops = vec![
            set(1, "Ward"),
            op(2, OpKind::MoodNoted { mood: Mood::Low }),
            heard(3, NudgeKind::Fading, true),
        ];
        assert_eq!(Butler::rebuild(&ops), Butler::rebuild(&ops));
    }
}

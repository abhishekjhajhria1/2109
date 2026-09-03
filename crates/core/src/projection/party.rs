//! The party - who else is here, and what they may see.
//!
//! The smallest projection in the codebase, and deliberately so. It folds three
//! ops into a roster and a grain, and it holds nothing else. See ADR-0033.
//!
//! # What is not here, and why that is the design
//!
//! **Liveness.** Whether somebody showed up today is not in this projection,
//! not in the log, and not anywhere on the device that survives a restart. The
//! server observes every push already, so it holds a day-resolution last-seen
//! and answers for the accounts you are paired with; a surface caches the reply
//! and redraws from it.
//!
//! `docs/phone.md` assumed a `PartnerSeen` op instead. That op would be
//! append-only and therefore permanent, and it travels in the archive export
//! (ADR-0018) - so a reader's own backup would carry a running record of
//! somebody else's study habits, with no way for that person to withdraw it.
//! For a fact that is one request away from being refetched. ADR-0033 section 1
//! is the argument in full; this paragraph is here because the roadmap said
//! otherwise for a fortnight and somebody will find that note before they find
//! the ADR.
//!
//! **Anything countable.** There is no total, no rank and no comparison of any
//! kind, at any length of party. [`Party::roster`] returns alphabetical order
//! and only alphabetical order: any ordering that moves because of what
//! somebody did is a leaderboard that has stopped printing its numbers.

use crate::ids::PartnerId;
use crate::op::{Op, OpKind, ShareGrain};
use crate::projection::Projection;
use std::collections::BTreeMap;

/// Somebody in the reader's party.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Partner {
    /// The account they are known by.
    pub id: PartnerId,
    /// What *this* reader calls them. Carried on the op, so a row still draws
    /// with the server unreachable.
    pub name: String,
}

/// Who is in the party, and how much of the graph they may see.
#[derive(Clone, Default, Debug)]
pub struct Party {
    /// Pinned partners, keyed by id so a re-pin corrects a name rather than
    /// adding a second row. `BTreeMap`, not `HashMap` - iteration order has to
    /// be identical on every rebuild (I-2), and `clippy.toml` denies the other
    /// one.
    pinned: BTreeMap<PartnerId, String>,
    /// How much a partner may see. `Nothing` until an op says otherwise, which
    /// is why the safe state needs no op to establish it.
    grain: ShareGrain,
}

impl Projection for Party {
    fn apply(&mut self, op: &Op) {
        match &op.kind {
            OpKind::PartnerPinned { partner, name } => {
                self.pinned.insert(partner.clone(), name.clone());
            }
            OpKind::PartnerReleased { partner } => {
                self.pinned.remove(partner);
            }
            OpKind::SharingAllowed { grain } => {
                self.grain = *grain;
            }
            _ => {}
        }
    }
}

impl Party {
    /// Everybody in the party, alphabetically by name.
    ///
    /// **Alphabetical is the whole of the ordering rule and it is load-bearing**
    /// (ADR-0033 section 5). Sorting by most-recently-active would put the most
    /// diligent person on top every morning, which is a rank with the numbers
    /// filed off. A row's position must never reflect behaviour.
    ///
    /// Ties break on id, so two people a reader named the same thing still come
    /// out in a stable order on every rebuild.
    pub fn roster(&self) -> Vec<Partner> {
        let mut people: Vec<Partner> = self
            .pinned
            .iter()
            .map(|(id, name)| Partner { id: id.clone(), name: name.clone() })
            .collect();
        people.sort_by(|a, b| {
            a.name.to_lowercase().cmp(&b.name.to_lowercase()).then_with(|| a.id.cmp(&b.id))
        });
        people
    }

    /// Whether anybody is in the party.
    ///
    /// The surface draws nothing at all when this is false. The book: *"an
    /// empty party is a lonely screen that says so"* - so there is no empty
    /// state and no invitation to recruit, the block is simply absent.
    pub fn is_empty(&self) -> bool {
        self.pinned.is_empty()
    }

    /// How many people are in the party.
    ///
    /// For a caller that needs to size something, never for display. There is
    /// no screen in this product that says how many friends anybody has.
    pub fn size(&self) -> usize {
        self.pinned.len()
    }

    /// Whether this person is in the party.
    ///
    /// The gate on asking the server about them: a device has no business
    /// requesting liveness for an account the reader has not pinned.
    pub fn holds(&self, partner: &PartnerId) -> bool {
        self.pinned.contains_key(partner)
    }

    /// How much of this reader's graph the party may see.
    pub fn grain(&self) -> ShareGrain {
        self.grain
    }

    /// Whether anything of the graph leaves this device at all.
    pub fn shares_anything(&self) -> bool {
        self.grain != ShareGrain::Nothing
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::time::Timestamp;

    fn op(seq: u64, kind: OpKind) -> Op {
        Op {
            id: OpId::new(format!("op-{seq}")),
            seq: Seq::new(seq),
            at: Timestamp::from_millis(seq as i64 * 1_000),
            kind,
        }
    }

    fn pin(seq: u64, id: &str, name: &str) -> Op {
        op(seq, OpKind::PartnerPinned { partner: PartnerId::new(id), name: name.to_owned() })
    }

    #[test]
    fn nothing_is_shared_before_anybody_says_so() {
        let party = Party::default();
        assert_eq!(party.grain(), ShareGrain::Nothing);
        assert!(!party.shares_anything(), "a log with no SharingAllowed shares nothing");
        assert!(party.is_empty());
    }

    #[test]
    fn a_grant_can_be_taken_back() {
        let party = Party::rebuild(&[
            op(1, OpKind::SharingAllowed { grain: ShareGrain::Warmth }),
            op(2, OpKind::SharingAllowed { grain: ShareGrain::Nothing }),
        ]);
        assert_eq!(party.grain(), ShareGrain::Nothing);
        assert!(!party.shares_anything(), "withdrawing has to actually withdraw");
    }

    #[test]
    fn releasing_somebody_takes_them_out_of_the_roster() {
        let party = Party::rebuild(&[
            pin(1, "u_ayush", "Ayush"),
            pin(2, "u_nandini", "Nandini"),
            op(3, OpKind::PartnerReleased { partner: PartnerId::new("u_ayush") }),
        ]);
        assert_eq!(party.size(), 1);
        assert!(!party.holds(&PartnerId::new("u_ayush")));
        assert!(party.holds(&PartnerId::new("u_nandini")));
    }

    #[test]
    fn releasing_somebody_who_was_never_pinned_changes_nothing() {
        let party = Party::rebuild(&[
            pin(1, "u_ayush", "Ayush"),
            op(2, OpKind::PartnerReleased { partner: PartnerId::new("u_stranger") }),
        ]);
        assert_eq!(party.size(), 1);
    }

    #[test]
    fn pinning_the_same_person_again_corrects_the_name_rather_than_adding_a_row() {
        let party = Party::rebuild(&[pin(1, "u_ayush", "Ayush"), pin(2, "u_ayush", "Ayush K")]);
        assert_eq!(party.size(), 1, "a re-pin is a correction, not a second person");
        assert_eq!(party.roster()[0].name, "Ayush K");
    }

    #[test]
    fn somebody_released_can_be_pinned_again() {
        let party = Party::rebuild(&[
            pin(1, "u_ayush", "Ayush"),
            op(2, OpKind::PartnerReleased { partner: PartnerId::new("u_ayush") }),
            pin(3, "u_ayush", "Ayush"),
        ]);
        assert!(party.holds(&PartnerId::new("u_ayush")), "a release is not a ban");
    }

    /// I-38. The one rule the party has, and the one a future change will break
    /// first.
    #[test]
    fn the_roster_is_alphabetical_and_nothing_else() {
        // Pinned newest-first and named in an order that disagrees with every
        // other order available: insertion, id, and recency all differ from the
        // answer.
        let party = Party::rebuild(&[
            pin(1, "u_003", "Zubin"),
            pin(2, "u_001", "ayush"),
            pin(3, "u_002", "Nandini"),
        ]);
        let names: Vec<String> = party.roster().into_iter().map(|p| p.name).collect();
        assert_eq!(
            names,
            vec!["ayush", "Nandini", "Zubin"],
            "case-insensitive alphabetical - never insertion order, never recency"
        );
    }

    #[test]
    fn two_people_with_the_same_name_still_come_out_in_a_stable_order() {
        let a = Party::rebuild(&[pin(1, "u_002", "Sam"), pin(2, "u_001", "Sam")]);
        let b = Party::rebuild(&[pin(1, "u_001", "Sam"), pin(2, "u_002", "Sam")]);
        let ids = |p: &Party| p.roster().into_iter().map(|x| x.id).collect::<Vec<_>>();
        assert_eq!(ids(&a), ids(&b), "the tiebreak has to be the id, not the order pinned");
    }

    #[test]
    fn rebuilding_twice_gives_the_same_answer() {
        let ops = vec![
            pin(1, "u_003", "Zubin"),
            op(2, OpKind::SharingAllowed { grain: ShareGrain::Shape }),
            pin(3, "u_001", "Ayush"),
            op(4, OpKind::PartnerReleased { partner: PartnerId::new("u_003") }),
        ];
        let once = Party::rebuild(&ops);
        let twice = Party::rebuild(&ops);
        assert_eq!(once.roster(), twice.roster());
        assert_eq!(once.grain(), twice.grain());
    }

    /// Ops can arrive out of wall-clock order (I-13), but a party is
    /// last-write-wins by *sequence*, which is the order `apply` sees them in.
    #[test]
    fn the_grain_follows_the_log_order_not_the_timestamps() {
        let mut early = op(1, OpKind::SharingAllowed { grain: ShareGrain::Warmth });
        early.at = Timestamp::from_millis(9_000);
        let mut late = op(2, OpKind::SharingAllowed { grain: ShareGrain::Shape });
        late.at = Timestamp::from_millis(1_000);

        let party = Party::rebuild(&[early, late]);
        assert_eq!(party.grain(), ShareGrain::Shape, "sequence decides, not the clock");
    }
}

//! The curated deck - questions, as opposed to answers-so-far.
//!
//! This module knows what can be asked. It does not know how anyone has done;
//! that is [`crate::projection::Knowledge`]. It is the exact sibling of
//! [`crate::graph`] and exists for the same reason:
//!
//! ```text
//!   authored syllabus files  ──>  ConceptGraph  (structure, shared)
//!                            └─>  CardDeck      (questions, shared)
//!                                      +
//!   the op log               ──>  Knowledge     (state, personal)
//!                                      │
//!                                      v
//!                                the review queue
//! ```
//!
//! # Why the deck is content and not ops
//!
//! A deck of exam questions is the same for everybody on a release. Writing one
//! `CardCreated` op per question into every reader's log would put ten thousand
//! identical lines into a store whose whole value is that every line is
//! something *that person* did - and it would make republishing a corrected
//! question impossible, because the log is append-only and already theirs.
//! ADR-0021 settled this for the concept graph; a deck is the same argument.
//!
//! # What happens the first time a curated card is answered
//!
//! It is written into the log as `CardCreated`, prompt and answer included, and
//! from that moment the log owns it. That single rule is what keeps everything
//! else simple:
//!
//! - A card the reader has answered survives being dropped from the syllabus.
//!   Their history stays readable, which an append-only log promises.
//! - Every projection over review history keeps working untouched, because a
//!   card with any history at all is in the log by definition.
//! - The deck therefore only ever contributes cards **nobody has answered
//!   yet**, which is why nothing here needs to merge with review state.
//!
//! The boundary does the writing, so all three surfaces do it identically -
//! see `brain_wire::review_ops`.

use crate::ids::{CardId, ConceptId};
use std::collections::BTreeMap;

/// One authored question.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct DeckCard {
    /// What it tests. Need not be a concept the graph knows: a deck may be
    /// published ahead of the concept that will hold it, and refusing the card
    /// would lose the question rather than surface the authoring mistake.
    pub concept: ConceptId,
    /// The question shown.
    pub prompt: String,
    /// The expected recall.
    pub answer: String,
}

/// Every authored question this build can ask, by id.
///
/// `BTreeMap`, like everything else that a projection iterates: an undefined
/// order here would make the queue differ between runs, which is invariant I-2
/// failing quietly rather than loudly.
#[derive(Clone, Debug, Default)]
pub struct CardDeck {
    cards: BTreeMap<CardId, DeckCard>,
}

impl CardDeck {
    /// An empty deck. What every session has until content is loaded.
    pub fn new() -> Self {
        Self::default()
    }

    /// Adds or replaces one question.
    ///
    /// Replacing is deliberate and is how a typo in a published answer gets
    /// fixed: the deck is rebuilt from the file on every load, so the newest
    /// bundle wins for every card nobody has answered yet.
    pub fn insert(&mut self, card: CardId, entry: DeckCard) -> &mut Self {
        self.cards.insert(card, entry);
        self
    }

    /// How many questions are authored.
    pub fn len(&self) -> usize {
        self.cards.len()
    }

    /// Whether there are none.
    pub fn is_empty(&self) -> bool {
        self.cards.is_empty()
    }

    /// One question, if it is in this deck.
    pub fn get(&self, card: &CardId) -> Option<&DeckCard> {
        self.cards.get(card)
    }

    /// Every question, in id order.
    pub fn iter(&self) -> impl Iterator<Item = (&CardId, &DeckCard)> {
        self.cards.iter()
    }

    /// Every question about `concept`, in id order.
    pub fn about<'a>(
        &'a self,
        concept: &'a ConceptId,
    ) -> impl Iterator<Item = (&'a CardId, &'a DeckCard)> {
        self.cards.iter().filter(move |(_, entry)| &entry.concept == concept)
    }

    /// The concepts this deck can ask about, in id order.
    pub fn concepts(&self) -> impl Iterator<Item = &ConceptId> {
        // Deduplicating through a map rather than a set of clones: the values
        // are already owned by the deck and nothing here needs a copy.
        let mut seen: Option<&ConceptId> = None;
        let mut ordered: Vec<&ConceptId> =
            self.cards.values().map(|entry| &entry.concept).collect();
        ordered.sort_unstable();
        ordered.retain(|concept| {
            let fresh = seen != Some(*concept);
            seen = Some(*concept);
            fresh
        });
        ordered.into_iter()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn card(concept: &str, prompt: &str) -> DeckCard {
        DeckCard {
            concept: ConceptId::new(concept),
            prompt: prompt.to_owned(),
            answer: "because".to_owned(),
        }
    }

    fn deck() -> CardDeck {
        let mut deck = CardDeck::new();
        deck.insert(CardId::new("k-2"), card("algebra", "second"))
            .insert(CardId::new("k-1"), card("arithmetic", "first"))
            .insert(CardId::new("k-3"), card("algebra", "third"));
        deck
    }

    #[test]
    fn an_empty_deck_asks_nothing() {
        let deck = CardDeck::new();
        assert!(deck.is_empty());
        assert_eq!(deck.len(), 0);
        assert_eq!(deck.concepts().count(), 0);
    }

    #[test]
    fn questions_come_back_in_id_order_whatever_order_they_were_added() {
        let deck = deck();
        let ids: Vec<&str> = deck.iter().map(|(id, _)| id.as_str()).collect();
        assert_eq!(ids, vec!["k-1", "k-2", "k-3"]);
    }

    #[test]
    fn a_concept_finds_only_its_own_questions() {
        let deck = deck();
        let algebra = ConceptId::new("algebra");
        let ids: Vec<&str> = deck.about(&algebra).map(|(id, _)| id.as_str()).collect();
        assert_eq!(ids, vec!["k-2", "k-3"]);
    }

    #[test]
    fn each_concept_is_named_once_however_many_questions_it_holds() {
        let deck = deck();
        let named: Vec<&str> = deck.concepts().map(|c| c.as_str()).collect();
        assert_eq!(named, vec!["algebra", "arithmetic"]);
    }

    #[test]
    fn republishing_a_card_replaces_it_rather_than_duplicating_it() {
        // The path a corrected answer takes. A deck that grew a second entry
        // here would ask the same question twice, one of them wrong.
        let mut deck = deck();
        deck.insert(CardId::new("k-1"), card("arithmetic", "corrected"));

        assert_eq!(deck.len(), 3);
        assert_eq!(deck.get(&CardId::new("k-1")).unwrap().prompt, "corrected");
    }
}

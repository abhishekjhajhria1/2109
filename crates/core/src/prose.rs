//! What a concept *is*, in a paragraph somebody wrote.
//!
//! The third content store, beside [`crate::graph`] (the shape) and
//! [`crate::deck`] (the questions). It is content in exactly the sense
//! ADR-0021 settled: the same for everybody on a release, shipped with the
//! bundle, never an op. Rewriting an explanation is publishing a new bundle,
//! not appending to ten thousand personal logs.
//!
//! # Why it is not in the lexicon
//!
//! [`crate::lexicon`] also holds strings about concepts, and the two are
//! opposites. The lexicon matches prose **against** a concept - it folds,
//! normalises and tokenises so that `bayes rule` in a spoken sentence finds
//! `stats/bayes`. This is prose **about** one, meant to be read as written. A
//! paragraph in the matcher's tables would be a paragraph competing to be
//! somebody's near-miss.
//!
//! # Why the core holds it at all, when the core renders nothing
//!
//! The same argument that brought titles back in ADR-0026. A surface reading
//! explanations out of a file beside the bundle is a second answer to "what
//! does this idea mean", and the moment there are two surfaces there are two
//! answers. The core already carries a card's prompt and answer, which is
//! display text by any measure; an explanation is the same kind of thing and
//! travels the same way.
//!
//! **Plain prose, not markdown.** Paragraphs are blank lines and there is no
//! other syntax, because a surface that has to parse is a surface that can
//! parse differently. See [`crate::markdown`] for where markup is genuinely
//! wanted: notes the reader wrote.

use crate::ids::ConceptId;
use std::collections::BTreeMap;

/// Every authored explanation this build can show, by concept.
///
/// `BTreeMap` for the same reason as everything else a projection or a boundary
/// iterates: a stable order is invariant I-2, and an undefined one fails it
/// quietly.
#[derive(Clone, Debug, Default)]
pub struct Prose {
    pages: BTreeMap<ConceptId, String>,
}

impl Prose {
    /// Nothing explained. What every session has until content is loaded, and
    /// what most bundles will honestly stay at - explanations are written by
    /// hand and a syllabus has thousands of concepts.
    pub fn new() -> Self {
        Self::default()
    }

    /// Adds or replaces one explanation.
    ///
    /// Replacing is how a correction reaches a reader, exactly as in
    /// [`crate::deck::CardDeck::insert`]: the store is rebuilt from the bundle
    /// on every load, so the newest file wins.
    pub fn insert(&mut self, concept: ConceptId, page: impl Into<String>) -> &mut Self {
        self.pages.insert(concept, page.into());
        self
    }

    /// The explanation for one concept, if anybody has written it.
    ///
    /// `None` is the ordinary case and is not an error. A surface meeting one
    /// says so plainly rather than drawing an empty page.
    pub fn of(&self, concept: &ConceptId) -> Option<&str> {
        self.pages.get(concept).map(String::as_str)
    }

    /// How many concepts arrived explained.
    pub fn len(&self) -> usize {
        self.pages.len()
    }

    /// Whether none did.
    pub fn is_empty(&self) -> bool {
        self.pages.is_empty()
    }

    /// Every concept that has one, in id order.
    pub fn concepts(&self) -> impl Iterator<Item = &ConceptId> {
        self.pages.keys()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn prose() -> Prose {
        let mut prose = Prose::new();
        prose
            .insert(ConceptId::new("world/light/scattering"), "Air scatters short wavelengths.")
            .insert(ConceptId::new("world/heat/conduction"), "Heat moves through touching.");
        prose
    }

    #[test]
    fn nothing_is_explained_until_something_is() {
        let prose = Prose::new();
        assert!(prose.is_empty());
        assert_eq!(prose.len(), 0);
        assert_eq!(prose.of(&ConceptId::new("world/light/scattering")), None);
    }

    #[test]
    fn a_concept_nobody_wrote_about_is_missing_rather_than_empty() {
        // The distinction the surface depends on: absent means "not written",
        // and the empty string would mean "written, and blank" - which the
        // loader refuses precisely so this can never be ambiguous.
        assert_eq!(prose().of(&ConceptId::new("world/money/interest")), None);
    }

    #[test]
    fn the_newest_bundle_wins_for_an_explanation_that_changed() {
        let mut prose = prose();
        let scattering = ConceptId::new("world/light/scattering");
        prose.insert(scattering.clone(), "Corrected: sixteen times more for blue.");
        assert_eq!(prose.of(&scattering), Some("Corrected: sixteen times more for blue."));
        assert_eq!(prose.len(), 2, "a correction replaces rather than accumulates");
    }

    #[test]
    fn explained_concepts_come_back_in_id_order() {
        let prose = prose();
        let named: Vec<&str> = prose.concepts().map(ConceptId::as_str).collect();
        assert_eq!(named, vec!["world/heat/conduction", "world/light/scattering"]);
    }
}

//! Typed identifiers.
//!
//! Every id is a distinct type. Passing a [`CardId`] where a [`ConceptId`]
//! belongs is a compile error rather than a mystery at runtime, which matters a
//! great deal in a codebase where nearly every function takes an id.
//!
//! Ids are never minted here. Generating one needs randomness, and randomness
//! breaks replay purity (invariant I-4), so ids are created at the edge and
//! arrive inside ops. See ADR-0005.

use serde::{Deserialize, Serialize};
use std::fmt;

macro_rules! id_type {
    ($(#[$doc:meta])* $name:ident) => {
        $(#[$doc])*
        #[derive(Clone, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
        #[serde(transparent)]
        pub struct $name(String);

        impl $name {
            #[doc = concat!("Wraps a raw `", stringify!($name), "` string.")]
            ///
            /// The core does not validate the shape of an id. Whoever mints it
            /// owns its format.
            pub fn new(raw: impl Into<String>) -> Self {
                Self(raw.into())
            }

            /// Borrows the underlying string.
            pub fn as_str(&self) -> &str {
                &self.0
            }
        }

        impl fmt::Display for $name {
            fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
                f.write_str(&self.0)
            }
        }

        impl fmt::Debug for $name {
            fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
                write!(f, "{}({})", stringify!($name), self.0)
            }
        }

        impl From<&str> for $name {
            fn from(raw: &str) -> Self {
                Self(raw.to_owned())
            }
        }

        impl From<String> for $name {
            fn from(raw: String) -> Self {
                Self(raw)
            }
        }
    };
}

id_type! {
    /// Identifies a goal the reader set (ADR-0167).
    GoalId
}

id_type! {
    /// Identifies one op. Client-generated, and the idempotency key for sync:
    /// the same `OpId` arriving twice is applied once.
    OpId
}

id_type! {
    /// Identifies a person. One op log per `UserId`.
    UserId
}

id_type! {
    /// Identifies saved source material - an article, a video, a PDF.
    /// Captures are immutable once saved.
    CaptureId
}

id_type! {
    /// Identifies a marked range inside a [`CaptureId`].
    HighlightId
}

id_type! {
    /// Identifies a user-authored document.
    NoteId
}

id_type! {
    /// Identifies an addressable unit inside a note or capture.
    ///
    /// Block ids must survive edits to surrounding blocks (invariant I-7) -
    /// cards and highlights anchor to them.
    BlockId
}

id_type! {
    /// Identifies a unit of knowledge, globally and exam-agnostically.
    ///
    /// Curated concepts use stable namespaced slugs
    /// (`quant/arithmetic/ratio-proportion`) because the syllabus DAG is
    /// authored content that lives in files and is reviewed in diffs.
    /// User-created concepts use a ULID. The core treats both as opaque.
    ConceptId
}

id_type! {
    /// Identifies one review item.
    CardId
}

id_type! {
    /// Identifies an exam - `gmat`, `gre`, `cat`, `upsc`.
    ///
    /// An exam owns a set of syllabus overlays onto shared concepts. See
    /// ADR-0003.
    ExamId
}

id_type! {
    /// Identifies one thing the reader means to do (ADR-0103). Minted by the
    /// surface, like every id the reader creates.
    TaskId
}

id_type! {
    /// Identifies one course the reader takes (ADR-0145). Minted by the
    /// surface.
    CourseId
}

id_type! {
    /// Identifies one skill the reader practises (ADR-0153). Minted by the
    /// surface.
    SkillId
}

id_type! {
    /// Identifies one rule the reader set for their days (ADR-0183). Minted
    /// by the surface.
    RuleId
}

id_type! {
    /// Identifies somebody else in the reader's party.
    ///
    /// The same shape as a [`UserId`] and deliberately a different type: a
    /// party is the one place the code holds two people's identifiers at once,
    /// and the compiler refusing to swap them is worth more here than anywhere
    /// else in the codebase. See ADR-0100 §7.
    PartnerId
}

/// A position in one user's op log.
///
/// Strictly monotonic with no gaps (invariant I-3). Sync is a range query over
/// this: "give me everything after `Seq`".
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash, Debug, Serialize, Deserialize)]
#[serde(transparent)]
pub struct Seq(u64);

impl Seq {
    /// The position before the first op. A client that has never synced starts here.
    pub const ORIGIN: Seq = Seq(0);

    /// Wraps a raw sequence number.
    ///
    /// Only an op log implementation should call this. Everyone else receives
    /// sequence numbers from a log and passes them back unmodified.
    pub const fn new(raw: u64) -> Self {
        Self(raw)
    }

    /// The raw sequence number.
    pub const fn get(self) -> u64 {
        self.0
    }

    /// The next position. Used only by log implementations when appending.
    pub const fn next(self) -> Self {
        Self(self.0 + 1)
    }
}

impl Default for Seq {
    /// A fresh cursor sits at [`Seq::ORIGIN`] - before the first op. Written out
    /// rather than derived so the meaning is stated, not inferred from `u64`.
    fn default() -> Self {
        Seq::ORIGIN
    }
}

impl fmt::Display for Seq {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "#{}", self.0)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ids_of_different_types_are_different_types() {
        // This test exists to document intent; the real proof is that the
        // following line does not compile:
        //     let _: ConceptId = CardId::new("x");
        let concept = ConceptId::new("quant/arithmetic/ratio-proportion");
        let card = CardId::new("01J0000000000000000000000A");
        assert_ne!(concept.as_str(), card.as_str());
    }

    #[test]
    fn seq_starts_at_origin_and_advances_without_gaps() {
        let mut seq = Seq::ORIGIN;
        for expected in 1..=5 {
            seq = seq.next();
            assert_eq!(seq.get(), expected);
        }
    }

    #[test]
    fn ids_sort_deterministically() {
        let mut ids = [ConceptId::new("b"), ConceptId::new("a"), ConceptId::new("c")];
        ids.sort();
        assert_eq!(ids[0].as_str(), "a");
        assert_eq!(ids[2].as_str(), "c");
    }
}

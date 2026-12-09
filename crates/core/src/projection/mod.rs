//! Projections - everything that is not the op log.
//!
//! A projection is a pure fold over ops. It holds no truth of its own: delete
//! one and it rebuilds from the log, byte for byte (invariant I-2). That is the
//! intended repair procedure for a corrupt index, not a disaster - see
//! `docs/known-traps.md`.
//!
//! Two rules make that guarantee hold, and both are easy to break by accident:
//!
//! - **No clock.** [`Projection::apply`] receives no time. Anything needing
//!   "now" is a Query and takes [`crate::time::Now`] as an argument.
//! - **No `HashMap`.** Iteration order varies per process, so a projection
//!   built on one would produce different output on each rebuild. `clippy.toml`
//!   denies it; use `BTreeMap`.

use crate::op::Op;

/// A derived view rebuilt by replaying ops.
pub trait Projection: Default {
    /// Folds one op into this view.
    ///
    /// Must be deterministic and must not observe time. Applying the same
    /// sequence of ops to two fresh projections must produce equal values.
    fn apply(&mut self, op: &Op);

    /// Replays a whole log into a fresh projection.
    fn rebuild<'a, I>(ops: I) -> Self
    where
        Self: Sized,
        I: IntoIterator<Item = &'a Op>,
    {
        let mut projection = Self::default();
        for op in ops {
            projection.apply(op);
        }
        projection
    }
}

pub mod butler;
pub mod calibrate;
pub mod companion;
pub mod knowledge;
pub mod library;
pub mod life;
pub mod meter;
pub mod notes;
pub mod party;
pub mod readiness;
pub mod shape;
pub mod tasks;
pub mod usage;
pub mod yours;

/// Every projection, kept in step.
///
/// The registry. Before this existed, each surface hand-wired
/// `knowledge.apply(op); library.apply(op); readiness.apply(op);` and adding a
/// fourth projection meant finding every one of those call sites.
///
/// **To add a projection: one field here, one line in `apply`.** Nothing else in
/// the codebase changes - `Session`, the WASM boundary, the server and every
/// test pick it up for free, because they all go through this type.
///
/// It implements [`Projection`] itself, so `Projections::rebuild(ops)` replays a
/// whole log into all of them at once.
#[derive(Clone, Default, Debug)]
pub struct Projections {
    /// What the user knows.
    pub knowledge: knowledge::Knowledge,
    /// What the user has saved.
    pub library: library::Library,
    /// What the user has written.
    pub notes: notes::Notes,
    /// How to find any of it again.
    pub index: crate::search::Index,
    /// Which feature is worth volunteering next.
    pub readiness: readiness::Readiness,
    /// What is worth saying, and when.
    pub companion: companion::Companion,
    /// The numbers that were constants until this person had a history.
    pub calibration: calibrate::Calibration,
    /// What has been spent on models.
    pub meter: meter::Meter,
    /// Who else is here, and what they may see.
    pub party: party::Party,
    /// What the reader allowed the app to notice about how they study.
    pub usage: usage::Usage,
    /// The shape the reader asked this app to take - what it may notice
    /// elsewhere on the phone, and what Today draws.
    pub shape: shape::Shape,
    /// The concepts the reader named for themselves (ADR-0090).
    pub yours: yours::Yours,
    /// What the reader means to do (ADR-0103).
    pub tasks: tasks::Tasks,
    /// Ward, the butler: its setting, the moods noted, what it sent (ADR-0138).
    pub butler: butler::Butler,
    /// Life around the studying: exercise, courses, what is in the way
    /// (ADR-0145).
    pub life: life::Life,
}

impl Projection for Projections {
    fn apply(&mut self, op: &Op) {
        // The one place that fans an op out. Deliberately not clever: a loop
        // over boxed trait objects would cost a virtual call per op per
        // projection and buy nothing, since the set is known at compile time.
        self.knowledge.apply(op);
        self.library.apply(op);
        self.notes.apply(op);
        self.index.apply(op);
        self.readiness.apply(op);
        self.companion.apply(op);
        self.calibration.apply(op);
        self.meter.apply(op);
        self.party.apply(op);
        self.usage.apply(op);
        self.shape.apply(op);
        self.yours.apply(op);
        self.tasks.apply(op);
        self.butler.apply(op);
        self.life.apply(op);
    }
}

pub use butler::Butler;
pub use calibrate::Calibration;
pub use companion::{
    Archetype, Beat, Companion, Cue, Facts, Notice, Rapport, Routine, Suggestion, REPERTOIRE,
};
pub use knowledge::{DueCard, Knowledge, Lit, Scheduled, Temperature, Workings};
pub use library::{Highlight, Item, Library};
pub use life::Life;
pub use meter::{Meter, Spend};
pub use notes::{Held, Notes, Page};
pub use party::{Partner, Party};
pub use readiness::{Readiness, Rung, Trigger, LADDER};
pub use shape::{
    default_tiles, preset, tile_by_default, Composed, Drifting, Shape, SECTIONS, SETUPS,
};
pub use tasks::{Task, Tasks};
pub use usage::Usage;
pub use yours::{Declared, Yours};

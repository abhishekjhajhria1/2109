//! The brain.
//!
//! All logic lives here. The browser extension, the Flutter app and the server
//! are surfaces: they render and collect input, and they decide nothing. This
//! crate compiles three ways - WASM for the extension, FFI for Flutter, native
//! for the server - so that all three necessarily agree. See ADR-0002.
//!
//! # How it fits together
//!
//! ```text
//!   surface  ──>  PendingOp  ──>  OpLog (append-only, the only truth)
//!                                    │
//!                                    │  replay
//!                                    v
//!                              Projections  ──>  Queries (take Now)
//!                              graph · mastery · queue · readiness
//! ```
//!
//! # The three rules
//!
//! 1. **Ops are truth.** Everything else is derived and disposable. Deleting a
//!    projection and rebuilding it is the repair procedure, not a disaster.
//! 2. **Projections cannot see time.** Ops carry their own timestamps. Anything
//!    needing "now" takes [`time::Now`] explicitly, which makes it a Query.
//! 3. **Nothing is captured without an explicit user action.**
//!
//! # Reading order
//!
//! [`op`] for what can happen, [`log`] for where it goes, [`projection`] for
//! what is made of it, [`fsrs`] for how forgetting is modelled.
//!
//! ```
//! use brain_core::fsrs::Grade;
//! use brain_core::ids::{CardId, ConceptId, OpId, Seq};
//! use brain_core::log::{MemoryLog, OpLog};
//! use brain_core::op::{OpKind, PendingOp};
//! use brain_core::projection::{Knowledge, Projection, Temperature};
//! use brain_core::time::{Now, Timestamp};
//!
//! let mut log = MemoryLog::new();
//! let concept = ConceptId::new("quant/arithmetic/ratio-proportion");
//!
//! log.append(PendingOp::new(
//!     OpId::new("op-1"),
//!     Timestamp::from_millis(0),
//!     OpKind::CardCreated {
//!         card: CardId::new("card-1"),
//!         concept: concept.clone(),
//!         source: None,
//!         prompt: "a:b = 3:4, b:c = 6:5. a:c?".into(),
//!         answer: "9:10".into(),
//!     },
//! ))
//! .unwrap();
//!
//! log.append(PendingOp::new(
//!     OpId::new("op-2"),
//!     Timestamp::from_millis(0),
//!     OpKind::CardReviewed { card: CardId::new("card-1"), grade: Grade::Good, took_ms: 3_000, revealed_ms: None, via: None },
//! ))
//! .unwrap();
//!
//! let knowledge = Knowledge::rebuild(log.iter());
//! let today = Now::at(Timestamp::from_millis(0));
//! assert_eq!(knowledge.temperature(&concept, today), Temperature::Encoded);
//! ```

// **Nothing below may panic on data.** The release profile sets
// `panic = "abort"` to keep the WASM bundle small, so `catch_unwind` in
// `crates/ffi` holds in debug and test and nowhere else: a panic reachable from
// a boundary takes the host application down with it, with no crash reporter to
// say why. Part 14 of the carry-over doc called for an audit of every `expect`
// and `unwrap` reachable from the boundary; this is that audit, kept.
//
// Denied only outside `cfg(test)`, where a panic is how a test fails. Each
// remaining call sits under its own `#[allow]` and says why it cannot fire.
#![cfg_attr(
    not(test),
    deny(
        clippy::unwrap_used,
        clippy::expect_used,
        clippy::panic,
        clippy::todo,
        clippy::unimplemented
    )
)]

pub mod about;
pub mod ahead;
pub mod archive;
pub mod ask;
pub mod blocks;
pub mod bookmarks;
pub mod brief;
pub mod busy;
pub mod butler;
pub mod calendar;
pub mod catch;
pub mod connect;
pub mod dates;
pub mod day;
pub mod deck;
pub mod deed;
pub mod design;
pub mod diagram;
pub mod drift;
pub mod easy;
pub mod facts;
pub mod focus;
pub mod fsrs;
pub mod get_back;
pub mod goals;
pub mod graph;
pub mod health;
pub mod hours;
pub mod ids;
pub mod inbound;
pub mod ingest;
pub mod intentions;
pub mod jobs;
pub mod keywords;
pub mod letter;
pub mod lexicon;
pub mod life;
pub mod log;
pub mod markdown;
pub mod memo;
pub mod migrate;
pub mod money;
pub mod off;
pub mod op;
pub mod page;
pub mod practice;
pub mod projection;
pub mod prose;
pub mod quarterly;
pub mod ready;
pub mod repeat;
pub mod replies;
pub mod rest;
pub mod revision;
pub mod roadmap;
pub mod rules;
pub mod scene;
pub mod search;
pub mod season;
pub mod session;
pub mod shared;
pub mod start;
pub mod syllabus;
pub mod sync;
pub mod things;
pub mod time;
pub mod today;
pub mod todo;
pub mod understood;
pub mod voice;
pub mod whatif;

pub use archive::{ArchiveError, Manifest};
pub use ids::{
    BlockId, CaptureId, CardId, ConceptId, ExamId, HighlightId, NoteId, OpId, Seq, UserId,
};
pub use op::{Op, OpKind, PendingOp};
pub use projection::{
    Companion, DueCard, Facts, Knowledge, Lit, Notice, Projection, Projections, Routine,
    Scheduled, Suggestion, Temperature, Workings,
};
pub use session::{Agenda, CheckIn, Diagnosis, Imported, LoadError, Session, Verdict};
pub use time::{Now, Timestamp};

/// The op schema version this build speaks.
///
/// Bumped whenever the set of shapes an op can hold changes - a new [`OpKind`]
/// variant, a changed field, or a new variant of a type an op carries, such as
/// `TouchSource`. All of them require an ADR.
///
/// The last of those looks harmless and is not: it leaves every stored op
/// valid while making *new* ops unreadable to an older build. Clients and
/// servers compare this number before syncing, so it is the only thing that
/// makes a stale client fail loudly instead of silently dropping ops it cannot
/// parse. A widening bump carries no migration work - see
/// [`migrate::Change::Widens`] and ADR-0014.
pub const SCHEMA_VERSION: u32 = 44;

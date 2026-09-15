//! The op log - the one thing in this system that is true.
//!
//! A log is append-only (invariant I-1) and hands out strictly monotonic
//! sequence numbers with no gaps (I-3). Those two properties are what make sync
//! a range query and undo a matter of not replaying the last op.
//!
//! Appending is idempotent on [`OpId`]. The same op arriving twice - a retried
//! request, a client that synced mid-flight - is applied once. Without this,
//! every network hiccup would double a review.

use crate::ids::{OpId, Seq};
use crate::op::{Op, PendingOp};
use std::collections::{BTreeMap, BTreeSet};
use std::error::Error;
use std::fmt;

/// What can go wrong appending to a log.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum LogError {
    /// The underlying storage refused the write.
    Storage(String),
    /// Two different ops claim the same position.
    ///
    /// Only reachable through [`MemoryLog::reinstate`], and only from a store
    /// that is already corrupt - `append` mints positions itself and cannot
    /// collide. Refusing loudly beats silently keeping one of the two, which
    /// would look like the op simply never existed.
    SequenceTaken(Seq),
}

impl fmt::Display for LogError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            LogError::Storage(detail) => write!(f, "op log storage failed: {detail}"),
            LogError::SequenceTaken(seq) => {
                write!(f, "two different ops both claim position {}", seq.get())
            }
        }
    }
}

impl Error for LogError {}

/// The outcome of appending.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Appended {
    /// The op was new and took this position.
    Committed(Seq),
    /// This op id was already in the log at this position. Nothing changed.
    AlreadyPresent(Seq),
}

impl Appended {
    /// The position this op occupies, however it got there.
    pub fn seq(self) -> Seq {
        match self {
            Appended::Committed(seq) | Appended::AlreadyPresent(seq) => seq,
        }
    }

    /// Whether this call actually wrote anything.
    pub fn is_new(self) -> bool {
        matches!(self, Appended::Committed(_))
    }
}

/// An append-only sequence of ops for one user.
///
/// Deliberately narrow. There is no `update`, no `delete`, and no way to write
/// anywhere but the end - the type is the enforcement of I-1, so a well-meaning
/// contributor cannot quietly add a mutation path.
///
/// Reads fill a caller-supplied buffer rather than returning an iterator, which
/// keeps the trait object-safe and lets callers reuse allocations across syncs.
pub trait OpLog {
    /// Appends an op, or recognises one already present.
    fn append(&mut self, op: PendingOp) -> Result<Appended, LogError>;

    /// Appends every op after `after`, in order, to `out`.
    ///
    /// This is the whole sync protocol: a client sends the last sequence it
    /// holds and receives what it is missing.
    fn read_after(&self, after: Seq, out: &mut Vec<Op>) -> Result<(), LogError>;

    /// The position of the most recent op, or [`Seq::ORIGIN`] when empty.
    fn head(&self) -> Seq;

    /// How many ops the log holds.
    fn len(&self) -> usize;

    /// Whether the log holds nothing.
    fn is_empty(&self) -> bool {
        self.len() == 0
    }
}

/// An op log held in memory.
///
/// The reference implementation and what every test runs against. Persistent
/// logs must behave identically; the shared conformance suite in
/// [`conformance`] is how that is proved rather than assumed.
#[derive(Clone, Default, Debug)]
pub struct MemoryLog {
    // BTreeMap rather than Vec so that a persistent implementation with the
    // same shape can be swapped in, and BTree rather than Hash so iteration
    // order is defined - see invariant I-2.
    ops: BTreeMap<Seq, Op>,
    seen: BTreeSet<OpId>,
    head: Seq,
}

impl MemoryLog {
    /// An empty log.
    pub fn new() -> Self {
        Self::default()
    }

    /// Every op, in position order.
    ///
    /// Position order is **arrival** order on this device, which after a merge
    /// is not the order things happened. Anything folding a projection wants
    /// [`Op::fold_key`] order instead - see ADR-0067.
    pub fn iter(&self) -> impl Iterator<Item = &Op> {
        self.ops.values()
    }

    /// The op at a position, if the log holds one.
    ///
    /// Read-only, so it cannot weaken I-1. It exists so a batch that has just
    /// entered the log can be folded once by position, without cloning it.
    pub fn get(&self, seq: Seq) -> Option<&Op> {
        self.ops.get(&seq)
    }

    /// Puts a committed op back at the position it already holds.
    ///
    /// **Rehydration, not writing.** [`OpLog::append`] mints a new position for
    /// something that has just happened. `reinstate` restores an op that was
    /// committed on an earlier run or by another device, at the position it was
    /// committed at. A process that starts from an empty `MemoryLog` and
    /// reinstates its stored ops ends up indistinguishable from the process
    /// that wrote them.
    ///
    /// This does not weaken I-1. An op already present is left exactly as it
    /// is - it is not overwritten, not compared, not touched - and `None` comes
    /// back instead. There is no argument you can pass that changes a stored op.
    ///
    /// Returns the reinstated op when it was new, so the caller can fold it into
    /// a projection. Returning `None` for one already present is the point:
    /// applying an op that is already folded in would double it.
    ///
    /// It is deliberately on `MemoryLog` and not on [`OpLog`]. Rehydration is
    /// something a log implementation does to itself on the way up, not part of
    /// the protocol every implementation must offer.
    pub fn reinstate(&mut self, op: Op) -> Result<Option<&Op>, LogError> {
        if self.seen.contains(&op.id) {
            return Ok(None);
        }
        if self.ops.contains_key(&op.seq) {
            return Err(LogError::SequenceTaken(op.seq));
        }

        let seq = op.seq;
        if seq > self.head {
            self.head = seq;
        }
        self.seen.insert(op.id.clone());
        Ok(Some(self.ops.entry(seq).or_insert(op)))
    }
}

impl OpLog for MemoryLog {
    fn append(&mut self, op: PendingOp) -> Result<Appended, LogError> {
        if self.seen.contains(&op.id) {
            let existing = self
                .ops
                .values()
                .find(|candidate| candidate.id == op.id)
                .map(|candidate| candidate.seq)
                .unwrap_or(Seq::ORIGIN);
            return Ok(Appended::AlreadyPresent(existing));
        }

        let seq = self.head.next();
        self.seen.insert(op.id.clone());
        self.ops.insert(seq, op.commit(seq));
        self.head = seq;
        Ok(Appended::Committed(seq))
    }

    fn read_after(&self, after: Seq, out: &mut Vec<Op>) -> Result<(), LogError> {
        out.extend(self.ops.range(after.next()..).map(|(_, op)| op.clone()));
        Ok(())
    }

    fn head(&self) -> Seq {
        self.head
    }

    fn len(&self) -> usize {
        self.ops.len()
    }
}

/// A conformance suite every [`OpLog`] implementation must pass.
///
/// The SQLite log, the server log and [`MemoryLog`] have to be
/// indistinguishable, because a projection rebuilt from one must equal a
/// projection rebuilt from another. Sharing the tests is the only way that
/// stays true as implementations diverge.
pub mod conformance {
    // Assertions for other crates to run against their own `OpLog`. It is test
    // code that happens not to live behind `cfg(test)`, because the crate under
    // test is a different one - so panicking is how it reports, exactly as in
    // any other test.
    #![allow(clippy::expect_used)]

    use super::*;
    use crate::op::OpKind;
    use crate::time::Timestamp;

    fn op(id: &str) -> PendingOp {
        PendingOp::new(OpId::new(id), Timestamp::from_millis(0), OpKind::SessionStarted)
    }

    /// Runs every conformance check against a freshly built log.
    pub fn assert_conforms<L: OpLog>(build: impl Fn() -> L) {
        assert_starts_empty(build());
        assert_sequence_is_monotonic_without_gaps(build());
        assert_appends_are_idempotent(build());
        assert_reads_are_exclusive_of_the_cursor(build());
    }

    fn assert_starts_empty<L: OpLog>(log: L) {
        assert!(log.is_empty(), "a new log must be empty");
        assert_eq!(log.head(), Seq::ORIGIN, "a new log must sit at the origin");
    }

    fn assert_sequence_is_monotonic_without_gaps<L: OpLog>(mut log: L) {
        // Invariant I-3.
        for expected in 1..=25u64 {
            let appended = log.append(op(&format!("op-{expected}"))).expect("appends");
            assert_eq!(appended.seq(), Seq::new(expected));
            assert!(appended.is_new());
        }
        assert_eq!(log.head(), Seq::new(25));
        assert_eq!(log.len(), 25);
    }

    fn assert_appends_are_idempotent<L: OpLog>(mut log: L) {
        let first = log.append(op("duplicate")).expect("appends");
        let second = log.append(op("duplicate")).expect("appends");

        assert!(first.is_new());
        assert!(!second.is_new(), "the same op id must not be written twice");
        assert_eq!(first.seq(), second.seq());
        assert_eq!(log.len(), 1);
    }

    fn assert_reads_are_exclusive_of_the_cursor<L: OpLog>(mut log: L) {
        for n in 1..=5 {
            log.append(op(&format!("op-{n}"))).expect("appends");
        }

        let mut out = Vec::new();
        log.read_after(Seq::new(2), &mut out).expect("reads");

        assert_eq!(out.len(), 3, "a cursor at 2 must yield 3, 4 and 5");
        assert_eq!(out[0].seq, Seq::new(3));
        assert_eq!(out[2].seq, Seq::new(5));

        let mut everything = Vec::new();
        log.read_after(Seq::ORIGIN, &mut everything).expect("reads");
        assert_eq!(everything.len(), 5, "the origin must yield the whole log");
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::op::OpKind;
    use crate::time::Timestamp;

    #[test]
    fn memory_log_conforms() {
        conformance::assert_conforms(MemoryLog::new);
    }

    #[test]
    fn ops_are_never_mutated_once_written() {
        // Invariant I-1. There is no API that could do this - the test exists
        // so that adding one fails loudly.
        let mut log = MemoryLog::new();
        log.append(PendingOp::new(
            OpId::new("op-1"),
            Timestamp::from_millis(10),
            OpKind::SessionStarted,
        ))
        .expect("appends");

        let before: Vec<Op> = log.iter().cloned().collect();

        log.append(PendingOp::new(
            OpId::new("op-2"),
            Timestamp::from_millis(20),
            OpKind::SessionEnded,
        ))
        .expect("appends");

        let after: Vec<Op> = log.iter().cloned().collect();
        assert_eq!(before[0], after[0], "an earlier op changed");
    }

    #[test]
    fn reading_past_the_head_yields_nothing() {
        let mut log = MemoryLog::new();
        log.append(PendingOp::new(
            OpId::new("op-1"),
            Timestamp::from_millis(0),
            OpKind::SessionStarted,
        ))
        .expect("appends");

        let mut out = Vec::new();
        log.read_after(Seq::new(99), &mut out).expect("reads");
        assert!(out.is_empty());
    }

    #[test]
    fn reads_append_to_the_caller_buffer_rather_than_clearing_it() {
        let mut log = MemoryLog::new();
        log.append(PendingOp::new(
            OpId::new("op-1"),
            Timestamp::from_millis(0),
            OpKind::SessionStarted,
        ))
        .expect("appends");

        let mut out = Vec::with_capacity(4);
        log.read_after(Seq::ORIGIN, &mut out).expect("reads");
        log.read_after(Seq::ORIGIN, &mut out).expect("reads");
        assert_eq!(out.len(), 2, "reads must extend, so buffers can be reused");
    }
}

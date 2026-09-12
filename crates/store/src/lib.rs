//! The op log, on disk.
//!
//! An [`OpLog`] that survives the process. The server uses it so a restart does
//! not lose everyone's history; a phone uses it so the app has storage without
//! writing any. Both get the same implementation, which is the point - a
//! storage bug found on one is fixed for the other.
//!
//! # It is a file, not a database
//!
//! One op per line, JSON, appended. No SQLite, no engine, no dependency at all
//! beyond the core and serde.
//!
//! That is not minimalism for its own sake. **The data model is literally an
//! append-only log** (ADR-0001): never updated, never deleted, only ever read
//! in sequence order or in full. A relational database would spend its entire
//! feature set on things this never does, and cost a C toolchain on every
//! platform we want to ship to - which on Android and iOS is a real tax rather
//! than a theoretical one.
//!
//! It also keeps a promise the archive already makes (ADR-0018): the file is
//! readable without our code. `tail -n 5` shows you the last five things that
//! happened.
//!
//! # The newline is the commit
//!
//! A crash mid-append leaves a partial line. On [`FileLog::open`] anything
//! after the last newline is treated as never having been written, and
//! truncated - so a torn write costs the op that was in flight and nothing
//! else. [`FileLog::recovered`] reports it, because silently discarding bytes
//! is how a storage layer earns distrust.
//!
//! A malformed line **in the middle** of the file is different. That is not a
//! torn write, it is corruption, and it is refused loudly rather than skipped.
//! Skipping would renumber nothing and lose one op invisibly, which is exactly
//! the failure this architecture exists to prevent.
//!
//! # What it holds in memory
//!
//! All of it. [`FileLog`] wraps a [`MemoryLog`] and writes through, so reads
//! never touch the disk and the whole conformance suite comes along for free.
//!
//! That sounds expensive and is not: every surface already replays the entire
//! log into memory on startup, so this changes nothing about the ceiling. If
//! the log ever outgrows memory, the fix is the same chunked decoding that cold
//! replay needs anyway.
//!
//! # One writer
//!
//! No locking, no advisory file lock. Two processes appending to the same file
//! will interleave and corrupt it. The server holds one handle per user behind
//! a mutex; a phone app is one process. Anything else needs a design first.

// The phone's log lives here, reached through `crates/ffi`, so the rule that
// governs the core governs this too: `panic = "abort"` in release means a panic
// on a malformed line takes the app down instead of refusing the line. See the
// note at the top of `brain_core`.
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

use brain_core::ids::{OpId, Seq};
use brain_core::log::{Appended, LogError, MemoryLog, OpLog};
use brain_core::op::{Op, PendingOp};
use std::fmt;
use std::fs::{File, OpenOptions};
use std::io::{BufWriter, Read, Write};
use std::path::{Path, PathBuf};

/// What can go wrong opening or writing a log.
#[derive(Debug)]
pub enum StoreError {
    /// The filesystem refused.
    Io(std::io::Error),
    /// A line that is not the last one would not decode.
    Corrupt {
        /// Which line, counting from 1.
        line: usize,
        /// What serde said.
        detail: String,
    },
    /// Two lines claim the same position, or the same op id twice.
    ///
    /// Not reachable by appending - only by editing the file by hand or by two
    /// processes writing at once, which the module docs rule out.
    Contradictory {
        /// Which line, counting from 1.
        line: usize,
        /// What is wrong with it.
        detail: String,
    },
}

impl fmt::Display for StoreError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            StoreError::Io(error) => write!(f, "the log file could not be used: {error}"),
            StoreError::Corrupt { line, detail } => {
                write!(f, "line {line} of the log is damaged and cannot be skipped: {detail}")
            }
            StoreError::Contradictory { line, detail } => {
                write!(f, "line {line} of the log contradicts an earlier one: {detail}")
            }
        }
    }
}

impl std::error::Error for StoreError {}

impl From<std::io::Error> for StoreError {
    fn from(error: std::io::Error) -> Self {
        StoreError::Io(error)
    }
}

/// What opening the log had to repair.
///
/// Returned rather than logged, so a surface can decide whether to tell the
/// user. Losing the last op is usually invisible - it is the review they were
/// mid-way through when the phone died - but it is theirs, and a store that
/// quietly drops data is a store nobody should trust.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Recovered {
    /// How many bytes after the last complete line were discarded.
    pub bytes: u64,
}

/// An op log kept in a file.
#[derive(Debug)]
pub struct FileLog {
    inner: MemoryLog,
    writer: BufWriter<File>,
    path: PathBuf,
    recovered: Option<Recovered>,
}

impl FileLog {
    /// Opens the log at `path`, creating it and its parent directories.
    ///
    /// Creating the parents is deliberate. On a phone the first launch is
    /// exactly when the directory does not exist yet, and making every caller
    /// remember that is how the first launch becomes the one that fails.
    pub fn open(path: impl AsRef<Path>) -> Result<Self, StoreError> {
        let path = path.as_ref().to_path_buf();

        if let Some(parent) = path.parent() {
            if !parent.as_os_str().is_empty() {
                std::fs::create_dir_all(parent)?;
            }
        }

        let (inner, recovered) = Self::replay(&path)?;

        let file = OpenOptions::new().create(true).append(true).open(&path)?;

        Ok(Self { inner, writer: BufWriter::new(file), path, recovered })
    }

    /// Reads the file back into memory, repairing a torn tail.
    fn replay(path: &Path) -> Result<(MemoryLog, Option<Recovered>), StoreError> {
        let mut log = MemoryLog::new();

        let mut contents = Vec::new();
        match File::open(path) {
            Ok(mut file) => {
                file.read_to_end(&mut contents)?;
            }
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => {
                return Ok((log, None));
            }
            Err(error) => return Err(error.into()),
        }

        // Everything after the final newline was in flight when something
        // stopped. It was never committed, so it never happened.
        let committed = match contents.iter().rposition(|byte| *byte == b'\n') {
            Some(last) => last + 1,
            None => 0,
        };

        let torn = (contents.len() - committed) as u64;
        let recovered = if torn > 0 { Some(Recovered { bytes: torn }) } else { None };

        let text = String::from_utf8_lossy(&contents[..committed]);
        for (index, line) in text.lines().enumerate() {
            let number = index + 1;
            if line.trim().is_empty() {
                continue;
            }

            let op: Op = serde_json::from_str(line)
                .map_err(|e| StoreError::Corrupt { line: number, detail: e.to_string() })?;

            let seq = op.seq;
            let id = op.id.clone();
            match log.reinstate(op) {
                Ok(Some(_)) => {}
                Ok(None) => {
                    return Err(StoreError::Contradictory {
                        line: number,
                        detail: format!("op {} is already in the log", id.as_str()),
                    })
                }
                Err(error) => {
                    return Err(StoreError::Contradictory {
                        line: number,
                        detail: format!("{error} (position {})", seq.get()),
                    })
                }
            }
        }

        if torn > 0 {
            // Truncating is what makes the repair durable. Leaving the partial
            // bytes there means the next append writes onto the end of them and
            // produces a line that is genuinely corrupt rather than merely
            // incomplete - turning a recoverable state into an unrecoverable one.
            let file = OpenOptions::new().write(true).open(path)?;
            file.set_len(committed as u64)?;
            file.sync_all()?;
        }

        Ok((log, recovered))
    }

    /// What opening had to repair, if anything.
    pub fn recovered(&self) -> Option<Recovered> {
        self.recovered
    }

    /// Where this log lives.
    pub fn path(&self) -> &Path {
        &self.path
    }

    /// Whether the log already holds this op id.
    pub fn holds(&self, id: &OpId) -> bool {
        self.inner.iter().any(|op| &op.id == id)
    }

    /// Every op in order.
    pub fn iter(&self) -> impl Iterator<Item = &Op> {
        self.inner.iter()
    }

    /// Writes ops that already have their positions.
    ///
    /// The other half of the pair, and a genuinely different verb from
    /// [`OpLog::append`]: `append` **mints** a position for something that has
    /// just happened, `store` **mirrors** something already sequenced. A server
    /// mints; a client mirrors what its `Session` has already committed, or
    /// what a sync pulled down.
    ///
    /// Ops already held are skipped, so this is safe to repeat with an
    /// overlapping range - which is exactly what a retried sync sends.
    ///
    /// Durability is paid once for the whole batch rather than per op. That
    /// matters: importing an archive writes tens of thousands of ops, and one
    /// `fsync` each turns a 300ms restore into a coffee break. Either the batch
    /// reaches the disk, or a crash mid-write leaves a torn tail that the next
    /// [`FileLog::open`] repairs.
    ///
    /// Returns how many were new.
    pub fn store(&mut self, ops: &[Op]) -> Result<usize, StoreError> {
        let mut written = 0;

        for op in ops {
            match self.inner.reinstate(op.clone()) {
                Ok(Some(_)) => {
                    self.record(op)?;
                    written += 1;
                }
                Ok(None) => {}
                Err(error) => {
                    return Err(StoreError::Contradictory {
                        line: 0,
                        detail: format!("{error} (position {})", op.seq.get()),
                    })
                }
            }
        }

        if written > 0 {
            self.commit()?;
        }
        Ok(written)
    }

    /// Writes one op as a line. Does not flush.
    fn record(&mut self, op: &Op) -> Result<(), StoreError> {
        let line = serde_json::to_string(op).map_err(|e| StoreError::Corrupt {
            line: 0,
            detail: format!("an op would not encode, which should be impossible: {e}"),
        })?;

        self.writer.write_all(line.as_bytes())?;
        // The newline is the commit. Nothing before it counts.
        self.writer.write_all(b"\n")?;
        Ok(())
    }

    /// Pushes everything written so far to the disk.
    fn commit(&mut self) -> Result<(), StoreError> {
        self.writer.flush()?;
        self.writer.get_ref().sync_data()?;
        Ok(())
    }
}

fn as_log_error(error: StoreError) -> LogError {
    LogError::Storage(error.to_string())
}

impl OpLog for FileLog {
    fn append(&mut self, op: PendingOp) -> Result<Appended, LogError> {
        // Cloned before the move so the committed form can be written without
        // reading it back out of the map. One clone either way; this one is a
        // move-and-stamp rather than a lookup.
        let mirror = op.clone();
        let appended = self.inner.append(op)?;

        if let Appended::Committed(seq) = appended {
            let op = mirror.commit(seq);
            self.record(&op).map_err(as_log_error)?;
            self.commit().map_err(as_log_error)?;
        }

        Ok(appended)
    }

    fn read_after(&self, after: Seq, out: &mut Vec<Op>) -> Result<(), LogError> {
        self.inner.read_after(after, out)
    }

    fn head(&self) -> Seq {
        self.inner.head()
    }

    fn len(&self) -> usize {
        self.inner.len()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use brain_core::log::conformance;
    use brain_core::op::OpKind;
    use brain_core::time::Timestamp;
    use std::sync::atomic::{AtomicU64, Ordering};

    /// A fresh path per call, so tests never share a file.
    fn scratch(name: &str) -> PathBuf {
        static NEXT: AtomicU64 = AtomicU64::new(0);
        let unique = NEXT.fetch_add(1, Ordering::Relaxed);
        let dir = std::env::temp_dir().join(format!("brain-store-{name}-{unique}"));
        let _ = std::fs::remove_dir_all(&dir);
        dir.join("nested").join("ops.jsonl")
    }

    fn op(id: &str) -> PendingOp {
        PendingOp::new(OpId::new(id), Timestamp::from_millis(0), OpKind::SessionStarted)
    }

    /// The whole point of the shared suite: a persistent log must be
    /// indistinguishable from the reference one, or a projection rebuilt from
    /// disk would not equal the same projection rebuilt from memory.
    #[test]
    fn a_file_log_is_indistinguishable_from_the_reference_log() {
        // `scratch` already hands out a distinct path per call, so every log the
        // suite builds is genuinely fresh - which is what `assert_starts_empty`
        // is checking and what a shared file would quietly break.
        conformance::assert_conforms(|| FileLog::open(scratch("conformance")).expect("opens"));
    }

    #[test]
    fn what_was_written_is_there_after_reopening() {
        let path = scratch("reopen");

        {
            let mut log = FileLog::open(&path).expect("opens");
            for n in 1..=5 {
                log.append(op(&format!("op-{n}"))).expect("appends");
            }
        }

        let reopened = FileLog::open(&path).expect("reopens");
        assert_eq!(reopened.len(), 5);
        assert_eq!(reopened.head(), Seq::new(5));
        assert!(reopened.recovered().is_none(), "nothing needed repairing");

        // And it keeps counting rather than starting again - I-3 across a
        // restart, which is the bug that ate the extension's log.
        let mut reopened = reopened;
        let next = reopened.append(op("op-6")).expect("appends");
        assert_eq!(next.seq(), Seq::new(6));
    }

    #[test]
    fn an_op_written_twice_is_stored_once_even_across_a_restart() {
        let path = scratch("idempotent");

        {
            let mut log = FileLog::open(&path).expect("opens");
            log.append(op("only-once")).expect("appends");
        }

        let mut reopened = FileLog::open(&path).expect("reopens");
        let again = reopened.append(op("only-once")).expect("appends");

        assert!(!again.is_new());
        assert_eq!(reopened.len(), 1);

        let lines = std::fs::read_to_string(&path).expect("readable");
        assert_eq!(lines.lines().count(), 1, "the duplicate reached the file");
    }

    #[test]
    fn a_torn_final_line_costs_the_op_in_flight_and_nothing_else() {
        let path = scratch("torn");

        {
            let mut log = FileLog::open(&path).expect("opens");
            for n in 1..=3 {
                log.append(op(&format!("op-{n}"))).expect("appends");
            }
        }

        // What a crash mid-append leaves behind: a fourth op, half written,
        // with no newline after it.
        let mut file = OpenOptions::new().append(true).open(&path).expect("opens");
        file.write_all(br#"{"id":"op-4","seq":4,"at":0,"kind":{"op":"sessi"#).expect("writes");
        drop(file);

        let reopened = FileLog::open(&path).expect("repairs rather than refusing");
        assert_eq!(reopened.len(), 3, "the three complete ops survived");
        assert!(reopened.recovered().is_some(), "and it said so");

        // The repair is durable: the next append must not write onto the end of
        // the partial bytes, which would turn incomplete into corrupt.
        let mut reopened = reopened;
        reopened.append(op("op-4")).expect("appends");
        drop(reopened);

        let again = FileLog::open(&path).expect("opens");
        assert_eq!(again.len(), 4);
        assert!(again.recovered().is_none(), "nothing left to repair");
    }

    #[test]
    fn damage_in_the_middle_is_refused_rather_than_skipped() {
        let path = scratch("corrupt");

        {
            let mut log = FileLog::open(&path).expect("opens");
            for n in 1..=3 {
                log.append(op(&format!("op-{n}"))).expect("appends");
            }
        }

        let good = std::fs::read_to_string(&path).expect("readable");
        let mut lines: Vec<&str> = good.lines().collect();
        lines[1] = "{ this is not an op }";
        std::fs::write(&path, lines.join("\n") + "\n").expect("writes");

        match FileLog::open(&path) {
            Err(StoreError::Corrupt { line, .. }) => assert_eq!(line, 2),
            other => panic!("skipping a damaged op silently loses it: {other:?}"),
        }
    }

    #[test]
    fn a_file_that_two_writers_fought_over_is_refused_by_name() {
        let path = scratch("contradiction");

        {
            let mut log = FileLog::open(&path).expect("opens");
            log.append(op("op-1")).expect("appends");
        }

        // Two ops claiming position 1 - what interleaved writers produce.
        let mut file = OpenOptions::new().append(true).open(&path).expect("opens");
        file.write_all(br#"{"id":"op-other","seq":1,"at":0,"kind":{"op":"session_started"}}"#)
            .expect("writes");
        file.write_all(b"\n").expect("writes");
        drop(file);

        match FileLog::open(&path) {
            Err(StoreError::Contradictory { line, detail }) => {
                assert_eq!(line, 2);
                assert!(detail.contains("position 1"), "got {detail}");
            }
            other => panic!("expected a refusal naming the contradiction: {other:?}"),
        }
    }

    #[test]
    fn an_empty_log_and_a_missing_file_are_the_same_thing() {
        let path = scratch("missing");
        let log = FileLog::open(&path).expect("opens a path that does not exist");

        assert!(log.is_empty());
        assert_eq!(log.head(), Seq::ORIGIN);
        assert!(log.recovered().is_none());
    }

    #[test]
    fn the_file_is_readable_without_our_code() {
        // The same promise the archive makes. `tail` should show you the last
        // thing that happened, with no tooling.
        let path = scratch("legible");
        let mut log = FileLog::open(&path).expect("opens");
        log.append(op("op-1")).expect("appends");

        let text = std::fs::read_to_string(&path).expect("readable");
        assert!(text.starts_with('{'), "got {text}");
        assert!(text.contains("\"op-1\""), "got {text}");
        assert!(text.ends_with('\n'), "every line is terminated");
    }

    #[test]
    fn storing_committed_ops_keeps_their_positions() {
        let path = scratch("store");

        // What a client does: its Session already sequenced these, so the file
        // must mirror those positions rather than mint new ones.
        let committed: Vec<Op> =
            (1..=4).map(|n| op(&format!("op-{n}")).commit(Seq::new(n * 10))).collect();

        {
            let mut log = FileLog::open(&path).expect("opens");
            assert_eq!(log.store(&committed).expect("writes"), 4);
            assert_eq!(log.head(), Seq::new(40), "the positions were kept, not renumbered");
        }

        let reopened = FileLog::open(&path).expect("reopens");
        assert_eq!(reopened.len(), 4);
        assert_eq!(reopened.head(), Seq::new(40));
    }

    #[test]
    fn storing_the_same_ops_again_writes_nothing() {
        // A retried sync sends an overlapping range. It has to be free.
        let path = scratch("store-again");
        let mut log = FileLog::open(&path).expect("opens");

        let committed: Vec<Op> =
            (1..=3).map(|n| op(&format!("op-{n}")).commit(Seq::new(n))).collect();

        assert_eq!(log.store(&committed).expect("writes"), 3);
        assert_eq!(log.store(&committed).expect("writes"), 0);
        assert_eq!(log.len(), 3);

        let lines = std::fs::read_to_string(&path).expect("readable");
        assert_eq!(lines.lines().count(), 3, "a duplicate reached the file");
    }

    #[test]
    fn a_bulk_store_of_many_ops_all_lands() {
        let path = scratch("bulk");

        {
            let mut log = FileLog::open(&path).expect("opens");
            let committed: Vec<Op> =
                (1..=500).map(|n| op(&format!("op-{n}")).commit(Seq::new(n))).collect();
            assert_eq!(log.store(&committed).expect("writes"), 500);
        }

        let reopened = FileLog::open(&path).expect("reopens");
        assert_eq!(reopened.len(), 500);
        assert_eq!(reopened.head(), Seq::new(500));
    }
}

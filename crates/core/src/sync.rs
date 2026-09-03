//! Syncing - a cursor and two verbs.
//!
//! Because the log is append-only and sequenced (ADR-0001), syncing needs no
//! merge algorithm, no vector clocks and no CRDT. A client says "I have
//! everything up to #412, give me the rest" and pushes whatever it wrote while
//! offline. That is the entire protocol.
//!
//! # Who assigns sequence numbers
//!
//! The server, always. A client holds two things:
//!
//! - a **synced log** of [`Op`]s carrying server-assigned sequence numbers, and
//! - an **outbox** of [`PendingOp`]s it has written but not yet pushed.
//!
//! Locally-written ops have no sequence number until the server grants one. That
//! removes the entire class of conflicts where two devices claim #413, at the
//! cost of a local op being invisible to the client's own projections until it
//! is either pushed or replayed from the outbox.
//!
//! # Order is arrival order, not wall-clock order
//!
//! Two devices offline at once will push in whatever order they reconnect, so
//! the log can contain an op timestamped 10:00 sitting after one timestamped
//! 10:01. **Every projection must tolerate this.** In practice that means
//! elapsed times can come out negative.
//!
//! The scheduler handles that in two places. [`crate::fsrs::Params::retrievability`]
//! floors elapsed time at zero rather than trusting its input, and
//! [`crate::fsrs::Params::next_state`] routes anything under a day - negative
//! included - to the same-day formula, which does not read elapsed time at all.
//! So a negative elapsed cannot reach a formula that would divide by it.
//!
//! Reordering the log to fix this would be worse: sequence numbers are what
//! cursors point at, so a reorder would silently invalidate every client's
//! cursor at once.

use crate::ids::Seq;
use crate::log::{Appended, LogError, OpLog};
use crate::op::{Op, PendingOp};
use std::error::Error;
use std::fmt;

/// The op schema this build speaks. Mirrors [`crate::SCHEMA_VERSION`].
use crate::SCHEMA_VERSION;

/// How many ops a single pull may carry.
///
/// Bounded so a client returning after months does not ask a server for a
/// hundred thousand rows in one response. The client simply pulls again; the
/// cursor makes that free.
pub const PAGE: usize = 500;

/// What can go wrong syncing.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum SyncError {
    /// The two sides speak different op schemas.
    ///
    /// Refused loudly rather than accommodated. A newer client pushing ops an
    /// older server cannot parse would have them silently dropped, and silent
    /// data loss is the one failure this architecture exists to prevent.
    SchemaMismatch {
        /// What the client speaks.
        client: u32,
        /// What the server speaks.
        server: u32,
    },
    /// The client's cursor points beyond the server's log.
    ///
    /// Means the server lost data or the client is talking to the wrong
    /// account. Either way, continuing would corrupt the client.
    CursorAhead {
        /// Where the client thinks it is.
        cursor: Seq,
        /// Where the server actually is.
        head: Seq,
    },
    /// Storage failed underneath.
    Log(LogError),
}

impl fmt::Display for SyncError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            SyncError::SchemaMismatch { client, server } => write!(
                f,
                "op schema mismatch: client speaks v{client}, server speaks v{server}"
            ),
            SyncError::CursorAhead { cursor, head } => write!(
                f,
                "client cursor {cursor} is ahead of server head {head}; the server lost data or this is the wrong account"
            ),
            SyncError::Log(inner) => write!(f, "{inner}"),
        }
    }
}

impl Error for SyncError {}

impl From<LogError> for SyncError {
    fn from(inner: LogError) -> Self {
        SyncError::Log(inner)
    }
}

/// A client asking for what it is missing.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Pull {
    /// Everything after this, please.
    pub since: Seq,
    /// The schema the client speaks.
    pub schema: u32,
}

impl Pull {
    /// A pull from a cursor, using this build's schema.
    pub fn since(cursor: Seq) -> Self {
        Self { since: cursor, schema: SCHEMA_VERSION }
    }

    /// A pull from the very beginning - a fresh device.
    pub fn everything() -> Self {
        Self::since(Seq::ORIGIN)
    }
}

/// What the server sends back.
#[derive(Clone, PartialEq, Debug)]
pub struct Delta {
    /// The ops, in sequence order.
    pub ops: Vec<Op>,
    /// Where the server's log ends.
    pub head: Seq,
}

impl Delta {
    /// Whether another pull is needed to catch up.
    ///
    /// Derived rather than sent as a flag: a flag can disagree with the payload,
    /// and this cannot.
    pub fn more_waiting(&self) -> bool {
        self.ops.last().is_some_and(|last| last.seq < self.head)
    }

    /// The cursor a client should hold after applying this.
    ///
    /// The last op received, **not** the server head. Advancing to the head
    /// after a partial page would skip everything the page could not fit.
    pub fn next_cursor(&self, current: Seq) -> Seq {
        self.ops.last().map_or(current, |last| last.seq)
    }
}

/// A client offering what it wrote while away.
#[derive(Clone, PartialEq, Debug)]
pub struct Push {
    /// Ops with no sequence number yet.
    pub ops: Vec<PendingOp>,
    /// The schema the client speaks.
    pub schema: u32,
}

impl Push {
    /// A push of these ops, using this build's schema.
    pub fn of(ops: Vec<PendingOp>) -> Self {
        Self { ops, schema: SCHEMA_VERSION }
    }
}

/// What the server did with a push.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct PushResult {
    /// One outcome per submitted op, in the order submitted.
    ///
    /// [`Appended::AlreadyPresent`] is the normal answer to a retry, not an
    /// error - that is what makes pushing safe to repeat after a timeout.
    pub outcomes: Vec<Appended>,
    /// Where the server's log ends now.
    pub head: Seq,
}

impl PushResult {
    /// How many ops were genuinely new.
    pub fn accepted(&self) -> usize {
        self.outcomes.iter().filter(|outcome| outcome.is_new()).count()
    }

    /// How many were recognised as already present.
    pub fn duplicates(&self) -> usize {
        self.outcomes.len() - self.accepted()
    }
}

/// Serves pulls and pushes from a log.
///
/// Pure apart from the log itself, so the same code runs in the server and in
/// any peer-to-peer arrangement later.
#[derive(Debug)]
pub struct Server<L: OpLog> {
    log: L,
}

impl<L: OpLog> Server<L> {
    /// Wraps a log.
    pub fn new(log: L) -> Self {
        Self { log }
    }

    /// The log underneath.
    pub fn log(&self) -> &L {
        &self.log
    }

    /// Answers a pull, at most [`PAGE`] ops at a time.
    pub fn pull(&self, request: &Pull) -> Result<Delta, SyncError> {
        Self::check_schema(request.schema)?;

        let head = self.log.head();
        if request.since > head {
            return Err(SyncError::CursorAhead { cursor: request.since, head });
        }

        let mut ops = Vec::new();
        self.log.read_after(request.since, &mut ops)?;
        ops.truncate(PAGE);

        Ok(Delta { ops, head })
    }

    /// Accepts a push, assigning sequence numbers.
    ///
    /// All-or-nothing on schema, op-by-op on everything else: one duplicate must
    /// not reject the batch around it, or a client that timed out mid-push could
    /// never make progress.
    pub fn push(&mut self, request: Push) -> Result<PushResult, SyncError> {
        Self::check_schema(request.schema)?;

        let mut outcomes = Vec::with_capacity(request.ops.len());
        for op in request.ops {
            outcomes.push(self.log.append(op)?);
        }

        Ok(PushResult { outcomes, head: self.log.head() })
    }

    fn check_schema(client: u32) -> Result<(), SyncError> {
        if client == SCHEMA_VERSION {
            Ok(())
        } else {
            Err(SyncError::SchemaMismatch { client, server: SCHEMA_VERSION })
        }
    }
}

/// A client's view of how far it has synced.
///
/// Holds the cursor and the outbox. Deliberately does no I/O - a surface owns
/// the transport and hands results back here.
#[derive(Clone, Default, Debug)]
pub struct Client {
    cursor: Seq,
    outbox: Vec<PendingOp>,
}

impl Client {
    /// A client that has never synced.
    pub fn new() -> Self {
        Self::default()
    }

    /// A client resuming from a stored cursor.
    pub fn resuming_at(cursor: Seq) -> Self {
        Self { cursor, outbox: Vec::new() }
    }

    /// How far this client has caught up.
    pub fn cursor(&self) -> Seq {
        self.cursor
    }

    /// Queues a locally-written op for the next push.
    pub fn write(&mut self, op: PendingOp) {
        self.outbox.push(op);
    }

    /// Ops waiting to be pushed.
    pub fn outbox(&self) -> &[PendingOp] {
        &self.outbox
    }

    /// Whether anything needs sending.
    pub fn has_unsent(&self) -> bool {
        !self.outbox.is_empty()
    }

    /// The pull this client should make next.
    pub fn next_pull(&self) -> Pull {
        Pull::since(self.cursor)
    }

    /// The push this client should make next, if any.
    pub fn next_push(&self) -> Option<Push> {
        (!self.outbox.is_empty()).then(|| Push::of(self.outbox.clone()))
    }

    /// Records a delta, advancing the cursor.
    ///
    /// Returns the ops for the caller to fold into its projections. The cursor
    /// advances to the last op actually received, so a truncated page resumes
    /// correctly rather than skipping the remainder.
    pub fn accept<'delta>(&mut self, delta: &'delta Delta) -> &'delta [Op] {
        self.cursor = delta.next_cursor(self.cursor);
        &delta.ops
    }

    /// Clears the outbox after a successful push.
    ///
    /// Takes the result so the count can be checked: a mismatch means the
    /// transport dropped something, and clearing the outbox then would lose it
    /// permanently.
    pub fn confirm_push(&mut self, result: &PushResult) -> Result<(), SyncError> {
        if result.outcomes.len() != self.outbox.len() {
            return Err(SyncError::Log(LogError::Storage(format!(
                "push returned {} outcomes for {} ops; refusing to clear the outbox",
                result.outcomes.len(),
                self.outbox.len()
            ))));
        }
        self.outbox.clear();
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::OpId;
    use crate::log::MemoryLog;
    use crate::op::OpKind;
    use crate::time::Timestamp;

    fn op(id: &str) -> PendingOp {
        PendingOp::new(OpId::new(id), Timestamp::from_millis(0), OpKind::SessionStarted)
    }

    fn server_with(count: usize) -> Server<MemoryLog> {
        let mut server = Server::new(MemoryLog::new());
        let ops: Vec<PendingOp> = (1..=count).map(|n| op(&format!("op-{n}"))).collect();
        server.push(Push::of(ops)).expect("push succeeds");
        server
    }

    #[test]
    fn a_fresh_client_pulls_everything() {
        let server = server_with(5);
        let client = Client::new();

        let delta = server.pull(&client.next_pull()).expect("pull succeeds");
        assert_eq!(delta.ops.len(), 5);
        assert_eq!(delta.head, Seq::new(5));
        assert!(!delta.more_waiting());
    }

    #[test]
    fn a_cursor_fetches_only_what_is_missing() {
        let server = server_with(5);
        let mut client = Client::resuming_at(Seq::new(3));

        let delta = server.pull(&client.next_pull()).expect("pull succeeds");
        assert_eq!(delta.ops.len(), 2);
        assert_eq!(delta.ops[0].seq, Seq::new(4));

        client.accept(&delta);
        assert_eq!(client.cursor(), Seq::new(5));
    }

    #[test]
    fn a_caught_up_client_gets_nothing_and_keeps_its_cursor() {
        let server = server_with(3);
        let mut client = Client::resuming_at(Seq::new(3));

        let delta = server.pull(&client.next_pull()).expect("pull succeeds");
        assert!(delta.ops.is_empty());

        client.accept(&delta);
        assert_eq!(client.cursor(), Seq::new(3), "an empty delta must not move the cursor");
    }

    #[test]
    fn pages_are_bounded_and_resume_from_the_last_op_received() {
        let server = server_with(PAGE + 40);
        let mut client = Client::new();

        let first = server.pull(&client.next_pull()).expect("pull succeeds");
        assert_eq!(first.ops.len(), PAGE);
        assert!(first.more_waiting(), "a truncated page must say so");

        client.accept(&first);
        // The cursor sits at the last op received, not the server head - the
        // difference is the 40 ops that would otherwise be skipped forever.
        assert_eq!(client.cursor(), Seq::new(PAGE as u64));

        let second = server.pull(&client.next_pull()).expect("pull succeeds");
        assert_eq!(second.ops.len(), 40);
        assert!(!second.more_waiting());

        client.accept(&second);
        assert_eq!(client.cursor(), second.head);
    }

    #[test]
    fn pushing_assigns_sequence_numbers() {
        let mut server = Server::new(MemoryLog::new());
        let mut client = Client::new();

        client.write(op("local-1"));
        client.write(op("local-2"));
        assert!(client.has_unsent());

        let result = server.push(client.next_push().expect("something to push")).expect("push");
        assert_eq!(result.accepted(), 2);
        assert_eq!(result.head, Seq::new(2));

        client.confirm_push(&result).expect("confirmed");
        assert!(!client.has_unsent());
    }

    #[test]
    fn re_pushing_after_a_timeout_is_safe() {
        // The push landed; the response did not. The client retries.
        let mut server = Server::new(MemoryLog::new());
        let ops = vec![op("local-1"), op("local-2")];

        let first = server.push(Push::of(ops.clone())).expect("push");
        assert_eq!(first.accepted(), 2);

        let retry = server.push(Push::of(ops)).expect("push");
        assert_eq!(retry.accepted(), 0);
        assert_eq!(retry.duplicates(), 2);
        assert_eq!(server.log().len(), 2, "a retry must not double the log");
    }

    #[test]
    fn one_duplicate_does_not_reject_the_batch_around_it() {
        let mut server = Server::new(MemoryLog::new());
        server.push(Push::of(vec![op("local-1")])).expect("push");

        let result = server
            .push(Push::of(vec![op("local-1"), op("local-2"), op("local-3")]))
            .expect("push");

        assert_eq!(result.accepted(), 2);
        assert_eq!(result.duplicates(), 1);
        assert_eq!(server.log().len(), 3);
    }

    #[test]
    fn a_schema_mismatch_is_refused_loudly_in_both_directions() {
        // Silent dropping of unparseable ops is the one failure this whole
        // architecture exists to prevent.
        let mut server = server_with(1);

        let stale_pull = Pull { since: Seq::ORIGIN, schema: SCHEMA_VERSION - 1 };
        assert_eq!(
            server.pull(&stale_pull),
            Err(SyncError::SchemaMismatch {
                client: SCHEMA_VERSION - 1,
                server: SCHEMA_VERSION
            })
        );

        let ahead_push = Push { ops: vec![op("x")], schema: SCHEMA_VERSION + 1 };
        assert_eq!(
            server.push(ahead_push),
            Err(SyncError::SchemaMismatch {
                client: SCHEMA_VERSION + 1,
                server: SCHEMA_VERSION
            })
        );
    }

    #[test]
    fn a_cursor_past_the_server_head_is_refused() {
        let server = server_with(3);
        let request = Pull::since(Seq::new(9));

        assert_eq!(
            server.pull(&request),
            Err(SyncError::CursorAhead { cursor: Seq::new(9), head: Seq::new(3) })
        );
    }

    #[test]
    fn the_outbox_survives_a_mismatched_push_response() {
        let mut client = Client::new();
        client.write(op("local-1"));
        client.write(op("local-2"));

        // The transport dropped one. Clearing now would lose it permanently.
        let short =
            PushResult { outcomes: vec![Appended::Committed(Seq::new(1))], head: Seq::new(1) };

        assert!(client.confirm_push(&short).is_err());
        assert_eq!(client.outbox().len(), 2, "unconfirmed ops must survive");
    }

    #[test]
    fn two_devices_converge_on_the_same_log() {
        let mut server = Server::new(MemoryLog::new());

        let mut phone = Client::new();
        let mut laptop = Client::new();

        phone.write(op("phone-1"));
        laptop.write(op("laptop-1"));

        let phone_result =
            server.push(phone.next_push().expect("push")).expect("push succeeds");
        phone.confirm_push(&phone_result).expect("confirmed");

        let laptop_result =
            server.push(laptop.next_push().expect("push")).expect("push succeeds");
        laptop.confirm_push(&laptop_result).expect("confirmed");

        let to_phone = server.pull(&phone.next_pull()).expect("pull");
        let to_laptop = server.pull(&laptop.next_pull()).expect("pull");
        phone.accept(&to_phone);
        laptop.accept(&to_laptop);

        assert_eq!(phone.cursor(), laptop.cursor());
        assert_eq!(phone.cursor(), Seq::new(2));
    }

    #[test]
    fn log_order_is_arrival_order_not_wall_clock_order() {
        // Two devices offline at once push in reconnect order, so a later
        // timestamp can precede an earlier one. Projections must tolerate it -
        // see the module docs and fsrs::retrievability's elapsed floor.
        let mut server = Server::new(MemoryLog::new());

        let late = PendingOp::new(
            OpId::new("late"),
            Timestamp::from_millis(10_000),
            OpKind::SessionStarted,
        );
        let early = PendingOp::new(
            OpId::new("early"),
            Timestamp::from_millis(1_000),
            OpKind::SessionStarted,
        );

        server.push(Push::of(vec![late, early])).expect("push");

        let delta = server.pull(&Pull::everything()).expect("pull");
        assert!(delta.ops[0].at > delta.ops[1].at);
        assert!(delta.ops[0].seq < delta.ops[1].seq);
    }
}

//! The wire format.
//!
//! `sync::Pull`, `Delta`, `Push` and `PushResult` are deliberately not
//! `Serialize` in the core: the core's types are internal and must stay free to
//! change, and a wire contract that moves whenever a field is renamed is not a
//! contract. These DTOs are the contract, and they are the same idea as the
//! DTOs in `crates/wasm` - see ADR-0002.

use brain_core::ids::Seq;
use brain_core::log::Appended;
use brain_core::op::{Op, PendingOp};
use brain_core::sync::{Delta, PushResult};
use serde::{Deserialize, Serialize};

/// `GET /v1/ops?since=…&schema=…`
#[derive(Debug, Deserialize)]
pub struct PullQuery {
    /// Everything after this sequence number.
    #[serde(default)]
    pub since: u64,
    /// The op schema the client speaks. Mismatches are refused, not translated.
    pub schema: u32,
}

/// What a pull returns.
#[derive(Debug, Serialize)]
pub struct DeltaDto {
    /// The ops, in sequence order.
    pub ops: Vec<Op>,
    /// Where the log ends right now.
    pub head: u64,
    /// Whether another pull is needed to catch up.
    ///
    /// Derived from the payload rather than tracked, so it cannot disagree
    /// with it.
    pub more: bool,
    /// The cursor the client should hold after applying this.
    ///
    /// The last op received, **not** the head: advancing to the head after a
    /// partial page would skip everything the page could not fit. Sent rather
    /// than left to the client to work out, because getting it wrong loses data
    /// silently and every client would have to get it right independently.
    pub cursor: u64,
}

impl DeltaDto {
    /// Shapes a delta for the wire, from the cursor the client sent.
    pub fn of(delta: Delta, current: Seq) -> Self {
        Self {
            more: delta.more_waiting(),
            cursor: delta.next_cursor(current).get(),
            head: delta.head.get(),
            ops: delta.ops,
        }
    }
}

/// `POST /v1/ops`
#[derive(Debug, Deserialize)]
pub struct PushBody {
    /// Ops with no sequence number yet.
    pub ops: Vec<PendingOp>,
    /// The op schema the client speaks.
    pub schema: u32,
}

/// What a push did.
#[derive(Debug, Serialize)]
pub struct PushResultDto {
    /// How many ops were genuinely new.
    pub accepted: usize,
    /// How many were already present.
    ///
    /// Not an error. A retry after a timeout is supposed to land here, and that
    /// is what makes pushing safe to repeat.
    pub duplicates: usize,
    /// The sequence number each op ended up at, in the order submitted.
    ///
    /// Returned so a client can stamp its outbox rather than pulling its own
    /// writes straight back.
    pub seqs: Vec<u64>,
    /// Where the log ends now.
    pub head: u64,
}

impl From<PushResult> for PushResultDto {
    fn from(result: PushResult) -> Self {
        Self {
            accepted: result.accepted(),
            duplicates: result.duplicates(),
            seqs: result
                .outcomes
                .iter()
                .map(|outcome| match outcome {
                    Appended::Committed(seq) | Appended::AlreadyPresent(seq) => seq.get(),
                })
                .collect(),
            head: result.head.get(),
        }
    }
}

/// What a blob upload returns.
#[derive(Debug, Serialize)]
pub struct BlobStored {
    /// The content hash, echoed back.
    pub hash: String,
    /// How many bytes are held.
    pub bytes: usize,
    /// Whether these bytes were already present.
    ///
    /// Content addressing makes storage idempotent and shared: two users who
    /// save the same PDF store it once.
    pub duplicate: bool,
}

/// An error, in one shape.
#[derive(Debug, Serialize)]
pub struct Fault {
    /// A stable machine-readable code.
    pub error: &'static str,
    /// What went wrong, for a human reading a log.
    pub detail: String,
}

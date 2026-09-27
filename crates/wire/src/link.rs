//! A paired browser and phone trading ops, against a `Session` (ADR-0069).
//!
//! `brain_link` holds the arithmetic and the sealing. This holds what is
//! sealed (pages of ops) and the two cursors that let an interrupted exchange
//! resume where it stopped. Hex and base64 in, JSON out, like the rest of this
//! crate, so neither boundary ever passes raw bytes.
//!
//! ```text
//!   browser                                   phone
//!   call(mine_after, theirs_after) ──sealed──> answer: merge, page of its own
//!   take: merge, move both cursors <──sealed── ops after theirs_after, minus
//!                                              what the browser just sent
//! ```
//!
//! Cursors are positions in each device's own log, which only ever grows, so
//! "everything after here" is exact. Neither device ever reads the other's
//! positions as its own: `mine_after` is the browser's, `theirs_after` the
//! phone's, and each is only compared with the log it came from.

use brain_core::ids::{OpId, Seq};
use brain_core::log::OpLog;
use brain_core::op::Op;
use brain_core::session::Session;
use brain_link::{
    commitment, digits, from_base64, from_hex, say_digits, to_base64, to_hex, Channel,
    Direction, Secret, Whereabouts, KEY_LEN, NONCE_LEN,
};
use serde::{Deserialize, Serialize};
use std::collections::BTreeSet;

use crate::encode;

// ---- where the phone is ----

/// The code the phone shows for an address and port slot. `{"code": "ABCD-EFGH"}`.
pub fn where_code(host: &str, slot: u8) -> Result<String, String> {
    let here = Whereabouts::new(host, slot).map_err(|e| e.to_string())?;
    encode(&CodeDto { code: here.code() })
}

/// Where a typed code points. `{"host": "192.168.1.20", "port": 47312}`.
///
/// A typo comes back as an error saying so, which is the difference between a
/// person checking the code and a person deciding the phone is broken.
pub fn find(code: &str) -> Result<String, String> {
    let here = Whereabouts::parse(code).map_err(|e| e.to_string())?;
    encode(&FoundDto { host: here.host(), port: here.port() })
}

// ---- who is calling ----

/// This device's public key, from the secret it keeps. `{"public": hex}`.
pub fn public_key(secret_hex: &str) -> Result<String, String> {
    encode(&PublicDto { public: to_hex(&secret(secret_hex)?.public()) })
}

/// The phone's second step: its public key, and a commitment to its nonce made
/// before it has seen the browser's. `{"public": hex, "commit": hex}`.
pub fn commit(
    listener_secret_hex: &str,
    caller_public_hex: &str,
    listener_nonce_hex: &str,
) -> Result<String, String> {
    let listener = secret(listener_secret_hex)?.public();
    let caller = key("browser's key", caller_public_hex)?;
    let nonce = key("phone's pairing nonce", listener_nonce_hex)?;
    encode(&CommitDto {
        public: to_hex(&listener),
        commit: to_hex(&commitment(&listener, &caller, &nonce)),
    })
}

/// The six digits, as the phone works them out. `{"digits": "042 917"}`.
pub fn pairing_digits(
    caller_public_hex: &str,
    listener_public_hex: &str,
    caller_nonce_hex: &str,
    listener_nonce_hex: &str,
) -> Result<String, String> {
    let n = digits(
        &key("browser's key", caller_public_hex)?,
        &key("phone's key", listener_public_hex)?,
        &key("browser's pairing nonce", caller_nonce_hex)?,
        &key("phone's pairing nonce", listener_nonce_hex)?,
    );
    encode(&DigitsDto { digits: say_digits(n) })
}

/// The six digits, as the browser works them out: only after checking that the
/// nonce the phone revealed is the one it committed to.
///
/// A broken commitment is refused outright rather than shown as digits that
/// happen not to match. It is not a typo; it is the one signature somebody in
/// the middle leaves.
pub fn checked_digits(
    commit_hex: &str,
    caller_public_hex: &str,
    listener_public_hex: &str,
    caller_nonce_hex: &str,
    listener_nonce_hex: &str,
) -> Result<String, String> {
    let caller = key("browser's key", caller_public_hex)?;
    let listener = key("phone's key", listener_public_hex)?;
    let listener_nonce = key("phone's pairing nonce", listener_nonce_hex)?;
    let promised = key("phone's commitment", commit_hex)?;

    if commitment(&listener, &caller, &listener_nonce) != promised {
        return Err("the phone answered with something other than what it promised, so this \
                    is not the phone it claimed to be. Nothing was paired - start again, on \
                    a network you trust"
            .to_owned());
    }
    pairing_digits(caller_public_hex, listener_public_hex, caller_nonce_hex, listener_nonce_hex)
}

// ---- the exchange ----

/// What the browser seals for the phone.
#[derive(Serialize, Deserialize)]
struct Request {
    /// How far into the phone's log the browser already is.
    after: u64,
    /// The browser's ops the phone has not taken yet.
    ops: Vec<Op>,
}

/// What the phone seals for the browser.
#[derive(Serialize, Deserialize)]
struct Reply {
    /// The phone's ops after `after`, minus what the browser just sent.
    ops: Vec<Op>,
    /// The last position of the phone's log this page covers.
    through: u64,
    /// Whether the phone has more after `through`.
    more: bool,
}

/// The browser's call: a page of its own ops after `mine_after`, sealed for the
/// pinned phone, asking for the phone's ops after `theirs_after`.
///
/// Returns `{"body": base64, "through": N, "more": bool, "sending": N}`.
/// `through` is the last position of this device's log the page covers - hand it
/// to [`take`] - and `more` says the page stopped short.
#[allow(clippy::too_many_arguments)]
pub fn call(
    session: &Session,
    secret_hex: &str,
    listener_public_hex: &str,
    nonce_hex: &str,
    mine_after: u64,
    theirs_after: u64,
    limit: usize,
) -> Result<String, String> {
    let channel =
        Channel::caller(&secret(secret_hex)?, &key("phone's key", listener_public_hex)?)
            .map_err(|e| e.to_string())?;
    let nonce = sealing_nonce(nonce_hex)?;

    // A log shorter than this device's own cursor was wiped and started again,
    // and whatever the phone sent before went with it. Ask for everything: the
    // merge on this side skips what is already held, so asking again is free.
    let rebuilt = mine_after > session.head().get();
    let theirs_after = if rebuilt { 0 } else { theirs_after };

    let (ops, through, more) = page(session, mine_after, limit, &BTreeSet::new())?;
    let request = Request { after: theirs_after, ops };

    let sending = request.ops.len();
    let plain =
        serde_json::to_vec(&request).map_err(|e| format!("could not encode the call: {e}"))?;
    let sealed =
        channel.seal(Direction::ToListener, &nonce, &plain).map_err(|e| e.to_string())?;
    encode(&CallDto { body: to_base64(&sealed), through, more, sending })
}

/// The phone's answer to a pinned browser: merges what it sent and seals a page
/// of the phone's own ops after where the browser said it was - **leaving out
/// the ops the browser has just sent**, so nothing is echoed back.
///
/// Returns `{"body": base64, "merged": N, "taken": [...]}`. `taken` is exactly
/// the ops this log did not hold, at their new positions, for a surface that
/// persists the log itself. The C boundary writes them through before it
/// answers.
pub fn answer(
    session: &mut Session,
    secret_hex: &str,
    caller_public_hex: &str,
    nonce_hex: &str,
    body_base64: &str,
    limit: usize,
) -> Result<String, String> {
    let channel =
        Channel::listener(&secret(secret_hex)?, &key("browser's key", caller_public_hex)?)
            .map_err(|e| e.to_string())?;
    let nonce = sealing_nonce(nonce_hex)?;

    let sealed = from_base64(body_base64).map_err(|e| e.to_string())?;
    let plain = channel.open(Direction::ToListener, &sealed).map_err(|e| e.to_string())?;
    let request: Request = serde_json::from_slice(&plain)
        .map_err(|e| format!("the browser's call opened but is not a page of ops: {e}"))?;

    let sent: BTreeSet<OpId> = request.ops.iter().map(|op| op.id.clone()).collect();
    let taken = session.merge(request.ops).map_err(|e| format!("could not merge: {e}"))?;

    let (ops, through, more) = page(session, request.after, limit, &sent)?;
    let reply = Reply { ops, through, more };

    let plain =
        serde_json::to_vec(&reply).map_err(|e| format!("could not encode the answer: {e}"))?;
    let sealed =
        channel.seal(Direction::ToCaller, &nonce, &plain).map_err(|e| e.to_string())?;
    encode(&AnswerDto { body: to_base64(&sealed), merged: taken.len(), taken })
}

/// The browser takes the phone's answer: merges its ops and moves both cursors.
///
/// `through` and `more` are what [`call`] returned for this call. Returns
/// `{"taken": [...], "merged": N, "mine_after": N, "theirs_after": N, "more": bool}`:
/// persist `taken`, keep both cursors, and call again while `more`.
pub fn take(
    session: &mut Session,
    secret_hex: &str,
    listener_public_hex: &str,
    body_base64: &str,
    through: u64,
    more: bool,
) -> Result<String, String> {
    let channel =
        Channel::caller(&secret(secret_hex)?, &key("phone's key", listener_public_hex)?)
            .map_err(|e| e.to_string())?;

    let sealed = from_base64(body_base64).map_err(|e| e.to_string())?;
    let plain = channel.open(Direction::ToCaller, &sealed).map_err(|e| e.to_string())?;
    let reply: Reply = serde_json::from_slice(&plain)
        .map_err(|e| format!("the phone's answer opened but is not a page of ops: {e}"))?;

    let head_before = session.head().get();
    let taken = session.merge(reply.ops).map_err(|e| format!("could not merge: {e}"))?;

    // Everything this merge committed came from the phone. When the phone had
    // taken all of ours up to where the log stood, the ops just taken sit
    // straight after that and the phone has them already - so the cursor moves
    // past them, and the next call does not send the phone its own ops back.
    // Anything recorded here while the call was out sits before them and keeps
    // the cursor where the phone's acknowledgement put it.
    let mine_after = if through >= head_before { session.head().get() } else { through };

    encode(&TakeDto {
        merged: taken.len(),
        taken,
        mine_after,
        theirs_after: reply.through,
        more: more || reply.more,
    })
}

/// This log's ops after `after`, up to `limit`, skipping `skip`.
///
/// Returns the page, the last position it covers - skipped ops included, so a
/// cursor moves past them - and whether anything is left. A cursor ahead of the
/// head means the log was wiped and rebuilt since the other side last saw it;
/// that restarts from the beginning rather than waiting forever for positions
/// that will never be written again.
fn page(
    session: &Session,
    after: u64,
    limit: usize,
    skip: &BTreeSet<OpId>,
) -> Result<(Vec<Op>, u64, bool), String> {
    let limit = if limit == 0 { brain_core::sync::PAGE } else { limit };
    let after = if after > session.head().get() { 0 } else { after };

    let mut held = Vec::new();
    session
        .log()
        .read_after(Seq::new(after), &mut held)
        .map_err(|e| format!("could not read the log: {e}"))?;

    let mut ops = Vec::new();
    let mut through = after;
    let mut more = false;
    for op in held {
        if ops.len() == limit {
            more = true;
            break;
        }
        through = op.seq.get();
        if !skip.contains(&op.id) {
            ops.push(op);
        }
    }
    Ok((ops, through, more))
}

// ---- a connector's copy (ADR-0089 §5) ----
//
// Not pairing, and not between two of one reader's devices: this seals the
// copy the phone publishes for an AI app the reader connected, so that the host
// keeping it cannot read it. Here because this is where the audited primitives
// already are, and because the phone seals through the C boundary while the
// host opens through the WASM one - one implementation, two boundaries (I-9).

/// Where a connector's copy is filed. `{"slot": hex}`.
///
/// Derived from the connector's secret and impossible to turn back into it, so
/// it is what the phone sends when it publishes.
pub fn lend_slot(secret_hex: &str) -> Result<String, String> {
    let lent = lent(secret_hex)?;
    encode(&SlotDto { slot: to_hex(&lent.slot()) })
}

/// What the host keeps to recognise the phone's later writes to a slot.
/// `{"proof": hex}`.
pub fn lend_proof(write_secret_hex: &str) -> Result<String, String> {
    let write = key("write secret", write_secret_hex)?;
    encode(&ProofDto { proof: to_hex(&brain_link::lend::write_proof(&write)) })
}

/// Seals a copy for its slot. `{"slot": hex, "body": base64}`.
///
/// `copy` is what the core answered for the connector - `brain_wire::studied`
/// or `brain_wire::written` - passed through untouched. `nonce_hex` must be 24
/// fresh random bytes every time.
pub fn lend_seal(secret_hex: &str, nonce_hex: &str, copy: &str) -> Result<String, String> {
    let lent = lent(secret_hex)?;
    let sealed =
        lent.seal(&sealing_nonce(nonce_hex)?, copy.as_bytes()).map_err(|e| e.to_string())?;
    encode(&SealedDto { slot: to_hex(&lent.slot()), body: to_base64(&sealed) })
}

/// Opens a copy with the secret from its address, answering the copy exactly
/// as it was sealed - JSON already, so it is not wrapped again.
pub fn lend_open(secret_hex: &str, body_base64: &str) -> Result<String, String> {
    let lent = lent(secret_hex)?;
    let sealed = from_base64(body_base64).map_err(|e| e.to_string())?;
    let plain = lent.open(&sealed).map_err(|e| e.to_string())?;
    String::from_utf8(plain).map_err(|_| "the copy opened but is not text".to_owned())
}

fn lent(secret_hex: &str) -> Result<brain_link::lend::Lent, String> {
    brain_link::lend::Lent::from_secret(&key("connector secret", secret_hex)?)
        .map_err(|e| e.to_string())
}

#[derive(Serialize)]
struct SlotDto {
    slot: String,
}

#[derive(Serialize)]
struct ProofDto {
    proof: String,
}

#[derive(Serialize)]
struct SealedDto {
    slot: String,
    body: String,
}

fn secret(hex: &str) -> Result<Secret, String> {
    Ok(Secret::from_bytes(key("device secret", hex)?))
}

pub(crate) fn key(what: &'static str, hex: &str) -> Result<[u8; KEY_LEN], String> {
    from_hex(what, hex).map_err(|e| e.to_string())
}

pub(crate) fn sealing_nonce(hex: &str) -> Result<[u8; NONCE_LEN], String> {
    from_hex("sealing nonce", hex).map_err(|e| e.to_string())
}

#[derive(Serialize)]
struct CodeDto {
    code: String,
}

#[derive(Serialize)]
struct FoundDto {
    host: String,
    port: u16,
}

#[derive(Serialize)]
struct PublicDto {
    public: String,
}

#[derive(Serialize)]
struct CommitDto {
    public: String,
    commit: String,
}

#[derive(Serialize)]
struct DigitsDto {
    digits: String,
}

#[derive(Serialize)]
struct CallDto {
    body: String,
    through: u64,
    more: bool,
    /// How many ops this call carries, so a screen can say what it did.
    sending: usize,
}

#[derive(Serialize)]
struct AnswerDto {
    body: String,
    merged: usize,
    taken: Vec<Op>,
}

#[derive(Serialize)]
struct TakeDto {
    taken: Vec<Op>,
    merged: usize,
    mine_after: u64,
    theirs_after: u64,
    more: bool,
}

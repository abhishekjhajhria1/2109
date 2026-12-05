//! Two of one reader's devices trading ops, against a `Session` (ADR-0069,
//! link v2).
//!
//! `brain_link` holds the arithmetic and the sealing. This holds what is
//! sealed (pages of ops), the two cursors that let an interrupted exchange
//! resume where it stopped, and the schema number that decides whether a page
//! can be taken at all. Hex and base64 in, JSON out, like the rest of this
//! crate, so neither boundary ever passes raw bytes.
//!
//! ```text
//!   caller                                     listener
//!   call(mine_after, theirs_after) ──sealed──> answer: merge, page of its own
//!     -> body + ticket                         ops after theirs_after, minus
//!   take(ticket, answer): merge, <──sealed──── what the caller just sent;
//!     move both cursors                        bound to the call's nonce
//! ```
//!
//! **Who is which.** The listener shows a code; the caller types it. A browser
//! can only call. Since v2 a phone can call too - another phone, or one day a
//! laptop - and nothing here knows or cares which device is which.
//!
//! **Cursors** are positions in each device's own log, which only ever grows,
//! so "everything after here" is exact. Neither device ever reads the other's
//! positions as its own: `mine_after` is the caller's, `theirs_after` the
//! listener's, and each is only compared with the log it came from. A cursor
//! moves only past what the other device actually took.
//!
//! **Schema.** Both pages carry the op schema their build speaks, and the
//! number decides - never whether the ops happened to decode. A widening
//! schema step adds fields with `#[serde(default)]`, so a newer op often
//! *does* decode on an older build, with the new field silently dropped; and
//! once merged and passed on, it is dropped forever. So:
//!
//! - **the same schema**: each side takes the other's ops;
//! - **an older one**: the newer side brings the older ops forward
//!   (`migrate`) and takes them, and sends none of its own back - they may
//!   carry what the older build cannot keep;
//! - **a newer one**: the older side takes nothing, still sends its own
//!   page, and says so (`took: false`), so the newer side keeps its cursor.
//!
//! **Switches stay home.** An op that [`OpKind::stays_on_device`] is never
//! sent and never taken: a grant to read or act was given to one device.
//!
//! [`OpKind::stays_on_device`]: brain_core::op::OpKind::stays_on_device

use brain_core::ids::Seq;
use brain_core::log::OpLog;
use brain_core::migrate;
use brain_core::op::Op;
use brain_core::session::Session;
use brain_core::SCHEMA_VERSION;
use brain_link::{
    commitment, digits, from_base64, from_hex, pick_address, say_digits, to_base64, to_hex,
    Channel, Secret, Whereabouts, KEY_LEN, NONCE_LEN,
};
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::cmp::Ordering;
use std::collections::BTreeSet;

use crate::encode;

// ---- where the listener is ----

/// The code a listener shows for an address and port slot. `{"code": "ABCD-EFGH"}`.
pub fn where_code(host: &str, slot: u8) -> Result<String, String> {
    let here = Whereabouts::new(host, slot).map_err(|e| e.to_string())?;
    encode(&CodeDto { code: here.code() })
}

/// Where a typed code points. `{"host": "192.168.1.20", "port": 47312}`.
///
/// A typo comes back as an error saying so, which is the difference between a
/// person checking the code and a person deciding the other device is broken.
pub fn find(code: &str) -> Result<String, String> {
    let here = Whereabouts::parse(code).map_err(|e| e.to_string())?;
    encode(&FoundDto { host: here.host(), port: here.port() })
}

/// Which of this device's addresses its code should carry.
/// `{"address": "192.168.43.1"}`, or `{"address": null}` when none can be
/// reached from another device on the same network.
///
/// `candidates_json` is every interface's IPv4 address as the surface found
/// it: `[{"name": "wlan0", "address": "192.168.1.20"}, ...]`. An address that
/// is not dotted IPv4 - an IPv6 one, say - is passed over rather than refused,
/// so a surface can hand over everything it found. The ranking is
/// [`brain_link::pick_address`].
pub fn pick(candidates_json: &str) -> Result<String, String> {
    let candidates: Vec<CandidateDto> = serde_json::from_str(candidates_json).map_err(|e| {
        format!("the addresses are not a list of {{\"name\", \"address\"}}: {e}")
    })?;
    let parsed: Vec<(&str, [u8; 4])> = candidates
        .iter()
        .filter_map(|c| Whereabouts::new(&c.address, 0).ok().map(|w| (c.name.as_str(), w.ip)))
        .collect();
    let address = pick_address(&parsed).map(|ip| Whereabouts { ip, slot: 0 }.host());
    encode(&PickedDto { address })
}

// ---- who is calling ----

/// This device's public key, from the secret it keeps. `{"public": hex}`.
pub fn public_key(secret_hex: &str) -> Result<String, String> {
    encode(&PublicDto { public: to_hex(&secret(secret_hex)?.public()) })
}

/// The listener's second step: its public key, and a commitment to its nonce
/// made before it has seen the caller's. `{"public": hex, "commit": hex}`.
pub fn commit(
    listener_secret_hex: &str,
    caller_public_hex: &str,
    listener_nonce_hex: &str,
) -> Result<String, String> {
    let listener = secret(listener_secret_hex)?.public();
    let caller = key("other device's key", caller_public_hex)?;
    let nonce = key("pairing nonce", listener_nonce_hex)?;
    encode(&CommitDto {
        public: to_hex(&listener),
        commit: to_hex(&commitment(&listener, &caller, &nonce)),
    })
}

/// The six digits, as the listener works them out. `{"digits": "042 917"}`.
pub fn pairing_digits(
    caller_public_hex: &str,
    listener_public_hex: &str,
    caller_nonce_hex: &str,
    listener_nonce_hex: &str,
) -> Result<String, String> {
    let n = digits(
        &key("calling device's key", caller_public_hex)?,
        &key("listening device's key", listener_public_hex)?,
        &key("calling device's pairing nonce", caller_nonce_hex)?,
        &key("listening device's pairing nonce", listener_nonce_hex)?,
    );
    encode(&DigitsDto { digits: say_digits(n) })
}

/// The six digits, as the caller works them out: only after checking that the
/// nonce the listener revealed is the one it committed to.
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
    let caller = key("this device's key", caller_public_hex)?;
    let listener = key("other device's key", listener_public_hex)?;
    let listener_nonce = key("other device's pairing nonce", listener_nonce_hex)?;
    let promised = key("other device's commitment", commit_hex)?;

    if commitment(&listener, &caller, &listener_nonce) != promised {
        return Err("the other device answered with something other than what it promised, \
                    so it is not the device it claimed to be. Nothing was paired - start \
                    again, on a network you trust"
            .to_owned());
    }
    pairing_digits(caller_public_hex, listener_public_hex, caller_nonce_hex, listener_nonce_hex)
}

// ---- the exchange ----

/// What the caller seals for the listener.
///
/// Generic so the same shape is written from typed ops and read back as plain
/// JSON: a listener reads the ops only once `schema` says it can.
#[derive(Serialize, Deserialize)]
struct Request<O> {
    /// The op schema the caller's build speaks.
    schema: u32,
    /// How far into the listener's log the caller already is.
    after: u64,
    /// The caller's ops the listener has not taken yet.
    ops: Vec<O>,
}

/// What the listener seals for the caller, bound to the call it answers.
#[derive(Serialize, Deserialize)]
struct Reply<O> {
    /// The op schema the listener's build speaks.
    schema: u32,
    /// Whether the listener took the ops the call carried. False only when
    /// the caller's build is newer, and then the caller keeps its cursor.
    took: bool,
    /// The listener's ops after the call's `after`, minus what the call just
    /// sent. Always empty to a caller whose build is older.
    ops: Vec<O>,
    /// The last position of the listener's log this page covers.
    through: u64,
    /// Whether the listener has more after `through`.
    more: bool,
}

/// What the caller keeps between its call and the answer, and hands back to
/// [`take`]. Never sent: it stays on the device that made the call.
#[derive(Serialize, Deserialize)]
struct Ticket {
    /// The call's sealing nonce, as hex. The answer opens only with it.
    call: String,
    /// The caller's cursor into its own log when it called, after any reset
    /// for a log that was wiped. Kept as it is when the call was not taken.
    mine_after: u64,
    /// The caller's cursor into the listener's log when it called. Kept as it
    /// is when the answer carried nothing this build could take.
    theirs_after: u64,
    /// The last position of the caller's own log the call's page covers.
    through: u64,
    /// Whether the caller's page stopped short of its head.
    more: bool,
}

/// The caller's call: a page of its own ops after `mine_after`, sealed for the
/// pinned listener, asking for the listener's ops after `theirs_after`.
///
/// Returns `{"body": base64, "ticket": {..}, "sending": N}`. Send `body`; keep
/// `ticket` as it is and hand it to [`take`] with the answer; `sending` is how
/// many ops the call carries, for a screen to say what it did. `nonce_hex` is
/// 24 fresh random bytes, and becomes the ticket's `call`.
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
        Channel::caller(&secret(secret_hex)?, &key("other device's key", listener_public_hex)?)
            .map_err(|e| e.to_string())?;
    let nonce = sealing_nonce(nonce_hex)?;

    // A log shorter than this device's own cursor was wiped and started again,
    // and whatever the listener sent before went with it. Ask for everything:
    // the merge on this side skips what is already held, so asking again is
    // free.
    let rebuilt = mine_after > session.head().get();
    let (mine_after, theirs_after) = if rebuilt { (0, 0) } else { (mine_after, theirs_after) };

    let (ops, through, more) = page(session, mine_after, limit, &BTreeSet::new())?;
    let sending = ops.len();
    let request = Request { schema: SCHEMA_VERSION, after: theirs_after, ops };

    let plain =
        serde_json::to_vec(&request).map_err(|e| format!("could not encode the call: {e}"))?;
    let sealed = channel.seal_call(&nonce, &plain).map_err(|e| e.to_string())?;
    encode(&CallDto {
        body: to_base64(&sealed),
        ticket: Ticket { call: to_hex(&nonce), mine_after, theirs_after, through, more },
        sending,
    })
}

/// The listener's answer to a pinned caller: takes what it sent, as far as the
/// two schemas allow, and seals a page of the listener's own ops after where
/// the caller said it was - **leaving out the ops the caller has just sent**,
/// so nothing is echoed back - bound to that one call.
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
        Channel::listener(&secret(secret_hex)?, &key("other device's key", caller_public_hex)?)
            .map_err(|e| e.to_string())?;
    let nonce = sealing_nonce(nonce_hex)?;

    let sealed = from_base64(body_base64).map_err(|e| e.to_string())?;
    let (call_nonce, plain) = channel.open_call(&sealed).map_err(|e| e.to_string())?;
    let request: Request<Value> = serde_json::from_slice(&plain)
        .map_err(|e| format!("the other device's call opened but is not a page of ops: {e}"))?;

    let sent = ids_of(&request.ops);
    let (taken, reply) = match request.schema.cmp(&SCHEMA_VERSION) {
        // The caller's build is newer: its ops may carry what this build
        // would drop, so none is taken. Its page still goes back, since
        // the newer build can bring these forward.
        Ordering::Greater => {
            let (ops, through, more) = page(session, request.after, limit, &sent)?;
            (Vec::new(), Reply { schema: SCHEMA_VERSION, took: false, ops, through, more })
        }
        // The same build, or an older one whose ops come forward first. To
        // an older caller nothing goes back, and its cursor stays put.
        Ordering::Equal | Ordering::Less => {
            let older = request.schema < SCHEMA_VERSION;
            let after = request.after;
            let ops = read_ops(request.schema, request.ops)?;
            let taken = merge(session, ops)?;
            let reply = if older {
                Reply {
                    schema: SCHEMA_VERSION,
                    took: true,
                    ops: Vec::new(),
                    through: after,
                    more: false,
                }
            } else {
                let (ops, through, more) = page(session, after, limit, &sent)?;
                Reply { schema: SCHEMA_VERSION, took: true, ops, through, more }
            };
            (taken, reply)
        }
    };

    let plain =
        serde_json::to_vec(&reply).map_err(|e| format!("could not encode the answer: {e}"))?;
    let sealed = channel.seal_answer(&call_nonce, &nonce, &plain).map_err(|e| e.to_string())?;
    encode(&AnswerDto { body: to_base64(&sealed), merged: taken.len(), taken })
}

/// The caller takes the listener's answer to one call: merges its ops and
/// moves both cursors, as far as what was taken on each side allows.
///
/// `ticket_json` is the `ticket` [`call`] returned for this call, as JSON.
/// Returns
/// `{"taken": [...], "merged": N, "mine_after": N, "theirs_after": N, "more": bool, "held": null|"theirs"|"mine", "say": "..."}`:
/// persist `taken`, keep both cursors, and call again while `more`. `held` says
/// what is waiting for an update: `"theirs"` when the other device's build is
/// newer and its changes cannot come here yet, `"mine"` when it is older and
/// could not take this device's; `say` is the sentence for it, empty when
/// nothing is held.
///
/// An answer that does not open - the answer to another call, replayed; a
/// changed byte; a device this one is not paired with - is an error, and so is
/// a newer build's answer that carries ops. Nothing is merged and no cursor is
/// returned, so none moves.
pub fn take(
    session: &mut Session,
    secret_hex: &str,
    listener_public_hex: &str,
    ticket_json: &str,
    body_base64: &str,
) -> Result<String, String> {
    let ticket: Ticket = serde_json::from_str(ticket_json)
        .map_err(|e| format!("the ticket is not one a call returned: {e}"))?;
    let call_nonce: [u8; NONCE_LEN] =
        from_hex("call's nonce", &ticket.call).map_err(|e| e.to_string())?;
    let channel =
        Channel::caller(&secret(secret_hex)?, &key("other device's key", listener_public_hex)?)
            .map_err(|e| e.to_string())?;

    let sealed = from_base64(body_base64).map_err(|e| e.to_string())?;
    let plain = channel.open_answer(&call_nonce, &sealed).map_err(|e| e.to_string())?;
    let reply: Reply<Value> = serde_json::from_slice(&plain).map_err(|e| {
        format!("the other device's answer opened but is not a page of ops: {e}")
    })?;

    let newer = reply.schema > SCHEMA_VERSION;
    if newer && !reply.ops.is_empty() {
        return Err(format!(
            "the other device answered with changes from a newer Saekhi (schema {}, and this \
             one reads {SCHEMA_VERSION}), so none of them were taken. Update Saekhi on this \
             device to get them",
            reply.schema
        ));
    }
    let ops = if newer { Vec::new() } else { read_ops(reply.schema, reply.ops)? };

    let head_before = session.head().get();
    let taken = merge(session, ops)?;

    // Only a build at least as new as this one can have taken this call's
    // ops; an older one that says otherwise is not believed.
    let took = reply.took && reply.schema >= SCHEMA_VERSION;
    let (mine_after, more) = if took {
        // Everything this merge committed came from the other device. When
        // it had taken all of ours up to where the log stood, the ops just
        // taken sit straight after that and it has them already - so the
        // cursor moves past them, and the next call does not send them back.
        // Anything recorded here while the call was out sits before them and
        // keeps the cursor where the acknowledgement put it.
        let mine =
            if ticket.through >= head_before { session.head().get() } else { ticket.through };
        (mine, ticket.more || reply.more)
    } else {
        // Nothing of ours was taken, so there is no point sending the rest:
        // call again only for the other device's own pages.
        (ticket.mine_after, reply.more)
    };
    // A newer build sends nothing back to an older one, so whatever it says
    // it covered, this device has not seen it.
    let theirs_after = if newer { ticket.theirs_after } else { reply.through };

    let (held, say) = if newer {
        (Some(Held::Theirs), "The other device has a newer Saekhi. Update Saekhi on this device to get its changes.")
    } else if !took {
        (Some(Held::Mine), "The other device has an older Saekhi. Update Saekhi there to give it this device's changes.")
    } else {
        (None, "")
    };

    encode(&TakeDto {
        merged: taken.len(),
        taken,
        mine_after,
        theirs_after,
        more,
        held,
        say: say.to_owned(),
    })
}

/// What is waiting for an update, from the calling device's side.
#[derive(Serialize, Clone, Copy)]
#[serde(rename_all = "snake_case")]
enum Held {
    /// The other device's changes: its build is newer than this one.
    Theirs,
    /// This device's changes: the other device's build is older.
    Mine,
}

/// Ops from the other device as this build's ops, read by the schema they
/// were written at: decoded as they are at this build's schema, brought
/// forward first from an older one. Any op that will not read refuses the
/// whole page, because dropping one is unacceptable in an append-only log.
fn read_ops(schema: u32, ops: Vec<Value>) -> Result<Vec<Op>, String> {
    migrate::migrate(schema, &Value::Array(ops)).map_err(|e| {
        format!("the other device's ops could not be read here, so none were taken: {e}")
    })
}

/// Merges what the other device sent, leaving out any switch that stays on
/// the device it was turned on. The sender leaves those out already; this is
/// the half that holds when the sender is a build that did not.
fn merge(session: &mut Session, ops: Vec<Op>) -> Result<Vec<Op>, String> {
    let ops = ops.into_iter().filter(|op| !op.kind.stays_on_device()).collect();
    session.merge(ops).map_err(|e| format!("could not merge: {e}"))
}

/// The ids of the ops a call carried, read without decoding them - a newer
/// build's ops may not decode here, and still must not be echoed back.
fn ids_of(ops: &[Value]) -> BTreeSet<String> {
    ops.iter()
        .filter_map(|op| op.get("id").and_then(Value::as_str))
        .map(str::to_owned)
        .collect()
}

/// This log's ops after `after`, up to `limit`, skipping the ids in `skip` and
/// every switch that stays on this device.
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
    skip: &BTreeSet<String>,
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
        if !skip.contains(op.id.as_str()) && !op.kind.stays_on_device() {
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

#[derive(Deserialize)]
struct CandidateDto {
    name: String,
    address: String,
}

#[derive(Serialize)]
struct PickedDto {
    address: Option<String>,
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
    ticket: Ticket,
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
    held: Option<Held>,
    say: String,
}

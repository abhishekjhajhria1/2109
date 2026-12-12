//! The C ABI boundary - what iOS, Android and desktop call.
//!
//! This crate holds **no logic and no wire format**. It turns the functions in
//! `brain-wire` into a C ABI and does nothing else, so a phone and the browser
//! extension get byte-identical answers from the same log (I-9). See ADR-0019.
//!
//! ```text
//!   Swift / Kotlin / Dart  ──C ABI──>  brain-ffi  ──>  brain-wire  ──>  Session
//! ```
//!
//! Plain `extern "C"` with JSON strings, rather than UniFFI or
//! flutter_rust_bridge. Three reasons: this repo already proves the
//! JSON-over-a-narrow-boundary pattern works, a C ABI is callable from Dart
//! FFI, Swift and JNI *without a code generator in the build*, and a generator
//! is one more thing to be broken at 2am for a boundary this small.
//!
//! # The rules, and they are not negotiable
//!
//! **1. Every non-null `char *` this library returns must be freed with
//! [`brain_string_free`]. No exceptions** - not the payloads, not the error
//! messages. One rule with no special cases is a rule a Swift developer can
//! actually follow at 4pm on a Friday.
//!
//! **2. Null means failure.** Every function returning a pointer returns null
//! on failure, and [`brain_last_error`] then returns why. The error is stored
//! on the handle, not in a thread-local, so two threads with two handles cannot
//! overwrite each other's explanation - and, since ADR-0199, it is kept per
//! thread on that handle, so a refresh read on a second thread cannot clear
//! the reason a tap on the first one failed before the tap asks for it.
//!
//! **3. Every pointer argument is checked.** Passing null anywhere returns a
//! failure rather than dereferencing it. A crash in someone's app that traces
//! back to our library is worth more than the branch costs.
//!
//! # Panics
//!
//! A Rust panic unwinding across a C ABI boundary is undefined behaviour, so
//! every entry point below wraps its work in [`std::panic::catch_unwind`].
//!
//! **The net holds on phones because phones build with the `mobile` profile**
//! (ADR-0084), which unwinds. The workspace's `release` profile still aborts,
//! because it is what the WASM bundle is built with and `abort` is what keeps
//! that bundle small - so a library built with plain `--release` has the old
//! hole back, and a panic takes the host process down. Build the phone
//! libraries with `--profile mobile`; `docs/runbooks/build-for-mobile.md` says
//! how, and `tools/core-freshness.cjs` refuses a stamp that says otherwise.
//!
//! **A caught panic poisons the handle.** `catch_unwind` needs
//! `AssertUnwindSafe`, which is an admission: a panic half way through
//! recording can leave the projections folded over half an op. So after one,
//! every call on that handle refuses without running, [`brain_poisoned`]
//! answers true, and the surface opens a fresh handle - which replays the log
//! from disk, the one thing that was never at risk. If the op that panicked was
//! committed, the replay meets it again and [`brain_open`] returns null, which
//! is an error the app can show rather than a crash it cannot.
//!
//! The real answer is still that the core must not panic (ADR-0062). This is
//! what happens when that answer is wrong.
//!
//! **So does any call that fails after the session has taken ops.** The one
//! that happens is a write to the log file that failed - a full disk, say. A
//! NULL tells the surface nothing was kept, so it keeps its cursors and writes
//! nothing, while the session holds the ops all the same. A handle that
//! carried on would count them as kept: its answers would show them, a
//! retried link call would move its cursors past them, and a restart would
//! lose them. The same repair holds - a new handle replays the log, and the
//! cursors a NULL left where they were ask for the rest again. See
//! `Brain::failed`.
//!
//! # Threading
//!
//! **Any thread may call, one call at a time** (ADR-0199). Every entry point
//! that touches a handle enters one process-wide gate ([`gate`]) before it
//! makes a reference from the pointer, and leaves it when it returns, so the
//! phone can read its refresh on a second isolate while taps write from the
//! platform thread. The gate is held for one call, never across calls, and
//! nothing here holds it while waiting on anything else. Two handles over the
//! same stored log is still fine - that is just two replays of the same ops.

// **Nothing below may panic on data.** The phone libraries unwind (the
// `mobile` profile, ADR-0084), so a panic here is caught and poisons its
// handle; the WASM bundle still aborts. Either way a panic is a bug - caught is
// better than fatal, and neither is acceptable. Part 14 of the carry-over doc called for an audit of every `expect`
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

mod gate;
pub mod meter;

use brain_core::session::Session;
use brain_store::FileLog;
use std::ffi::{c_char, CStr, CString};
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::thread::{self, ThreadId};

/// An opaque handle. Create with [`brain_new`], destroy with [`brain_free`].
///
/// The last error lives here rather than in a thread-local so that its lifetime
/// is obviously tied to the thing that produced it.
pub struct Brain {
    session: Session,
    /// Why the last call on each thread failed (ADR-0199); a thread whose
    /// last call succeeded has no entry. A handle is reached from two threads
    /// now, and one shared slot would let a refresh's success on one clear a
    /// tap's failure on the other in the moment between the tap's null and
    /// its `brain_last_error`. One entry per thread that has called, so two
    /// or three at most.
    last_error: Vec<(ThreadId, String)>,
    /// Where ops are persisted, if this handle was opened rather than created.
    ///
    /// `None` means everything lives in memory and dies with the handle, which
    /// is what [`brain_new`] gives you and what tests want.
    store: Option<FileLog>,
    /// Set by a caught panic (ADR-0084), or by a call that failed after the
    /// session had taken ops ([`Brain::failed`]) - a write to the log file
    /// that failed ([`Brain::persist`]) is the usual one - and never cleared.
    ///
    /// A panic can stop half way through folding an op, and a call that fails
    /// after the session took ops leaves memory out of step with what the
    /// caller was told, so either way nothing this handle holds in memory can
    /// be trusted afterwards. The log on disk can: open a new handle. There is
    /// deliberately no way to un-poison one - a handle that decided it was
    /// fine again would be guessing.
    poisoned: bool,
    /// What each call has cost (ADR-0160). Beside the session, never in it.
    meter: meter::Meter,
}

/// How many threads' reasons a handle keeps (ADR-0199): enough for every
/// thread the app calls from, few enough that reasons left by threads that
/// never call again cannot pile up.
const REASONS_KEPT: usize = 8;

/// What every refused call says once a handle is poisoned.
const POISONED: &str = "an earlier call on this handle panicked, or failed after taking ops into \
                        memory (a write to the log file that failed, say), so what it holds can \
                        no longer be trusted; open a new handle, which replays the log";

impl Brain {
    /// Records why this thread's call failed.
    fn say(&mut self, why: String) {
        let me = thread::current().id();
        self.last_error.retain(|(who, _)| *who != me);
        // A thread that failed and never called again leaves its reason here.
        // Dart moves an isolate between pool threads, so over a long run there
        // can be many; only the newest few can still be asked for.
        if self.last_error.len() >= REASONS_KEPT {
            self.last_error.remove(0);
        }
        self.last_error.push((me, why));
    }

    /// Clears this thread's reason, as a call that is about to run does.
    fn unsay(&mut self) {
        let me = thread::current().id();
        self.last_error.retain(|(who, _)| *who != me);
    }

    /// Why this thread's last call failed, if it did.
    fn said(&self) -> Option<&str> {
        let me = thread::current().id();
        self.last_error.iter().find(|(who, _)| *who == me).map(|(_, why)| why.as_str())
    }

    /// Mirrors ops the session has already committed into the file.
    ///
    /// The session mints the positions; the store only records them. Doing it
    /// the other way round - letting the file mint too - would give one op two
    /// different positions and is the shape of the bug that once ate the
    /// extension's log.
    ///
    /// **A write that fails poisons the handle.** By then the session has
    /// already taken the ops, and `FileLog::store` has already counted them as
    /// held before writing each one, so memory now holds ops the file does
    /// not. Carrying on would be worse than stopping: a retried link call
    /// would find them "already present", take nothing, write nothing, and
    /// hand back cursors that skip them - and a restart would then lose them
    /// for good. A new handle replays only what reached the file, and the
    /// surface's cursors, which a NULL did not move, ask for the rest again.
    /// It is the common case of [`Brain::failed`]'s rule, poisoned here so the
    /// store's own reason is the one the caller reads.
    fn persist(&mut self, ops: &[brain_core::Op]) -> Result<(), String> {
        let Some(store) = &mut self.store else {
            return Ok(());
        };
        match store.store(ops) {
            Ok(_) => Ok(()),
            Err(error) => {
                self.poison();
                Err(format!(
                    "{error}; nothing more will be done on this handle - open a new one, \
                     which replays what reached the file"
                ))
            }
        }
    }

    /// Stops this handle for good, and lets go of its file.
    ///
    /// The file goes now, not at `brain_free`. A failed flush leaves its lines
    /// in the writer's buffer, and the buffer flushes when it is dropped; if
    /// that waited for `brain_free`, a surface that opened the new handle
    /// first would get those lines written behind the new handle's back, at
    /// positions it is about to mint again. Dropped here, that last flush
    /// happens before any new handle can exist - and a poisoned handle writes
    /// nothing more, so nothing is lost by letting go early.
    fn poison(&mut self) {
        self.poisoned = true;
        self.store = None;
    }

    /// Records why a call failed, and poisons the handle if the session took
    /// ops before it did. `held` is how many ops the log held when the call
    /// began.
    ///
    /// A failure tells the caller nothing was kept: it keeps its cursors, and
    /// a `brain_new` handle's own storage writes nothing. If the session took
    /// ops anyway - the core's reply would not decode, the second op of a
    /// review failed after the first went in, a stored log was refused part
    /// way through `brain_load` - memory no longer matches what the caller
    /// holds, and carrying on would build on ops the caller never kept, or on
    /// half a log. That is the state a failed write leaves, so it gets the
    /// same repair, on a stored handle and a memory-only one alike.
    ///
    /// Counted in ops, not by the head: ops are never removed (I-1), so the
    /// count moves whenever anything went in, and a replay can put an op back
    /// below the head without moving it.
    fn failed(&mut self, held: usize, why: String) {
        if self.poisoned || self.session.op_count() == held {
            // Nothing went in, or `persist` already stopped the handle and
            // said why in its own words.
            self.say(why);
            return;
        }
        self.poison();
        self.say(format!(
            "{why}; this call had already taken ops into memory, so nothing more will be done \
             on this handle - open a new one, which replays the log"
        ));
    }
}

// ---- helpers, none of them public ----

/// Turns an owned `String` into a pointer the caller must free.
fn hand_over(text: String) -> *mut c_char {
    match CString::new(text) {
        Ok(owned) => owned.into_raw(),
        // Only reachable if a reply contains a NUL byte, which JSON cannot.
        // Returning null is still correct: the caller checks it either way.
        Err(_) => std::ptr::null_mut(),
    }
}

/// Reads a C string argument, or `None` if it is null or not UTF-8.
///
/// # Safety
/// `text` must be null or a valid NUL-terminated string.
unsafe fn borrow<'a>(text: *const c_char) -> Option<&'a str> {
    if text.is_null() {
        return None;
    }
    CStr::from_ptr(text).to_str().ok()
}

/// Runs `work` against the handle, catching panics and recording failures.
///
/// A failure after the session took ops poisons the handle ([`Brain::failed`]),
/// so no entry point has to remember to.
///
/// # Safety
/// `handle` must be null or a pointer from [`brain_new`] that has not been freed.
unsafe fn answering(
    handle: *mut Brain,
    what: &str,
    work: impl FnOnce(&mut Brain) -> Result<String, String>,
) -> *mut c_char {
    // Before the pointer becomes a reference, never after (ADR-0199).
    let _inside = gate::enter();
    let Some(brain) = handle.as_mut() else {
        return std::ptr::null_mut();
    };

    if brain.poisoned {
        brain.say(POISONED.to_owned());
        return std::ptr::null_mut();
    }
    brain.unsay();

    let held = brain.session.op_count();
    let started = meter::start();
    let outcome = catch_unwind(AssertUnwindSafe(|| work(brain)));
    brain.meter.note(what, &started);
    match outcome {
        Ok(Ok(reply)) => hand_over(reply),
        Ok(Err(why)) => {
            brain.failed(held, why);
            std::ptr::null_mut()
        }
        Err(_) => {
            brain.poison();
            brain.say(format!("{what} panicked; this is a bug in the core, not in the caller"));
            std::ptr::null_mut()
        }
    }
}

// ---- lifecycle ----

/// Creates an empty brain. Returns null only if allocation fails.
///
/// # Safety
/// The returned pointer must be freed exactly once with [`brain_free`].
#[no_mangle]
pub extern "C" fn brain_new() -> *mut Brain {
    match catch_unwind(|| Brain {
        session: Session::new(),
        last_error: Vec::new(),
        store: None,
        poisoned: false,
        meter: meter::Meter::default(),
    }) {
        Ok(brain) => Box::into_raw(Box::new(brain)),
        Err(_) => std::ptr::null_mut(),
    }
}

/// Opens a brain backed by a file, replaying whatever is already there.
///
/// **This is what an app should call.** It replaces `brain_new` plus your own
/// storage plus `brain_load`: the file is created if it is missing, its parent
/// directories along with it, every op in it is replayed, and from then on
/// every op is written through before the call returns.
///
/// Pass a path inside your app's private directory - `Application Support` on
/// iOS, `filesDir` on Android. Anything ending `.jsonl` by convention; it is a
/// text file with one op per line and nothing stops you reading it.
///
/// Returns null if the file cannot be opened or is damaged in a way that cannot
/// be repaired. There is no handle to hang the reason on in that case, so the
/// reason is written to stderr - which lands in Logcat and in the Xcode console.
///
/// A crash mid-write costs the op that was in flight and nothing else; the next
/// open repairs the tail. `brain_recovered` says whether that happened.
///
/// # Safety
/// `path` must be a valid NUL-terminated string. The returned pointer must be
/// freed exactly once with [`brain_free`].
#[no_mangle]
pub unsafe extern "C" fn brain_open(path: *const c_char) -> *mut Brain {
    let Some(path) = borrow(path) else {
        eprintln!("[brain] brain_open: the path was null or not valid UTF-8");
        return std::ptr::null_mut();
    };
    let path = path.to_owned();

    let built = catch_unwind(move || -> Result<Brain, String> {
        let started = meter::start();
        let store = FileLog::open(&path).map_err(|error| error.to_string())?;

        let mut session = Session::new();
        // Straight from the decoded ops rather than through JSON. They were
        // decoded on the way in; re-encoding them so the session can decode
        // them again would double the cost of every launch.
        session.absorb(store.iter().cloned().collect()).map_err(|error| error.to_string())?;

        // The replay is the one cost paid before any screen can draw, so it
        // is the first row of the meter.
        let mut meter = meter::Meter::default();
        meter.note("open", &started);
        Ok(Brain {
            session,
            last_error: Vec::new(),
            store: Some(store),
            poisoned: false,
            meter,
        })
    });

    match built {
        Ok(Ok(brain)) => Box::into_raw(Box::new(brain)),
        Ok(Err(why)) => {
            eprintln!("[brain] brain_open: {why}");
            std::ptr::null_mut()
        }
        Err(_) => {
            eprintln!("[brain] brain_open panicked; this is a bug in the core");
            std::ptr::null_mut()
        }
    }
}

/// How many bytes an interrupted write cost when this handle was opened.
///
/// Zero for a clean open, for an in-memory handle, and for a null one. Non-zero
/// means the app or the device stopped mid-append and the partial op was
/// discarded — usually the review someone was part-way through. Worth
/// surfacing rather than swallowing.
///
/// # Safety
/// `handle` must be null or live.
#[no_mangle]
pub unsafe extern "C" fn brain_recovered(handle: *mut Brain) -> u64 {
    let _inside = gate::enter();
    match handle.as_ref() {
        Some(brain) => match &brain.store {
            Some(store) => store.recovered().map(|it| it.bytes).unwrap_or(0),
            None => 0,
        },
        None => 0,
    }
}

/// Destroys a brain. Null is accepted and ignored.
///
/// # Safety
/// `handle` must come from [`brain_new`] and must not be used afterwards.
/// Freeing twice is undefined behaviour, as it is for any C allocator.
#[no_mangle]
pub unsafe extern "C" fn brain_free(handle: *mut Brain) {
    // A free waits for a call in flight on another thread, so the handle is
    // never dropped under it (ADR-0199). The caller still must not call
    // again with a freed pointer: the gate orders calls, it cannot revive one.
    let _inside = gate::enter();
    if !handle.is_null() {
        drop(Box::from_raw(handle));
    }
}

/// Whether this handle has stopped: a caught panic (ADR-0084), or a call that
/// failed after taking ops into memory (`Brain::failed`) - a write to the
/// log file that failed, say, or a [`brain_load`] refused part way.
///
/// True means every further call refuses and the surface must open a new
/// handle. A null handle is not poisoned - it is absent, which every call
/// already answers for itself.
///
/// # Safety
/// `handle` must be null or live.
#[no_mangle]
pub unsafe extern "C" fn brain_poisoned(handle: *mut Brain) -> bool {
    let _inside = gate::enter();
    handle.as_ref().is_some_and(|brain| brain.poisoned)
}

/// Why the last call on this handle **from this thread** returned null, or
/// null if it succeeded (ADR-0199).
///
/// # Safety
/// `handle` must be null or a live pointer from [`brain_new`]. The returned
/// string is owned by the caller and must be freed with [`brain_string_free`].
#[no_mangle]
pub unsafe extern "C" fn brain_last_error(handle: *mut Brain) -> *mut c_char {
    let _inside = gate::enter();
    let Some(brain) = handle.as_ref() else {
        return std::ptr::null_mut();
    };

    match brain.said() {
        Some(why) => hand_over(why.to_owned()),
        None => std::ptr::null_mut(),
    }
}

/// What every call on this handle has cost since it was opened or last reset
/// (ADR-0160): `[{"call","calls","total_us","max_us"}]`, costliest first.
///
/// `open` is the replay. Reading the table costs nothing it then reports.
///
/// # Safety
/// `handle` must be null or a live pointer. The returned string is owned by
/// the caller and must be freed with [`brain_string_free`].
#[no_mangle]
pub unsafe extern "C" fn brain_costs(handle: *mut Brain) -> *mut c_char {
    let _inside = gate::enter();
    match handle.as_ref() {
        Some(brain) => hand_over(brain.meter.json()),
        None => std::ptr::null_mut(),
    }
}

/// Forgets what the meter measured, so the next table is of what follows.
///
/// # Safety
/// `handle` must be null or a live pointer.
#[no_mangle]
pub unsafe extern "C" fn brain_costs_reset(handle: *mut Brain) {
    let _inside = gate::enter();
    if let Some(brain) = handle.as_mut() {
        brain.meter.reset();
    }
}

/// Frees a string this library returned. Null is accepted and ignored.
///
/// # Safety
/// `text` must be null or a pointer this library returned and that has not
/// already been freed.
#[no_mangle]
pub unsafe extern "C" fn brain_string_free(text: *mut c_char) {
    if !text.is_null() {
        drop(CString::from_raw(text));
    }
}

/// The op schema this build speaks. Never fails.
#[no_mangle]
pub extern "C" fn brain_schema_version() -> u32 {
    brain_core::SCHEMA_VERSION
}

// ---- writing ----

/// Replays stored ops, migrating them forward first.
///
/// Returns how many were replayed, or **-1** on failure - see
/// [`brain_last_error`]. A log from a newer build is refused rather than
/// guessed at.
///
/// A log refused part way - two ops claiming one position - has already put
/// the ops before that one in, so the handle is poisoned (`Brain::failed`):
/// it holds part of a log, and the next op it minted could take a position the
/// rest already uses. One refused before anything went in leaves it usable.
///
/// # Safety
/// `handle` must be live; `ops_json` must be a valid NUL-terminated string.
#[no_mangle]
pub unsafe extern "C" fn brain_load(
    handle: *mut Brain,
    stored_version: u32,
    ops_json: *const c_char,
) -> i64 {
    let _inside = gate::enter();
    let Some(brain) = handle.as_mut() else {
        return -1;
    };
    if brain.poisoned {
        brain.say(POISONED.to_owned());
        return -1;
    }
    brain.unsay();

    let Some(ops) = borrow(ops_json) else {
        brain.say("ops_json was null or not valid UTF-8".to_owned());
        return -1;
    };

    let held = brain.session.op_count();
    match catch_unwind(AssertUnwindSafe(|| {
        brain_wire::load(&mut brain.session, stored_version, ops)
    })) {
        Ok(Ok(count)) => count as i64,
        Ok(Err(why)) => {
            brain.failed(held, why);
            -1
        }
        Err(_) => {
            brain.poison();
            brain.say("load panicked; this is a bug in the core".to_owned());
            -1
        }
    }
}

/// Records something that happened, returning the committed op to persist.
///
/// # Safety
/// `handle` must be live; `pending_json` must be a valid NUL-terminated string.
#[no_mangle]
pub unsafe extern "C" fn brain_append(
    handle: *mut Brain,
    pending_json: *const c_char,
) -> *mut c_char {
    let pending = borrow(pending_json).map(str::to_owned);
    answering(handle, "append", move |brain| {
        let pending = pending.ok_or("pending_json was null or not valid UTF-8")?;
        let committed = brain_wire::append(&mut brain.session, &pending)?;

        // Written through before this returns, so an app killed the instant
        // after a review still has the review. One fsync per user action is the
        // right trade for the one thing here that cannot be rebuilt.
        //
        // Decoding the op back out of the string it was just encoded into looks
        // wasteful and is not worth avoiding: it is a couple of hundred bytes,
        // against an fsync three orders of magnitude more expensive sitting
        // right behind it.
        let op: brain_core::Op = serde_json::from_str(&committed)
            .map_err(|e| format!("the core returned an op that will not decode: {e}"))?;
        brain.persist(&[op])?;

        Ok(committed)
    })
}

/// Answers one card: writes the review, and the card itself if it is new.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_review(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    card_id: *const c_char,
    grade: u8,
    took_ms: u32,
) -> *mut c_char {
    brain_review_observed(handle, op_id, at_ms, card_id, grade, took_ms, -1, std::ptr::null())
}

/// [`brain_review`], with what the reader allowed to be noticed - ADR-0057.
///
/// `revealed_ms` below zero means not measured; `via` null or empty means not
/// known, otherwise `tap` or `voice`. **Both are dropped by the core for a
/// reader who has not allowed observing**, so a surface may call this
/// unconditionally and the log still holds nothing it was not given leave to.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[allow(clippy::too_many_arguments)]
#[no_mangle]
pub unsafe extern "C" fn brain_review_observed(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    card_id: *const c_char,
    grade: u8,
    took_ms: u32,
    revealed_ms: i64,
    via: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let card_id = borrow(card_id).map(str::to_owned);
    let via = borrow(via).filter(|word| !word.is_empty()).map(str::to_owned);
    let revealed_ms = u32::try_from(revealed_ms).ok();

    answering(handle, "review", move |brain| {
        let op_id = op_id.ok_or("op_id was null or not valid UTF-8")?;
        let card_id = card_id.ok_or("card_id was null or not valid UTF-8")?;

        let pending: Vec<serde_json::Value> =
            serde_json::from_str(&brain_wire::review_ops_observed(
                &brain.session,
                &op_id,
                at_ms,
                &card_id,
                grade,
                took_ms,
                revealed_ms,
                via.as_deref(),
            )?)
            .map_err(|e| format!("the core returned ops that will not decode: {e}"))?;

        // Recorded in the order given - creation before review, never the
        // other way round - then written through together. One user action,
        // one fsync: a crash between two separate writes would leave a review
        // of a card that does not exist, which every projection would drop.
        let mut committed = Vec::with_capacity(pending.len());
        for op in &pending {
            let json = serde_json::to_string(op)
                .map_err(|e| format!("could not re-encode an op: {e}"))?;
            let done = brain_wire::append(&mut brain.session, &json)?;
            committed.push(
                serde_json::from_str::<brain_core::Op>(&done).map_err(|e| {
                    format!("the core returned an op that will not decode: {e}")
                })?,
            );
        }

        brain.persist(&committed)?;

        serde_json::to_string(&committed)
            .map_err(|e| format!("could not encode the committed ops: {e}"))
    })
}

/// Builds a `CardCreated` op for the caller to pass to [`brain_append`].
///
/// Separate from [`brain_review`] because making a card and answering one are
/// different acts: this is what a note or a highlight turns into.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_card_created_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    card_id: *const c_char,
    concept: *const c_char,
    prompt: *const c_char,
    answer: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let card_id = borrow(card_id).map(str::to_owned);
    let concept = borrow(concept).map(str::to_owned);
    let prompt = borrow(prompt).map(str::to_owned);
    let answer = borrow(answer).map(str::to_owned);

    answering(handle, "card_created_op", move |_| {
        brain_wire::card_created_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &card_id.ok_or("card_id was null or not valid UTF-8")?,
            &concept.ok_or("concept was null or not valid UTF-8")?,
            &prompt.ok_or("prompt was null or not valid UTF-8")?,
            &answer.ok_or("answer was null or not valid UTF-8")?,
        )
    })
}

/// Builds a `CardCreated` op for a card made from one of the reader's notes,
/// naming that note as where it came from (ADR-0117 §6). See
/// `brain_wire::card_from_note_op`.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_card_from_note_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    card_id: *const c_char,
    concept: *const c_char,
    note_id: *const c_char,
    prompt: *const c_char,
    answer: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let card_id = borrow(card_id).map(str::to_owned);
    let concept = borrow(concept).map(str::to_owned);
    let note_id = borrow(note_id).map(str::to_owned);
    let prompt = borrow(prompt).map(str::to_owned);
    let answer = borrow(answer).map(str::to_owned);

    answering(handle, "card_from_note_op", move |brain| {
        brain_wire::card_from_note_op(
            &brain.session,
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &card_id.ok_or("card_id was null or not valid UTF-8")?,
            &concept.ok_or("concept was null or not valid UTF-8")?,
            &note_id.ok_or("note_id was null or not valid UTF-8")?,
            &prompt.ok_or("prompt was null or not valid UTF-8")?,
            &answer.ok_or("answer was null or not valid UTF-8")?,
        )
    })
}

/// The whole disclosure policy, and where the reader stands on it.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_ladder(handle: *mut Brain, now_ms: f64) -> *mut c_char {
    answering(handle, "ladder", |brain| brain_wire::ladder(&brain.session, now_ms))
}

/// Builds a `FeatureEnabled` op for the caller to pass to [`brain_append`].
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_feature_enabled_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    feature: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let feature = borrow(feature).map(str::to_owned);

    answering(handle, "feature_enabled_op", move |_| {
        brain_wire::feature_enabled_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &feature.ok_or("feature was null or not valid UTF-8")?,
        )
    })
}

/// Builds a `FeatureDismissed` op for the caller to pass to [`brain_append`].
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_feature_dismissed_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    feature: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let feature = borrow(feature).map(str::to_owned);

    answering(handle, "feature_dismissed_op", move |_| {
        brain_wire::feature_dismissed_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &feature.ok_or("feature was null or not valid UTF-8")?,
        )
    })
}

/// Everything saved, in its three states.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_library(handle: *mut Brain) -> *mut c_char {
    answering(handle, "library", |brain| brain_wire::library(&brain.session))
}

/// Everything one concept's sheet shows, in one call.
///
/// # Safety
/// `handle` must be live; `concept` must be a valid NUL-terminated string.
#[no_mangle]
pub unsafe extern "C" fn brain_concept(
    handle: *mut Brain,
    concept: *const c_char,
    now_ms: f64,
) -> *mut c_char {
    let concept = borrow(concept).map(str::to_owned);

    answering(handle, "concept", move |brain| {
        let concept = concept.ok_or("concept was null or not valid UTF-8")?;
        brain_wire::concept(&brain.session, &concept, now_ms)
    })
}

/// Every exam the loaded content knows, and where the reader stands.
///
/// What the first-launch picker is built from.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_exams(handle: *mut Brain) -> *mut c_char {
    answering(handle, "exams", |brain| brain_wire::exams(&brain.session))
}

/// Builds an `ExamChosen` op for the caller to pass to [`brain_append`].
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_exam_chosen_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    exam: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let exam = borrow(exam).map(str::to_owned);

    answering(handle, "exam_chosen_op", move |_| {
        brain_wire::exam_chosen_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &exam.ok_or("exam was null or not valid UTF-8")?,
        )
    })
}

/// Builds an `ExamDropped` op for the caller to pass to [`brain_append`].
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_exam_dropped_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    exam: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let exam = borrow(exam).map(str::to_owned);

    answering(handle, "exam_dropped_op", move |_| {
        brain_wire::exam_dropped_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &exam.ok_or("exam was null or not valid UTF-8")?,
        )
    })
}

/// Builds a `GoalSet` op naming when the exam is.
///
/// **The only thing that gives [`brain_outlook`] a horizon.** Without one the
/// outlook answers `has_date: false` and every number in it is zero, which is
/// correct rather than empty: a horizon nobody named is not a horizon, and
/// decay measured against a date the reader never gave would be a deadline the
/// app invented for them.
///
/// `sitting_on_ms` is an instant rather than a local date, unlike the hour in
/// [`brain_routine_set_op`]. The difference is the point: a routine is a fact
/// about a life and survives travel, an exam sitting is a fact about a moment
/// that does not move when the reader does.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_goal_set_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    exam: *const c_char,
    sitting_on_ms: f64,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let exam = borrow(exam).map(str::to_owned);

    answering(handle, "goal_set_op", move |_| {
        brain_wire::goal_set_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &exam.ok_or("exam was null or not valid UTF-8")?,
            sitting_on_ms,
        )
    })
}

/// Builds a `ReminderSet` op: bring this capture back at `remind_at_ms`.
///
/// One per capture; setting it again moves it (ADR-0066). An instant rather
/// than a local time, because "tomorrow at nine" is a question only the surface
/// holding the reader's clock can answer.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_reminder_set_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    capture: *const c_char,
    remind_at_ms: f64,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let capture = borrow(capture).map(str::to_owned);

    answering(handle, "reminder_set_op", move |_| {
        brain_wire::reminder_set_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &capture.ok_or("capture was null or not valid UTF-8")?,
            remind_at_ms,
        )
    })
}

/// Builds a `ReminderCleared` op: stop asking about this capture.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_reminder_cleared_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    capture: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let capture = borrow(capture).map(str::to_owned);

    answering(handle, "reminder_cleared_op", move |_| {
        brain_wire::reminder_cleared_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &capture.ok_or("capture was null or not valid UTF-8")?,
        )
    })
}

/// Builds a `CaptureTriaged` op: `state` is `inbox`, `later` or `archived`.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_capture_triaged_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    capture: *const c_char,
    state: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let capture = borrow(capture).map(str::to_owned);
    let state = borrow(state).map(str::to_owned);

    answering(handle, "capture_triaged_op", move |_| {
        brain_wire::capture_triaged_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &capture.ok_or("capture was null or not valid UTF-8")?,
            &state.ok_or("state was null or not valid UTF-8")?,
        )
    })
}

// ---- another of the reader's devices on the same network (ADR-0069) ----
//
// A phone listens for a browser, and since link v2 listens for or calls
// another phone. So both halves are here: the listener's key, commitment,
// digits, code, address and answer, and the caller's find, checked digits,
// call and take.

/// This device's public key, from the secret it keeps. `{"public": hex}`.
///
/// # Safety
/// `handle` must be live; `secret_hex` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_link_public(
    handle: *mut Brain,
    secret_hex: *const c_char,
) -> *mut c_char {
    let secret = borrow(secret_hex).map(str::to_owned);
    answering(handle, "link_public", move |_| {
        brain_wire::link::public_key(&secret.ok_or("secret_hex was null or not valid UTF-8")?)
    })
}

/// Where a connector's copy is filed. See `brain_wire::link::lend_slot`.
///
/// # Safety
/// `handle` must be live; `secret_hex` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_lend_slot(
    handle: *mut Brain,
    secret_hex: *const c_char,
) -> *mut c_char {
    let secret = borrow(secret_hex).map(str::to_owned);
    answering(handle, "lend_slot", move |_| {
        brain_wire::link::lend_slot(&secret.ok_or("secret_hex was null or not valid UTF-8")?)
    })
}

/// What the host keeps to recognise the phone's writes. See
/// `brain_wire::link::lend_proof`.
///
/// # Safety
/// `handle` must be live; `write_secret_hex` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_lend_proof(
    handle: *mut Brain,
    write_secret_hex: *const c_char,
) -> *mut c_char {
    let write = borrow(write_secret_hex).map(str::to_owned);
    answering(handle, "lend_proof", move |_| {
        brain_wire::link::lend_proof(
            &write.ok_or("write_secret_hex was null or not valid UTF-8")?,
        )
    })
}

/// Seals a connector's copy for its slot. See `brain_wire::link::lend_seal`.
///
/// # Safety
/// `handle` must be live; every string must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_lend_seal(
    handle: *mut Brain,
    secret_hex: *const c_char,
    nonce_hex: *const c_char,
    copy: *const c_char,
) -> *mut c_char {
    let secret = borrow(secret_hex).map(str::to_owned);
    let nonce = borrow(nonce_hex).map(str::to_owned);
    let copy = borrow(copy).map(str::to_owned);
    answering(handle, "lend_seal", move |_| {
        brain_wire::link::lend_seal(
            &secret.ok_or("secret_hex was null or not valid UTF-8")?,
            &nonce.ok_or("nonce_hex was null or not valid UTF-8")?,
            &copy.ok_or("copy was null or not valid UTF-8")?,
        )
    })
}

/// Opens a connector's copy. See `brain_wire::link::lend_open`. The host is the
/// one that needs this; it is here so the two boundaries stay twins.
///
/// # Safety
/// `handle` must be live; both strings must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_lend_open(
    handle: *mut Brain,
    secret_hex: *const c_char,
    body_base64: *const c_char,
) -> *mut c_char {
    let secret = borrow(secret_hex).map(str::to_owned);
    let body = borrow(body_base64).map(str::to_owned);
    answering(handle, "lend_open", move |_| {
        brain_wire::link::lend_open(
            &secret.ok_or("secret_hex was null or not valid UTF-8")?,
            &body.ok_or("body_base64 was null or not valid UTF-8")?,
        )
    })
}

/// A reader's party key from its secret (ADR-0096). See
/// `brain_wire::party::party_key`.
///
/// # Safety
/// `handle` must be live; the string must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_party_key(
    handle: *mut Brain,
    secret_hex: *const c_char,
) -> *mut c_char {
    let secret = borrow(secret_hex).map(str::to_owned);
    answering(handle, "party_key", move |_| {
        brain_wire::party::party_key(&secret.ok_or("secret_hex was null or not valid UTF-8")?)
    })
}

/// Seals what the reader shares for one partner. See
/// `brain_wire::party::party_seal`.
///
/// # Safety
/// `handle` must be live; every string must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_party_seal(
    handle: *mut Brain,
    secret_hex: *const c_char,
    their_public_hex: *const c_char,
    nonce_hex: *const c_char,
    text: *const c_char,
) -> *mut c_char {
    let secret = borrow(secret_hex).map(str::to_owned);
    let theirs = borrow(their_public_hex).map(str::to_owned);
    let nonce = borrow(nonce_hex).map(str::to_owned);
    let text = borrow(text).map(str::to_owned);
    answering(handle, "party_seal", move |_| {
        brain_wire::party::party_seal(
            &secret.ok_or("secret_hex was null or not valid UTF-8")?,
            &theirs.ok_or("their_public_hex was null or not valid UTF-8")?,
            &nonce.ok_or("nonce_hex was null or not valid UTF-8")?,
            &text.ok_or("text was null or not valid UTF-8")?,
        )
    })
}

/// Opens a box a partner sealed for this reader. See
/// `brain_wire::party::party_open`.
///
/// # Safety
/// `handle` must be live; every string must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_party_open(
    handle: *mut Brain,
    secret_hex: *const c_char,
    their_public_hex: *const c_char,
    sealed_base64: *const c_char,
) -> *mut c_char {
    let secret = borrow(secret_hex).map(str::to_owned);
    let theirs = borrow(their_public_hex).map(str::to_owned);
    let sealed = borrow(sealed_base64).map(str::to_owned);
    answering(handle, "party_open", move |_| {
        brain_wire::party::party_open(
            &secret.ok_or("secret_hex was null or not valid UTF-8")?,
            &theirs.ok_or("their_public_hex was null or not valid UTF-8")?,
            &sealed.ok_or("sealed_base64 was null or not valid UTF-8")?,
        )
    })
}

/// A party code as somebody typed it, read. See
/// `brain_wire::party::party_code`.
///
/// # Safety
/// `handle` must be live; the string must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_party_code(
    handle: *mut Brain,
    typed: *const c_char,
) -> *mut c_char {
    let typed = borrow(typed).map(str::to_owned);
    answering(handle, "party_code", move |_| {
        brain_wire::party::party_code(&typed.ok_or("typed was null or not valid UTF-8")?)
    })
}

/// A new party code from five random bytes. The host's half; here so the two
/// boundaries stay twins.
///
/// # Safety
/// `handle` must be live; the string must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_party_code_mint(
    handle: *mut Brain,
    random_hex: *const c_char,
) -> *mut c_char {
    let random = borrow(random_hex).map(str::to_owned);
    answering(handle, "party_code_mint", move |_| {
        brain_wire::party::party_code_mint(
            &random.ok_or("random_hex was null or not valid UTF-8")?,
        )
    })
}

/// A QR code's rows for `text`. See `brain_wire::party::qr`.
///
/// # Safety
/// `handle` must be live; the string must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_qr(handle: *mut Brain, text: *const c_char) -> *mut c_char {
    let text = borrow(text).map(str::to_owned);
    answering(handle, "qr", move |_| {
        brain_wire::party::qr(&text.ok_or("text was null or not valid UTF-8")?)
    })
}

/// A partner's landscape from what they shared, in this reader's light. See
/// `brain_wire::party::partner_scene`.
///
/// # Safety
/// `handle` must be live; the string must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_partner_scene(
    handle: *mut Brain,
    shared_json: *const c_char,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> *mut c_char {
    let shared = borrow(shared_json).map(str::to_owned);
    answering(handle, "partner_scene", move |brain| {
        brain_wire::party::partner_scene(
            &brain.session,
            &shared.ok_or("shared_json was null or not valid UTF-8")?,
            now_ms,
            utc_offset_minutes,
        )
    })
}

/// The phone's commitment to its pairing nonce. `{"public": hex, "commit": hex}`.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_link_commit(
    handle: *mut Brain,
    listener_secret_hex: *const c_char,
    caller_public_hex: *const c_char,
    listener_nonce_hex: *const c_char,
) -> *mut c_char {
    let secret = borrow(listener_secret_hex).map(str::to_owned);
    let caller = borrow(caller_public_hex).map(str::to_owned);
    let nonce = borrow(listener_nonce_hex).map(str::to_owned);
    answering(handle, "link_commit", move |_| {
        brain_wire::link::commit(
            &secret.ok_or("listener_secret_hex was null or not valid UTF-8")?,
            &caller.ok_or("caller_public_hex was null or not valid UTF-8")?,
            &nonce.ok_or("listener_nonce_hex was null or not valid UTF-8")?,
        )
    })
}

/// The six digits both screens show. `{"digits": "042 917"}`.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_link_digits(
    handle: *mut Brain,
    caller_public_hex: *const c_char,
    listener_public_hex: *const c_char,
    caller_nonce_hex: *const c_char,
    listener_nonce_hex: *const c_char,
) -> *mut c_char {
    let caller = borrow(caller_public_hex).map(str::to_owned);
    let listener = borrow(listener_public_hex).map(str::to_owned);
    let caller_nonce = borrow(caller_nonce_hex).map(str::to_owned);
    let listener_nonce = borrow(listener_nonce_hex).map(str::to_owned);
    answering(handle, "link_digits", move |_| {
        brain_wire::link::pairing_digits(
            &caller.ok_or("caller_public_hex was null or not valid UTF-8")?,
            &listener.ok_or("listener_public_hex was null or not valid UTF-8")?,
            &caller_nonce.ok_or("caller_nonce_hex was null or not valid UTF-8")?,
            &listener_nonce.ok_or("listener_nonce_hex was null or not valid UTF-8")?,
        )
    })
}

/// The code the phone shows for where it is listening. `{"code": "ABCD-EFGH"}`.
///
/// # Safety
/// `handle` must be live; `host` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_link_where(
    handle: *mut Brain,
    host: *const c_char,
    slot: u8,
) -> *mut c_char {
    let host = borrow(host).map(str::to_owned);
    answering(handle, "link_where", move |_| {
        brain_wire::link::where_code(&host.ok_or("host was null or not valid UTF-8")?, slot)
    })
}

/// Answers a paired device's call, and writes what it merged through.
///
/// Persisted here for the reason `brain_merge` persists: an op merged and not
/// written is one this phone forgets on the next cold start, while the caller
/// has already moved its cursor past it and will never send it again.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_link_answer(
    handle: *mut Brain,
    secret_hex: *const c_char,
    caller_public_hex: *const c_char,
    nonce_hex: *const c_char,
    body: *const c_char,
    limit: u32,
) -> *mut c_char {
    let secret = borrow(secret_hex).map(str::to_owned);
    let caller = borrow(caller_public_hex).map(str::to_owned);
    let nonce = borrow(nonce_hex).map(str::to_owned);
    let body = borrow(body).map(str::to_owned);
    answering(handle, "link_answer", move |brain| {
        let reply = brain_wire::link::answer(
            &mut brain.session,
            &secret.ok_or("secret_hex was null or not valid UTF-8")?,
            &caller.ok_or("caller_public_hex was null or not valid UTF-8")?,
            &nonce.ok_or("nonce_hex was null or not valid UTF-8")?,
            &body.ok_or("body was null or not valid UTF-8")?,
            limit as usize,
        )?;

        let answered: Answered = serde_json::from_str(&reply)
            .map_err(|e| format!("the core returned ops that will not decode: {e}"))?;
        brain.persist(&answered.taken)?;

        Ok(reply)
    })
}

/// Just enough of a link answer, or a take, to persist what it took.
#[derive(serde::Deserialize)]
struct Answered {
    taken: Vec<brain_core::Op>,
}

/// Where a typed code points. `{"host": "192.168.1.20", "port": 47312}`; a
/// typo is an error that says so.
///
/// # Safety
/// `handle` must be live; `code` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_link_find(
    handle: *mut Brain,
    code: *const c_char,
) -> *mut c_char {
    let code = borrow(code).map(str::to_owned);
    answering(handle, "link_find", move |_| {
        brain_wire::link::find(&code.ok_or("code was null or not valid UTF-8")?)
    })
}

/// The six digits, as the caller works them out, only after checking the
/// listener revealed the nonce it committed to. `{"digits": "042 917"}`; a
/// broken promise is an error.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_link_checked_digits(
    handle: *mut Brain,
    commit_hex: *const c_char,
    caller_public_hex: *const c_char,
    listener_public_hex: *const c_char,
    caller_nonce_hex: *const c_char,
    listener_nonce_hex: *const c_char,
) -> *mut c_char {
    let commit = borrow(commit_hex).map(str::to_owned);
    let caller = borrow(caller_public_hex).map(str::to_owned);
    let listener = borrow(listener_public_hex).map(str::to_owned);
    let caller_nonce = borrow(caller_nonce_hex).map(str::to_owned);
    let listener_nonce = borrow(listener_nonce_hex).map(str::to_owned);
    answering(handle, "link_checked_digits", move |_| {
        brain_wire::link::checked_digits(
            &commit.ok_or("commit_hex was null or not valid UTF-8")?,
            &caller.ok_or("caller_public_hex was null or not valid UTF-8")?,
            &listener.ok_or("listener_public_hex was null or not valid UTF-8")?,
            &caller_nonce.ok_or("caller_nonce_hex was null or not valid UTF-8")?,
            &listener_nonce.ok_or("listener_nonce_hex was null or not valid UTF-8")?,
        )
    })
}

/// A sealed call to a paired listener: a page of this log after `mine_after`,
/// asking for the listener's ops after `theirs_after`.
/// `{"body": base64, "ticket": {..}, "sending": N}`. See
/// `brain_wire::link::call`.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_link_call(
    handle: *mut Brain,
    secret_hex: *const c_char,
    listener_public_hex: *const c_char,
    nonce_hex: *const c_char,
    mine_after: u64,
    theirs_after: u64,
    limit: u32,
) -> *mut c_char {
    let secret = borrow(secret_hex).map(str::to_owned);
    let listener = borrow(listener_public_hex).map(str::to_owned);
    let nonce = borrow(nonce_hex).map(str::to_owned);
    answering(handle, "link_call", move |brain| {
        brain_wire::link::call(
            &brain.session,
            &secret.ok_or("secret_hex was null or not valid UTF-8")?,
            &listener.ok_or("listener_public_hex was null or not valid UTF-8")?,
            &nonce.ok_or("nonce_hex was null or not valid UTF-8")?,
            mine_after,
            theirs_after,
            limit as usize,
        )
    })
}

/// Takes a listener's answer to one call, and writes what it took through
/// **before** the cursors come back. See `brain_wire::link::take`.
///
/// The order is the point. A surface keeps the cursors this returns; if the
/// ops behind them were only in memory, a phone killed straight after would
/// come back holding cursors past ops it never kept, and would never ask for
/// them again. Persisted the way `brain_link_answer` persists.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_link_take(
    handle: *mut Brain,
    secret_hex: *const c_char,
    listener_public_hex: *const c_char,
    ticket_json: *const c_char,
    body: *const c_char,
) -> *mut c_char {
    let secret = borrow(secret_hex).map(str::to_owned);
    let listener = borrow(listener_public_hex).map(str::to_owned);
    let ticket = borrow(ticket_json).map(str::to_owned);
    let body = borrow(body).map(str::to_owned);
    answering(handle, "link_take", move |brain| {
        let reply = brain_wire::link::take(
            &mut brain.session,
            &secret.ok_or("secret_hex was null or not valid UTF-8")?,
            &listener.ok_or("listener_public_hex was null or not valid UTF-8")?,
            &ticket.ok_or("ticket_json was null or not valid UTF-8")?,
            &body.ok_or("body was null or not valid UTF-8")?,
        )?;

        let took: Answered = serde_json::from_str(&reply)
            .map_err(|e| format!("the core returned ops that will not decode: {e}"))?;
        brain.persist(&took.taken)?;

        Ok(reply)
    })
}

/// Which of this device's addresses its code should carry, from every
/// interface it found: `[{"name": "wlan0", "address": "192.168.1.20"}, ...]`.
/// `{"address": "192.168.43.1"}` or `{"address": null}`. See
/// `brain_wire::link::pick`.
///
/// # Safety
/// `handle` must be live; `candidates_json` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_link_pick(
    handle: *mut Brain,
    candidates_json: *const c_char,
) -> *mut c_char {
    let candidates = borrow(candidates_json).map(str::to_owned);
    answering(handle, "link_pick", move |_| {
        brain_wire::link::pick(
            &candidates.ok_or("candidates_json was null or not valid UTF-8")?,
        )
    })
}

// ---- the party ----

/// Who is in the party, in the order they must be drawn, and what they see.
///
/// Carries no liveness: whether somebody showed up today comes from the server
/// and is cached by the surface, never stored here. See ADR-0100 §7.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_party(handle: *mut Brain) -> *mut c_char {
    answering(handle, "party", |brain| brain_wire::party(&brain.session))
}

/// Every highlight in one saved thing, oldest first.
///
/// # Safety
/// `handle` must be live and `capture` a NUL-terminated UTF-8 string.
#[no_mangle]
pub unsafe extern "C" fn brain_highlights(
    handle: *mut Brain,
    capture: *const c_char,
) -> *mut c_char {
    let capture = borrow(capture).map(str::to_owned);
    answering(handle, "highlights", move |brain| {
        let capture = capture.ok_or("capture was null or not valid UTF-8")?;
        brain_wire::highlights(&brain.session, &capture)
    })
}

/// What actually leaves the device for the party, or `null` (ADR-0077).
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_shared(handle: *mut Brain, now_ms: f64) -> *mut c_char {
    answering(handle, "shared", |brain| brain_wire::shared(&brain.session, now_ms))
}

/// Builds a `PartnerPinned` op for the caller to pass to [`brain_append`].
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_partner_pinned_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    partner: *const c_char,
    name: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let partner = borrow(partner).map(str::to_owned);
    let name = borrow(name).map(str::to_owned);

    answering(handle, "partner_pinned_op", move |_| {
        brain_wire::partner_pinned_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &partner.ok_or("partner was null or not valid UTF-8")?,
            &name.ok_or("name was null or not valid UTF-8")?,
        )
    })
}

/// Builds a `PartnerReleased` op for the caller to pass to [`brain_append`].
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_partner_released_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    partner: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let partner = borrow(partner).map(str::to_owned);

    answering(handle, "partner_released_op", move |_| {
        brain_wire::partner_released_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &partner.ok_or("partner was null or not valid UTF-8")?,
        )
    })
}

/// Builds a `SharingAllowed` op for the caller to pass to [`brain_append`].
///
/// `grain` is `"nothing"`, `"shape"` or `"warmth"`. An unrecognised value is an
/// error rather than a default, because both plausible defaults are wrong on
/// opposite sides of a consent decision.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_sharing_allowed_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    grain: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let grain = borrow(grain).map(str::to_owned);

    answering(handle, "sharing_allowed_op", move |_| {
        brain_wire::sharing_allowed_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &grain.ok_or("grain was null or not valid UTF-8")?,
        )
    })
}

// ---- sync ----

/// Everything after `after`, up to `limit` ops, ready to send to a server.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_ops_since(
    handle: *mut Brain,
    after: u64,
    limit: u32,
) -> *mut c_char {
    answering(handle, "ops_since", move |brain| {
        brain_wire::ops_since(&brain.session, after, limit as usize)
    })
}

/// Folds ops pulled from a server in, and writes the new ones through.
///
/// # Safety
/// `handle` must be live; `ops_json` must be a valid NUL-terminated string.
#[no_mangle]
pub unsafe extern "C" fn brain_merge(
    handle: *mut Brain,
    ops_json: *const c_char,
) -> *mut c_char {
    let ops = borrow(ops_json).map(str::to_owned);
    answering(handle, "merge", move |brain| {
        let ops = ops.ok_or("ops_json was null or not valid UTF-8")?;
        let reply = brain_wire::merge(&mut brain.session, &ops)?;

        // Persisted here rather than left to the caller. A merged op that is
        // not written through is one this device forgets on the next cold
        // start and then pulls again forever - the cursor moved, the file did
        // not, and nothing anywhere would report it.
        let taken: Merged = serde_json::from_str(&reply)
            .map_err(|e| format!("the core returned ops that will not decode: {e}"))?;
        brain.persist(&taken.ops)?;

        Ok(reply)
    })
}

/// Just enough of the merge reply to persist what it took.
#[derive(serde::Deserialize)]
struct Merged {
    ops: Vec<brain_core::Op>,
}

// ---- reading ----

/// Everything a home screen needs, in one call.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_today(handle: *mut Brain, now_ms: f64) -> *mut c_char {
    answering(handle, "today", |brain| brain_wire::today(&brain.session, now_ms))
}

/// Where the reader stands with the app, and how long they have stood there.
///
/// The one call a surface needs to decide how much of itself to draw. Takes the
/// clock offset because "days you showed up" is a fact about somebody's life
/// rather than about a moment - a person who studies at 11pm has not shown up
/// twice when midnight passes mid-session.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_phase(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> *mut c_char {
    answering(handle, "phase", |brain| {
        brain_wire::phase(&brain.session, now_ms, utc_offset_minutes)
    })
}

/// The inbox, newest first.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_inbox(handle: *mut Brain) -> *mut c_char {
    answering(handle, "inbox", |brain| brain_wire::inbox(&brain.session))
}

/// What a share from another app becomes (ADR-0102). See
/// `brain_wire::keep_shared`: a link's `CaptureSaved` op ready to append, a
/// duplicate, text to keep as a note, or nothing.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_keep_shared(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    capture: *const c_char,
    text: *const c_char,
    subject: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let capture = borrow(capture).map(str::to_owned);
    let text = borrow(text).map(str::to_owned);
    // A share with no subject is ordinary; null is read as none.
    let subject = borrow(subject).map(str::to_owned).unwrap_or_default();

    answering(handle, "keep_shared", move |brain| {
        brain_wire::keep_shared(
            &brain.session,
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &capture.ok_or("capture was null or not valid UTF-8")?,
            &text.ok_or("text was null or not valid UTF-8")?,
            &subject,
        )
    })
}

/// Everything already saved carrying this exact content.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_duplicates_of_hash(
    handle: *mut Brain,
    content_hash: *const c_char,
) -> *mut c_char {
    let content_hash = borrow(content_hash).map(str::to_owned);

    answering(handle, "duplicates_of_hash", move |brain| {
        let content_hash =
            content_hash.ok_or("the content hash was null or not valid UTF-8")?;
        brain_wire::duplicates_of_hash(&brain.session, &content_hash)
    })
}

/// Concepts and their temperatures, for drawing the map.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_map_nodes(handle: *mut Brain, now_ms: f64) -> *mut c_char {
    answering(handle, "map_nodes", |brain| brain_wire::map_nodes(&brain.session, now_ms))
}

/// The roadmap: what to learn, in three bands.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_roadmap(handle: *mut Brain, now_ms: f64) -> *mut c_char {
    answering(handle, "roadmap", |brain| brain_wire::roadmap(&brain.session, now_ms))
}

/// Every curated edge, for drawing the map.
///
/// The other half of [`brain_map_nodes`], which answers only concepts the
/// reader has touched - so a surface drawing the whole world has to hold the
/// shape of it, and before this existed it held that shape by parsing the
/// content bundle a second time. Two parsers of one format are two sets of
/// rules about what an edge is.
///
/// Takes no time, unlike almost everything else here, and that is the honest
/// signature: the shape of the syllabus is not a fact about a moment.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_map_edges(handle: *mut Brain) -> *mut c_char {
    answering(handle, "map_edges", |brain| brain_wire::map_edges(&brain.session))
}

/// Every note, newest work first.
///
/// **The second-brain half, and nothing could ask for it before.** The `Notes`
/// projection has been folded on every op since it was written; `Session` had
/// no accessor, so no wire function existed, so no surface could show a note.
/// See ADR-0048.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_notes(handle: *mut Brain) -> *mut c_char {
    answering(handle, "notes", |brain| brain_wire::notes(&brain.session))
}

/// One note: its blocks in order, its links, its tags and its backlinks.
///
/// Answers the JSON `null` for a note that does not exist, which is a real
/// answer rather than a failure - a surface that opened a removed note draws an
/// absence.
///
/// # Safety
/// `handle` must be live; `note_id` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_note_page(
    handle: *mut Brain,
    note_id: *const c_char,
) -> *mut c_char {
    let note_id = borrow(note_id).map(str::to_owned);
    answering(handle, "note_page", move |brain| {
        brain_wire::note_page(
            &brain.session,
            &note_id.ok_or("note_id was null or not valid UTF-8")?,
        )
    })
}

/// Titles that are linked to and do not exist yet.
///
/// Obsidian's unresolved links, and here also a writing prompt: a name somebody
/// reached for is a note they already believe should exist.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_wanted_notes(handle: *mut Brain) -> *mut c_char {
    answering(handle, "wanted_notes", |brain| brain_wire::wanted_notes(&brain.session))
}

/// Turns an edited note into the ops that bring it up to date.
///
/// **The call an editor is built on.** The reader edits one piece of text and
/// the core works out which existing block each line *is*, so an unchanged
/// paragraph keeps its id and every highlight and card anchored to it survives
/// (I-7). A surface writing block ops from its own diff breaks that on the
/// first inserted paragraph, silently.
///
/// `fresh_ids_json` is a JSON array of block ids minted by the caller (ADR-0005
/// - ids come from the edge). Only genuinely new blocks draw from it, so a save
///   that changes nothing consumes none and returns an empty array.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_note_save_ops(
    handle: *mut Brain,
    op_id_prefix: *const c_char,
    at_ms: f64,
    note_id: *const c_char,
    text: *const c_char,
    fresh_ids_json: *const c_char,
) -> *mut c_char {
    let op_id_prefix = borrow(op_id_prefix).map(str::to_owned);
    let note_id = borrow(note_id).map(str::to_owned);
    let text = borrow(text).map(str::to_owned);
    let fresh = borrow(fresh_ids_json).map(str::to_owned);

    answering(handle, "note_save_ops", move |brain| {
        let fresh: Vec<String> =
            serde_json::from_str(&fresh.ok_or("fresh_ids_json was null or not valid UTF-8")?)
                .map_err(|e| format!("fresh_ids_json is not an array of ids: {e}"))?;
        brain_wire::note_save_ops(
            &brain.session,
            &op_id_prefix.ok_or("op_id_prefix was null or not valid UTF-8")?,
            at_ms,
            &note_id.ok_or("note_id was null or not valid UTF-8")?,
            &text.ok_or("text was null or not valid UTF-8")?,
            &fresh,
        )
    })
}

/// Builds a `NoteCreated` op.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_note_created_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    note_id: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let note_id = borrow(note_id).map(str::to_owned);
    answering(handle, "note_created_op", move |_| {
        brain_wire::note_created_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &note_id.ok_or("note_id was null or not valid UTF-8")?,
        )
    })
}

/// Builds a `NoteTitled` op.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_note_titled_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    note_id: *const c_char,
    title: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let note_id = borrow(note_id).map(str::to_owned);
    let title = borrow(title).map(str::to_owned);
    answering(handle, "note_titled_op", move |_| {
        brain_wire::note_titled_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &note_id.ok_or("note_id was null or not valid UTF-8")?,
            &title.ok_or("title was null or not valid UTF-8")?,
        )
    })
}

/// The notes on one shelf, each with a glimpse, and the shelf's labels
/// (ADR-0110).
///
/// One answer for Today's band and for the grid: `archived` picks the shelf,
/// `label` narrows it to one `#tag` (empty or null for all), `limit` is how
/// many notes (zero for all) and `lines` how much of each note's glimpse.
///
/// # Safety
/// `handle` must be live; `label` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_note_shelf(
    handle: *mut Brain,
    archived: bool,
    label: *const c_char,
    limit: u32,
    lines: u32,
) -> *mut c_char {
    let label = borrow(label).map(str::to_owned).unwrap_or_default();
    answering(handle, "note_shelf", move |brain| {
        brain_wire::note_shelf(&brain.session, archived, &label, limit, lines)
    })
}

/// Builds a `NotePinned` op: a note kept at the top, or let go of (ADR-0110).
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_note_pinned_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    note_id: *const c_char,
    pinned: bool,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let note_id = borrow(note_id).map(str::to_owned);
    answering(handle, "note_pinned_op", move |_| {
        brain_wire::note_pinned_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &note_id.ok_or("note_id was null or not valid UTF-8")?,
            pinned,
        )
    })
}

/// Builds a `NoteArchived` op: a note put away, or brought back (ADR-0110).
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_note_archived_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    note_id: *const c_char,
    archived: bool,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let note_id = borrow(note_id).map(str::to_owned);
    answering(handle, "note_archived_op", move |_| {
        brain_wire::note_archived_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &note_id.ok_or("note_id was null or not valid UTF-8")?,
            archived,
        )
    })
}

/// Ticks or unticks one box in a note, as the ops that do it (ADR-0110).
///
/// The box's own block, rewritten in the one character inside the box, so the
/// block keeps its id (I-7). A JSON array of ops to append, empty when the box
/// was already in that state; an error for a block that is not a box.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_note_check_ops(
    handle: *mut Brain,
    op_id_prefix: *const c_char,
    at_ms: f64,
    note_id: *const c_char,
    block_id: *const c_char,
    done: bool,
) -> *mut c_char {
    let op_id_prefix = borrow(op_id_prefix).map(str::to_owned);
    let note_id = borrow(note_id).map(str::to_owned);
    let block_id = borrow(block_id).map(str::to_owned);
    answering(handle, "note_check_ops", move |brain| {
        brain_wire::note_check_ops(
            &brain.session,
            &op_id_prefix.ok_or("op_id_prefix was null or not valid UTF-8")?,
            at_ms,
            &note_id.ok_or("note_id was null or not valid UTF-8")?,
            &block_id.ok_or("block_id was null or not valid UTF-8")?,
            done,
        )
    })
}

/// Dates still ahead in the reader's notes, soonest first (ADR-0111). See
/// `brain_wire::found_dates::found_dates`. `note_id` null or empty is every note on
/// the shelf; a note's id is that note alone. `limit` zero is all of them.
///
/// # Safety
/// `handle` must be live; `note_id` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_found_dates(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    note_id: *const c_char,
    limit: u32,
) -> *mut c_char {
    let note_id = borrow(note_id).map(str::to_owned).unwrap_or_default();
    answering(handle, "found_dates", move |brain| {
        brain_wire::found_dates::found_dates(
            &brain.session,
            now_ms,
            utc_offset_minutes,
            &note_id,
            limit,
        )
    })
}

/// Builds a `DateHidden` op: a found date the reader said not to offer, or
/// took that back (ADR-0111).
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_date_hidden_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    note_id: *const c_char,
    block_id: *const c_char,
    said: *const c_char,
    hidden: bool,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let note_id = borrow(note_id).map(str::to_owned);
    let block_id = borrow(block_id).map(str::to_owned);
    let said = borrow(said).map(str::to_owned);
    answering(handle, "date_hidden_op", move |_| {
        brain_wire::found_dates::date_hidden_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &note_id.ok_or("note_id was null or not valid UTF-8")?,
            &block_id.ok_or("block_id was null or not valid UTF-8")?,
            &said.ok_or("said was null or not valid UTF-8")?,
            hidden,
        )
    })
}

/// Builds the `TaskSet` that reminds the reader of a found date, at
/// `remind_ms` (ADR-0111). See `brain_wire::found_dates::date_task_op`.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_date_task_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    task_id: *const c_char,
    note_id: *const c_char,
    block_id: *const c_char,
    said: *const c_char,
    remind_ms: f64,
    utc_offset_minutes: i16,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let task_id = borrow(task_id).map(str::to_owned);
    let note_id = borrow(note_id).map(str::to_owned);
    let block_id = borrow(block_id).map(str::to_owned);
    let said = borrow(said).map(str::to_owned);
    answering(handle, "date_task_op", move |brain| {
        brain_wire::found_dates::date_task_op(
            &brain.session,
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &task_id.ok_or("task_id was null or not valid UTF-8")?,
            &note_id.ok_or("note_id was null or not valid UTF-8")?,
            &block_id.ok_or("block_id was null or not valid UTF-8")?,
            &said.ok_or("said was null or not valid UTF-8")?,
            remind_ms,
            utc_offset_minutes,
        )
    })
}

/// Builds a `CaptureRead` op from a saved page's HTML (ADR-0115): the core
/// reads the page and the op keeps its words. Answers `{op, words, title}`, or
/// null and an error for a page with no words. See
/// `brain_wire::finding::capture_read_op`.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_capture_read_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    capture_id: *const c_char,
    html: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let capture_id = borrow(capture_id).map(str::to_owned);
    let html = borrow(html).map(str::to_owned);
    answering(handle, "capture_read_op", move |_| {
        brain_wire::finding::capture_read_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &capture_id.ok_or("capture_id was null or not valid UTF-8")?,
            &html.ok_or("html was null or not valid UTF-8")?,
        )
    })
}

/// Searches everything kept - notes, saved pages and their words, marked
/// passages - each switched by its flag, all three when none is (ADR-0115).
/// See `brain_wire::finding::search`.
///
/// # Safety
/// `handle` must be live; `query` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_search(
    handle: *mut Brain,
    query: *const c_char,
    captures: bool,
    notes: bool,
    highlights: bool,
    limit: u32,
    now_ms: f64,
) -> *mut c_char {
    let query = borrow(query).map(str::to_owned).unwrap_or_default();
    answering(handle, "search", move |brain| {
        brain_wire::finding::search(
            &brain.session,
            &query,
            captures,
            notes,
            highlights,
            limit,
            now_ms,
        )
    })
}

/// What else is about the same thing as one note or saved page, with why.
/// `kind` is `note` or `capture`. See `brain_wire::finding::related`.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_related(
    handle: *mut Brain,
    kind: *const c_char,
    id: *const c_char,
    limit: u32,
) -> *mut c_char {
    let kind = borrow(kind).map(str::to_owned);
    let id = borrow(id).map(str::to_owned);
    answering(handle, "related", move |brain| {
        brain_wire::finding::related(
            &brain.session,
            &kind.ok_or("kind was null or not valid UTF-8")?,
            &id.ok_or("id was null or not valid UTF-8")?,
            limit,
        )
    })
}

/// Reads typed or spoken words as an intention - what the reader said they
/// would do, and when (ADR-0116). Answers the JSON `null` for words that say
/// when and not what. See `brain_wire::intentions::intention_read`.
///
/// # Safety
/// `handle` must be live; `text` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_intention_read(
    handle: *mut Brain,
    text: *const c_char,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> *mut c_char {
    let text = borrow(text).map(str::to_owned);
    answering(handle, "intention_read", move |_| {
        brain_wire::intentions::intention_read(
            &text.ok_or("text was null or not valid UTF-8")?,
            now_ms,
            utc_offset_minutes,
        )
    })
}

/// Builds the `TaskSet` that typed or spoken words ask for (ADR-0116). See
/// `brain_wire::intentions::intention_task_op`.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_intention_task_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    task_id: *const c_char,
    text: *const c_char,
    utc_offset_minutes: i16,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let task_id = borrow(task_id).map(str::to_owned);
    let text = borrow(text).map(str::to_owned);
    answering(handle, "intention_task_op", move |_| {
        brain_wire::intentions::intention_task_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &task_id.ok_or("task_id was null or not valid UTF-8")?,
            &text.ok_or("text was null or not valid UTF-8")?,
            utc_offset_minutes,
        )
    })
}

/// The intentions in the reader's notes (ADR-0116). `note_id` null or empty is
/// what the task list offers; a note's id is every one in it. `limit` zero is
/// all. See `brain_wire::intentions::note_intentions`.
///
/// # Safety
/// `handle` must be live; `note_id` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_note_intentions(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    note_id: *const c_char,
    limit: u32,
) -> *mut c_char {
    let note_id = borrow(note_id).map(str::to_owned).unwrap_or_default();
    answering(handle, "note_intentions", move |brain| {
        brain_wire::intentions::note_intentions(
            &brain.session,
            now_ms,
            utc_offset_minutes,
            &note_id,
            limit,
        )
    })
}

/// Builds the `TaskSet` for one intention found in a note, named by its note,
/// block and line (ADR-0116). See
/// `brain_wire::intentions::note_intention_task_op`.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_note_intention_task_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    task_id: *const c_char,
    note_id: *const c_char,
    block_id: *const c_char,
    line: *const c_char,
    utc_offset_minutes: i16,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let task_id = borrow(task_id).map(str::to_owned);
    let note_id = borrow(note_id).map(str::to_owned);
    let block_id = borrow(block_id).map(str::to_owned);
    let line = borrow(line).map(str::to_owned);
    answering(handle, "note_intention_task_op", move |brain| {
        brain_wire::intentions::note_intention_task_op(
            &brain.session,
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &task_id.ok_or("task_id was null or not valid UTF-8")?,
            &note_id.ok_or("note_id was null or not valid UTF-8")?,
            &block_id.ok_or("block_id was null or not valid UTF-8")?,
            &line.ok_or("line was null or not valid UTF-8")?,
            utc_offset_minutes,
        )
    })
}

/// What one notification holds for the reader's day (ADR-0212): a date, a
/// change or an ask, or the JSON `null`. See `brain_wire::catch::caught`.
/// Reads only the words handed in; writes nothing.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_caught(
    handle: *mut Brain,
    app: *const c_char,
    title: *const c_char,
    text: *const c_char,
    at_ms: f64,
    utc_offset_minutes: i16,
) -> *mut c_char {
    let app = borrow(app).map(str::to_owned);
    let title = borrow(title).map(str::to_owned);
    let text = borrow(text).map(str::to_owned);
    answering(handle, "caught", move |brain| {
        brain_wire::catch::caught(
            &brain.session,
            &app.ok_or("app was null or not valid UTF-8")?,
            &title.ok_or("title was null or not valid UTF-8")?,
            &text.ok_or("text was null or not valid UTF-8")?,
            at_ms,
            utc_offset_minutes,
        )
    })
}

/// Builds a `BlockUpserted` op - a block written or rewritten.
///
/// `parent` may be null for a block at the top level.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_block_upserted_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    note_id: *const c_char,
    block_id: *const c_char,
    parent: *const c_char,
    order: u32,
    text: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let note_id = borrow(note_id).map(str::to_owned);
    let block_id = borrow(block_id).map(str::to_owned);
    let parent = borrow(parent).map(str::to_owned);
    let text = borrow(text).map(str::to_owned);
    answering(handle, "block_upserted_op", move |_| {
        brain_wire::block_upserted_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &note_id.ok_or("note_id was null or not valid UTF-8")?,
            &block_id.ok_or("block_id was null or not valid UTF-8")?,
            parent.as_deref(),
            order,
            &text.ok_or("text was null or not valid UTF-8")?,
        )
    })
}

/// Builds a `BlockRemoved` op.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_block_removed_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    block_id: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let block_id = borrow(block_id).map(str::to_owned);
    answering(handle, "block_removed_op", move |_| {
        brain_wire::block_removed_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &block_id.ok_or("block_id was null or not valid UTF-8")?,
        )
    })
}

/// Builds a `HighlightAdded` op.
///
/// The anchor is the marked text plus a little either side, **not** a character
/// range: an offset breaks the moment the extractor changes by a word.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
// The attribute sits **above** `#[no_mangle]`, not between it and the
// signature: `tests/header.rs` arms on `#[no_mangle]` and reads the next line,
// so anything in between makes the export invisible to it and the header check
// reports a link error that is not real.
#[allow(clippy::too_many_arguments)]
#[no_mangle]
pub unsafe extern "C" fn brain_highlight_added_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    highlight_id: *const c_char,
    capture: *const c_char,
    exact: *const c_char,
    prefix: *const c_char,
    suffix: *const c_char,
    start_hint: u32,
    colour: *const c_char,
    note: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let highlight_id = borrow(highlight_id).map(str::to_owned);
    let capture = borrow(capture).map(str::to_owned);
    let exact = borrow(exact).map(str::to_owned);
    let prefix = borrow(prefix).map(str::to_owned).unwrap_or_default();
    let suffix = borrow(suffix).map(str::to_owned).unwrap_or_default();
    let colour = borrow(colour).map(str::to_owned);
    let note = borrow(note).map(str::to_owned);
    answering(handle, "highlight_added_op", move |_| {
        brain_wire::highlight_added_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &highlight_id.ok_or("highlight_id was null or not valid UTF-8")?,
            &capture.ok_or("capture was null or not valid UTF-8")?,
            &exact.ok_or("exact was null or not valid UTF-8")?,
            &prefix,
            &suffix,
            start_hint,
            &colour.ok_or("colour was null or not valid UTF-8")?,
            note.as_deref(),
        )
    })
}

/// Builds an `EdgeAsserted` op - a link the reader drew themselves.
///
/// `kind` is `requires`, `part_of`, `example_of` or `contradicts`. An
/// unrecognised kind is refused rather than defaulted: defaulting to `requires`
/// would put a prerequisite in somebody's graph that they did not draw.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_edge_asserted_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    from: *const c_char,
    kind: *const c_char,
    to: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let from = borrow(from).map(str::to_owned);
    let kind = borrow(kind).map(str::to_owned);
    let to = borrow(to).map(str::to_owned);
    answering(handle, "edge_asserted_op", move |_| {
        brain_wire::edge_asserted_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &from.ok_or("from was null or not valid UTF-8")?,
            &kind.ok_or("kind was null or not valid UTF-8")?,
            &to.ok_or("to was null or not valid UTF-8")?,
        )
    })
}

/// Builds an `EdgeRetracted` op.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_edge_retracted_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    from: *const c_char,
    kind: *const c_char,
    to: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let from = borrow(from).map(str::to_owned);
    let kind = borrow(kind).map(str::to_owned);
    let to = borrow(to).map(str::to_owned);
    answering(handle, "edge_retracted_op", move |_| {
        brain_wire::edge_retracted_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &from.ok_or("from was null or not valid UTF-8")?,
            &kind.ok_or("kind was null or not valid UTF-8")?,
            &to.ok_or("to was null or not valid UTF-8")?,
        )
    })
}

/// Why the repeatedly-failed cards are being failed.
///
/// **This is the product's own sentence, and until now no phone could ask for
/// it.** `Verdict::MissingFoundation` carries the named prerequisites a reader
/// does not hold under a card they keep failing - which is the difference
/// between "you are bad at this" and "you never learned the thing under it",
/// and the entire reason this project models a graph rather than a pile of
/// cards. It has been computed and tested in the core since the beginning and
/// was exported to WASM only; the FFI, which is what the app speaks, had no
/// door to it at all.
///
/// Returns an empty array when nothing has been failed enough times to say
/// anything, which is the usual answer and is not a gap.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_diagnose(handle: *mut Brain, now_ms: f64) -> *mut c_char {
    answering(handle, "diagnose", |brain| brain_wire::diagnose(&brain.session, now_ms))
}

/// The review queue, each card ready to be asked.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_due_cards(handle: *mut Brain, now_ms: f64) -> *mut c_char {
    answering(handle, "due_cards", |brain| brain_wire::due_cards(&brain.session, now_ms))
}

/// The review queue, ordered by what each card is worth **on exam day**.
///
/// Identical to `brain_due_cards` when no exam date is set - there is no such
/// thing as exam value without an exam.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_worth_doing(handle: *mut Brain, now_ms: f64) -> *mut c_char {
    answering(handle, "worth_doing", |brain| brain_wire::worth_doing(&brain.session, now_ms))
}

/// What the exam looks like from here, assuming no further study.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_outlook(handle: *mut Brain, now_ms: f64) -> *mut c_char {
    answering(handle, "outlook", |brain| brain_wire::outlook(&brain.session, now_ms))
}

/// The four calibrations, each null until there is enough history for it.
///
/// Takes no `now_ms`: every one of them is a fold over the whole log and none
/// of them is a question about the present moment.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_calibration(handle: *mut Brain) -> *mut c_char {
    answering(handle, "calibration", |brain| brain_wire::calibration(&brain.session))
}

/// One workings page: how a thing works, at this reader's temperature.
///
/// # Safety
/// `handle` must be live; `concept` must be a valid NUL-terminated string.
#[no_mangle]
pub unsafe extern "C" fn brain_workings(
    handle: *mut Brain,
    concept: *const c_char,
    now_ms: f64,
) -> *mut c_char {
    let concept = borrow(concept).map(str::to_owned);
    answering(handle, "workings", move |brain| {
        let concept = concept.ok_or("concept was null or not valid UTF-8")?;
        brain_wire::workings(&brain.session, &concept, now_ms)
    })
}

/// What every concept is called: an object of id to title.
///
/// The one answer, so a surface stops working it out from the id. See
/// ADR-0026.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_titles(handle: *mut Brain) -> *mut c_char {
    answering(handle, "titles", |brain| brain_wire::titles(&brain.session))
}

/// The concepts a stretch of prose names, and which of them are new.
///
/// Called on every partial transcript while somebody is speaking, and on the
/// text of a photographed page or a captured article. `known_json` is a JSON
/// array of concept ids the caller has already lit; pass `[]` the first time.
///
/// # Safety
/// `handle` must be live; `said` and `known_json` must be valid NUL-terminated
/// strings.
#[no_mangle]
pub unsafe extern "C" fn brain_heard(
    handle: *mut Brain,
    said: *const c_char,
    known_json: *const c_char,
) -> *mut c_char {
    let said = borrow(said).map(str::to_owned);
    let known = borrow(known_json).map(str::to_owned);
    answering(handle, "heard", move |brain| {
        let said = said.ok_or("said was null or not valid UTF-8")?;
        let known = known.ok_or("known was null or not valid UTF-8")?;
        let known: Vec<String> = serde_json::from_str(&known)
            .map_err(|error| format!("known must be a JSON array of concept ids: {error}"))?;
        brain_wire::heard(&brain.session, &said, &known)
    })
}

/// A transcript, cleaned up the way the speaker would have typed it.
///
/// # Safety
/// `handle` must be live; `said` must be a valid NUL-terminated string.
#[no_mangle]
pub unsafe extern "C" fn brain_polish(handle: *mut Brain, said: *const c_char) -> *mut c_char {
    let said = borrow(said).map(str::to_owned);
    answering(handle, "polish", move |brain| {
        let said = said.ok_or("said was null or not valid UTF-8")?;
        brain_wire::polish(&brain.session, &said)
    })
}

/// Reads a page of OCR lines into paragraphs, in reading order.
///
/// `scan_json` is what iOS Vision and Android ML Kit both produce, as a JSON
/// array of `{text, left, top, right, bottom}`. Y increases downward.
///
/// # Safety
/// `handle` must be live; `scan_json` must be a valid NUL-terminated string.
#[no_mangle]
pub unsafe extern "C" fn brain_read_scan(
    handle: *mut Brain,
    scan_json: *const c_char,
) -> *mut c_char {
    let scan = borrow(scan_json).map(str::to_owned);
    answering(handle, "read_scan", move |brain| {
        let scan = scan.ok_or("scan was null or not valid UTF-8")?;
        brain_wire::read_scan(&brain.session, &scan)
    })
}

/// Reads a screenshot: the page, with the app it was taken in removed, placed
/// against what this reader knows.
///
/// Same input as `brain_read_scan`. Writes nothing - the op is written when the
/// person presses save.
///
/// # Safety
/// `handle` must be live; `scan_json` must be a valid NUL-terminated string.
#[no_mangle]
pub unsafe extern "C" fn brain_read_shot(
    handle: *mut Brain,
    scan_json: *const c_char,
    now_ms: f64,
) -> *mut c_char {
    let scan = borrow(scan_json).map(str::to_owned);
    answering(handle, "read_shot", move |brain| {
        let scan = scan.ok_or("scan was null or not valid UTF-8")?;
        brain_wire::read_shot(&brain.session, &scan, now_ms)
    })
}

/// What a free-recall attempt about a concept expects to hear.
///
/// # Safety
/// `handle` must be live; `concept` must be a valid NUL-terminated string.
#[no_mangle]
pub unsafe extern "C" fn brain_recall_prompt(
    handle: *mut Brain,
    concept: *const c_char,
) -> *mut c_char {
    let concept = borrow(concept).map(str::to_owned);
    answering(handle, "recall_prompt", move |brain| {
        let concept = concept.ok_or("concept was null or not valid UTF-8")?;
        brain_wire::recall_prompt(&brain.session, &concept)
    })
}

/// Marks a spoken free-recall attempt: covered, missed, and a grade to record.
///
/// # Safety
/// `handle` must be live; `concept` and `said` must be valid NUL-terminated
/// strings.
#[no_mangle]
pub unsafe extern "C" fn brain_mark_recall(
    handle: *mut Brain,
    concept: *const c_char,
    said: *const c_char,
) -> *mut c_char {
    let concept = borrow(concept).map(str::to_owned);
    let said = borrow(said).map(str::to_owned);
    answering(handle, "mark_recall", move |brain| {
        let concept = concept.ok_or("concept was null or not valid UTF-8")?;
        let said = said.ok_or("said was null or not valid UTF-8")?;
        brain_wire::mark_recall(&brain.session, &concept, &said)
    })
}

/// The companion: one thing worth saying, and what to do with the time.
///
/// `utc_offset_minutes` is the caller's own offset, positive east of UTC. The
/// core holds no timezone, so anything needing one takes it as an argument.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_check_in(
    handle: *mut Brain,
    now_ms: f64,
    minutes: u32,
    utc_offset_minutes: i16,
) -> *mut c_char {
    answering(handle, "check_in", |brain| {
        brain_wire::check_in(&brain.session, now_ms, minutes, utc_offset_minutes)
    })
}

/// Builds a `NoticeShown` op for the notice [`brain_check_in`] just returned.
///
/// **The other half of the check-in, and not optional.** The core will not
/// repeat an observation it knows has been heard, and it learns that only from
/// this op. A surface that draws `said` without recording `notice` gets the
/// same sentence every morning for ever, which turns a remark into nagging.
///
/// Written when the notice is *shown*, not when it is dismissed: one hearing is
/// the rule, and somebody who scrolls past mid-sentence has still heard it.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_notice_shown_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    notice: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let notice = borrow(notice).map(str::to_owned);

    answering(handle, "notice_shown_op", move |_| {
        brain_wire::notice_shown_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &notice.ok_or("notice was null or not valid UTF-8")?,
        )
    })
}

/// Builds a `ToneChosen` op: `plain`, `warm` or `roast`.
///
/// **Recorded, never inferred.** How somebody wants to be spoken to is a thing
/// they say, not a thing an app deduces from their behaviour, and it is in the
/// log rather than in a settings blob so every change of mind is auditable
/// beside the sentences it changed. Tone changes the wording and never which
/// notice fires — see ADR-0015.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_tone_chosen_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    tone: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let tone = borrow(tone).map(str::to_owned);

    answering(handle, "tone_chosen_op", move |_| {
        brain_wire::tone_chosen_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &tone.ok_or("tone was null or not valid UTF-8")?,
        )
    })
}

/// When the user said they mean to work, and for how long.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_routine(handle: *mut Brain) -> *mut c_char {
    answering(handle, "routine", |brain| brain_wire::routine(&brain.session))
}

/// What is waiting on the reader today, in list order (ADR-0068).
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_to_do(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> *mut c_char {
    answering(handle, "to_do", |brain| {
        brain_wire::to_do(&brain.session, now_ms, utc_offset_minutes)
    })
}

/// The reader's study as a landscape, for the top of Today (ADR-0094).
///
/// Takes the offset for the same reason `brain_to_do` does: the lanterns are
/// today's work, and today is the reader's own.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_scene(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> *mut c_char {
    answering(handle, "scene", |brain| {
        brain_wire::scene(&brain.session, now_ms, utc_offset_minutes)
    })
}

/// What that routine came to: the promise joined to the record.
///
/// Separate from `brain_routine` because this one needs a clock and that one
/// does not - the routine is a stored wish, this is a Query about it.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_kept(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> *mut c_char {
    answering(handle, "kept", |brain| {
        brain_wire::kept(&brain.session, now_ms, utc_offset_minutes)
    })
}

/// Builds a `ConceptTouched` op for something the reader has just read about.
///
/// **This is how reading lights a star.** It records the shallowest depth
/// (`Seen`) via `Workings` - exposure without effort, which is exactly what
/// reading an explanation is. A concept lit this way appears on the map like
/// any other, so following curiosity and following a syllabus feed the same
/// sky.
///
/// It is deliberately not a review: nothing about having read something says it
/// can be recalled, and the schedule is untouched.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_concept_read_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    concept: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let concept = borrow(concept).map(str::to_owned);

    answering(handle, "concept_read_op", move |_| {
        brain_wire::concept_read_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &concept.ok_or("concept was null or not valid UTF-8")?,
        )
    })
}

/// Builds a `RoutineSet` op for the caller to pass to [`brain_append`].
///
/// `days` is a comma-separated list of `mon`..`sun`; an empty list is refused,
/// because "never" is said by not setting a routine rather than by setting an
/// empty one. `hour` is 0-23 **in the reader's local time and deliberately so**:
/// "evenings" is a fact about a person's life, not about a moment, and storing
/// it as an instant would make it wrong the first time they travelled.
///
/// This is the honest form of a habit feature. It records when somebody is
/// *willing to be spoken to*, not a counter of days they did not miss - there is
/// no streak in this product and there will not be one. See ADR-0015.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_routine_set_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    days: *const c_char,
    hour: u8,
    minutes: u16,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let days = borrow(days).map(str::to_owned);

    answering(handle, "routine_set_op", move |_| {
        brain_wire::routine_set_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &days.ok_or("days was null or not valid UTF-8")?,
            hour,
            minutes,
        )
    })
}

/// Whether the user allowed activity signals to be used.
///
/// Returns false for a null handle, which is the safe answer: rule 4 of
/// `AGENTS.md` says a signal is never read without a recorded grant, and a
/// broken handle has certainly not granted anything.
///
/// # Safety
/// `handle` must be null or live.
#[no_mangle]
pub unsafe extern "C" fn brain_may_watch(handle: *mut Brain) -> bool {
    let _inside = gate::enter();
    match handle.as_ref() {
        Some(brain) if !brain.poisoned => brain_wire::may_watch(&brain.session),
        _ => false,
    }
}

/// Whether the reader allowed the app to notice how they study - ADR-0057.
///
/// False until an op says otherwise, and false for a null handle. Check it
/// before recording any observation; the observing op builders refuse without
/// it anyway.
///
/// # Safety
/// `handle` must be null or live.
#[no_mangle]
pub unsafe extern "C" fn brain_may_observe(handle: *mut Brain) -> bool {
    let _inside = gate::enter();
    match handle.as_ref() {
        Some(brain) if !brain.poisoned => brain_wire::may_observe(&brain.session),
        _ => false,
    }
}

/// What the app has noticed about how this reader studies. See `brain_wire::usage`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_usage(handle: *mut Brain) -> *mut c_char {
    answering(handle, "usage", |brain| brain_wire::usage(&brain.session))
}

/// What this app may notice elsewhere on the phone. See `brain_wire::catching`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_catching(handle: *mut Brain) -> *mut c_char {
    answering(handle, "catching", |brain| brain_wire::catching(&brain.session))
}

/// Builds the op that allows, or withdraws, catching one source - ADR-0080.
///
/// `source` is `"screenshot"` or `"clipboard"`. Per source on purpose: saying
/// yes to one must never say yes to the other.
///
/// # Safety
/// `handle` must be live; `op_id` and `source` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_catching_allowed_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    source: *const c_char,
    granted: bool,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let source = borrow(source).map(str::to_owned);

    answering(handle, "catching_allowed_op", move |_| {
        brain_wire::catching_allowed_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &source.ok_or("source was null or not valid UTF-8")?,
            granted,
        )
    })
}

/// Builds `FocusAllowed` (ADR-0128). See `brain_wire::focus_allowed_op`.
///
/// # Safety
/// `handle` must be live; `op_id` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_focus_allowed_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    granted: bool,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    answering(handle, "focus_allowed_op", move |_| {
        brain_wire::focus_allowed_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            granted,
        )
    })
}

/// Which connectors are open. See `brain_wire::connectors`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_connectors(handle: *mut Brain) -> *mut c_char {
    answering(handle, "connectors", |brain| brain_wire::connectors(&brain.session))
}

/// Builds the op that allows, or withdraws, one connector - ADR-0089.
///
/// `connector` is `"studied"` or `"notes"`. Separate on purpose: saying yes to
/// one must never say yes to the other.
///
/// # Safety
/// `handle` must be live; `op_id` and `connector` must be NUL-terminated or
/// null.
#[no_mangle]
pub unsafe extern "C" fn brain_connector_allowed_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    connector: *const c_char,
    granted: bool,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let connector = borrow(connector).map(str::to_owned);

    answering(handle, "connector_allowed_op", move |_| {
        brain_wire::connector_allowed_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &connector.ok_or("connector was null or not valid UTF-8")?,
            granted,
        )
    })
}

/// What a connected AI app may read about what was studied, or `null`. See
/// `brain_wire::studied`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_studied(handle: *mut Brain, now_ms: f64) -> *mut c_char {
    answering(handle, "studied", move |brain| brain_wire::studied(&brain.session, now_ms))
}

/// A new reader's first steps on Today (ADR-0176). See
/// `brain_wire::first_steps`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_first_steps(handle: *mut Brain, now_ms: f64) -> *mut c_char {
    answering(handle, "first_steps", move |brain| {
        brain_wire::first_steps(&brain.session, now_ms)
    })
}

/// What a connected AI app may read about the reader's day, or `null`
/// (ADR-0175). See `brain_wire::day_copy`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_day_copy(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: *const c_char,
) -> *mut c_char {
    let phone = borrow(phone_json).map(str::to_owned);
    answering(handle, "day_copy", move |brain| {
        brain_wire::day_copy(
            &brain.session,
            now_ms,
            utc_offset_minutes,
            &phone.ok_or("phone_json was null or not valid UTF-8")?,
        )
    })
}

/// What a connected AI app may read of what was written and saved, or `null`.
/// See `brain_wire::written`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_written(handle: *mut Brain, now_ms: f64) -> *mut c_char {
    answering(handle, "written", move |brain| brain_wire::written(&brain.session, now_ms))
}

/// What Today draws, and what the composer offers. See `brain_wire::composition`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_composition(handle: *mut Brain) -> *mut c_char {
    answering(handle, "composition", |brain| brain_wire::composition(&brain.session))
}

/// Builds the op carrying the reader's Edit Today - ADR-0195. See
/// `brain_wire::today_set_op`.
///
/// # Safety
/// `handle` must be live; `op_id`, `setup`, `bands` and `tiles` must be
/// NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_today_set_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    setup: *const c_char,
    bands: *const c_char,
    tiles: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let setup = borrow(setup).map(str::to_owned);
    let bands = borrow(bands).map(str::to_owned);
    let tiles = borrow(tiles).map(str::to_owned);

    answering(handle, "today_set_op", move |_| {
        brain_wire::today_set_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &setup.ok_or("setup was null or not valid UTF-8")?,
            &bands.ok_or("bands was null or not valid UTF-8")?,
            &tiles.ok_or("tiles was null or not valid UTF-8")?,
        )
    })
}

/// Builds the op that switches the plan's adaptations on or off. See
/// `brain_wire::adapting_allowed_op`.
///
/// # Safety
/// `handle` must be live; `op_id` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_adapting_allowed_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    granted: bool,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);

    answering(handle, "adapting_allowed_op", move |_| {
        brain_wire::adapting_allowed_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            granted,
        )
    })
}

/// Builds the op that allows, or withdraws, the use of signals from outside
/// the app - screen time, on the phone (ADR-0015, ADR-0103).
///
/// The grant [`brain_may_watch`] answers. A system permission means the phone
/// *can* report a signal; only this op means the reader agreed it *should* be
/// used, and the core ignores screen time without it.
///
/// # Safety
/// `handle` must be live; `op_id` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_watching_allowed_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    granted: bool,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);

    answering(handle, "watching_allowed_op", move |_| {
        brain_wire::watching_allowed_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            granted,
        )
    })
}

/// Builds the op that allows, or withdraws, observing.
///
/// # Safety
/// `handle` must be live; `op_id` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_observing_allowed_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    granted: bool,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);

    answering(handle, "observing_allowed_op", move |_| {
        brain_wire::observing_allowed_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            granted,
        )
    })
}

/// Builds the op recording that a place was opened. Refused unless observing
/// is allowed.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_place_visited_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    place: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let place = borrow(place).map(str::to_owned);

    answering(handle, "place_visited_op", move |brain| {
        brain_wire::place_visited_op(
            &brain.session,
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &place.ok_or("place was null or not valid UTF-8")?,
        )
    })
}

/// Builds the op recording that a review was put down with cards left.
/// Refused unless observing is allowed.
///
/// # Safety
/// `handle` must be live; `op_id` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_review_left_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    answered: u32,
    left: u32,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);

    answering(handle, "review_left_op", move |brain| {
        brain_wire::review_left_op(
            &brain.session,
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            answered,
            left,
        )
    })
}

/// How many ops are held, or -1 for a null handle.
///
/// # Safety
/// `handle` must be null or live.
#[no_mangle]
pub unsafe extern "C" fn brain_op_count(handle: *mut Brain) -> i64 {
    let _inside = gate::enter();
    match handle.as_ref() {
        Some(brain) if !brain.poisoned => brain_wire::op_count(&brain.session) as i64,
        _ => -1,
    }
}

// ---- the record, out and back in ----

/// Packs the whole log into a portable archive.
///
/// The one call linear in the size of the log that returns all of it. Treat it
/// as a file write, not a query - on a phone, off the UI thread.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_export(handle: *mut Brain, now_ms: f64) -> *mut c_char {
    answering(handle, "export", |brain| brain_wire::export(&brain.session, now_ms))
}

/// Merges an archive back in. Never destroys anything.
///
/// # Safety
/// `handle` must be live; `archive_json` must be a valid NUL-terminated string.
#[no_mangle]
pub unsafe extern "C" fn brain_import(
    handle: *mut Brain,
    archive_json: *const c_char,
) -> *mut c_char {
    let archive = borrow(archive_json).map(str::to_owned);
    answering(handle, "import", move |brain| {
        let archive = archive.ok_or("archive_json was null or not valid UTF-8")?;
        let outcome = brain_wire::import(&mut brain.session, &archive)?;

        // Only the ops the import actually took, written in one batch and one
        // fsync. Restoring a backup of forty thousand ops with a sync each
        // would take minutes; this takes the same time as writing the file.
        #[derive(serde::Deserialize)]
        struct Took {
            ops: Vec<brain_core::Op>,
        }
        let took: Took = serde_json::from_str(&outcome)
            .map_err(|e| format!("the core returned an import that will not decode: {e}"))?;
        brain.persist(&took.ops)?;

        Ok(outcome)
    })
}

/// Loads a syllabus bundle: which concepts exist, and how they relate.
///
/// **Content, not user data.** Nothing is written to the log, no projection is
/// rebuilt, and no temperature changes - the reader's history is untouched and
/// concepts new to this bundle simply begin unlit. Call it once at startup,
/// before the first screen asks anything, and again whenever the content
/// updates.
///
/// Without it the core runs on an empty graph: an empty map, no prerequisites,
/// and explainer pages with nothing on them.
///
/// # Safety
/// `handle` must be live; `content_json` must be a valid NUL-terminated string.
#[no_mangle]
pub unsafe extern "C" fn brain_load_content(
    handle: *mut Brain,
    content_json: *const c_char,
) -> *mut c_char {
    let content = borrow(content_json).map(str::to_owned);
    answering(handle, "load_content", move |brain| {
        let content = content.ok_or("content_json was null or not valid UTF-8")?;
        brain_wire::load_content(&mut brain.session, &content)
    })
}

// ---- the fitted model ----

/// Fits the forgetting curve to this user and rebuilds against it.
///
/// `steps` is a budget in **candidate values, never milliseconds**, so a slow
/// phone and a fast desktop given the same number reach the same curve. Pass 0
/// for the default. Costs a full replay: run it on a background task with a
/// charging constraint, never on a screen open.
///
/// Returns the JSON `null` when there is not enough history or nothing to gain
/// - which is a successful answer, not a failure, and is not a null pointer.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_refit(handle: *mut Brain, steps: u32) -> *mut c_char {
    answering(handle, "refit", |brain| brain_wire::refit(&mut brain.session, steps))
}

/// How many review outcomes are available to fit against, and how many are
/// needed.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_fit_progress(handle: *mut Brain) -> *mut c_char {
    answering(handle, "fit_progress", |brain| brain_wire::fit_progress(&brain.session))
}

/// Fits the **whole twenty-one weight set** to this reader, and rebuilds.
///
/// The expensive twin of `brain_refit`, which fits one parameter and leaves
/// twenty at the population default. Those twenty govern how stability and
/// difficulty evolve, which no snapshot can show - scoring them means
/// replaying every card's whole history under candidate weights.
///
/// `steps` and `rounds` are the grid, counted in candidates and sweeps and
/// **never in milliseconds**; 0 means the default for either. Roughly eight
/// times the cost of `brain_refit` at the defaults. Run it from a background
/// task with a charging constraint - WorkManager on Android, BGProcessingTask
/// on iOS - never on a screen open.
///
/// Returns the JSON `null` when the history is thin, when the fit did not beat
/// the population default on chains it never saw, or when it landed on the
/// weights already in use. All three are successful answers, not failures, and
/// none is a null pointer.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_refit_all(
    handle: *mut Brain,
    steps: u32,
    rounds: u32,
) -> *mut c_char {
    answering(handle, "refit_all", |brain| {
        brain_wire::refit_all(&mut brain.session, steps, rounds)
    })
}

/// How far this reader is from a full-weight fit, in reviews and in cards.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_weight_fit_progress(handle: *mut Brain) -> *mut c_char {
    answering(handle, "weight_fit_progress", |brain| {
        brain_wire::weight_fit_progress(&brain.session)
    })
}

/// What the reader's nights did to their recall. See `brain_wire::rested`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_rested(
    handle: *mut Brain,
    nights_json: *const c_char,
    utc_offset_minutes: i16,
) -> *mut c_char {
    let nights = borrow(nights_json).map(str::to_owned);
    answering(handle, "rested", move |brain| {
        brain_wire::rested(
            &brain.session,
            &nights.ok_or("nights_json was null or not valid UTF-8")?,
            utc_offset_minutes,
        )
    })
}

// ---- what the reader means to do, and the words to listen for ----
//
// ADR-0103 and ADR-0104. Optional numbers cross as C does them, and as
// `brain_wire::tasks` documents: a negative instant is none, zero minutes is
// none, and a null or empty string is none.

/// Builds a `TaskSet` op for [`brain_append`]. See
/// `brain_wire::tasks::task_set_op`; an empty title with a line is a line to
/// come back to, and an empty title with a person is someone to get back to
/// (ADR-0194). The core words both titles.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[allow(clippy::too_many_arguments)]
#[no_mangle]
pub unsafe extern "C" fn brain_task_set_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    task: *const c_char,
    title: *const c_char,
    due_ms: f64,
    planned_ms: f64,
    minutes: u32,
    concept: *const c_char,
    note: *const c_char,
    line: *const c_char,
    person: *const c_char,
    app: *const c_char,
    wrote_ms: f64,
    via: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let task = borrow(task).map(str::to_owned);
    let title = borrow(title).unwrap_or("").to_owned();
    let concept = borrow(concept).unwrap_or("").to_owned();
    let note = borrow(note).unwrap_or("").to_owned();
    let line = borrow(line).unwrap_or("").to_owned();
    let person = borrow(person).unwrap_or("").to_owned();
    let app = borrow(app).unwrap_or("").to_owned();
    let via = borrow(via).unwrap_or("").to_owned();

    answering(handle, "task_set_op", move |_| {
        brain_wire::tasks::task_set_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &task.ok_or("task was null or not valid UTF-8")?,
            &title,
            due_ms,
            planned_ms,
            minutes,
            &concept,
            &note,
            &line,
            &person,
            &app,
            wrote_ms,
            &via,
        )
    })
}

/// Builds a `TaskDone` op: done, or not done after all.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_task_done_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    task: *const c_char,
    done: bool,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let task = borrow(task).map(str::to_owned);
    answering(handle, "task_done_op", move |_| {
        brain_wire::tasks::task_done_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &task.ok_or("task was null or not valid UTF-8")?,
            done,
        )
    })
}

/// Builds a `TaskDropped` op: off the list, its history kept.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_task_dropped_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    task: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let task = borrow(task).map(str::to_owned);
    answering(handle, "task_dropped_op", move |_| {
        brain_wire::tasks::task_dropped_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &task.ok_or("task was null or not valid UTF-8")?,
        )
    })
}

/// Builds a `KeywordsSet` op from a JSON array of words: the whole list.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_keywords_set_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    words_json: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let words = borrow(words_json).map(str::to_owned);
    answering(handle, "keywords_set_op", move |_| {
        brain_wire::tasks::keywords_set_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &words.ok_or("words_json was null or not valid UTF-8")?,
        )
    })
}

/// Every task, open and recently done. See `brain_wire::tasks::tasks`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_tasks(handle: *mut Brain) -> *mut c_char {
    answering(handle, "tasks", |brain| brain_wire::tasks::tasks(&brain.session))
}

/// The rest of today, planned by the core. See `brain_wire::tasks::day`.
///
/// `nights_json` and `screen_minutes` are read and not kept; a negative
/// `screen_minutes` is none, and the core ignores it without `WatchingAllowed`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_day(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    nights_json: *const c_char,
    screen_minutes: i32,
) -> *mut c_char {
    let nights = borrow(nights_json).map(str::to_owned);
    answering(handle, "day", move |brain| {
        brain_wire::tasks::day(
            &brain.session,
            now_ms,
            utc_offset_minutes,
            &nights.ok_or("nights_json was null or not valid UTF-8")?,
            screen_minutes,
        )
    })
}

/// Builds `ActingAllowed` for `busy_replies` or `send_sms` (ADR-0182).
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_acting_allowed_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    act: *const c_char,
    allowed: bool,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let act = borrow(act).map(str::to_owned);
    answering(handle, "acting_allowed_op", move |_| {
        brain_wire::busy::acting_allowed_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &act.ok_or("act was null or not valid UTF-8")?,
            allowed,
        )
    })
}

/// When the reader is busy from now, and the reply for each stretch, in the
/// reader's own words (ADR-0182). Writes nothing. See
/// `brain_wire::busy::busy_with`.
///
/// # Safety
/// `handle` must be live, and the strings NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_busy_with(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: *const c_char,
    template: *const c_char,
) -> *mut c_char {
    let phone = borrow(phone_json).map(str::to_owned);
    let template = borrow(template).map(str::to_owned);
    answering(handle, "busy_with", move |brain| {
        brain_wire::busy::busy_with(
            &brain.session,
            now_ms,
            utc_offset_minutes,
            &phone.ok_or("phone_json was null or not valid UTF-8")?,
            &template.ok_or("template was null or not valid UTF-8")?,
        )
    })
}

/// What the reader is told about the messages caught while they were busy,
/// or `null` (ADR-0182). Writes nothing and keeps nothing. See
/// `brain_wire::busy::messages_with`.
///
/// # Safety
/// `handle` must be live, and `caught_json` NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_messages_with(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    caught_json: *const c_char,
) -> *mut c_char {
    let caught = borrow(caught_json).map(str::to_owned);
    answering(handle, "messages_with", move |_| {
        brain_wire::busy::messages_with(
            now_ms,
            utc_offset_minutes,
            &caught.ok_or("caught_json was null or not valid UTF-8")?,
        )
    })
}

/// A WhatsApp chat with a number and words in its box, as a JSON string, or
/// `null` (ADR-0182). See `brain_wire::busy::chat_link`.
///
/// # Safety
/// `handle` must be live, and the strings NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_chat_link(
    handle: *mut Brain,
    number: *const c_char,
    words: *const c_char,
) -> *mut c_char {
    let number = borrow(number).map(str::to_owned);
    let words = borrow(words).map(str::to_owned);
    answering(handle, "chat_link", move |_| {
        brain_wire::busy::chat_link(
            &number.ok_or("number was null or not valid UTF-8")?,
            &words.ok_or("words was null or not valid UTF-8")?,
        )
    })
}

/// A rule for the reader's days read from `text`, offered for a tap:
/// `{said, go, done, op}`, or `null` when the words are not a rule
/// (ADR-0183). Writes nothing. See `brain_wire::rules::rule_with`.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_rule_with(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    rule_id: *const c_char,
    text: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let rule_id = borrow(rule_id).map(str::to_owned);
    let text = borrow(text).map(str::to_owned);
    answering(handle, "rule_with", move |_| {
        brain_wire::rules::rule_with(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &rule_id.ok_or("rule_id was null or not valid UTF-8")?,
            &text.ok_or("text was null or not valid UTF-8")?,
        )
    })
}

/// Builds `RuleDropped` for `rule_id` (ADR-0183).
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_rule_dropped_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    rule_id: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let rule_id = borrow(rule_id).map(str::to_owned);
    answering(handle, "rule_dropped_op", move |_| {
        brain_wire::rules::rule_dropped_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &rule_id.ok_or("rule_id was null or not valid UTF-8")?,
        )
    })
}

/// The reader's rules: `[{id, said, plain, kind, words}]` (ADR-0183).
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_rules(handle: *mut Brain) -> *mut c_char {
    answering(handle, "rules", |brain| brain_wire::rules::rules(&brain.session))
}

/// Builds `SignalAllowed` for `apps` or `steps` (ADR-0141).
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_signal_allowed_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    signal: *const c_char,
    allowed: bool,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let signal = borrow(signal).map(str::to_owned);
    answering(handle, "signal_allowed_op", move |_| {
        brain_wire::signals::signal_allowed_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &signal.ok_or("signal was null or not valid UTF-8")?,
            allowed,
        )
    })
}

/// Which signals the reader allowed: `{apps, steps}` (ADR-0141).
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_signals(handle: *mut Brain) -> *mut c_char {
    answering(handle, "signals", |brain| brain_wire::signals::signals(&brain.session))
}

/// The day, from everything the phone read today as one JSON object
/// (ADR-0141). See `brain_wire::signals::day_with`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_day_with(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: *const c_char,
) -> *mut c_char {
    let phone = borrow(phone_json).map(str::to_owned);
    answering(handle, "day_with", move |brain| {
        brain_wire::signals::day_with(
            &brain.session,
            now_ms,
            utc_offset_minutes,
            &phone.ok_or("phone_json was null or not valid UTF-8")?,
        )
    })
}

/// The week ahead (ADR-0159). See `brain_wire::signals::week_ahead`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_week_ahead(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: *const c_char,
) -> *mut c_char {
    let phone = borrow(phone_json).map(str::to_owned);
    answering(handle, "week_ahead", move |brain| {
        brain_wire::signals::week_ahead(
            &brain.session,
            now_ms,
            utc_offset_minutes,
            &phone.ok_or("phone_json was null or not valid UTF-8")?,
        )
    })
}

/// Ward, from everything the phone read today (ADR-0141). See
/// `brain_wire::butler::ward_with`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_ward_with(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: *const c_char,
) -> *mut c_char {
    let phone = borrow(phone_json).map(str::to_owned);
    answering(handle, "ward_with", move |brain| {
        brain_wire::butler::ward_with(
            &brain.session,
            now_ms,
            utc_offset_minutes,
            &phone.ok_or("phone_json was null or not valid UTF-8")?,
        )
    })
}

/// Life around the studying, from everything the phone read today
/// (ADR-0145). See `brain_wire::life::life_with`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_life_with(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: *const c_char,
) -> *mut c_char {
    let phone = borrow(phone_json).map(str::to_owned);
    answering(handle, "life_with", move |brain| {
        brain_wire::life::life_with(
            &brain.session,
            now_ms,
            utc_offset_minutes,
            &phone.ok_or("phone_json was null or not valid UTF-8")?,
        )
    })
}

/// What the home screen's calendar widget shows (ADR-0146). See
/// `brain_wire::life::calendar_with`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_calendar_with(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: *const c_char,
) -> *mut c_char {
    let phone = borrow(phone_json).map(str::to_owned);
    answering(handle, "calendar_with", move |brain| {
        brain_wire::life::calendar_with(
            &brain.session,
            now_ms,
            utc_offset_minutes,
            &phone.ok_or("phone_json was null or not valid UTF-8")?,
        )
    })
}

/// Everything ready for the reader's go-ahead (ADR-0157). See
/// `brain_wire::ready::ready_with`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_ready_with(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: *const c_char,
) -> *mut c_char {
    let phone = borrow(phone_json).map(str::to_owned);
    answering(handle, "ready_with", move |brain| {
        brain_wire::ready::ready_with(
            &brain.session,
            now_ms,
            utc_offset_minutes,
            &phone.ok_or("phone_json was null or not valid UTF-8")?,
        )
    })
}

/// The op a go-ahead writes, to append (ADR-0157); `other` non-zero for an
/// offer's second answer. See `brain_wire::ready::ready_op`.
///
/// # Safety
/// `handle` must be live, and the strings NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_ready_op(
    handle: *mut Brain,
    op_id: *const c_char,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: *const c_char,
    key: *const c_char,
    other: i32,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let phone = borrow(phone_json).map(str::to_owned);
    let key = borrow(key).map(str::to_owned);
    answering(handle, "ready_op", move |brain| {
        brain_wire::ready::ready_op(
            &brain.session,
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            now_ms,
            utc_offset_minutes,
            &phone.ok_or("phone_json was null or not valid UTF-8")?,
            &key.ok_or("key was null or not valid UTF-8")?,
            other != 0,
        )
    })
}

/// A job read from what was typed, or `null` (ADR-0157). Writes nothing.
/// See `brain_wire::ready::job_with`.
///
/// # Safety
/// `handle` must be live, and the strings NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_job_with(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: *const c_char,
    text: *const c_char,
) -> *mut c_char {
    let phone = borrow(phone_json).map(str::to_owned);
    let text = borrow(text).map(str::to_owned);
    answering(handle, "job_with", move |brain| {
        brain_wire::ready::job_with(
            &brain.session,
            now_ms,
            utc_offset_minutes,
            &phone.ok_or("phone_json was null or not valid UTF-8")?,
            &text.ok_or("text was null or not valid UTF-8")?,
        )
    })
}

/// A question about the reader's own day, answered in a sentence, or `null`
/// (ADR-0163): what is next, today, a day this week, the week, what is due,
/// free time, classes, attendance, the list, practice, review. Writes
/// nothing. See `brain_wire::ready::about_with`.
///
/// # Safety
/// `handle` must be live, and both strings NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_about_with(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: *const c_char,
    text: *const c_char,
) -> *mut c_char {
    let phone = borrow(phone_json).map(str::to_owned);
    let text = borrow(text).map(str::to_owned);
    answering(handle, "about_with", move |brain| {
        brain_wire::ready::about_with(
            &brain.session,
            now_ms,
            utc_offset_minutes,
            &phone.ok_or("phone_json was null or not valid UTF-8")?,
            &text.ok_or("text was null or not valid UTF-8")?,
        )
    })
}

/// Focus time asked for, as an offer, or `null` (plan `2026-12-08-goldmine`
/// step 2): *"focus on the deck for 2 hours"* held in the longest free
/// stretch left in today's work hours. **Writes nothing**: the reply carries
/// a task with a planned time, appended only when the reader taps. The task
/// id is minted by the surface (ADR-0005). See `brain_wire::ready::focus_with`.
///
/// # Safety
/// `handle` must be live, and the strings NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_focus_with(
    handle: *mut Brain,
    op_id: *const c_char,
    task_id: *const c_char,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: *const c_char,
    text: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let task_id = borrow(task_id).map(str::to_owned);
    let phone = borrow(phone_json).map(str::to_owned);
    let text = borrow(text).map(str::to_owned);
    answering(handle, "focus_with", move |brain| {
        brain_wire::ready::focus_with(
            &brain.session,
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            &task_id.ok_or("task_id was null or not valid UTF-8")?,
            now_ms,
            utc_offset_minutes,
            &phone.ok_or("phone_json was null or not valid UTF-8")?,
            &text.ok_or("text was null or not valid UTF-8")?,
        )
    })
}

/// Something said to be done to the day, as an offer, or `null` (ADR-0165):
/// a task done, dropped or moved in time, a class attended or missed, the
/// session done or skipped, a skill practised. **Writes nothing**: the reply carries the op
/// to append when the reader taps. See `brain_wire::ready::deed_with`.
///
/// # Safety
/// `handle` must be live, and both strings NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_deed_with(
    handle: *mut Brain,
    op_id: *const c_char,
    now_ms: f64,
    utc_offset_minutes: i16,
    text: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let text = borrow(text).map(str::to_owned);
    answering(handle, "deed_with", move |brain| {
        brain_wire::ready::deed_with(
            &brain.session,
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            now_ms,
            utc_offset_minutes,
            &text.ok_or("text was null or not valid UTF-8")?,
        )
    })
}

/// What the phone's own model understood of what the reader `said`, answered
/// as the rules answer it, or `null` (ADR-0180): `{read_as, deed, told,
/// intention}`, one of the last three set. `output` is the model's call as it
/// wrote it; a name in it the reader did not say is refused. **Writes
/// nothing**: a `deed`'s op is appended only when the reader taps. See
/// `brain_wire::ready::understood_with`.
///
/// # Safety
/// `handle` must be live, and the strings NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_understood_with(
    handle: *mut Brain,
    op_id: *const c_char,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: *const c_char,
    said: *const c_char,
    output: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let phone = borrow(phone_json).map(str::to_owned);
    let said = borrow(said).map(str::to_owned);
    let output = borrow(output).map(str::to_owned);
    answering(handle, "understood_with", move |brain| {
        brain_wire::ready::understood_with(
            &brain.session,
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            now_ms,
            utc_offset_minutes,
            &phone.ok_or("phone_json was null or not valid UTF-8")?,
            &said.ok_or("said was null or not valid UTF-8")?,
            &output.ok_or("output was null or not valid UTF-8")?,
        )
    })
}

/// The prompt the phone's own model is asked under for what the reader
/// said, as a JSON string (ADR-0180). The phone hands it to the model as is.
///
/// # Safety
/// `handle` must be live, and `said` NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_understood_prompt(
    handle: *mut Brain,
    said: *const c_char,
) -> *mut c_char {
    let said = borrow(said).map(str::to_owned);
    answering(handle, "understood_prompt", move |_| {
        brain_wire::ready::understood_prompt(&said.ok_or("said was null or not valid UTF-8")?)
    })
}

/// A task that could wait, brought back into today at the free time the
/// day's `can_wait` named, as an op to append on the tap, or `null`
/// (ADR-0169). **Writes nothing.** See `brain_wire::tasks::bring_back`.
///
/// # Safety
/// `handle` must be live, and both strings NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_bring_back(
    handle: *mut Brain,
    op_id: *const c_char,
    now_ms: f64,
    task: *const c_char,
    back_ms: f64,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let task = borrow(task).map(str::to_owned);
    answering(handle, "bring_back", move |brain| {
        brain_wire::tasks::bring_back(
            &brain.session,
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            now_ms,
            &task.ok_or("task was null or not valid UTF-8")?,
            back_ms,
        )
    })
}

/// The replies that fit a shared message, or `null` (ADR-0157). Reads the
/// message, keeps nothing. See `brain_wire::ready::replies_for`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_replies(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    text: *const c_char,
) -> *mut c_char {
    let text = borrow(text).map(str::to_owned);
    answering(handle, "replies", move |_| {
        brain_wire::ready::replies_for(
            &text.ok_or("text was null or not valid UTF-8")?,
            now_ms,
            utc_offset_minutes,
        )
    })
}

/// The scroll watch: `{on, minutes, apps, quiet_from, quiet_to}`
/// (ADR-0157), the quiet hours from the sleep the reader said or the
/// nights in `phone_json`. `now_ms` is taken for the shape every `_with`
/// call shares and not read. See `brain_wire::ready::scroll_watch`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_scroll_watch(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: *const c_char,
) -> *mut c_char {
    let _ = now_ms;
    let phone = borrow(phone_json).map(str::to_owned);
    answering(handle, "scroll_watch", move |brain| {
        brain_wire::ready::scroll_watch(
            &brain.session,
            utc_offset_minutes,
            &phone.ok_or("phone_json was null or not valid UTF-8")?,
        )
    })
}

/// Day one, answered (ADR-0156): whether the reader has said what they are
/// working towards, which first questions they answered, and when they sleep
/// as the core uses it. `now_ms` is taken for the shape every `_with` call
/// shares and not read. See `brain_wire::life::start_with`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_start_with(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: *const c_char,
) -> *mut c_char {
    let _ = now_ms;
    let phone = borrow(phone_json).map(str::to_owned);
    answering(handle, "start_with", move |brain| {
        brain_wire::life::start_with(
            &brain.session,
            utc_offset_minutes,
            &phone.ok_or("phone_json was null or not valid UTF-8")?,
        )
    })
}

/// What moved in today's plan since this part of the day began (ADR-0146).
/// See `brain_wire::life::moved_with`.
///
/// # Safety
/// `handle` must be live, and the strings NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_moved_with(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: *const c_char,
    kept_json: *const c_char,
) -> *mut c_char {
    let phone = borrow(phone_json).map(str::to_owned);
    let kept = borrow(kept_json).map(str::to_owned);
    answering(handle, "moved_with", move |brain| {
        brain_wire::life::moved_with(
            &brain.session,
            now_ms,
            utc_offset_minutes,
            &phone.ok_or("phone_json was null or not valid UTF-8")?,
            &kept.unwrap_or_default(),
        )
    })
}

/// Every skill the reader practises, with its hours, heat, level,
/// achievements and calendar of days practised (ADR-0153). See
/// `brain_wire::practice::practice_with`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_practice(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> *mut c_char {
    answering(handle, "practice", move |brain| {
        brain_wire::practice::practice_with(&brain.session, now_ms, utc_offset_minutes)
    })
}

/// The reader's goals this week, each measured from the log, with next
/// week's size where the weeks behind it suggest one (ADR-0167). Read-only.
/// See `brain_wire::practice::goals_with`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_goals(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> *mut c_char {
    answering(handle, "goals", move |brain| {
        brain_wire::practice::goals_with(&brain.session, now_ms, utc_offset_minutes)
    })
}

/// Food and water, today and this week (ADR-0171). Read-only. See
/// `brain_wire::practice::health_with`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_health(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> *mut c_char {
    answering(handle, "health", move |brain| {
        brain_wire::practice::health_with(&brain.session, now_ms, utc_offset_minutes)
    })
}

/// A letter from Saekhi about a month of the reader's own record
/// (ADR-0170): the last whole month, or with `this_month` the month so far.
/// Read-only. See `brain_wire::practice::letter_with`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_letter(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    this_month: bool,
) -> *mut c_char {
    answering(handle, "letter", move |brain| {
        brain_wire::practice::letter_with(
            &brain.session,
            now_ms,
            utc_offset_minutes,
            this_month,
        )
    })
}

/// This week's spending: the total, by kind, the budget and what is left,
/// and the week's spends, every amount written by the core (ADR-0168).
/// Read-only. See `brain_wire::practice::spending_with`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_spending(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> *mut c_char {
    answering(handle, "spending", move |brain| {
        brain_wire::practice::spending_with(&brain.session, now_ms, utc_offset_minutes)
    })
}

/// The facts in a page the reader hands over - dates, links, phone numbers,
/// emails, amounts, reference numbers, addresses and a title - with one-time
/// codes and card numbers left out (ADR-0151). Writes nothing. See
/// `brain_wire::facts::facts`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_facts(
    handle: *mut Brain,
    text: *const c_char,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> *mut c_char {
    let text = borrow(text).map(str::to_owned);
    answering(handle, "facts", move |_| {
        brain_wire::facts::facts(
            &text.ok_or("text was null or not valid UTF-8")?,
            now_ms,
            utc_offset_minutes,
        )
    })
}

/// The next three months from a calendar file, a chat export, a timetable
/// or a photo's lines, read into a draft the reader looks over before
/// anything is kept (ADR-0146). See `brain_wire::life::quarterly`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_quarterly(
    handle: *mut Brain,
    text: *const c_char,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> *mut c_char {
    let text = borrow(text).map(str::to_owned);
    answering(handle, "quarterly", move |_| {
        brain_wire::life::quarterly(
            &text.ok_or("text was null or not valid UTF-8")?,
            now_ms,
            utc_offset_minutes,
        )
    })
}

/// Builds one of ADR-0145's ops from its kind and a JSON object of its fields.
/// See `brain_wire::life::life_op`.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_life_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    kind: *const c_char,
    fields_json: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let kind = borrow(kind).map(str::to_owned);
    let fields = borrow(fields_json).map(str::to_owned);
    answering(handle, "life_op", move |_| {
        brain_wire::life::life_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &kind.ok_or("kind was null or not valid UTF-8")?,
            &fields.ok_or("fields_json was null or not valid UTF-8")?,
        )
    })
}

/// One of the reader's own things, back when it matters (ADR-0130), or
/// `null`. See `brain_wire::sources::resurface`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_resurface(handle: *mut Brain, now_ms: f64) -> *mut c_char {
    answering(handle, "resurface", move |brain| {
        brain_wire::sources::resurface(&brain.session, now_ms)
    })
}

/// A question answered from the reader's own things (ADR-0129). See
/// `brain_wire::finding::ask`.
///
/// # Safety
/// `handle` must be live, and `question` NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_ask(
    handle: *mut Brain,
    question: *const c_char,
    now_ms: f64,
) -> *mut c_char {
    let question = borrow(question).map(str::to_owned);
    answering(handle, "ask", move |brain| {
        brain_wire::finding::ask(
            &brain.session,
            &question.ok_or("question was null or not valid UTF-8")?,
            now_ms,
        )
    })
}

/// A PDF's words, as a note to keep (ADR-0127). See
/// `brain_wire::document_note`.
///
/// # Safety
/// `handle` must be live, and `text` NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_document_note(
    handle: *mut Brain,
    text: *const c_char,
) -> *mut c_char {
    let text = borrow(text).map(str::to_owned);
    answering(handle, "document_note", move |_| {
        brain_wire::document_note(&text.ok_or("text was null or not valid UTF-8")?)
    })
}

/// A bookmark export, read (ADR-0127). See `brain_wire::bookmark_import`.
///
/// # Safety
/// `handle` must be live, and the three strings NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_bookmark_import(
    handle: *mut Brain,
    text: *const c_char,
    op_id_prefix: *const c_char,
    capture_id_prefix: *const c_char,
    at_ms: f64,
) -> *mut c_char {
    let text = borrow(text).map(str::to_owned);
    let ops = borrow(op_id_prefix).map(str::to_owned);
    let captures = borrow(capture_id_prefix).map(str::to_owned);
    answering(handle, "bookmark_import", move |brain| {
        brain_wire::bookmark_import(
            &brain.session,
            &text.ok_or("text was null or not valid UTF-8")?,
            &ops.ok_or("op_id_prefix was null or not valid UTF-8")?,
            &captures.ok_or("capture_id_prefix was null or not valid UTF-8")?,
            at_ms,
        )
    })
}

/// The week, looked back on (ADR-0131). See `brain_wire::butler::week`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_week(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> *mut c_char {
    answering(handle, "week", move |brain| {
        brain_wire::butler::week(&brain.session, now_ms, utc_offset_minutes)
    })
}

/// Your things (ADR-0159). See `brain_wire::found_dates::things`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_things(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> *mut c_char {
    answering(handle, "things", move |brain| {
        brain_wire::found_dates::things(&brain.session, now_ms, utc_offset_minutes)
    })
}

/// What is coming, dates and timed tasks in one order. See
/// `brain_wire::found_dates::coming_up`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_coming_up(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    limit: u32,
) -> *mut c_char {
    answering(handle, "coming_up", move |brain| {
        brain_wire::found_dates::coming_up(&brain.session, now_ms, utc_offset_minutes, limit)
    })
}

/// Concepts whose name is being typed, best first (ADR-0140). See
/// `brain_wire::find_concepts`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_find_concepts(
    handle: *mut Brain,
    now_ms: f64,
    query: *const c_char,
    limit: u32,
) -> *mut c_char {
    let query = borrow(query).map(str::to_owned);
    answering(handle, "find_concepts", move |brain| {
        brain_wire::find_concepts(
            &brain.session,
            now_ms,
            &query.ok_or("query was null or not valid UTF-8")?,
            limit,
        )
    })
}

/// Everything about Ward, the butler, for this moment (ADR-0138). See
/// `brain_wire::butler::ward`. `nights_json` and `screen_minutes` as for
/// `brain_day`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_ward(
    handle: *mut Brain,
    now_ms: f64,
    utc_offset_minutes: i16,
    nights_json: *const c_char,
    screen_minutes: i32,
) -> *mut c_char {
    let nights = borrow(nights_json).map(str::to_owned);
    answering(handle, "ward", move |brain| {
        brain_wire::butler::ward(
            &brain.session,
            now_ms,
            utc_offset_minutes,
            &nights.ok_or("nights_json was null or not valid UTF-8")?,
            screen_minutes,
        )
    })
}

/// Builds `ButlerSet`, Ward's whole setting (ADR-0138). A minute of `-1` is
/// off. See `brain_wire::butler::butler_set_op`.
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_butler_set_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    name: *const c_char,
    speaks: bool,
    morning: i32,
    evening: i32,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let name = borrow(name).map(str::to_owned);
    answering(handle, "butler_set_op", move |_| {
        brain_wire::butler::butler_set_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &name.ok_or("name was null or not valid UTF-8")?,
            speaks,
            morning,
            evening,
        )
    })
}

/// Builds `MoodNoted` from `low`, `okay` or `good` (ADR-0138).
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_mood_noted_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    mood: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let mood = borrow(mood).map(str::to_owned);
    answering(handle, "mood_noted_op", move |_| {
        brain_wire::butler::mood_noted_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &mood.ok_or("mood was null or not valid UTF-8")?,
        )
    })
}

/// Builds `NudgeHeard`: a nudge fired at `sent_ms`, and whether it opened the
/// app (ADR-0138).
///
/// # Safety
/// `handle` must be live; the string arguments must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_nudge_heard_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    kind: *const c_char,
    sent_ms: f64,
    opened: bool,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let kind = borrow(kind).map(str::to_owned);
    answering(handle, "nudge_heard_op", move |_| {
        brain_wire::butler::nudge_heard_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &kind.ok_or("kind was null or not valid UTF-8")?,
            sent_ms,
            opened,
        )
    })
}

/// The words to listen for. See `brain_wire::tasks::keywords`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_keywords(handle: *mut Brain) -> *mut c_char {
    answering(handle, "keywords", |brain| brain_wire::tasks::keywords(&brain.session))
}

/// The lines of `text` holding them. The text is read, never kept.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_keyword_hits(
    handle: *mut Brain,
    text: *const c_char,
) -> *mut c_char {
    let text = borrow(text).map(str::to_owned);
    answering(handle, "keyword_hits", move |brain| {
        brain_wire::tasks::keyword_hits(
            &brain.session,
            &text.ok_or("text was null or not valid UTF-8")?,
        )
    })
}

/// The same across every kept note.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_keywords_in_notes(handle: *mut Brain) -> *mut c_char {
    answering(handle, "keywords_in_notes", |brain| {
        brain_wire::tasks::keywords_in_notes(&brain.session)
    })
}

// ---- your own key (ADR-0070) ----
//
// None of these takes a key, and none ever will. A request comes back naming
// the header a key goes in; the caller attaches it and makes the call.

/// The providers a surface can offer. See `brain_wire::ai::providers`.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_ai_providers(handle: *mut Brain) -> *mut c_char {
    answering(handle, "ai_providers", |_| brain_wire::ai::providers())
}

/// Checks an endpoint before a key is kept for it. See `brain_wire::ai::check`.
///
/// # Safety
/// `handle` must be live, and the string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_ai_check(
    handle: *mut Brain,
    endpoint_json: *const c_char,
) -> *mut c_char {
    let endpoint = borrow(endpoint_json).map(str::to_owned);
    answering(handle, "ai_check", move |_| {
        brain_wire::ai::check(&endpoint.ok_or("endpoint_json was null or not valid UTF-8")?)
    })
}

/// A call that explains a concept. See `brain_wire::ai::explain`.
///
/// # Safety
/// `handle` must be live, and every string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_ai_explain(
    handle: *mut Brain,
    concept: *const c_char,
    endpoint_json: *const c_char,
    now_ms: f64,
) -> *mut c_char {
    let concept = borrow(concept).map(str::to_owned);
    let endpoint = borrow(endpoint_json).map(str::to_owned);

    answering(handle, "ai_explain", move |brain| {
        brain_wire::ai::explain(
            &brain.session,
            &concept.ok_or("concept was null or not valid UTF-8")?,
            &endpoint.ok_or("endpoint_json was null or not valid UTF-8")?,
            now_ms,
        )
    })
}

/// A call that words an answer from cited passages (ADR-0143). See
/// `brain_wire::ai::ask`.
///
/// # Safety
/// `handle` must be live, and every string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_ai_ask(
    handle: *mut Brain,
    question: *const c_char,
    endpoint_json: *const c_char,
    now_ms: f64,
) -> *mut c_char {
    let question = borrow(question).map(str::to_owned);
    let endpoint = borrow(endpoint_json).map(str::to_owned);
    answering(handle, "ai_ask", move |brain| {
        brain_wire::ai::ask(
            &brain.session,
            &question.ok_or("question was null or not valid UTF-8")?,
            &endpoint.ok_or("endpoint_json was null or not valid UTF-8")?,
            now_ms,
        )
    })
}

/// Builds `AskingAllowed` (ADR-0143). See `brain_wire::asking_allowed_op`.
///
/// # Safety
/// `handle` must be live; `op_id` must be NUL-terminated or null.
#[no_mangle]
pub unsafe extern "C" fn brain_asking_allowed_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    granted: bool,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    answering(handle, "asking_allowed_op", move |_| {
        brain_wire::asking_allowed_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            granted,
        )
    })
}

/// A call for a short note on a capture. See `brain_wire::ai::capture_note`.
///
/// # Safety
/// `handle` must be live, and every string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_ai_capture_note(
    handle: *mut Brain,
    capture: *const c_char,
    endpoint_json: *const c_char,
    now_ms: f64,
) -> *mut c_char {
    let capture = borrow(capture).map(str::to_owned);
    let endpoint = borrow(endpoint_json).map(str::to_owned);

    answering(handle, "ai_capture_note", move |brain| {
        brain_wire::ai::capture_note(
            &brain.session,
            &capture.ok_or("capture was null or not valid UTF-8")?,
            &endpoint.ok_or("endpoint_json was null or not valid UTF-8")?,
            now_ms,
        )
    })
}

/// Reads what a provider answered. See `brain_wire::ai::answer`.
///
/// # Safety
/// `handle` must be live, and every string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_ai_answer(
    handle: *mut Brain,
    purpose: *const c_char,
    dialect: *const c_char,
    status: u16,
    body: *const c_char,
) -> *mut c_char {
    let purpose = borrow(purpose).map(str::to_owned);
    let dialect = borrow(dialect).map(str::to_owned);
    let body = borrow(body).map(str::to_owned);

    answering(handle, "ai_answer", move |brain| {
        brain_wire::ai::answer(
            &brain.session,
            &purpose.ok_or("purpose was null or not valid UTF-8")?,
            &dialect.ok_or("dialect was null or not valid UTF-8")?,
            status,
            &body.ok_or("body was null or not valid UTF-8")?,
        )
    })
}

/// The `AiCallMade` op for a call that was made. See
/// `brain_wire::ai::call_made_op`.
///
/// # Safety
/// `handle` must be live, and every string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_ai_call_made_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    purpose: *const c_char,
    tokens_in: u32,
    tokens_out: u32,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let purpose = borrow(purpose).map(str::to_owned);

    answering(handle, "ai_call_made_op", move |_| {
        brain_wire::ai::call_made_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &purpose.ok_or("purpose was null or not valid UTF-8")?,
            tokens_in,
            tokens_out,
        )
    })
}

// ---- What the reader adds (ADR-0090) ----

/// Builds the op naming a concept of the reader's own. See
/// `brain_wire::sources::concept_declared_op`.
///
/// # Safety
/// `handle` must be live, and every string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_concept_declared_op(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    concept: *const c_char,
    title: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let concept = borrow(concept).map(str::to_owned);
    let title = borrow(title).map(str::to_owned);
    answering(handle, "concept_declared_op", move |_| {
        brain_wire::sources::concept_declared_op(
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &concept.ok_or("concept was null or not valid UTF-8")?,
            &title.ok_or("title was null or not valid UTF-8")?,
        )
    })
}

/// The ops filing one save against what its text speaks of. See
/// `brain_wire::sources::capture_touched_ops`. The text is read, never kept.
///
/// # Safety
/// `handle` must be live, and every string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_capture_touched_ops(
    handle: *mut Brain,
    op_id: *const c_char,
    at_ms: f64,
    capture: *const c_char,
    text: *const c_char,
) -> *mut c_char {
    let op_id = borrow(op_id).map(str::to_owned);
    let capture = borrow(capture).map(str::to_owned);
    let text = borrow(text).map(str::to_owned);
    answering(handle, "capture_touched_ops", move |brain| {
        brain_wire::sources::capture_touched_ops(
            &brain.session,
            &op_id.ok_or("op_id was null or not valid UTF-8")?,
            at_ms,
            &capture.ok_or("capture was null or not valid UTF-8")?,
            &text.ok_or("text was null or not valid UTF-8")?,
        )
    })
}

/// Everything the reader kept or wrote that speaks of one concept.
///
/// # Safety
/// `handle` must be live; `concept` must be NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_sources_of(
    handle: *mut Brain,
    concept: *const c_char,
) -> *mut c_char {
    let concept = borrow(concept).map(str::to_owned);
    answering(handle, "sources_of", move |brain| {
        brain_wire::sources::sources_of(
            &brain.session,
            &concept.ok_or("concept was null or not valid UTF-8")?,
        )
    })
}

/// How many saves and notes stand behind each concept, for the map.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_source_counts(handle: *mut Brain) -> *mut c_char {
    answering(handle, "source_counts", |brain| {
        brain_wire::sources::source_counts(&brain.session)
    })
}

/// The concepts one note names.
///
/// # Safety
/// `handle` must be live; `note_id` must be NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_concepts_in_note(
    handle: *mut Brain,
    note_id: *const c_char,
) -> *mut c_char {
    let note_id = borrow(note_id).map(str::to_owned);
    answering(handle, "concepts_in_note", move |brain| {
        brain_wire::sources::concepts_in_note(
            &brain.session,
            &note_id.ok_or("note_id was null or not valid UTF-8")?,
        )
    })
}

/// Every concept the reader named for themselves.
///
/// # Safety
/// `handle` must be live.
#[no_mangle]
pub unsafe extern "C" fn brain_yours(handle: *mut Brain, now_ms: f64) -> *mut c_char {
    answering(handle, "yours", move |brain| brain_wire::sources::yours(&brain.session, now_ms))
}

/// A call drafting cards about a concept. See `brain_wire::ai::draft_cards`.
///
/// `note` may be null: the drafts are then drawn from the syllabus's own
/// explanation of the concept.
///
/// # Safety
/// `handle` must be live; every non-null string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_ai_draft_cards(
    handle: *mut Brain,
    concept: *const c_char,
    note: *const c_char,
    endpoint_json: *const c_char,
    now_ms: f64,
) -> *mut c_char {
    let concept = borrow(concept).map(str::to_owned);
    let note = borrow(note).map(str::to_owned);
    let endpoint = borrow(endpoint_json).map(str::to_owned);
    answering(handle, "ai_draft_cards", move |brain| {
        brain_wire::ai::draft_cards(
            &brain.session,
            &concept.ok_or("concept was null or not valid UTF-8")?,
            note.as_deref(),
            &endpoint.ok_or("endpoint_json was null or not valid UTF-8")?,
            now_ms,
        )
    })
}

/// Reads a provider's drafted cards. See `brain_wire::ai::drafts`.
///
/// # Safety
/// `handle` must be live, and every string NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn brain_ai_drafts(
    handle: *mut Brain,
    concept: *const c_char,
    dialect: *const c_char,
    status: u16,
    body: *const c_char,
) -> *mut c_char {
    let concept = borrow(concept).map(str::to_owned);
    let dialect = borrow(dialect).map(str::to_owned);
    let body = borrow(body).map(str::to_owned);
    answering(handle, "ai_drafts", move |brain| {
        brain_wire::ai::drafts(
            &brain.session,
            &concept.ok_or("concept was null or not valid UTF-8")?,
            &dialect.ok_or("dialect was null or not valid UTF-8")?,
            status,
            &body.ok_or("body was null or not valid UTF-8")?,
        )
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Reads a reply and frees it, the way a caller must.
    ///
    /// # Safety
    /// `text` must be a pointer this library returned.
    unsafe fn take(text: *mut c_char) -> Option<String> {
        if text.is_null() {
            return None;
        }
        let owned = CStr::from_ptr(text).to_str().expect("valid UTF-8").to_owned();
        brain_string_free(text);
        Some(owned)
    }

    fn c(text: &str) -> CString {
        CString::new(text).expect("no NUL")
    }

    fn capture(n: u64) -> String {
        format!(
            r#"{{"id":"op-{n}","at":{n}000,"kind":{{"op":"capture_saved","capture":"cap-{n}",
               "url":"https://example.test/{n}","title":"Item {n}","kind":"article",
               "content_hash":"hash-{n}","words":440}}}}"#
        )
    }

    #[test]
    fn a_brain_can_be_made_used_and_freed() {
        unsafe {
            let brain = brain_new();
            assert!(!brain.is_null());

            let committed = take(brain_append(brain, c(&capture(1)).as_ptr()));
            assert!(committed.expect("appends").contains("\"seq\":1"));
            assert_eq!(brain_op_count(brain), 1);

            let today = take(brain_today(brain, 9_000.0)).expect("answers");
            assert!(today.contains("\"inbox_count\":1"), "got {today}");

            brain_free(brain);
        }
    }

    /// Rule 3. Every one of these would be a crash in someone's app.
    #[test]
    fn every_entry_point_survives_a_null_handle() {
        unsafe {
            assert!(brain_today(std::ptr::null_mut(), 0.0).is_null());
            assert!(brain_inbox(std::ptr::null_mut()).is_null());
            assert!(brain_duplicates_of_hash(std::ptr::null_mut(), c("h").as_ptr()).is_null());
            assert!(brain_map_nodes(std::ptr::null_mut(), 0.0).is_null());
            assert!(brain_map_edges(std::ptr::null_mut()).is_null());
            assert!(brain_notes(std::ptr::null_mut()).is_null());
            assert!(brain_wanted_notes(std::ptr::null_mut()).is_null());
            assert!(
                brain_note_shelf(std::ptr::null_mut(), false, std::ptr::null(), 4, 3).is_null()
            );
            assert!(brain_note_check_ops(
                std::ptr::null_mut(),
                c("op").as_ptr(),
                0.0,
                c("n").as_ptr(),
                c("b").as_ptr(),
                true,
            )
            .is_null());
            assert!(
                brain_found_dates(std::ptr::null_mut(), 0.0, 0, std::ptr::null(), 0).is_null()
            );
            assert!(brain_date_task_op(
                std::ptr::null_mut(),
                c("op").as_ptr(),
                0.0,
                c("t").as_ptr(),
                c("n").as_ptr(),
                c("b").as_ptr(),
                c("s").as_ptr(),
                0.0,
                0,
            )
            .is_null());
            assert!(brain_search(
                std::ptr::null_mut(),
                c("x").as_ptr(),
                true,
                true,
                true,
                5,
                0.0
            )
            .is_null());
            assert!(brain_related(
                std::ptr::null_mut(),
                c("note").as_ptr(),
                c("n").as_ptr(),
                3
            )
            .is_null());
            assert!(
                brain_intention_read(std::ptr::null_mut(), c("x").as_ptr(), 0.0, 0).is_null()
            );
            assert!(brain_intention_task_op(
                std::ptr::null_mut(),
                c("op").as_ptr(),
                0.0,
                c("t").as_ptr(),
                c("call Mum at 6").as_ptr(),
                0,
            )
            .is_null());
            assert!(brain_note_intentions(std::ptr::null_mut(), 0.0, 0, std::ptr::null(), 0)
                .is_null());
            assert!(brain_note_intention_task_op(
                std::ptr::null_mut(),
                c("op").as_ptr(),
                0.0,
                c("t").as_ptr(),
                c("n").as_ptr(),
                c("b").as_ptr(),
                c("l").as_ptr(),
                0,
            )
            .is_null());
            assert!(brain_diagnose(std::ptr::null_mut(), 0.0).is_null());
            assert!(brain_due_cards(std::ptr::null_mut(), 0.0).is_null());
            assert!(brain_check_in(std::ptr::null_mut(), 0.0, 30, 0).is_null());
            assert!(brain_routine(std::ptr::null_mut()).is_null());
            assert!(brain_ai_providers(std::ptr::null_mut()).is_null());
            assert!(brain_rested(std::ptr::null_mut(), c("[]").as_ptr(), 0).is_null());
            assert!(brain_ai_check(std::ptr::null_mut(), c("{}").as_ptr()).is_null());
            assert!(brain_ai_explain(
                std::ptr::null_mut(),
                c("x").as_ptr(),
                c("{}").as_ptr(),
                0.0
            )
            .is_null());
            assert!(brain_ai_capture_note(
                std::ptr::null_mut(),
                c("x").as_ptr(),
                c("{}").as_ptr(),
                0.0
            )
            .is_null());
            assert!(brain_ai_answer(
                std::ptr::null_mut(),
                c("summarise").as_ptr(),
                c("openai").as_ptr(),
                200,
                c("{}").as_ptr()
            )
            .is_null());
            assert!(brain_ai_call_made_op(
                std::ptr::null_mut(),
                c("op").as_ptr(),
                0.0,
                c("summarise").as_ptr(),
                1,
                1
            )
            .is_null());
            assert!(brain_export(std::ptr::null_mut(), 0.0).is_null());
            assert!(brain_refit(std::ptr::null_mut(), 0).is_null());
            assert!(brain_fit_progress(std::ptr::null_mut()).is_null());
            assert!(brain_refit_all(std::ptr::null_mut(), 0, 0).is_null());
            assert!(brain_weight_fit_progress(std::ptr::null_mut()).is_null());
            assert!(brain_last_error(std::ptr::null_mut()).is_null());
            assert!(brain_append(std::ptr::null_mut(), c("{}").as_ptr()).is_null());
            assert!(brain_import(std::ptr::null_mut(), c("{}").as_ptr()).is_null());
            assert!(brain_workings(std::ptr::null_mut(), c("x").as_ptr(), 0.0).is_null());

            assert_eq!(brain_load(std::ptr::null_mut(), 1, c("[]").as_ptr()), -1);
            assert_eq!(brain_op_count(std::ptr::null_mut()), -1);
            assert!(
                !brain_may_watch(std::ptr::null_mut()),
                "a broken handle consents to nothing"
            );

            // And freeing null is a no-op rather than a crash.
            brain_free(std::ptr::null_mut());
            brain_string_free(std::ptr::null_mut());
        }
    }

    #[test]
    fn a_null_string_argument_is_a_failure_and_not_a_crash() {
        unsafe {
            let brain = brain_new();

            assert!(brain_append(brain, std::ptr::null()).is_null());
            let why = take(brain_last_error(brain)).expect("says why");
            assert!(why.contains("null"), "got {why}");

            assert_eq!(brain_load(brain, 1, std::ptr::null()), -1);
            assert!(brain_workings(brain, std::ptr::null(), 0.0).is_null());
            assert!(brain_import(brain, std::ptr::null()).is_null());

            brain_free(brain);
        }
    }

    /// A handle's address, carried to another thread the way a second Dart
    /// isolate carries it (ADR-0199). The gate is what makes this sound.
    #[derive(Clone, Copy)]
    struct Shared(usize);
    // SAFETY: the test only ever uses the pointer through entry points, every
    // one of which enters the gate before touching it.
    unsafe impl Send for Shared {}
    impl Shared {
        fn handle(self) -> *mut Brain {
            self.0 as *mut Brain
        }
    }

    #[test]
    fn a_handle_read_on_one_thread_and_written_on_another_stays_whole() {
        unsafe {
            let brain = Shared(brain_new() as usize);
            let reader = std::thread::spawn(move || {
                let mut answers = 0;
                for _ in 0..300 {
                    let today = take(brain_today(brain.handle(), 9_000_000.0));
                    assert!(today.is_some(), "a read beside a write still answers");
                    answers += 1;
                }
                answers
            });
            for n in 1..=300 {
                let committed = take(brain_append(brain.handle(), c(&capture(n)).as_ptr()));
                assert!(committed.is_some(), "op {n} appends beside a reader");
            }
            assert_eq!(reader.join().expect("the reader finishes"), 300);
            assert_eq!(brain_op_count(brain.handle()), 300, "every write is held once");
            brain_free(brain.handle());
        }
    }

    #[test]
    fn reasons_left_by_threads_that_never_call_again_do_not_pile_up() {
        let handle = brain_new();
        for i in 0..40 {
            let shared = Shared(handle as usize);
            std::thread::spawn(move || {
                let _inside = gate::enter();
                // SAFETY: a live handle from brain_new, made a reference only
                // inside the gate.
                let brain = unsafe { &mut *shared.handle() };
                brain.say(format!("thread {i} failed"));
            })
            .join()
            .expect("the thread finishes");
        }
        // SAFETY: as above, and no other thread is left.
        let kept = unsafe { (*handle).last_error.len() };
        assert!(kept <= REASONS_KEPT, "{kept} reasons kept");
        unsafe { brain_free(handle) };
    }

    #[test]
    fn a_success_on_one_thread_does_not_clear_a_failure_on_another() {
        unsafe {
            let brain = Shared(brain_new() as usize);
            assert!(brain_append(brain.handle(), c("not an op").as_ptr()).is_null());
            // Between the null and the question "why?", another thread's call
            // succeeds - the moment a refresh on a second isolate lands.
            std::thread::spawn(move || {
                assert!(take(brain_today(brain.handle(), 9_000.0)).is_some());
                assert!(
                    brain_last_error(brain.handle()).is_null(),
                    "the reader's own success leaves it nothing to explain"
                );
            })
            .join()
            .expect("the other thread finishes");
            let why = take(brain_last_error(brain.handle())).expect("still says why");
            assert!(why.contains("malformed op"), "got {why}");
            brain_free(brain.handle());
        }
    }

    #[test]
    fn a_failure_returns_null_and_then_explains_itself() {
        unsafe {
            let brain = brain_new();

            assert!(brain_append(brain, c("not an op").as_ptr()).is_null());
            let why = take(brain_last_error(brain)).expect("says why");
            assert!(why.contains("malformed op"), "got {why}");

            // And a success clears it, so nobody reads a stale explanation.
            assert!(!brain_append(brain, c(&capture(1)).as_ptr()).is_null());
            assert!(brain_last_error(brain).is_null(), "a success left an error behind");

            brain_free(brain);
        }
    }

    /// Holds wherever the library unwinds: the test profile, and the `mobile`
    /// profile the phones ship (ADR-0084). The WASM bundle aborts instead.
    #[test]
    fn a_panic_inside_the_core_does_not_cross_the_boundary() {
        unsafe {
            let brain = brain_new();
            assert!(!brain_poisoned(brain), "a new handle starts trusted");

            let caught = answering(brain, "a deliberate test", |_| {
                panic!("this must not reach the caller");
            });

            assert!(caught.is_null());
            let why = take(brain_last_error(brain)).expect("says why");
            assert!(why.contains("panicked"), "got {why}");
            assert!(brain_poisoned(brain));
            brain_free(brain);
        }
    }

    /// A panic can stop half way through folding an op, so the handle that
    /// caught one must not be believed about anything afterwards.
    #[test]
    fn a_handle_that_caught_a_panic_refuses_everything_after_it() {
        unsafe {
            let brain = brain_new();
            let _ = answering(brain, "a deliberate test", |_| panic!("half an op"));

            assert!(brain_today(brain, 0.0).is_null(), "a poisoned handle still answered");
            let why = take(brain_last_error(brain)).expect("says why");
            assert!(why.contains("open a new handle"), "got {why}");

            // The answers that are not JSON give their safe value.
            assert!(!brain_may_watch(brain), "a poisoned handle granted watching");
            assert!(!brain_may_observe(brain), "a poisoned handle granted observing");
            assert_eq!(brain_op_count(brain), -1);

            let ops = CString::new("[]").expect("no NUL");
            assert_eq!(brain_load(brain, brain_core::SCHEMA_VERSION, ops.as_ptr()), -1);

            // And there is no way back: the only repair is a new handle.
            assert!(brain_poisoned(brain));
            brain_free(brain);
        }
    }

    /// The repair ADR-0084 relies on: the log on disk was never at risk, so a
    /// new handle over it is whole.
    #[test]
    fn a_new_handle_over_the_same_log_is_whole_after_a_panic() {
        unsafe {
            let dir = std::env::temp_dir().join(format!("brain-poison-{}", std::process::id()));
            let _ = std::fs::remove_dir_all(&dir);
            std::fs::create_dir_all(&dir).expect("scratch dir");
            let path = CString::new(dir.join("ops.jsonl").to_string_lossy().as_bytes())
                .expect("no NUL");

            let first = brain_open(path.as_ptr());
            assert!(!first.is_null());
            let _ = answering(first, "a deliberate test", |_| panic!("half an op"));
            assert!(brain_poisoned(first));
            brain_free(first);

            let second = brain_open(path.as_ptr());
            assert!(!second.is_null(), "the log was never touched by the panic");
            assert!(!brain_poisoned(second));
            assert!(!brain_today(second, 0.0).is_null());
            brain_free(second);
            let _ = std::fs::remove_dir_all(&dir);
        }
    }

    /// Points the descriptor an open handle writes `path` through at
    /// `/dev/full`, so its next write fails exactly as a full disk does.
    ///
    /// Done underneath a live handle because there is no other honest way:
    /// the store opens its file once and keeps it, and opening a store on
    /// `/dev/full` itself would never finish, since reading it yields zeros
    /// forever. Linux only - it needs `/proc/self/fd` and `/dev/full`.
    ///
    /// Nothing puts the descriptor back. A handle whose write fails lets go
    /// of its file, which closes that number, and by then it may belong to
    /// another test's file.
    #[cfg(target_os = "linux")]
    fn fill_the_disk_under(path: &str) {
        use std::os::fd::AsRawFd;
        use std::os::raw::c_int;
        extern "C" {
            fn dup2(old: c_int, new: c_int) -> c_int;
        }

        let wanted = std::fs::canonicalize(path).expect("the log exists");
        let open: Vec<c_int> = std::fs::read_dir("/proc/self/fd")
            .expect("this process's descriptors can be listed")
            .filter_map(Result::ok)
            .filter_map(|entry| {
                let number: c_int = entry.file_name().to_str()?.parse().ok()?;
                (std::fs::read_link(entry.path()).ok()? == wanted).then_some(number)
            })
            .collect();
        assert_eq!(open.len(), 1, "expected one descriptor on {path}, found {open:?}");

        let full =
            std::fs::OpenOptions::new().write(true).open("/dev/full").expect("/dev/full");
        // SAFETY: both numbers are open; dup2 swaps what the second refers to
        // in one step, so no other thread can be handed it in between.
        let swapped = unsafe { dup2(full.as_raw_fd(), open[0]) };
        assert_eq!(swapped, open[0], "the descriptor could not be swapped");
    }

    /// A full disk, met part way through a session. The session took the op
    /// and the file did not, so the handle must stop believing itself; a new
    /// one over the same file knows only what reached it.
    #[cfg(target_os = "linux")]
    #[test]
    fn a_write_that_fails_stops_the_handle_and_a_new_one_holds_only_what_reached_the_file() {
        let path = scratch("full-disk");

        unsafe {
            let first = brain_open(c(&path).as_ptr());
            for n in 1..=2 {
                take(brain_append(first, c(&capture(n)).as_ptr())).expect("appends");
            }

            fill_the_disk_under(&path);
            assert!(
                brain_append(first, c(&capture(3)).as_ptr()).is_null(),
                "a write to a full disk was reported as kept"
            );
            let why = take(brain_last_error(first)).expect("says why");
            assert!(why.contains("could not be used"), "the store's reason was lost: {why}");
            assert!(why.contains("open a new one"), "got {why}");
            assert!(brain_poisoned(first), "a handle whose write failed still trusts itself");

            // Refused from here on, with no way back.
            assert!(brain_today(first, 0.0).is_null(), "a poisoned handle still answered");
            let why = take(brain_last_error(first)).expect("says why");
            assert!(why.contains("failed after taking ops into memory"), "got {why}");
            assert_eq!(brain_op_count(first), -1);

            // And it has let go of the file, so lines a failed flush left in
            // its buffer cannot land later, behind a new handle's back.
            assert!((*first).store.is_none(), "a poisoned handle still holds its file");

            // The new handle opens while the old one still lives - an order a
            // surface is free to choose.
            let second = brain_open(c(&path).as_ptr());
            assert!(!second.is_null());
            assert_eq!(brain_op_count(second), 2, "more came back than reached the file");
            let again = take(brain_append(second, c(&capture(3)).as_ptr())).expect("appends");
            assert!(again.contains("\"seq\":3"), "got {again}");
            brain_free(first);
            brain_free(second);

            let third = brain_open(c(&path).as_ptr());
            assert!(!third.is_null(), "the file was left contradicting itself");
            assert_eq!(brain_op_count(third), 3);
            brain_free(third);
        }
        if let Some(dir) = std::path::Path::new(&path).parent() {
            let _ = std::fs::remove_dir_all(dir);
        }
    }

    /// Takes `pending` into the session the way `brain_append` does, then
    /// fails before anything is written - the way a reply from the core that
    /// would not decode would.
    ///
    /// No entry point can be made to do this today: the session's own log
    /// never refuses an op, and the core's replies always decode. So the body
    /// is handed to `answering` directly, as the panic tests hand it a panic;
    /// the rule under test lives there, not in any one entry point.
    ///
    /// # Safety
    /// `handle` must be live.
    unsafe fn take_an_op_then_fail(handle: *mut Brain, pending: &str) -> *mut c_char {
        answering(handle, "a deliberate test", |brain| {
            brain_wire::append(&mut brain.session, pending)?;
            Err("the core's reply would not decode".to_owned())
        })
    }

    /// The session took the op and the file never saw it, while the NULL told
    /// the surface nothing was kept - the state a full disk leaves, by another
    /// road, so the same repair.
    #[test]
    fn a_call_that_fails_after_taking_an_op_stops_the_handle_and_lets_go_of_the_file() {
        let path = scratch("failed-after-taking");

        unsafe {
            let first = brain_open(c(&path).as_ptr());
            take(brain_append(first, c(&capture(1)).as_ptr())).expect("appends");

            assert!(take_an_op_then_fail(first, &capture(2)).is_null());
            let why = take(brain_last_error(first)).expect("says why");
            assert!(why.contains("would not decode"), "the call's own reason was lost: {why}");
            assert!(why.contains("open a new one"), "got {why}");
            assert!(
                brain_poisoned(first),
                "a handle holding an op it never wrote trusts itself"
            );
            assert!((*first).store.is_none(), "a poisoned handle still holds its file");
            assert!(brain_today(first, 0.0).is_null(), "a poisoned handle still answered");

            // The new handle knows only what reached the file, and the op the
            // surface was told failed can be recorded again at the next position.
            let second = brain_open(c(&path).as_ptr());
            assert!(!second.is_null());
            assert_eq!(brain_op_count(second), 1, "an op that was never written came back");
            let again = take(brain_append(second, c(&capture(2)).as_ptr())).expect("appends");
            assert!(again.contains("\"seq\":2"), "got {again}");
            brain_free(first);
            brain_free(second);
        }
        if let Some(dir) = std::path::Path::new(&path).parent() {
            let _ = std::fs::remove_dir_all(dir);
        }
    }

    /// A `brain_new` handle has no file to fall behind, but its caller keeps
    /// the log and was told nothing was kept, so memory is just as far ahead.
    #[test]
    fn a_memory_only_handle_stops_too_when_a_call_fails_after_taking_an_op() {
        unsafe {
            let brain = brain_new();
            take(brain_append(brain, c(&capture(1)).as_ptr())).expect("appends");

            assert!(take_an_op_then_fail(brain, &capture(2)).is_null());
            assert!(
                brain_poisoned(brain),
                "memory ran ahead of the caller and nothing stopped"
            );
            assert!(brain_append(brain, c(&capture(3)).as_ptr()).is_null());
            let why = take(brain_last_error(brain)).expect("says why");
            assert!(why.contains("open a new handle"), "got {why}");
            brain_free(brain);
        }
    }

    /// The same rule on a real path. A stored log in which two different ops
    /// claim position 1 is refused at the second, after the first went in;
    /// carrying on, the next op would be minted at position 2, which the rest
    /// of the caller's log already uses. A load refused before anything went
    /// in leaves the handle as it was, and so does any other failure that
    /// took nothing.
    #[test]
    fn a_load_refused_part_way_stops_the_handle_and_one_refused_at_the_start_does_not() {
        unsafe {
            // Committed ops, as a phone with storage of its own keeps them.
            let one = brain_new();
            let other = brain_new();
            let first = take(brain_append(one, c(&capture(1)).as_ptr())).expect("appends");
            let second = take(brain_append(one, c(&capture(2)).as_ptr())).expect("appends");
            let clash = take(brain_append(other, c(&capture(3)).as_ptr())).expect("appends");
            brain_free(one);
            brain_free(other);
            assert!(clash.contains("\"seq\":1"), "got {clash}");

            let untouched = brain_new();
            let clean = format!("[{first},{second}]");
            assert_eq!(
                brain_load(untouched, brain_schema_version() + 1, c(&clean).as_ptr()),
                -1,
                "a log from a newer build was taken"
            );
            assert!(brain_append(untouched, c("not an op").as_ptr()).is_null());
            assert!(
                !brain_poisoned(untouched),
                "a failure that took nothing stopped the handle"
            );
            assert_eq!(brain_load(untouched, brain_schema_version(), c(&clean).as_ptr()), 2);
            brain_free(untouched);

            let half = brain_new();
            let corrupt = format!("[{first},{clash},{second}]");
            assert_eq!(brain_load(half, brain_schema_version(), c(&corrupt).as_ptr()), -1);
            let why = take(brain_last_error(half)).expect("says why");
            assert!(
                why.contains("both claim position 1"),
                "the load's own reason was lost: {why}"
            );
            assert!(why.contains("open a new one"), "got {why}");
            assert!(brain_poisoned(half), "a handle holding half a log still trusts itself");
            assert!(
                brain_append(half, c(&capture(4)).as_ptr()).is_null(),
                "a position the rest of the log already uses was handed out"
            );
            brain_free(half);
        }
    }

    #[test]
    fn a_log_survives_a_round_trip_through_the_c_boundary() {
        unsafe {
            let brain = brain_new();
            for n in 1..=3 {
                brain_append(brain, c(&capture(n)).as_ptr());
            }

            let archive = take(brain_export(brain, 9_000.0)).expect("exports");

            let restored = brain_new();
            let outcome = take(brain_import(restored, c(&archive).as_ptr())).expect("imports");
            assert!(outcome.contains("\"added\":3"), "got {outcome}");
            assert_eq!(brain_op_count(restored), 3);

            brain_free(brain);
            brain_free(restored);
        }
    }

    /// A fresh path per call, so tests never share a file.
    fn scratch(name: &str) -> String {
        use std::sync::atomic::{AtomicU64, Ordering};
        static NEXT: AtomicU64 = AtomicU64::new(0);
        let unique = NEXT.fetch_add(1, Ordering::Relaxed);
        let dir = std::env::temp_dir().join(format!("brain-ffi-{name}-{unique}"));
        let _ = std::fs::remove_dir_all(&dir);
        dir.join("ops.jsonl").to_string_lossy().into_owned()
    }

    /// What an app relaunch actually is: the handle is gone, the file is not.
    #[test]
    fn an_opened_brain_still_knows_everything_after_a_relaunch() {
        let path = scratch("relaunch");

        unsafe {
            let first = brain_open(c(&path).as_ptr());
            assert!(!first.is_null(), "opening a path that does not exist yet must work");

            for n in 1..=4 {
                assert!(!brain_append(first, c(&capture(n)).as_ptr()).is_null());
            }
            let before = take(brain_today(first, 9_000.0)).expect("answers");
            assert_eq!(brain_op_count(first), 4);
            brain_free(first);

            let second = brain_open(c(&path).as_ptr());
            assert!(!second.is_null());
            assert_eq!(brain_op_count(second), 4, "the log did not come back");
            assert_eq!(brain_recovered(second), 0, "nothing needed repairing");

            let after = take(brain_today(second, 9_000.0)).expect("answers");
            assert_eq!(before, after, "the app came back knowing something different");

            // And I-3 across the relaunch: the next op must not reuse a
            // position the file already has a line for.
            let next = take(brain_append(second, c(&capture(5)).as_ptr())).expect("appends");
            assert!(next.contains("\"seq\":5"), "got {next}");

            brain_free(second);
        }
    }

    #[test]
    fn an_in_memory_brain_persists_nothing_and_says_so_quietly() {
        // `brain_new` is for tests and tools. It must not silently write a file
        // somewhere, and it must not fail when asked whether it repaired one.
        unsafe {
            let brain = brain_new();
            assert!(!brain_append(brain, c(&capture(1)).as_ptr()).is_null());
            assert_eq!(brain_op_count(brain), 1);
            assert_eq!(brain_recovered(brain), 0);
            brain_free(brain);
        }
    }

    #[test]
    fn opening_a_path_that_cannot_be_used_returns_null_rather_than_crashing() {
        unsafe {
            assert!(brain_open(std::ptr::null()).is_null());

            // A directory where a file should be.
            let dir = std::env::temp_dir().join("brain-ffi-not-a-file");
            let _ = std::fs::create_dir_all(&dir);
            let as_file = dir.to_string_lossy().into_owned();
            assert!(brain_open(c(&as_file).as_ptr()).is_null());
            let _ = std::fs::remove_dir_all(&dir);
        }
    }

    #[test]
    fn a_restored_archive_is_on_disk_before_the_call_returns() {
        let source = scratch("restore-from");
        let target = scratch("restore-to");

        unsafe {
            let from = brain_open(c(&source).as_ptr());
            for n in 1..=3 {
                brain_append(from, c(&capture(n)).as_ptr());
            }
            let archive = take(brain_export(from, 9_000.0)).expect("exports");
            brain_free(from);

            let to = brain_open(c(&target).as_ptr());
            let outcome = take(brain_import(to, c(&archive).as_ptr())).expect("imports");
            assert!(outcome.contains("\"added\":3"), "got {outcome}");
            brain_free(to);

            // The point: killed right after a restore, the restore is still there.
            let reopened = brain_open(c(&target).as_ptr());
            assert_eq!(brain_op_count(reopened), 3, "the restore was only in memory");
            brain_free(reopened);
        }
    }

    #[test]
    fn the_file_a_phone_writes_is_readable_without_our_code() {
        let path = scratch("legible");

        unsafe {
            let brain = brain_open(c(&path).as_ptr());
            brain_append(brain, c(&capture(1)).as_ptr());
            brain_free(brain);
        }

        let text = std::fs::read_to_string(&path).expect("readable");
        assert_eq!(text.lines().count(), 1);
        assert!(text.contains("\"cap-1\""), "got {text}");
    }

    /// I-9, made mechanical.
    ///
    /// The extension and the phone must give the same answer to the same
    /// question about the same log. Every other check of that is a promise
    /// somebody wrote in a document; this one compares the actual bytes.
    ///
    /// It looks tautological - both adapters call `brain_wire`, so of course
    /// they agree - and that is exactly the point. It fails the moment somebody
    /// "just quickly" shapes a reply inside one adapter, which is how two
    /// surfaces drift in every codebase this has ever happened to. The test is
    /// cheap. Two devices disagreeing about what is due is not.
    ///
    /// It lives on this side of the boundary because `brain-wasm` sets
    /// `unsafe_code = "forbid"`, which is a rule worth more than the
    /// convenience of putting the test there.
    #[test]
    fn the_c_and_wasm_boundaries_return_identical_bytes() {
        use brain_wasm::Brain as Wasm;

        unsafe {
            let mut wasm = Wasm::new();
            let ffi = brain_new();

            for n in 1..=4 {
                let op = capture(n);
                let through_wasm = wasm.append(&op).expect("appends");
                let through_ffi = take(brain_append(ffi, c(&op).as_ptr())).expect("appends");
                assert_eq!(through_wasm, through_ffi, "append disagreed on op {n}");
            }

            let now = 9_000.0;
            let same = |what: &str, left: String, right: Option<String>| {
                assert_eq!(left, right.expect("the C boundary answered"), "{what} disagreed");
            };

            same("today", wasm.today(now).expect("t"), take(brain_today(ffi, now)));
            same("the inbox", wasm.inbox().expect("i"), take(brain_inbox(ffi)));
            let dupes = wasm.duplicates_of_hash("hash-2").expect("d");
            assert!(dupes.contains("cap-2"), "two empty lists agree about everything: {dupes}");
            same(
                "what is already saved, so one device would make a duplicate the other refuses",
                dupes,
                take(brain_duplicates_of_hash(ffi, c("hash-2").as_ptr())),
            );
            same(
                "a link shared from another app, so two devices would not keep it differently",
                wasm.keep_shared("op-k", now, "cap-k", "Read this: https://a.test/x", "")
                    .expect("k"),
                take(brain_keep_shared(
                    ffi,
                    c("op-k").as_ptr(),
                    now,
                    c("cap-k").as_ptr(),
                    c("Read this: https://a.test/x").as_ptr(),
                    std::ptr::null(),
                )),
            );
            same("the map", wasm.map_nodes(now).expect("m"), take(brain_map_nodes(ffi, now)));
            same(
                "the review queue, so two devices would disagree about what is due",
                wasm.due_cards(now).expect("d"),
                take(brain_due_cards(ffi, now)),
            );
            same(
                "the companion",
                wasm.check_in(now, 30, 0).expect("c"),
                take(brain_check_in(ffi, now, 30, 0)),
            );
            same("the routine", wasm.routine().expect("r"), take(brain_routine(ffi)));

            // Both new boundaries, added with the ops in ADR-0080 and
            // ADR-0081. A grant that reads as given on one surface and
            // withheld on the other is the worst possible drift here, and a
            // Today composed on the phone has to mean the same in the browser.
            same("what may be caught", wasm.catching().expect("c"), take(brain_catching(ffi)));
            same(
                "Today's composition",
                wasm.composition().expect("c"),
                take(brain_composition(ffi)),
            );
            same(
                "a catching grant",
                brain_wasm::catching_allowed_op("op-c", now, "screenshot", true).expect("c"),
                take(brain_catching_allowed_op(
                    ffi,
                    c("op-c").as_ptr(),
                    now,
                    c("screenshot").as_ptr(),
                    true,
                )),
            );
            same(
                "an Edit Today",
                brain_wasm::today_set_op("op-b", now, "learner", "review,next,money", "money")
                    .expect("b"),
                take(brain_today_set_op(
                    ffi,
                    c("op-b").as_ptr(),
                    now,
                    c("learner").as_ptr(),
                    c("review,next,money").as_ptr(),
                    c("money").as_ptr(),
                )),
            );

            // ADR-0110. A note pinned on the phone that leads the grid there
            // and not in the browser, or a box that ticks into different text
            // through the two boundaries, is two second brains rather than one.
            let note_ops = [
                brain_wire::note_created_op("op-nn", now, "note-k").expect("n"),
                brain_wire::block_upserted_op(
                    "op-nb",
                    now,
                    "note-k",
                    "box-1",
                    None,
                    0,
                    "- [ ] pack #trip",
                )
                .expect("b"),
            ];
            for op in &note_ops {
                wasm.append(op).expect("appends");
                take(brain_append(ffi, c(op).as_ptr())).expect("appends");
            }
            same(
                "a pin",
                brain_wasm::note_pinned_op("op-np", now, "note-k", true).expect("p"),
                take(brain_note_pinned_op(
                    ffi,
                    c("op-np").as_ptr(),
                    now,
                    c("note-k").as_ptr(),
                    true,
                )),
            );
            same(
                "an archive",
                brain_wasm::note_archived_op("op-na", now, "note-k", false).expect("a"),
                take(brain_note_archived_op(
                    ffi,
                    c("op-na").as_ptr(),
                    now,
                    c("note-k").as_ptr(),
                    false,
                )),
            );
            let pin = brain_wasm::note_pinned_op("op-np", now, "note-k", true).expect("p");
            wasm.append(&pin).expect("appends");
            take(brain_append(ffi, c(&pin).as_ptr())).expect("appends");
            same(
                "the notes' shelf, so Today and the grid lead with the same note",
                wasm.note_shelf(false, "trip", 4, 3).expect("shelf"),
                take(brain_note_shelf(ffi, false, c("trip").as_ptr(), 4, 3)),
            );
            same(
                "a tick, so a box ticks into the same line through either door",
                wasm.note_check_ops("op-nx", now, "note-k", "box-1", true).expect("x"),
                take(brain_note_check_ops(
                    ffi,
                    c("op-nx").as_ptr(),
                    now,
                    c("note-k").as_ptr(),
                    c("box-1").as_ptr(),
                    true,
                )),
            );

            // ADR-0111. A date the phone finds in a note and the browser does
            // not is two surfaces disagreeing about the reader's own words.
            let dated = brain_wire::block_upserted_op(
                "op-nd",
                now,
                "note-k",
                "dated-1",
                None,
                9,
                "Talk tomorrow 6 pm at Hall B",
            )
            .expect("d");
            wasm.append(&dated).expect("appends");
            take(brain_append(ffi, c(&dated).as_ptr())).expect("appends");
            // ADR-0115. A page read on the phone and searched in the browser
            // must be the same words found the same way.
            let page = "<article><p>Prevalence and the base rate decide a screening test.</p></article>";
            same(
                "a page's words",
                brain_wasm::capture_read_op("op-pr", now, "cap-1", page).expect("p"),
                take(brain_capture_read_op(
                    ffi,
                    c("op-pr").as_ptr(),
                    now,
                    c("cap-1").as_ptr(),
                    c(page).as_ptr(),
                )),
            );
            same(
                "a search across everything kept",
                wasm.search("base rate", false, false, false, 10, now).expect("s"),
                take(brain_search(ffi, c("base rate").as_ptr(), false, false, false, 10, now)),
            );
            same(
                "what is related to a note",
                wasm.related("note", "note-k", 3).expect("r"),
                take(brain_related(ffi, c("note").as_ptr(), c("note-k").as_ptr(), 3)),
            );
            // ADR-0116. What the reader said they would do must be the same
            // task on the phone and in the browser, timed the same.
            let said = "remind me to call Mum tomorrow at 6 pm";
            same(
                "an intention read",
                brain_wasm::intention_read(said, now, 330).expect("i"),
                take(brain_intention_read(ffi, c(said).as_ptr(), now, 330)),
            );
            same(
                "the task an intention asks for",
                brain_wasm::intention_task_op("op-it", now, "t-it", said, 330).expect("t"),
                take(brain_intention_task_op(
                    ffi,
                    c("op-it").as_ptr(),
                    now,
                    c("t-it").as_ptr(),
                    c(said).as_ptr(),
                    330,
                )),
            );
            // ADR-0211. A repeat read from words is the same rule on both.
            let rent = "Pay rent on the 1st every month";
            same(
                "a repeat read from words",
                brain_wasm::intention_read(rent, now, 330).expect("i"),
                take(brain_intention_read(ffi, c(rent).as_ptr(), now, 330)),
            );
            same(
                "the repeating task it asks for",
                brain_wasm::intention_task_op("op-rent", now, "t-rent", rent, 330).expect("t"),
                take(brain_intention_task_op(
                    ffi,
                    c("op-rent").as_ptr(),
                    now,
                    c("t-rent").as_ptr(),
                    c(rent).as_ptr(),
                    330,
                )),
            );
            // ADR-0212. A notification reads the same on both, matched
            // against the same reader.
            for (app, title, text) in [
                ("WhatsApp", "CS group", "Riya: lab moved to Thursday 2 pm"),
                ("Gmail", "Accounts", "Semester fee due 20 Dec"),
                ("Messages", "AD-BANK", "123456 is your OTP"),
            ] {
                same(
                    "a notification caught",
                    wasm.caught(app, title, text, now, 330).expect("c"),
                    take(brain_caught(
                        ffi,
                        c(app).as_ptr(),
                        c(title).as_ptr(),
                        c(text).as_ptr(),
                        now,
                        330,
                    )),
                );
            }
            let todo = brain_wire::block_upserted_op(
                "op-ni",
                now,
                "note-k",
                "todo-1",
                None,
                10,
                "Remember to email Prof. Rao by Friday",
            )
            .expect("n");
            wasm.append(&todo).expect("appends");
            take(brain_append(ffi, c(&todo).as_ptr())).expect("appends");
            let offered = wasm.note_intentions(now, 330, "", 0).expect("o");
            assert!(offered.contains("Email Prof. Rao"), "an intention was found: {offered}");
            same(
                "the intentions in the notes",
                offered,
                take(brain_note_intentions(ffi, now, 330, std::ptr::null(), 0)),
            );
            same(
                "the task for one in a note",
                wasm.note_intention_task_op(
                    "op-nt",
                    now,
                    "t-nt",
                    "note-k",
                    "todo-1",
                    "Remember to email Prof. Rao by Friday",
                    330,
                )
                .expect("nt"),
                take(brain_note_intention_task_op(
                    ffi,
                    c("op-nt").as_ptr(),
                    now,
                    c("t-nt").as_ptr(),
                    c("note-k").as_ptr(),
                    c("todo-1").as_ptr(),
                    c("Remember to email Prof. Rao by Friday").as_ptr(),
                    330,
                )),
            );

            let coming = wasm.found_dates(now, 330, "", 0).expect("m");
            assert!(coming.contains("\"place\":\"Hall B\""), "a date was found: {coming}");
            same(
                "the dates coming up, so both doors offer the same talk",
                coming,
                take(brain_found_dates(ffi, now, 330, std::ptr::null(), 0)),
            );
            same(
                "a hidden date",
                brain_wasm::date_hidden_op(
                    "op-nh",
                    now,
                    "note-k",
                    "dated-1",
                    "tomorrow 6 pm",
                    true,
                )
                .expect("h"),
                take(brain_date_hidden_op(
                    ffi,
                    c("op-nh").as_ptr(),
                    now,
                    c("note-k").as_ptr(),
                    c("dated-1").as_ptr(),
                    c("tomorrow 6 pm").as_ptr(),
                    true,
                )),
            );
            same(
                "a reminder of a date",
                wasm.date_task_op(
                    "op-nt",
                    now,
                    "task-d",
                    "note-k",
                    "dated-1",
                    "tomorrow 6 pm",
                    now + 3_600_000.0,
                    330,
                )
                .expect("t"),
                take(brain_date_task_op(
                    ffi,
                    c("op-nt").as_ptr(),
                    now,
                    c("task-d").as_ptr(),
                    c("note-k").as_ptr(),
                    c("dated-1").as_ptr(),
                    c("tomorrow 6 pm").as_ptr(),
                    now + 3_600_000.0,
                    330,
                )),
            );

            // ADR-0089. A connector read as open on one surface and closed on
            // the other would lend from one and not the other, and what leaves
            // has to be the same bytes whichever boundary built it.
            same(
                "which connectors are open",
                wasm.connectors().expect("c"),
                take(brain_connectors(ffi)),
            );
            same(
                "a connector grant",
                brain_wasm::connector_allowed_op("op-s", now, "studied", true).expect("s"),
                take(brain_connector_allowed_op(
                    ffi,
                    c("op-s").as_ptr(),
                    now,
                    c("studied").as_ptr(),
                    true,
                )),
            );
            for (id, which) in [("op-cs", "studied"), ("op-cn", "notes"), ("op-cd", "day")] {
                let op = brain_wasm::connector_allowed_op(id, now, which, true).expect("op");
                wasm.append(&op).expect("appends");
                take(brain_append(ffi, c(&op).as_ptr())).expect("appends");
            }
            let written = wasm.written(now).expect("w");
            assert_ne!(written, "null", "the grant must have opened it");
            same(
                "what was studied",
                wasm.studied(now).expect("s"),
                take(brain_studied(ffi, now)),
            );
            same("what was written", written, take(brain_written(ffi, now)));
            // ADR-0176: a new reader's first steps.
            same(
                "the first steps",
                wasm.first_steps(now).expect("f"),
                take(brain_first_steps(ffi, now)),
            );
            // ADR-0175: the day lent to the reader's own AI app.
            let day = wasm.day_copy(now, 330, "{}").expect("d");
            assert_ne!(day, "null", "the grant must have opened it");
            same("the day lent", day, take(brain_day_copy(ffi, now, 330, c("{}").as_ptr())));

            // ADR-0090. A save filed against a concept on the phone and not in
            // the browser is a page that lights a star on one screen only, and
            // a reader's own card asked on one device and not the other is the
            // defect this ADR fixed, back again through a boundary.
            let content = r#"{"format":1,"about":"x","concepts":[
                {"id":"prob/bayes","title":"Bayes' theorem","aliases":[]}],
                "edges":[],"cards":[],"exams":[]}"#;
            wasm.load_content(content).expect("loads");
            take(brain_load_content(ffi, c(content).as_ptr())).expect("loads");
            let declared =
                brain_wasm::concept_declared_op("op-y", now, "yours/topics/venn-k1", "Venn")
                    .expect("y");
            same(
                "a concept of the reader's own",
                declared.clone(),
                take(brain_concept_declared_op(
                    ffi,
                    c("op-y").as_ptr(),
                    now,
                    c("yours/topics/venn-k1").as_ptr(),
                    c("Venn").as_ptr(),
                )),
            );
            let card = brain_wasm::card_created_op(
                "op-k",
                now,
                "mine-1",
                "yours/topics/venn-k1",
                "Where do three circles overlap?",
                "The triple intersection.",
            )
            .expect("k");
            for op in [&declared, &card] {
                wasm.append(op).expect("appends");
                take(brain_append(ffi, c(op).as_ptr())).expect("appends");
            }
            // ADR-0117 §6. A card that says which note it came from on the
            // phone and not in the browser is a Review that says *From your
            // note* through one door only.
            let note_ops = [
                brain_wire::note_created_op("op-vn", now, "note-v").expect("n"),
                brain_wire::note_titled_op("op-vt", now, "note-v", "Venn").expect("t"),
                brain_wire::block_upserted_op(
                    "op-vb",
                    now,
                    "note-v",
                    "blk-v",
                    None,
                    0,
                    "Three circles.",
                )
                .expect("b"),
            ];
            for op in &note_ops {
                wasm.append(op).expect("appends");
                take(brain_append(ffi, c(op).as_ptr())).expect("appends");
            }
            let from_note = wasm
                .card_from_note_op(
                    "op-kn",
                    now,
                    "mine-2",
                    "yours/topics/venn-k1",
                    "note-v",
                    "How many regions do three circles make?",
                    "Eight.",
                )
                .expect("kn");
            assert!(from_note.contains("\"source\":\"blk-v\""), "no source: {from_note}");
            same(
                "a card made from a note",
                from_note.clone(),
                take(brain_card_from_note_op(
                    ffi,
                    c("op-kn").as_ptr(),
                    now,
                    c("mine-2").as_ptr(),
                    c("yours/topics/venn-k1").as_ptr(),
                    c("note-v").as_ptr(),
                    c("How many regions do three circles make?").as_ptr(),
                    c("Eight.").as_ptr(),
                )),
            );
            wasm.append(&from_note).expect("appends");
            take(brain_append(ffi, c(&from_note).as_ptr())).expect("appends");
            let filed = wasm
                .capture_touched_ops("op-f", now, "cap-1", "Bayes, and then Bayes again")
                .expect("f");
            assert!(
                filed.contains("prob/bayes"),
                "nothing filed agrees about nothing: {filed}"
            );
            same(
                "what a save is filed against",
                filed.clone(),
                take(brain_capture_touched_ops(
                    ffi,
                    c("op-f").as_ptr(),
                    now,
                    c("cap-1").as_ptr(),
                    c("Bayes, and then Bayes again").as_ptr(),
                )),
            );
            for op in serde_json::from_str::<Vec<serde_json::Value>>(&filed).expect("ops") {
                let op = op.to_string();
                wasm.append(&op).expect("appends");
                take(brain_append(ffi, c(&op).as_ptr())).expect("appends");
            }
            same("the reader's own", wasm.yours(now).expect("y"), take(brain_yours(ffi, now)));
            same(
                "what speaks of a concept",
                wasm.sources_of("prob/bayes").expect("s"),
                take(brain_sources_of(ffi, c("prob/bayes").as_ptr())),
            );
            same(
                "what stands behind each place on the map",
                wasm.source_counts().expect("s"),
                take(brain_source_counts(ffi)),
            );
            same(
                "the queue, now holding a card the reader wrote",
                wasm.due_cards(now).expect("d"),
                take(brain_due_cards(ffi, now)),
            );

            // The phone runs the C half of pairing and the browser the WASM half,
            // so a digit that differs between them is two screens that never
            // match for anybody.
            let secret = "07".repeat(32);
            let other = brain_wasm::link_public(&"2a".repeat(32)).expect("k");
            let other = other.split('"').nth(3).expect("a public key").to_owned();
            let (n1, n2) = ("01".repeat(32), "02".repeat(32));
            same(
                "a public key",
                brain_wasm::link_public(&secret).expect("p"),
                take(brain_link_public(ffi, c(&secret).as_ptr())),
            );

            // ADR-0089 §5. The phone seals through C and the host opens through
            // WASM, so a copy either side cannot open is a connector that is
            // on and says nothing.
            let lend_nonce = "05".repeat(24);
            same(
                "a connector's slot",
                brain_wasm::lend_slot(&secret).expect("s"),
                take(brain_lend_slot(ffi, c(&secret).as_ptr())),
            );
            same(
                "a write proof",
                brain_wasm::lend_proof(&n1).expect("p"),
                take(brain_lend_proof(ffi, c(&n1).as_ptr())),
            );
            let sealed_here = take(brain_lend_seal(
                ffi,
                c(&secret).as_ptr(),
                c(&lend_nonce).as_ptr(),
                c("{\"due\":3}").as_ptr(),
            ))
            .expect("the C boundary sealed");
            same(
                "a sealed copy",
                brain_wasm::lend_seal(&secret, &lend_nonce, "{\"due\":3}").expect("s"),
                Some(sealed_here.clone()),
            );
            let body = sealed_here.split('"').nth(7).expect("a body").to_owned();
            assert_eq!(
                brain_wasm::lend_open(&secret, &body)
                    .expect("the host opens what the phone sealed"),
                "{\"due\":3}"
            );
            same(
                "an opened copy",
                brain_wasm::lend_open(&secret, &body).expect("o"),
                take(brain_lend_open(ffi, c(&secret).as_ptr(), c(&body).as_ptr())),
            );
            // ADR-0096. The phone seals through C and a partner's phone opens
            // through C too, but the host mints codes through WASM - so a code
            // the host makes must read the same on the phone.
            let party_secret = "03".repeat(32);
            let partner_secret = "05".repeat(32);
            let partner_public = brain_wasm::party_key(&partner_secret).expect("k");
            let partner_public =
                partner_public.split('"').nth(3).expect("a public key").to_owned();
            same(
                "a party key",
                brain_wasm::party_key(&party_secret).expect("k"),
                take(brain_party_key(ffi, c(&party_secret).as_ptr())),
            );
            let boxed = take(brain_party_seal(
                ffi,
                c(&party_secret).as_ptr(),
                c(&partner_public).as_ptr(),
                c(&lend_nonce).as_ptr(),
                c("{\"grain\":\"shape\"}").as_ptr(),
            ))
            .expect("the C boundary sealed");
            same(
                "a box for one partner",
                brain_wasm::party_seal(
                    &party_secret,
                    &partner_public,
                    &lend_nonce,
                    "{\"grain\":\"shape\"}",
                )
                .expect("s"),
                Some(boxed.clone()),
            );
            let sealed = boxed.split('"').nth(3).expect("sealed").to_owned();
            let party_public = brain_wasm::party_key(&party_secret).expect("k");
            let party_public = party_public.split('"').nth(3).expect("a public key").to_owned();
            same(
                "an opened box",
                brain_wasm::party_open(&partner_secret, &party_public, &sealed).expect("o"),
                take(brain_party_open(
                    ffi,
                    c(&partner_secret).as_ptr(),
                    c(&party_public).as_ptr(),
                    c(&sealed).as_ptr(),
                )),
            );
            same(
                "a minted code",
                brain_wasm::party_code_mint("5a13c702ff").expect("m"),
                take(brain_party_code_mint(ffi, c("5a13c702ff").as_ptr())),
            );
            let minted = brain_wasm::party_code_mint("5a13c702ff").expect("m");
            let typed = minted.split('"').nth(7).expect("shown").to_lowercase();
            same(
                "a typed code",
                brain_wasm::party_code(&typed).expect("t"),
                take(brain_party_code(ffi, c(&typed).as_ptr())),
            );
            same(
                "a QR code",
                brain_wasm::qr("https://example.test/j/7K2M9QXD").expect("q"),
                take(brain_qr(ffi, c("https://example.test/j/7K2M9QXD").as_ptr())),
            );
            let theirs = wasm.shared(now).expect("s");
            same(
                "a partner's landscape",
                wasm.partner_scene(&theirs, now, 330).expect("p"),
                take(brain_partner_scene(ffi, c(&theirs).as_ptr(), now, 330)),
            );
            same(
                "a pairing commitment",
                brain_wasm::link_commit(&secret, &other, &n2).expect("c"),
                take(brain_link_commit(
                    ffi,
                    c(&secret).as_ptr(),
                    c(&other).as_ptr(),
                    c(&n2).as_ptr(),
                )),
            );
            same(
                "the six digits",
                brain_wasm::link_digits(&other, &other, &n1, &n2).expect("d"),
                take(brain_link_digits(
                    ffi,
                    c(&other).as_ptr(),
                    c(&other).as_ptr(),
                    c(&n1).as_ptr(),
                    c(&n2).as_ptr(),
                )),
            );
            same(
                "the phone's code",
                brain_wasm::link_where("192.168.1.20", 2).expect("w"),
                take(brain_link_where(ffi, c("192.168.1.20").as_ptr(), 2)),
            );
            same(
                "a triage, so a capture archived on the phone is archived in the browser",
                brain_wasm::capture_triaged_op("op-t", now, "cap-1", "archived").expect("t"),
                take(brain_capture_triaged_op(
                    ffi,
                    c("op-t").as_ptr(),
                    now,
                    c("cap-1").as_ptr(),
                    c("archived").as_ptr(),
                )),
            );
            same(
                "what is waiting, so the phone and the browser would hand one reader two lists",
                wasm.to_do(now, 330).expect("w"),
                take(brain_to_do(ffi, now, 330)),
            );
            same(
                "the landscape, so the phone and the browser would draw two scenes",
                wasm.scene(now, 330).expect("s"),
                take(brain_scene(ffi, now, 330)),
            );
            let nights = r#"[{"woke_ms":86400000,"minutes":300}]"#;
            same(
                "what the nights did, so one reader is not told two different things",
                wasm.rested(nights, 0).expect("r"),
                take(brain_rested(ffi, c(nights).as_ptr(), 0)),
            );

            // ADR-0103 and ADR-0104: a task and the words, written through
            // each boundary's own builder and appended to both, so every
            // answer below is about something rather than two empty lists.
            let task = brain_wasm::task_set_op(
                "op-task",
                now,
                "task-1",
                "Hand in the essay",
                50_000.0,
                20_000.0,
                30,
                "",
                "",
                "",
                "",
                "",
                -1.0,
                "",
            )
            .expect("t");
            same(
                "a task, so one written on the phone is the same task in the browser",
                task.clone(),
                take(brain_task_set_op(
                    ffi,
                    c("op-task").as_ptr(),
                    now,
                    c("task-1").as_ptr(),
                    c("Hand in the essay").as_ptr(),
                    50_000.0,
                    20_000.0,
                    30,
                    std::ptr::null(),
                    c("").as_ptr(),
                    std::ptr::null(),
                    std::ptr::null(),
                    std::ptr::null(),
                    -1.0,
                    std::ptr::null(),
                )),
            );
            let line = brain_wasm::task_set_op(
                "op-line",
                now,
                "task-2",
                "",
                -1.0,
                30_000.0,
                0,
                "",
                "note-1",
                "This is in the exam.",
                "",
                "",
                -1.0,
                "",
            )
            .expect("l");
            same(
                "a line to come back to, so both surfaces word its title alike",
                line.clone(),
                take(brain_task_set_op(
                    ffi,
                    c("op-line").as_ptr(),
                    now,
                    c("task-2").as_ptr(),
                    std::ptr::null(),
                    -1.0,
                    30_000.0,
                    0,
                    std::ptr::null(),
                    c("note-1").as_ptr(),
                    c("This is in the exam.").as_ptr(),
                    c("").as_ptr(),
                    std::ptr::null(),
                    -1.0,
                    c("").as_ptr(),
                )),
            );
            // ADR-0194: someone to get back to, from While you were busy, so
            // both surfaces word the title and keep who, where and when alike.
            let reply = brain_wasm::task_set_op(
                "op-reply", now, "task-3", "", -1.0, -1.0, 0, "", "", "", "Aman", "WhatsApp",
                10_000.0, "told",
            )
            .expect("r");
            same(
                "someone to get back to, so a reply later on the phone is the same task in the browser",
                reply.clone(),
                take(brain_task_set_op(
                    ffi,
                    c("op-reply").as_ptr(),
                    now,
                    c("task-3").as_ptr(),
                    std::ptr::null(),
                    -1.0,
                    -1.0,
                    0,
                    std::ptr::null(),
                    std::ptr::null(),
                    std::ptr::null(),
                    c("Aman").as_ptr(),
                    c("WhatsApp").as_ptr(),
                    10_000.0,
                    c("told").as_ptr(),
                )),
            );
            same(
                "a watching grant, the consent screen time needs on the phone",
                brain_wasm::watching_allowed_op("op-watch", now, true).expect("w"),
                take(brain_watching_allowed_op(ffi, c("op-watch").as_ptr(), now, true)),
            );
            same(
                "asking allowed, so the reader's own AI may word an answer",
                brain_wasm::asking_allowed_op("op-ask", now, true).expect("a"),
                take(brain_asking_allowed_op(ffi, c("op-ask").as_ptr(), now, true)),
            );
            same(
                "Study mode allowed, so a study block may offer it",
                brain_wasm::focus_allowed_op("op-focus", now, true).expect("f"),
                take(brain_focus_allowed_op(ffi, c("op-focus").as_ptr(), now, true)),
            );
            same(
                "a task done",
                brain_wasm::task_done_op("op-done", now, "task-2", true).expect("d"),
                take(brain_task_done_op(
                    ffi,
                    c("op-done").as_ptr(),
                    now,
                    c("task-2").as_ptr(),
                    true,
                )),
            );
            same(
                "a task dropped",
                brain_wasm::task_dropped_op("op-drop", now, "task-9").expect("d"),
                take(brain_task_dropped_op(
                    ffi,
                    c("op-drop").as_ptr(),
                    now,
                    c("task-9").as_ptr(),
                )),
            );
            let words = r#"["exam","assignment"]"#;
            let listen = brain_wasm::keywords_set_op("op-words", now, words).expect("w");
            same(
                "the words to listen for",
                listen.clone(),
                take(brain_keywords_set_op(
                    ffi,
                    c("op-words").as_ptr(),
                    now,
                    c(words).as_ptr(),
                )),
            );
            for op in [&task, &line, &reply, &listen] {
                wasm.append(op).expect("appends");
                take(brain_append(ffi, c(op).as_ptr())).expect("appends");
            }
            same("the tasks", wasm.tasks().expect("t"), take(brain_tasks(ffi)));
            let planned = wasm.day(now, 330, nights, -1).expect("d");
            assert!(
                planned.contains("Hand in the essay"),
                "a day with the task in it: {planned}"
            );
            same(
                "the day, so the phone and the browser would plan one reader two days",
                planned,
                take(brain_day(ffi, now, 330, c(nights).as_ptr(), -1)),
            );
            let apps_on =
                brain_wasm::signal_allowed_op("op-sig", now, "steps", true).expect("s");
            same(
                "a signal allowed",
                apps_on.clone(),
                take(brain_signal_allowed_op(
                    ffi,
                    c("op-sig").as_ptr(),
                    now,
                    c("steps").as_ptr(),
                    true,
                )),
            );
            wasm.append(&apps_on).expect("appends");
            take(brain_append(ffi, c(&apps_on).as_ptr())).expect("appends");
            let names_on =
                brain_wasm::signal_allowed_op("op-names", now, "meeting_titles", true)
                    .expect("names");
            same(
                "meeting names allowed",
                names_on.clone(),
                take(brain_signal_allowed_op(
                    ffi,
                    c("op-names").as_ptr(),
                    now,
                    c("meeting_titles").as_ptr(),
                    true,
                )),
            );
            wasm.append(&names_on).expect("appends");
            take(brain_append(ffi, c(&names_on).as_ptr())).expect("appends");
            // Work hours (ADR-0192): built once, recorded on both, so the day
            // from the whole phone below carries its stretch and its words.
            let hours = r#"{"slots":[{"day":"mon","start":540,"end":1080},{"day":"tue","start":540,"end":1080},{"day":"wed","start":540,"end":1080},{"day":"thu","start":540,"end":1080},{"day":"fri","start":540,"end":1080},{"day":"sat","start":1320,"end":360},{"day":"sun","start":1320,"end":360}]}"#;
            let work =
                brain_wire::life::life_op("op-work", now, "work_hours", hours).expect("work");
            same(
                "work hours built",
                work.clone(),
                take(brain_life_op(
                    ffi,
                    c("op-work").as_ptr(),
                    now,
                    c("work_hours").as_ptr(),
                    c(hours).as_ptr(),
                )),
            );
            wasm.append(&work).expect("appends");
            take(brain_append(ffi, c(&work).as_ptr())).expect("appends");
            // The calendar, so the named meeting below is drawn by name on
            // both (ADR-0192).
            let calendar =
                brain_wasm::signal_allowed_op("op-cal", now, "calendar", true).expect("cal");
            wasm.append(&calendar).expect("appends");
            take(brain_append(ffi, c(&calendar).as_ptr())).expect("appends");
            same("the signals allowed", wasm.signals().expect("s"), take(brain_signals(ffi)));
            let phone = format!(
                r#"{{"nights":[],"screen":300,"apps":[{{"name":"Instagram","minutes":120}}],"steps":800,"busy":[{{"from_ms":{},"to_ms":{},"title":"Design review"}}]}}"#,
                now + 3_600_000.0,
                now + 5_400_000.0
            );
            let phone = phone.as_str();
            let whole_day = wasm.day_with(now, 330, phone).expect("d");
            assert!(whole_day.contains("At work until"), "work hours in the day: {whole_day}");
            assert!(whole_day.contains("Design review"), "a named meeting: {whole_day}");
            same(
                "the day from the whole phone",
                whole_day,
                take(brain_day_with(ffi, now, 330, c(phone).as_ptr())),
            );
            same(
                "Ward from the whole phone",
                wasm.ward_with(now, 330, phone).expect("w"),
                take(brain_ward_with(ffi, now, 330, c(phone).as_ptr())),
            );
            same(
                "one of yours, back when it matters",
                wasm.resurface(now).expect("r"),
                take(brain_resurface(ffi, now)),
            );
            same(
                "a question, answered from what was kept",
                wasm.ask("what is the trick for ratios?", now).expect("a"),
                take(brain_ask(ffi, c("what is the trick for ratios?").as_ptr(), now)),
            );
            same(
                "a PDF's words, as a note",
                brain_wasm::document_note("Two lines of a\npage.\u{c}Next").expect("d"),
                take(brain_document_note(ffi, c("Two lines of a\npage.\u{c}Next").as_ptr())),
            );
            let export = "title,url,time_added\nRatios,https://example.com/r,1\nx,nope,2\n";
            same(
                "a bookmark export, read",
                wasm.bookmark_import(export, "imp", "cap", now).expect("b"),
                take(brain_bookmark_import(
                    ffi,
                    c(export).as_ptr(),
                    c("imp").as_ptr(),
                    c("cap").as_ptr(),
                    now,
                )),
            );
            same(
                "the week, looked back on",
                wasm.week(now, 330).expect("w"),
                take(brain_week(ffi, now, 330)),
            );
            same(
                "what is coming, dates and tasks in one order",
                wasm.coming_up(now, 330, 0).expect("c"),
                take(brain_coming_up(ffi, now, 330, 0)),
            );
            same(
                "a concept search, so the Atlas finds one topic on both",
                wasm.find_concepts(now, "rat", 5).expect("f"),
                take(brain_find_concepts(ffi, now, c("rat").as_ptr(), 5)),
            );
            // Ward (ADR-0138): its three ops built alike on both sides, then
            // the whole answer once they are in the log.
            let set =
                brain_wasm::butler_set_op("op-ward", now, "Ward", true, 450, 1260).expect("w");
            same(
                "Ward set up",
                set.clone(),
                take(brain_butler_set_op(
                    ffi,
                    c("op-ward").as_ptr(),
                    now,
                    c("Ward").as_ptr(),
                    true,
                    450,
                    1260,
                )),
            );
            let mood = brain_wasm::mood_noted_op("op-mood", now, "low").expect("m");
            same(
                "a mood",
                mood.clone(),
                take(brain_mood_noted_op(ffi, c("op-mood").as_ptr(), now, c("low").as_ptr())),
            );
            let heard =
                brain_wasm::nudge_heard_op("op-heard", now, "study", now - 3_600_000.0, true)
                    .expect("h");
            same(
                "a nudge heard",
                heard.clone(),
                take(brain_nudge_heard_op(
                    ffi,
                    c("op-heard").as_ptr(),
                    now,
                    c("study").as_ptr(),
                    now - 3_600_000.0,
                    true,
                )),
            );
            for op in [&set, &mood, &heard] {
                wasm.append(op).expect("appends");
                take(brain_append(ffi, c(op).as_ptr())).expect("appends");
            }
            same(
                "Ward, so the phone and the browser greet one reader alike",
                wasm.ward(now, 330, nights, -1).expect("w"),
                take(brain_ward(ffi, now, 330, c(nights).as_ptr(), -1)),
            );
            same(
                "the day with Ward's nudges in it",
                wasm.day(now, 330, nights, -1).expect("d"),
                take(brain_day(ffi, now, 330, c(nights).as_ptr(), -1)),
            );
            same(
                "what is waiting, with a task on it",
                wasm.to_do(now, 330).expect("w"),
                take(brain_to_do(ffi, now, 330)),
            );
            same("the words", wasm.keywords().expect("k"), take(brain_keywords(ffi)));
            let said = "Filler.\nThis will be in the exam.\nThe assignment is due.";
            same(
                "the lines holding them, so one transcript is not marked two ways",
                wasm.keyword_hits(said).expect("h"),
                take(brain_keyword_hits(ffi, c(said).as_ptr())),
            );
            same(
                "the notes holding them",
                wasm.keywords_in_notes().expect("n"),
                take(brain_keywords_in_notes(ffi)),
            );
            same(
                "the providers offered, so the phone and the browser offer one list",
                brain_wasm::ai_providers().expect("p"),
                take(brain_ai_providers(ffi)),
            );
            let gemini = r#"{"dialect":"openai","base_url":"https://generativelanguage.googleapis.com/v1beta/openai","model":"gemini-2.5-flash"}"#;
            same(
                "a checked endpoint, so one surface does not keep what the other refuses",
                brain_wasm::ai_check(gemini).expect("c"),
                take(brain_ai_check(ffi, c(gemini).as_ptr())),
            );
            same(
                "a note on a capture, so both surfaces send a provider the same words",
                wasm.ai_capture_note("cap-1", gemini, now).expect("n"),
                take(brain_ai_capture_note(ffi, c("cap-1").as_ptr(), c(gemini).as_ptr(), now)),
            );
            let reply = r#"{"content":[{"type":"text","text":"A guide."}],"usage":{"input_tokens":9,"output_tokens":2}}"#;
            same(
                "an answer, so one reply is not read as two different notes",
                wasm.ai_answer("summarise", "anthropic", 200, reply).expect("a"),
                take(brain_ai_answer(
                    ffi,
                    c("summarise").as_ptr(),
                    c("anthropic").as_ptr(),
                    200,
                    c(reply).as_ptr(),
                )),
            );
            same(
                "a metered call",
                brain_wasm::ai_call_made_op("op-ai", now, "summarise", 9, 2).expect("m"),
                take(brain_ai_call_made_op(
                    ffi,
                    c("op-ai").as_ptr(),
                    now,
                    c("summarise").as_ptr(),
                    9,
                    2,
                )),
            );
            same(
                "a reminder, so one set on the phone would not be the one the browser rings",
                brain_wasm::reminder_set_op("op-r", now, "cap-1", now + 60_000.0).expect("r"),
                take(brain_reminder_set_op(
                    ffi,
                    c("op-r").as_ptr(),
                    now,
                    c("cap-1").as_ptr(),
                    now + 60_000.0,
                )),
            );
            same(
                "a cleared reminder",
                brain_wasm::reminder_cleared_op("op-c", now, "cap-1").expect("c"),
                take(brain_reminder_cleared_op(
                    ffi,
                    c("op-c").as_ptr(),
                    now,
                    c("cap-1").as_ptr(),
                )),
            );
            same("the party", wasm.party().expect("p"), take(brain_party(ffi)));
            same(
                "the passages somebody marked in one saved thing",
                wasm.highlights("cap-1").expect("h"),
                take(brain_highlights(ffi, c("cap-1").as_ptr())),
            );
            same(
                "what leaves the device for the party",
                wasm.shared(now).expect("s"),
                take(brain_shared(ffi, now)),
            );
            same("what it has noticed", wasm.usage().expect("u"), take(brain_usage(ffi)));
            same(
                "how far off a fitted curve is",
                wasm.fit_progress().expect("f"),
                take(brain_fit_progress(ffi)),
            );
            same(
                "how far off a full-weight fit is, in both of its dimensions",
                wasm.weight_fit_progress().expect("w"),
                take(brain_weight_fit_progress(ffi)),
            );
            // **Both must refuse, and refuse identically.** This log holds four
            // captures and no reviews at all, so the honest answer is `null` on
            // both sides - and the refusal is the half of fitting that runs for
            // every reader for months (I-29). A boundary that answered `null`
            // one way and an error the other would be two apps.
            same("a refused curve fit", wasm.refit(0).expect("r"), take(brain_refit(ffi, 0)));
            same(
                "a refused full-weight fit",
                wasm.refit_all(0, 0).expect("r"),
                take(brain_refit_all(ffi, 0, 0)),
            );
            same(
                "the archive, so a backup from one device would not restore on the other",
                wasm.export(now).expect("e"),
                take(brain_export(ffi, now)),
            );

            // Link v2. A browser calls through WASM and since v2 a phone calls
            // through C, and the same phone answers both: a code read, a
            // promise checked, a call sealed or an answer taken differently on
            // the two is two devices that never catch each other up. Last,
            // because the take changes both logs.
            let code = brain_wasm::link_where("192.168.1.20", 2).expect("w");
            let code = code.split('"').nth(3).expect("a code").to_owned();
            same(
                "where a typed code points",
                brain_wasm::link_find(&code).expect("f"),
                take(brain_link_find(ffi, c(&code).as_ptr())),
            );
            let mine = brain_wasm::link_public(&secret).expect("k");
            let mine = mine.split('"').nth(3).expect("a public key").to_owned();
            let listener_secret = "2a".repeat(32);
            let promise = brain_wasm::link_commit(&listener_secret, &mine, &n2).expect("c");
            let promise = promise.split('"').nth(7).expect("a commitment").to_owned();
            same(
                "the six digits, checked against the promise",
                brain_wasm::link_checked_digits(&promise, &mine, &other, &n1, &n2).expect("d"),
                take(brain_link_checked_digits(
                    ffi,
                    c(&promise).as_ptr(),
                    c(&mine).as_ptr(),
                    c(&other).as_ptr(),
                    c(&n1).as_ptr(),
                    c(&n2).as_ptr(),
                )),
            );
            let call_nonce = "0c".repeat(24);
            let called = take(brain_link_call(
                ffi,
                c(&secret).as_ptr(),
                c(&other).as_ptr(),
                c(&call_nonce).as_ptr(),
                1,
                0,
                3,
            ))
            .expect("the C boundary called");
            same(
                "a sealed call, with its ticket",
                wasm.link_call(&secret, &other, &call_nonce, 1.0, 0.0, 3).expect("c"),
                Some(called.clone()),
            );

            // One phone answers, and both boundaries take that answer.
            let called: serde_json::Value = serde_json::from_str(&called).expect("JSON");
            let listener = brain_new();
            for n in 50..=51 {
                take(brain_append(listener, c(&capture(n)).as_ptr())).expect("appends");
            }
            let answered = take(brain_link_answer(
                listener,
                c(&listener_secret).as_ptr(),
                c(&mine).as_ptr(),
                c(&"0d".repeat(24)).as_ptr(),
                c(called["body"].as_str().expect("a body")).as_ptr(),
                0,
            ))
            .expect("the listener answered");
            let answered: serde_json::Value = serde_json::from_str(&answered).expect("JSON");
            let ticket = called["ticket"].to_string();
            let body = answered["body"].as_str().expect("a body");
            let took_here = take(brain_link_take(
                ffi,
                c(&secret).as_ptr(),
                c(&other).as_ptr(),
                c(&ticket).as_ptr(),
                c(body).as_ptr(),
            ))
            .expect("the C boundary took");
            assert!(
                took_here.contains("\"merged\":2"),
                "two takes of nothing agree about nothing: {took_here}"
            );
            same(
                "a taken answer, and the cursors it moves",
                wasm.link_take(&secret, &other, &ticket, body).expect("t"),
                Some(took_here),
            );
            brain_free(listener);

            brain_free(ffi);
        }
    }

    /// The caller's half of what `brain_link_answer` does for the listener.
    ///
    /// A phone that calls keeps the cursors `brain_link_take` returns. If the
    /// ops behind them were only in memory, a phone killed straight after
    /// would come back holding cursors past ops it never kept - and never ask
    /// for them again, because as far as its cursors know it has them.
    #[test]
    fn a_taken_answer_is_written_through_before_the_cursors_come_back() {
        let path = scratch("link-take");
        let (caller_secret, listener_secret) = ("07".repeat(32), "2a".repeat(32));

        unsafe {
            let public_of = |handle: *mut Brain, secret: &str| -> String {
                let reply =
                    take(brain_link_public(handle, c(secret).as_ptr())).expect("a public key");
                reply.split('"').nth(3).expect("hex").to_owned()
            };

            let caller = brain_open(c(&path).as_ptr());
            take(brain_append(caller, c(&capture(1)).as_ptr())).expect("appends");
            let listener = brain_new();
            for n in 2..=4 {
                take(brain_append(listener, c(&capture(n)).as_ptr())).expect("appends");
            }
            let caller_public = public_of(listener, &caller_secret);
            let listener_public = public_of(listener, &listener_secret);

            let call = take(brain_link_call(
                caller,
                c(&caller_secret).as_ptr(),
                c(&listener_public).as_ptr(),
                c(&"0c".repeat(24)).as_ptr(),
                0,
                0,
                0,
            ))
            .expect("calls");
            let call: serde_json::Value = serde_json::from_str(&call).expect("JSON");
            let answer = take(brain_link_answer(
                listener,
                c(&listener_secret).as_ptr(),
                c(&caller_public).as_ptr(),
                c(&"0d".repeat(24)).as_ptr(),
                c(call["body"].as_str().expect("a body")).as_ptr(),
                0,
            ))
            .expect("answers");
            let answer: serde_json::Value = serde_json::from_str(&answer).expect("JSON");
            let took = take(brain_link_take(
                caller,
                c(&caller_secret).as_ptr(),
                c(&listener_public).as_ptr(),
                c(&call["ticket"].to_string()).as_ptr(),
                c(answer["body"].as_str().expect("a body")).as_ptr(),
            ))
            .expect("takes");
            let took: serde_json::Value = serde_json::from_str(&took).expect("JSON");
            assert_eq!(took["merged"], 3, "{took}");
            assert_eq!(took["mine_after"], 4);
            assert_eq!(took["theirs_after"], 4);

            // Killed the moment the cursors came back: the handle is gone, the
            // file is not.
            brain_free(caller);
            let reopened = brain_open(c(&path).as_ptr());
            assert_eq!(brain_op_count(reopened), 4, "the three taken were only in memory");

            // So the kept cursors are ones the log behind them can stand on: a
            // call from them carries nothing, and nothing comes back.
            let again = take(brain_link_call(
                reopened,
                c(&caller_secret).as_ptr(),
                c(&listener_public).as_ptr(),
                c(&"0e".repeat(24)).as_ptr(),
                4,
                4,
                0,
            ))
            .expect("calls");
            assert!(again.contains("\"sending\":0"), "{again}");

            brain_free(reopened);
            brain_free(listener);
        }
    }

    /// What a failed write used to leave behind. The take merged the
    /// listener's ops into memory and could not write them. Had the handle
    /// carried on, the retry would have found them already present, taken
    /// nothing, written nothing, and handed back cursors past ops that were
    /// never on disk - lost for good at the next restart. Now the retry is
    /// refused, and a new handle, calling from the cursors the NULL left
    /// alone, is sent them again.
    #[cfg(target_os = "linux")]
    #[test]
    fn a_take_that_could_not_be_written_is_asked_for_again_rather_than_skipped() {
        let path = scratch("link-take-full");
        let (caller_secret, listener_secret) = ("07".repeat(32), "2a".repeat(32));

        unsafe {
            let public_of = |handle: *mut Brain, secret: &str| -> String {
                let reply =
                    take(brain_link_public(handle, c(secret).as_ptr())).expect("a public key");
                reply.split('"').nth(3).expect("hex").to_owned()
            };

            let caller = brain_open(c(&path).as_ptr());
            take(brain_append(caller, c(&capture(1)).as_ptr())).expect("appends");
            let listener = brain_new();
            for n in 2..=4 {
                take(brain_append(listener, c(&capture(n)).as_ptr())).expect("appends");
            }
            let caller_public = public_of(listener, &caller_secret);
            let listener_public = public_of(listener, &listener_secret);

            // One catch-up from cursors (0, 0) - all a surface has kept, since
            // no take has come back yet. None when the caller is refused.
            let round = |handle: *mut Brain, nonce: u8| -> Option<String> {
                let call = take(brain_link_call(
                    handle,
                    c(&caller_secret).as_ptr(),
                    c(&listener_public).as_ptr(),
                    c(&format!("{nonce:02x}").repeat(24)).as_ptr(),
                    0,
                    0,
                    0,
                ))?;
                let call: serde_json::Value = serde_json::from_str(&call).expect("JSON");
                let answer = take(brain_link_answer(
                    listener,
                    c(&listener_secret).as_ptr(),
                    c(&caller_public).as_ptr(),
                    c(&format!("{:02x}", nonce + 1).repeat(24)).as_ptr(),
                    c(call["body"].as_str().expect("a body")).as_ptr(),
                    0,
                ))
                .expect("the listener answers");
                let answer: serde_json::Value = serde_json::from_str(&answer).expect("JSON");
                take(brain_link_take(
                    handle,
                    c(&caller_secret).as_ptr(),
                    c(&listener_public).as_ptr(),
                    c(&call["ticket"].to_string()).as_ptr(),
                    c(answer["body"].as_str().expect("a body")).as_ptr(),
                ))
            };

            fill_the_disk_under(&path);
            assert!(
                round(caller, 0x10).is_none(),
                "a take the disk refused handed back cursors"
            );
            assert!(brain_poisoned(caller));

            // The retry the reader makes once there is room again. It must
            // not get as far as a take that finds nothing new.
            assert!(round(caller, 0x20).is_none(), "the retry ran on the handle that failed");
            let why = take(brain_last_error(caller)).expect("says why");
            assert!(why.contains("open a new handle"), "got {why}");
            brain_free(caller);

            let reopened = brain_open(c(&path).as_ptr());
            assert_eq!(brain_op_count(reopened), 1, "the three taken were never on disk");
            let took = round(reopened, 0x30).expect("the new handle takes");
            let took: serde_json::Value = serde_json::from_str(&took).expect("JSON");
            assert_eq!(took["merged"], 3, "the listener's ops were not sent again: {took}");
            assert_eq!(took["mine_after"], 4);
            assert_eq!(took["theirs_after"], 4);
            brain_free(reopened);

            let relaunched = brain_open(c(&path).as_ptr());
            assert_eq!(brain_op_count(relaunched), 4, "the second take was only in memory");
            brain_free(relaunched);
            brain_free(listener);
        }
        if let Some(dir) = std::path::Path::new(&path).parent() {
            let _ = std::fs::remove_dir_all(dir);
        }
    }

    /// I-3 at the boundary a phone app will actually use: an app relaunch
    /// replays the store, and the next op must not reuse a stored position.
    #[test]
    fn recording_after_a_relaunch_does_not_reuse_a_stored_position() {
        unsafe {
            let brain = brain_new();

            // The committed ops, collected the way a phone would persist them,
            // rather than dug back out of an archive. An earlier version of
            // this test sliced the ops array out of the export by hand and was
            // wrong: `serde_json` sorts object keys, so "ops" is not the last
            // field and the slice carried `"schema":5` along with it.
            let stored: Vec<String> = (1..=3)
                .map(|n| take(brain_append(brain, c(&capture(n)).as_ptr())).expect("appends"))
                .collect();
            let ops = format!("[{}]", stored.join(","));

            let relaunched = brain_new();
            assert_eq!(brain_load(relaunched, brain_schema_version(), c(&ops).as_ptr()), 3);

            let next =
                take(brain_append(relaunched, c(&capture(4)).as_ptr())).expect("appends");
            assert!(next.contains("\"seq\":4"), "got {next}");

            brain_free(brain);
            brain_free(relaunched);
        }
    }
}

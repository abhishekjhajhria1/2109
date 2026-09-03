//! The server: sequence numbers and bytes.
//!
//! It holds **no logic**. `brain_core::sync` already is the protocol - a cursor
//! and two verbs, with no merge algorithm, no vector clocks and no CRDT,
//! because the log is append-only and sequenced (ADR-0001). This crate is the
//! transport around it plus a place to put blobs.
//!
//! ```text
//!   client ──POST /v1/signup─────────>  Accounts::signup    ──> user id + token
//!   client ──POST /v1/login──────────>  Accounts::login     ──> token
//!   client ──GET  /v1/me─────────────>  who am I, and how far along is my log
//!   client ──GET  /v1/content────────>  Content::list       ──> bundles + versions
//!   client ──GET  /v1/content/<name>─>  the syllabus        ──> or 304
//!   client ──GET  /v1/ops?since=412──>  sync::Server::pull  ──> ops 413..
//!   client ──POST /v1/ops────────────>  sync::Server::push  ──> sequence numbers
//!   client ──PUT  /v1/blobs/<sha256>─>  Blobs::put          ──> verified bytes
//! ```
//!
//! # Two things belong to nobody
//!
//! `/v1/health` and `/v1/content` take no token. Health is health. Content is
//! the same bytes for every reader, ships inside the app anyway, and putting
//! it behind a login would mean a first-run download that cannot happen until
//! after signup. Everything else is scoped to the account the token names.
//!
//! # The one job that is genuinely the server's
//!
//! **Assigning sequence numbers.** Nothing else may do it. Two devices offline
//! at once cannot both claim #413, so a client's local writes stay unsequenced
//! in an outbox until a server grants numbers. That single rule removes the
//! entire class of sync conflicts, and it is why peer-to-peer exchange between
//! two devices can trade *outboxes* but never sequence numbers.
//!
//! # Routing is not the transport
//!
//! [`handle`] takes a [`Req`] and returns a [`Reply`]. It never touches a
//! socket, which is why every test below runs without opening one and why
//! replacing `tiny_http` later is a change to [`serve`] alone.
//!
//! # Storage
//!
//! One append-only file per user under `root/logs`, via `brain_store::FileLog`.
//! A restart keeps everything, which `what_was_pushed_is_still_there_after_a_
//! restart` proves by building two `App`s over one root.
//!
//! That is a file rather than Postgres because the shape of the data is a log
//! and nothing else - see ADR-0020. When one process is no longer enough, the
//! replacement is another implementation of a four-method trait, and the
//! conformance suite in `brain_core::log` is how it gets proved equivalent
//! rather than assumed to be.
//!
//! **One process only.** No file locking: two servers over one directory will
//! interleave writes and corrupt them. Horizontal scaling needs a design first.
//!
//! # Accounts
//!
//! Argon2id passwords, opaque session tokens stored hashed, one append-only
//! file. See [`accounts`]. The token is **not** the user id any more, which it
//! was until 30 Aug 2026 - anybody who guessed an id read a stranger's log.
//!
//! # What is deliberately not here yet
//!
//! - **TLS.** Terminate it in front; this speaks plain HTTP/1.1.
//! - **Rate limiting.** `/v1/login` will answer as fast as you can ask. This
//!   belongs in front of the process, not inside it, but it is not there yet.
//! - **Password reset and email verification.** Neither exists, so a forgotten
//!   password is a lost account and an address is never checked.
//! - **Session expiry.** A token is live until the file says otherwise, and
//!   nothing yet says otherwise. There is no logout.
//! - **Content updates without a restart.** Bundles are read once at startup.
//!
//! All of them are in `DECISIONS.md`. None changes the shape of anything here,
//! which is the reason this exists before them.

#![deny(missing_docs)]

pub mod accounts;
pub mod blobs;
pub mod content;
pub mod wire;

use accounts::{AccountError, Accounts, Tier};
use blobs::{BlobError, Blobs};
use brain_core::ids::Seq;
use brain_core::sync::{Pull, Push, Server as Protocol, SyncError};
use brain_store::FileLog;
use content::{Content, ContentError};
use std::collections::BTreeMap;
use std::sync::{Arc, Mutex};
use wire::{BlobStored, DeltaDto, Fault, PushBody, PushResultDto};

/// What a request looks like once the transport is stripped off.
#[derive(Clone, Debug, Default)]
pub struct Req {
    /// `GET`, `POST`, `PUT`.
    pub method: String,
    /// Path only, no query.
    pub path: String,
    /// Raw query string, without the `?`.
    pub query: String,
    /// The `Authorization` header, verbatim.
    pub authorization: Option<String>,
    /// The `If-None-Match` header, for content a client may already hold.
    pub if_none_match: Option<String>,
    /// The body, already read.
    pub body: Vec<u8>,
}

impl Req {
    /// A request with no body.
    pub fn get(path: &str, query: &str, token: Option<&str>) -> Self {
        Self {
            method: "GET".into(),
            path: path.into(),
            query: query.into(),
            authorization: token.map(|t| format!("Bearer {t}")),
            if_none_match: None,
            body: Vec::new(),
        }
    }

    /// A request carrying bytes.
    pub fn with_body(method: &str, path: &str, token: Option<&str>, body: Vec<u8>) -> Self {
        Self {
            method: method.into(),
            path: path.into(),
            query: String::new(),
            authorization: token.map(|t| format!("Bearer {t}")),
            if_none_match: None,
            body,
        }
    }

    /// One query parameter, or `None`.
    ///
    /// Deliberately not percent-decoded: every parameter this server takes is a
    /// number or a schema version, and a decoder that is never exercised is a
    /// decoder nobody has tested.
    pub fn param(&self, name: &str) -> Option<&str> {
        self.query
            .split('&')
            .filter_map(|pair| pair.split_once('='))
            .find(|(key, _)| *key == name)
            .map(|(_, value)| value)
    }
}

/// What goes back.
#[derive(Clone, Debug)]
pub struct Reply {
    /// HTTP status.
    pub status: u16,
    /// Content type.
    pub content_type: &'static str,
    /// Body bytes.
    pub body: Vec<u8>,
    /// Whether the body may be cached forever.
    ///
    /// True only for blobs, which are named by their own contents and therefore
    /// cannot go stale.
    pub immutable: bool,
    /// The version of the body, when there is one worth caching by.
    ///
    /// Sent as `ETag`. A client returns it in `If-None-Match` and gets a 304
    /// rather than the bytes - which for a syllabus that changes a few times a
    /// year is the difference between every cold start costing a download and
    /// almost none of them doing so.
    pub etag: Option<String>,
}

impl Reply {
    fn json(status: u16, value: &impl serde::Serialize) -> Self {
        Self {
            status,
            content_type: "application/json",
            body: serde_json::to_vec(value).unwrap_or_else(|_| b"{}".to_vec()),
            immutable: false,
            etag: None,
        }
    }

    fn fault(status: u16, error: &'static str, detail: impl Into<String>) -> Self {
        Reply::json(status, &Fault { error, detail: detail.into() })
    }
}

/// What can stop the server coming up.
///
/// Three different subsystems fail at startup and a caller can do nothing
/// different about any of them, but it still has to be told *which* - "could
/// not start" with no noun is the least actionable message a server can give.
#[derive(Debug)]
pub enum StartupError {
    /// The blob store would not open.
    Blobs(BlobError),
    /// The account store would not open.
    Accounts(AccountError),
    /// The content directory would not read.
    Content(ContentError),
}

impl std::fmt::Display for StartupError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            StartupError::Blobs(error) => write!(f, "the blob store: {error}"),
            StartupError::Accounts(error) => write!(f, "the account store: {error}"),
            StartupError::Content(error) => write!(f, "the content directory: {error}"),
        }
    }
}

impl std::error::Error for StartupError {}

impl From<BlobError> for StartupError {
    fn from(error: BlobError) -> Self {
        StartupError::Blobs(error)
    }
}

impl From<AccountError> for StartupError {
    fn from(error: AccountError) -> Self {
        StartupError::Accounts(error)
    }
}

impl From<ContentError> for StartupError {
    fn from(error: ContentError) -> Self {
        StartupError::Content(error)
    }
}

/// Everything the routes share.
#[derive(Clone)]
pub struct App {
    /// One log per user.
    ///
    /// `BTreeMap` rather than `HashMap` for the same reason the core insists on
    /// it: iteration order that varies per process turns reproducible behaviour
    /// into a coin flip, and this map will one day be iterated for backups.
    logs: Arc<Mutex<BTreeMap<String, Protocol<FileLog>>>>,
    blobs: Blobs,
    /// Where each user's log file lives.
    log_root: std::path::PathBuf,
    /// Accounts and live sessions.
    accounts: Arc<Mutex<Accounts>>,
    /// The syllabus bundles this server hands out.
    content: Content,
    /// The operator's token, from `BRAIN_ADMIN_TOKEN`.
    ///
    /// `None` disables the operator routes entirely. That is the default, and
    /// it is the right one: an admin route guarded by an unset variable that
    /// compares equal to an empty header is not a guard.
    admin: Option<String>,
}

impl App {
    /// Builds an app keeping everything under `root`.
    ///
    /// `root/blobs` holds content-addressed bytes; `root/logs` holds one
    /// append-only file per user. Both survive a restart, which is the whole
    /// difference between this being a server and being a demo.
    pub fn new(root: impl Into<std::path::PathBuf>) -> Result<Self, StartupError> {
        let root = root.into();
        Ok(Self {
            logs: Arc::new(Mutex::new(BTreeMap::new())),
            blobs: Blobs::open(root.join("blobs"))?,
            log_root: root.join("logs"),
            accounts: Arc::new(Mutex::new(Accounts::open(root.join("accounts.jsonl"))?)),
            content: Content::open(root.join("content"))?,
            admin: std::env::var("BRAIN_ADMIN_TOKEN")
                .ok()
                .map(|token| token.trim().to_owned())
                .filter(|token| token.len() >= 16),
        })
    }

    /// Sets the operator token directly. For tests, and for a host that keeps
    /// its secrets somewhere other than the environment.
    pub fn with_admin_token(mut self, token: impl Into<String>) -> Self {
        self.admin = Some(token.into());
        self
    }

    /// Serves syllabus bundles from `dir` instead of `root/content`.
    ///
    /// Exists because the bundles live in `content/` at the repo root, next to
    /// the app that also ships them - one source of truth for the syllabus,
    /// rather than a copy under the server's data directory that somebody has
    /// to remember to update.
    pub fn serving_content(
        mut self,
        dir: impl AsRef<std::path::Path>,
    ) -> Result<Self, StartupError> {
        self.content = Content::open(dir)?;
        Ok(self)
    }

    /// The content being served.
    pub fn content(&self) -> &Content {
        &self.content
    }

    /// The blob store.
    pub fn blobs(&self) -> &Blobs {
        &self.blobs
    }
}

/// Which user a request belongs to.
///
/// The bearer token is an opaque session token minted at signup or login, and
/// it is looked up against the account store - it is **not** the user id, and
/// guessing a user id gets nobody anything.
///
/// The shape check below survives from the stub that came before, and still
/// earns its place: a token is refused for being unusable before the store is
/// touched at all, so a request with sixty kilobytes in the header costs a
/// length comparison rather than a lock.
fn user_of(app: &App, req: &Req) -> Result<String, Reply> {
    let token = req
        .authorization
        .as_deref()
        .and_then(|value| value.strip_prefix("Bearer "))
        .map(str::trim)
        .filter(|token| !token.is_empty());

    match token {
        Some(token) if token.len() > 128 => {
            Err(Reply::fault(400, "bad_token", "token is too long"))
        }
        // A user id names a file on disk now, so it has to be an identifier
        // rather than arbitrary text. Refusing the whole alphabet except this
        // is what makes `log_root.join(user)` safe by construction - not a
        // traversal check that somebody has to remember to keep.
        //
        // It also rules out the characters Windows will not put in a filename
        // (`:` `*` `?` `<` `>` `|` `"`), which would otherwise be a user who
        // simply cannot sync and no obvious reason why.
        Some(token)
            if !token.bytes().all(|b| b.is_ascii_alphanumeric() || b"-_.".contains(&b)) =>
        {
            Err(Reply::fault(
                400,
                "bad_token",
                "a user id may hold only letters, digits, dash, underscore and dot",
            ))
        }
        // `.` and `..` pass the check above and mean something to a filesystem.
        Some(token) if token.bytes().all(|b| b == b'.') => {
            Err(Reply::fault(400, "bad_token", "a user id of only dots is not a user id"))
        }
        Some(token) => {
            let accounts = app.accounts.lock().unwrap_or_else(|p| p.into_inner());
            match accounts.user_for(token) {
                Some(user) => Ok(user.to_owned()),
                None => Err(Reply::fault(
                    401,
                    "bad_token",
                    "that token is not a live session; log in again",
                )),
            }
        }
        None => Err(Reply::fault(401, "no_token", "send Authorization: Bearer <token>")),
    }
}

/// Sync errors are refused loudly, never accommodated.
///
/// A newer client pushing ops an older server cannot parse would have them
/// silently dropped, and silent data loss is the one failure this architecture
/// exists to prevent.
fn sync_fault(error: SyncError) -> Reply {
    match error {
        SyncError::SchemaMismatch { .. } => {
            Reply::fault(409, "schema_mismatch", error.to_string())
        }
        other => Reply::fault(500, "log", other.to_string()),
    }
}

fn blob_fault(error: BlobError) -> Reply {
    match error {
        BlobError::NotAHash => Reply::fault(
            400,
            "not_a_hash",
            "a blob is named by the lowercase hex sha-256 of its own bytes",
        ),
        BlobError::HashMismatch { claimed, actual } => Reply::fault(
            400,
            "hash_mismatch",
            format!("these bytes are {actual}, not {claimed}"),
        ),
        BlobError::TooLarge { bytes } => Reply::fault(
            413,
            "too_large",
            format!("{bytes} bytes; the limit is {}", blobs::MAX_BYTES),
        ),
        BlobError::Missing => Reply::fault(404, "missing", "no such blob"),
        BlobError::Storage(detail) => Reply::fault(500, "storage", detail),
    }
}

/// Routes one request.
pub fn handle(app: &App, req: &Req) -> Reply {
    match (req.method.as_str(), req.path.as_str()) {
        ("GET", "/v1/health") => health(),
        ("POST", "/v1/signup") => signup(app, req),
        ("POST", "/v1/login") => login(app, req),
        ("GET", "/v1/me") => me(app, req),
        ("PUT", "/v1/admin/tier") => set_tier(app, req),
        ("GET", "/v1/content") => list_content(app),
        ("GET", path) if path.starts_with("/v1/content/") => {
            fetch_content(app, req, &path["/v1/content/".len()..])
        }
        ("GET", "/v1/ops") => pull(app, req),
        ("POST", "/v1/ops") => push(app, req),
        ("GET", path) if path.starts_with("/v1/blobs/") => fetch_blob(app, req, &path[10..]),
        ("PUT", path) if path.starts_with("/v1/blobs/") => store_blob(app, req, &path[10..]),
        ("GET" | "POST" | "PUT", _) => Reply::fault(404, "no_route", "nothing here"),
        _ => Reply::fault(405, "bad_method", "GET, POST or PUT"),
    }
}

/// Wall clock, for records that are about when something happened here.
///
/// `clippy.toml` disallows `SystemTime::now` across the workspace, and that
/// rule is about the **core**: a projection that reads a clock is not a pure
/// fold, and its replay drifts (I-4, ADR-0005). A server stamping the moment
/// an account was created is not a projection and is not replayed. The allow
/// is narrow and this is the only place it appears.
#[allow(clippy::disallowed_methods, clippy::disallowed_types)]
fn now_ms() -> i64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|since| since.as_millis() as i64)
        .unwrap_or(0)
}

/// What signup and login both take.
#[derive(serde::Deserialize)]
struct Credentials {
    email: String,
    password: String,
}

/// Turns an account failure into a reply.
///
/// `Refused` is 401 and says nothing about which half was wrong, because
/// anything else turns the login form into a "does this person have an account"
/// oracle - a privacy leak before it is a security one.
fn account_fault(error: AccountError) -> Reply {
    match error {
        AccountError::Taken => {
            Reply::fault(409, "email_taken", "that email already has an account")
        }
        AccountError::Refused => {
            Reply::fault(401, "refused", "the email or the password is wrong")
        }
        AccountError::NotAnEmail => Reply::fault(400, "not_an_email", error.to_string()),
        AccountError::TooShort => Reply::fault(400, "password_too_short", error.to_string()),
        other => Reply::fault(500, "accounts", other.to_string()),
    }
}

fn credentials(req: &Req) -> Result<Credentials, Reply> {
    serde_json::from_slice(&req.body).map_err(|error| {
        Reply::fault(400, "bad_body", format!("expected {{email, password}}: {error}"))
    })
}

/// Creates an account and returns a token that works immediately.
///
/// Signing up logs you in. Making someone log in again straight after proving
/// they own the password they just chose is a step that exists only because it
/// was easier to build.
fn signup(app: &App, req: &Req) -> Reply {
    let creds = match credentials(req) {
        Ok(creds) => creds,
        Err(reply) => return reply,
    };

    let mut accounts = app.accounts.lock().unwrap_or_else(|p| p.into_inner());
    match accounts.signup(&creds.email, &creds.password, now_ms()) {
        Ok((user, token)) => {
            Reply::json(201, &serde_json::json!({ "user": user, "token": token }))
        }
        Err(error) => account_fault(error),
    }
}

fn login(app: &App, req: &Req) -> Reply {
    let creds = match credentials(req) {
        Ok(creds) => creds,
        Err(reply) => return reply,
    };

    let mut accounts = app.accounts.lock().unwrap_or_else(|p| p.into_inner());
    match accounts.login(&creds.email, &creds.password, now_ms()) {
        Ok((user, token)) => {
            Reply::json(200, &serde_json::json!({ "user": user, "token": token }))
        }
        Err(error) => account_fault(error),
    }
}

/// Who this token belongs to, and how much of their log the server holds.
///
/// The call a client makes on launch to find out whether it is still signed
/// in. `head` doubles as a cheap sync check: a client whose cursor already
/// matches has nothing to pull and can skip the request that would say so.
fn me(app: &App, req: &Req) -> Reply {
    let user = match user_of(app, req) {
        Ok(user) => user,
        Err(reply) => return reply,
    };

    let tier = {
        let accounts = app.accounts.lock().unwrap_or_else(|p| p.into_inner());
        accounts.tier_of(&user)
    };

    match with_log(app, user.clone(), |protocol| {
        use brain_core::log::OpLog;
        protocol.log().head()
    }) {
        Ok(head) => Reply::json(
            200,
            &serde_json::json!({
                "user": user,
                "head": head.get(),
                "tier": tier.name(),
                "schema": brain_core::SCHEMA_VERSION,
            }),
        ),
        Err(reply) => reply,
    }
}

/// Grants or revokes Pro. **Operator only.**
///
/// Entitlement is server-side and the reader cannot assert it - that is the
/// whole point (see [`accounts::Tier`]). So the one route that changes it is
/// guarded by a token that is not any user's, and is off entirely unless the
/// operator set one.
///
/// **There is no payment processor behind this.** Today an operator calls it
/// by hand. When there is a processor, its webhook calls exactly this and
/// nothing else in the system moves - which is the reason to build the
/// mechanism before the billing rather than after.
fn set_tier(app: &App, req: &Req) -> Reply {
    let Some(expected) = app.admin.as_deref() else {
        return Reply::fault(
            403,
            "no_admin",
            "this server has no operator token set; BRAIN_ADMIN_TOKEN is unset or too short",
        );
    };

    let offered = req
        .authorization
        .as_deref()
        .and_then(|value| value.strip_prefix("Bearer "))
        .map(str::trim)
        .unwrap_or_default();

    // Constant-time-ish: compare every byte rather than returning early on the
    // first mismatch. The timing signal here is small, and so is the cost of
    // not leaking it.
    let matches = offered.len() == expected.len()
        && offered
            .bytes()
            .zip(expected.bytes())
            .fold(0u8, |differences, (a, b)| differences | (a ^ b))
            == 0;

    if !matches {
        return Reply::fault(403, "not_the_operator", "that is not the operator token");
    }

    #[derive(serde::Deserialize)]
    struct Grant {
        user: String,
        tier: String,
    }

    let grant: Grant = match serde_json::from_slice(&req.body) {
        Ok(grant) => grant,
        Err(error) => {
            return Reply::fault(400, "bad_body", format!("expected {{user, tier}}: {error}"))
        }
    };

    let Some(tier) = Tier::parse(&grant.tier) else {
        return Reply::fault(
            400,
            "bad_tier",
            format!("unknown tier {:?}; free or pro", grant.tier),
        );
    };

    let mut accounts = app.accounts.lock().unwrap_or_else(|p| p.into_inner());

    // A typo would otherwise succeed silently and leave somebody who paid
    // still on Free, with a record that looks perfectly fine.
    if !accounts.exists(&grant.user) {
        return Reply::fault(404, "no_such_user", format!("no account {}", grant.user));
    }

    match accounts.set_tier(&grant.user, tier, now_ms()) {
        Ok(()) => {
            Reply::json(200, &serde_json::json!({ "user": grant.user, "tier": tier.name() }))
        }
        Err(error) => Reply::fault(500, "accounts", error.to_string()),
    }
}

/// What syllabus bundles exist, and each one's version.
///
/// **No token.** Content belongs to nobody: it is the same bytes for every
/// reader, it is shipped inside the app anyway, and putting it behind a login
/// would mean a first-run download that cannot happen before signup.
fn list_content(app: &App) -> Reply {
    Reply::json(200, &serde_json::json!({ "bundles": app.content.list() }))
}

/// One bundle, or 304 if the client already has this version.
fn fetch_content(app: &App, req: &Req, name: &str) -> Reply {
    let found = match app.content.get(name) {
        Ok(found) => found,
        Err(error) => return Reply::fault(400, "not_a_bundle", error.to_string()),
    };

    let Some((bundle, bytes)) = found else {
        return Reply::fault(404, "no_bundle", format!("this server has no {name}"));
    };

    // The version is the sha256 of the bytes, so a client holding it holds
    // exactly these bytes - there is no staleness window to reason about.
    if req.if_none_match.as_deref() == Some(bundle.version.as_str()) {
        return Reply {
            status: 304,
            content_type: "application/json",
            body: Vec::new(),
            immutable: false,
            etag: Some(bundle.version.clone()),
        };
    }

    Reply {
        status: 200,
        content_type: "application/json",
        body: bytes.to_vec(),
        immutable: false,
        etag: Some(bundle.version.clone()),
    }
}

fn health() -> Reply {
    Reply::json(
        200,
        &serde_json::json!({
            "ok": true,
            "schema": brain_core::SCHEMA_VERSION,
            "page": brain_core::sync::PAGE,
        }),
    )
}

/// Runs `f` against this user's log, opening it on first contact.
///
/// The open can fail - a full disk, a damaged file - so this hands back a
/// `Reply` rather than swallowing it. Answering a sync request as though the
/// log were empty when it is merely unreadable would tell the client it has
/// everything, and the client would then believe its own copy is complete.
fn with_log<T>(
    app: &App,
    user: String,
    f: impl FnOnce(&mut Protocol<FileLog>) -> T,
) -> Result<T, Reply> {
    // A poisoned mutex means another thread panicked mid-request. Recovering the
    // guard is right here: the log behind it is append-only, so a panic cannot
    // have left it half-written in a way that reading would misinterpret.
    let mut logs = app.logs.lock().unwrap_or_else(|poisoned| poisoned.into_inner());

    if !logs.contains_key(&user) {
        // `user_of` has already refused anything that is not an identifier, so
        // this cannot escape `log_root`.
        let path = app.log_root.join(format!("{user}.jsonl"));
        let log = FileLog::open(&path).map_err(|error| {
            Reply::fault(500, "log_unavailable", format!("could not open the log: {error}"))
        })?;

        if let Some(recovered) = log.recovered() {
            // Loud on purpose. This is the only place that knows a user lost
            // something, and the only chance anyone has to find out.
            eprintln!(
                "[brain-server] repaired a torn write for {user}: discarded {} bytes",
                recovered.bytes
            );
        }

        logs.insert(user.clone(), Protocol::new(log));
    }

    let protocol = logs.get_mut(&user).expect("just inserted");
    Ok(f(protocol))
}

fn pull(app: &App, req: &Req) -> Reply {
    let user = match user_of(app, req) {
        Ok(user) => user,
        Err(reply) => return reply,
    };

    let Some(schema) = req.param("schema").and_then(|value| value.parse::<u32>().ok()) else {
        return Reply::fault(400, "no_schema", "say which op schema you speak: ?schema=N");
    };

    let since = Seq::new(req.param("since").and_then(|v| v.parse::<u64>().ok()).unwrap_or(0));
    let request = Pull { since, schema };

    // Either arm is a Reply: the inner one answers the sync, the outer one
    // says the log could not be opened at all.
    with_log(app, user, |protocol| match protocol.pull(&request) {
        Ok(delta) => Reply::json(200, &DeltaDto::of(delta, since)),
        Err(error) => sync_fault(error),
    })
    .unwrap_or_else(|unavailable| unavailable)
}

fn push(app: &App, req: &Req) -> Reply {
    let user = match user_of(app, req) {
        Ok(user) => user,
        Err(reply) => return reply,
    };

    let body: PushBody = match serde_json::from_slice(&req.body) {
        Ok(body) => body,
        Err(error) => return Reply::fault(400, "malformed", error.to_string()),
    };

    let request = Push { ops: body.ops, schema: body.schema };

    with_log(app, user, |protocol| match protocol.push(request) {
        Ok(result) => Reply::json(200, &PushResultDto::from(result)),
        Err(error) => sync_fault(error),
    })
    .unwrap_or_else(|unavailable| unavailable)
}

/// Bytes by content hash.
///
/// Not user-scoped, deliberately: a blob is named by what it contains, so two
/// users who save the same paper share one copy. Knowing a hash means having
/// seen an op that names it, and ops are user-scoped.
fn fetch_blob(app: &App, req: &Req, hash: &str) -> Reply {
    if let Err(reply) = user_of(app, req) {
        return reply;
    }

    match app.blobs.get(hash) {
        Ok(bytes) => Reply {
            status: 200,
            content_type: "application/octet-stream",
            body: bytes,
            immutable: true,
            // A blob is named by the sha-256 of its own contents, so its
            // name is already its version. `immutable` says the same thing
            // more strongly than an ETag would.
            etag: None,
        },
        Err(error) => blob_fault(error),
    }
}

/// Bytes, verified against the name they were given.
fn store_blob(app: &App, req: &Req, hash: &str) -> Reply {
    if let Err(reply) = user_of(app, req) {
        return reply;
    }

    match app.blobs.put(hash, &req.body) {
        Ok(duplicate) => Reply::json(
            if duplicate { 200 } else { 201 },
            &BlobStored { hash: hash.to_owned(), bytes: req.body.len(), duplicate },
        ),
        Err(error) => blob_fault(error),
    }
}

// ---- the transport ----

/// Serves forever on `addr`, with `threads` workers.
///
/// Blocking, one request at a time per thread. The protocol is two verbs over
/// small payloads; an async runtime would be more machinery than the problem
/// has. If that stops being true, [`handle`] does not change.
pub fn serve(app: App, addr: &str, threads: usize) -> Result<(), String> {
    let server = Arc::new(tiny_http::Server::http(addr).map_err(|e| e.to_string())?);
    let mut workers = Vec::new();

    for _ in 0..threads.max(1) {
        let server = Arc::clone(&server);
        let app = app.clone();
        workers.push(std::thread::spawn(move || loop {
            let Ok(mut request) = server.recv() else { break };
            let reply = match read(&mut request) {
                Ok(req) => handle(&app, &req),
                Err(reply) => reply,
            };
            respond(request, reply);
        }));
    }

    for worker in workers {
        let _ = worker.join();
    }
    Ok(())
}

/// Turns a live request into a [`Req`], or a reply explaining why not.
///
/// The length is checked before a single byte is read. Reading first would mean
/// holding sixty megabytes in memory for a request that turns out to be
/// unauthenticated, which is a denial of service with extra steps.
fn read(request: &mut tiny_http::Request) -> Result<Req, Reply> {
    let url = request.url().to_owned();
    let (path, query) = match url.split_once('?') {
        Some((path, query)) => (path.to_owned(), query.to_owned()),
        None => (url.clone(), String::new()),
    };

    let method = request.method().as_str().to_owned();
    let authorization = request
        .headers()
        .iter()
        .find(|header| header.field.equiv("Authorization"))
        .map(|header| header.value.as_str().to_owned());

    let if_none_match = request
        .headers()
        .iter()
        .find(|header| header.field.equiv("If-None-Match"))
        .map(|header| header.value.as_str().trim_matches('"').to_owned());

    let length = request.body_length().unwrap_or(0);
    if length > blobs::MAX_BYTES {
        return Err(Reply::fault(
            413,
            "too_large",
            format!("{length} bytes; the limit is {}", blobs::MAX_BYTES),
        ));
    }

    let mut body = Vec::with_capacity(length.min(64 * 1024));
    if length > 0 {
        use std::io::Read;
        // `take` rather than trusting Content-Length: a body that claims one
        // length and sends another must not be able to grow past the cap.
        if request.as_reader().take(blobs::MAX_BYTES as u64 + 1).read_to_end(&mut body).is_err()
        {
            return Err(Reply::fault(400, "unreadable", "the body ended early"));
        }
        if body.len() > blobs::MAX_BYTES {
            return Err(Reply::fault(
                413,
                "too_large",
                "body exceeded the limit while reading",
            ));
        }
    }

    Ok(Req { method, path, query, authorization, if_none_match, body })
}

fn respond(request: tiny_http::Request, reply: Reply) {
    let mut response =
        tiny_http::Response::from_data(reply.body).with_status_code(reply.status);

    if let Ok(header) =
        tiny_http::Header::from_bytes(&b"Content-Type"[..], reply.content_type.as_bytes())
    {
        response.add_header(header);
    }

    if reply.immutable {
        if let Ok(header) = tiny_http::Header::from_bytes(
            &b"Cache-Control"[..],
            &b"public, max-age=31536000, immutable"[..],
        ) {
            response.add_header(header);
        }
    }

    if let Some(etag) = reply.etag {
        // Quoted, because RFC 9110 says an entity-tag is a quoted string and a
        // client library that follows the spec will not match an unquoted one.
        // `read` strips the quotes coming back in.
        if let Ok(header) =
            tiny_http::Header::from_bytes(&b"ETag"[..], format!("\"{etag}\"").as_bytes())
        {
            response.add_header(header);
        }
    }

    let _ = request.respond(response);
}

#[cfg(test)]
mod tests {
    use super::*;

    fn app() -> App {
        let root = std::env::temp_dir().join(format!(
            "brain-server-{}-{:?}",
            std::process::id(),
            std::thread::current().id()
        ));
        let _ = std::fs::remove_dir_all(&root);
        App::new(root).expect("opens")
    }

    fn json(reply: &Reply) -> serde_json::Value {
        serde_json::from_slice(&reply.body).unwrap_or(serde_json::Value::Null)
    }

    fn capture(n: u64) -> serde_json::Value {
        serde_json::json!({
            "id": format!("op-{n}"),
            "at": 1_700_000_000_000i64 + (n as i64) * 1000,
            "kind": {
                "op": "capture_saved",
                "capture": format!("cap-{n}"),
                "url": format!("https://example.test/{n}"),
                "title": format!("Article {n}"),
                "kind": "article",
                "content_hash": format!("hash-{n}"),
                "words": 440
            }
        })
    }

    /// A live session token for `who`, creating the account if needed.
    ///
    /// Every sync test needs a real token now that the bearer token is not the
    /// user id. Signing up inside the helper keeps each test about the thing it
    /// is testing - and going through the routes rather than the store means
    /// these tests exercise signup and login on the way past, every time.
    fn token_for(app: &App, who: &str) -> String {
        let body = serde_json::json!({
            "email": format!("{who}@example.test"),
            "password": "correct horse battery",
        })
        .to_string()
        .into_bytes();

        let reply = handle(app, &Req::with_body("POST", "/v1/signup", None, body.clone()));
        let reply = if reply.status == 409 {
            handle(app, &Req::with_body("POST", "/v1/login", None, body))
        } else {
            reply
        };

        assert!(reply.status < 300, "could not get a token for {who}: {:?}", json(&reply));
        json(&reply)["token"].as_str().expect("a token").to_owned()
    }

    fn push_req(app: &App, who: &str, ops: Vec<serde_json::Value>, schema: u32) -> Req {
        Req::with_body(
            "POST",
            "/v1/ops",
            Some(&token_for(app, who)),
            serde_json::json!({ "ops": ops, "schema": schema }).to_string().into_bytes(),
        )
    }

    fn pull_req(app: &App, who: &str, since: u64) -> Req {
        Req::get(
            "/v1/ops",
            &format!("since={since}&schema={}", brain_core::SCHEMA_VERSION),
            Some(&token_for(app, who)),
        )
    }

    /// The whole reason `brain-store` exists.
    ///
    /// Two `App`s over one root is what a restart looks like: the process is
    /// gone, the memory with it, the disk still there. Before this, everything
    /// anybody had ever synced lived until the next deploy.
    #[test]
    fn what_was_pushed_is_still_there_after_a_restart() {
        let root = std::env::temp_dir().join(format!(
            "brain-server-restart-{}-{:?}",
            std::process::id(),
            std::thread::current().id()
        ));
        let _ = std::fs::remove_dir_all(&root);

        {
            let before = App::new(&root).expect("opens");
            let reply = handle(
                &before,
                &push_req(
                    &before,
                    "ana",
                    vec![capture(1), capture(2)],
                    brain_core::SCHEMA_VERSION,
                ),
            );
            assert_eq!(reply.status, 200);
            assert_eq!(json(&reply)["accepted"], 2);
        }

        let after = App::new(&root).expect("reopens");
        let reply = handle(&after, &pull_req(&after, "ana", 0));
        assert_eq!(reply.status, 200);

        let ops = json(&reply)["ops"].as_array().cloned().unwrap_or_default();
        assert_eq!(ops.len(), 2, "a restart lost the log");
        assert_eq!(ops[0]["id"], "op-1");
        assert_eq!(ops[1]["seq"], 2);

        // And it keeps counting rather than reissuing #1, which would put two
        // different ops at the same position for every client that pulls.
        let again = handle(
            &after,
            &push_req(&after, "ana", vec![capture(3)], brain_core::SCHEMA_VERSION),
        );
        assert_eq!(again.status, 200);
        let head = handle(&after, &pull_req(&after, "ana", 2));
        let rest = json(&head)["ops"].as_array().cloned().unwrap_or_default();
        assert_eq!(rest.len(), 1);
        assert_eq!(rest[0]["seq"], 3);

        let _ = std::fs::remove_dir_all(&root);
    }

    #[test]
    fn one_users_log_is_not_another_users_log_on_disk_either() {
        let app = app();

        handle(&app, &push_req(&app, "ana", vec![capture(1)], brain_core::SCHEMA_VERSION));
        handle(&app, &push_req(&app, "ben", vec![capture(2)], brain_core::SCHEMA_VERSION));

        let hers = json(&handle(&app, &pull_req(&app, "ana", 0)));
        let his = json(&handle(&app, &pull_req(&app, "ben", 0)));

        assert_eq!(hers["ops"].as_array().map(Vec::len), Some(1));
        assert_eq!(his["ops"].as_array().map(Vec::len), Some(1));
        assert_eq!(hers["ops"][0]["id"], "op-1");
        assert_eq!(his["ops"][0]["id"], "op-2");
    }

    /// A user id names a file now, so the set of legal ones got smaller.
    #[test]
    fn a_user_id_that_could_not_be_a_filename_is_refused() {
        for bad in ["../../etc", "ana/ben", "ana:stream", "a*b", "..", ".", "wh?t"] {
            let reply = handle(&app(), &Req::get("/v1/ops", "since=0&schema=2", Some(bad)));
            assert_eq!(reply.status, 400, "{bad:?} should have been refused");
            assert_eq!(json(&reply)["error"], "bad_token", "{bad:?}");
        }

        // And the ordinary ones still work.
        for good in ["ana", "ANA-1", "device_42", "user.name"] {
            let app = app();
            let reply = handle(&app, &pull_req(&app, good, 0));
            assert_eq!(reply.status, 200, "{good:?} should have been allowed");
        }
    }

    #[test]
    fn health_reports_the_schema_it_speaks() {
        let reply = handle(&app(), &Req::get("/v1/health", "", None));
        assert_eq!(reply.status, 200);
        assert_eq!(json(&reply)["schema"], brain_core::SCHEMA_VERSION);
    }

    #[test]
    fn a_push_gets_sequence_numbers_and_a_pull_gets_them_back() {
        let app = app();
        let reply = handle(
            &app,
            &push_req(&app, "ana", (1..=3).map(capture).collect(), brain_core::SCHEMA_VERSION),
        );

        assert_eq!(reply.status, 200);
        let body = json(&reply);
        assert_eq!(body["accepted"], 3);
        assert_eq!(body["seqs"], serde_json::json!([1, 2, 3]));
        assert_eq!(body["head"], 3);

        let reply = handle(&app, &pull_req(&app, "ana", 0));
        let body = json(&reply);
        assert_eq!(body["ops"].as_array().expect("ops").len(), 3);
        assert_eq!(body["cursor"], 3);
        assert_eq!(body["more"], false);
    }

    #[test]
    fn pushing_the_same_op_twice_is_recognised_not_rejected() {
        // What makes a retry after a timeout safe. If this ever returns an
        // error, every flaky connection becomes either data loss or a duplicate
        // depending on which way the client guesses.
        let app = app();
        let ops: Vec<_> = (1..=2).map(capture).collect();

        handle(&app, &push_req(&app, "ana", ops.clone(), brain_core::SCHEMA_VERSION));
        let body = json(&handle(&app, &push_req(&app, "ana", ops, brain_core::SCHEMA_VERSION)));

        assert_eq!(body["accepted"], 0);
        assert_eq!(body["duplicates"], 2);
        assert_eq!(body["head"], 2, "a retry must not advance the log");
    }

    #[test]
    fn a_cursor_only_returns_what_comes_after_it() {
        let app = app();
        handle(
            &app,
            &push_req(&app, "ana", (1..=4).map(capture).collect(), brain_core::SCHEMA_VERSION),
        );

        let body = json(&handle(&app, &pull_req(&app, "ana", 2)));
        let ops = body["ops"].as_array().expect("ops");
        assert_eq!(ops.len(), 2);
        assert_eq!(ops[0]["seq"], 3);
        assert_eq!(body["cursor"], 4);
    }

    #[test]
    fn one_users_log_is_invisible_to_another() {
        let app = app();
        handle(
            &app,
            &push_req(&app, "ana", (1..=3).map(capture).collect(), brain_core::SCHEMA_VERSION),
        );

        let body = json(&handle(&app, &pull_req(&app, "bo", 0)));
        assert_eq!(body["ops"].as_array().expect("ops").len(), 0);
        assert_eq!(body["head"], 0);
    }

    #[test]
    fn a_client_speaking_a_different_schema_is_refused_loudly() {
        let app = app();
        let reply = handle(
            &app,
            &push_req(&app, "ana", vec![capture(1)], brain_core::SCHEMA_VERSION + 1),
        );

        assert_eq!(reply.status, 409);
        assert_eq!(json(&reply)["error"], "schema_mismatch");
    }

    #[test]
    fn a_pull_must_say_which_schema_it_speaks() {
        // Defaulting would mean an old client silently receiving ops it cannot
        // parse, which is the failure this whole protocol is built to avoid.
        let app = app();
        let reply =
            handle(&app, &Req::get("/v1/ops", "since=0", Some(&token_for(&app, "ana"))));
        assert_eq!(reply.status, 400);
        assert_eq!(json(&reply)["error"], "no_schema");
    }

    #[test]
    fn nothing_is_reachable_without_a_token() {
        let app = app();
        for req in [
            Req::get("/v1/ops", "since=0&schema=2", None),
            Req::with_body("POST", "/v1/ops", None, b"{}".to_vec()),
            Req::get("/v1/blobs/abc", "", None),
        ] {
            let reply = handle(&app, &req);
            assert_eq!(reply.status, 401, "{} {}", req.method, req.path);
            assert_eq!(json(&reply)["error"], "no_token");
        }
    }

    #[test]
    fn a_token_cannot_be_a_path() {
        // The token names a log. If it could contain a separator it could name
        // something else the moment logs stop living in a map.
        let reply = handle(&app(), &Req::get("/v1/ops", "since=0&schema=2", Some("../../etc")));
        assert_eq!(reply.status, 400);
        assert_eq!(json(&reply)["error"], "bad_token");
    }

    #[test]
    fn a_blob_round_trips_and_is_verified_on_the_way_in() {
        let app = app();
        let bytes = b"the base rate dominates the accuracy".to_vec();
        let hash = blobs::hash_of(&bytes);
        let path = format!("/v1/blobs/{hash}");

        let token = token_for(&app, "ana");

        let reply = handle(&app, &Req::with_body("PUT", &path, Some(&token), bytes.clone()));
        assert_eq!(reply.status, 201);
        assert_eq!(json(&reply)["duplicate"], false);

        let reply = handle(&app, &Req::with_body("PUT", &path, Some(&token), bytes.clone()));
        assert_eq!(reply.status, 200);
        assert_eq!(json(&reply)["duplicate"], true, "one paper, saved twice, stored once");

        // Lying about the hash must fail, or peer-to-peer blob transfer has no
        // security model at all.
        let reply =
            handle(&app, &Req::with_body("PUT", &path, Some(&token), b"different".to_vec()));
        assert_eq!(reply.status, 400);
        assert_eq!(json(&reply)["error"], "hash_mismatch");

        // Any authenticated user may fetch by hash: knowing the hash means
        // having seen an op that names it.
        let reply = handle(&app, &Req::get(&path, "", Some(&token_for(&app, "bo"))));
        assert_eq!(reply.status, 200);
        assert_eq!(reply.body, bytes);
        assert!(reply.immutable, "content-addressed bytes can never go stale");
    }

    #[test]
    fn a_missing_blob_is_a_404_not_a_500() {
        let app = app();
        let path = format!("/v1/blobs/{}", blobs::hash_of(b"never stored"));
        let reply = handle(&app, &Req::get(&path, "", Some(&token_for(&app, "ana"))));

        assert_eq!(reply.status, 404);
        assert_eq!(json(&reply)["error"], "missing");
    }

    // ---- accounts ----

    fn creds(email: &str, password: &str) -> Vec<u8> {
        serde_json::json!({ "email": email, "password": password }).to_string().into_bytes()
    }

    #[test]
    fn signing_up_returns_a_token_that_immediately_works() {
        let app = app();
        let reply = handle(
            &app,
            &Req::with_body(
                "POST",
                "/v1/signup",
                None,
                creds("ana@example.test", "correct horse battery"),
            ),
        );

        assert_eq!(reply.status, 201);
        let token = json(&reply)["token"].as_str().expect("a token").to_owned();

        // Signing up logs you in. Making somebody log in again straight after
        // proving they own the password they just chose is a step that exists
        // only because it was easier to build.
        let me = handle(&app, &Req::get("/v1/me", "", Some(&token)));
        assert_eq!(me.status, 200);
        assert_eq!(json(&me)["user"], json(&reply)["user"]);
        assert_eq!(json(&me)["head"], 0);
    }

    #[test]
    fn one_users_token_does_not_reach_another_users_log() {
        // The stub this replaced made the token *be* the user id, so anybody
        // who guessed an id read a stranger's whole log. This is the test that
        // would have failed then and is the point of the whole change.
        let app = app();
        handle(&app, &push_req(&app, "ana", vec![capture(1)], brain_core::SCHEMA_VERSION));

        let hers = json(&handle(&app, &Req::get("/v1/me", "", Some(&token_for(&app, "ana")))));
        let his = json(&handle(&app, &Req::get("/v1/me", "", Some(&token_for(&app, "ben")))));

        assert_eq!(hers["head"], 1);
        assert_eq!(his["head"], 0, "ben can see ana's ops");
        assert_ne!(hers["user"], his["user"]);
    }

    #[test]
    fn a_token_that_was_never_issued_is_refused() {
        let app = app();
        let reply = handle(&app, &Req::get("/v1/me", "", Some("t_deadbeef")));

        assert_eq!(reply.status, 401);
        assert_eq!(json(&reply)["error"], "bad_token");
    }

    #[test]
    fn the_same_email_cannot_be_taken_twice() {
        let app = app();
        let body = creds("ana@example.test", "correct horse battery");

        assert_eq!(
            handle(&app, &Req::with_body("POST", "/v1/signup", None, body.clone())).status,
            201
        );

        let again = handle(&app, &Req::with_body("POST", "/v1/signup", None, body));
        assert_eq!(again.status, 409);
        assert_eq!(json(&again)["error"], "email_taken");
    }

    #[test]
    fn a_wrong_password_says_nothing_about_whether_the_account_exists() {
        let app = app();
        handle(
            &app,
            &Req::with_body(
                "POST",
                "/v1/signup",
                None,
                creds("ana@example.test", "correct horse battery"),
            ),
        );

        let wrong = handle(
            &app,
            &Req::with_body(
                "POST",
                "/v1/login",
                None,
                creds("ana@example.test", "wrong password here"),
            ),
        );
        let unknown = handle(
            &app,
            &Req::with_body(
                "POST",
                "/v1/login",
                None,
                creds("nobody@example.test", "wrong password here"),
            ),
        );

        assert_eq!(wrong.status, 401);
        assert_eq!(wrong.status, unknown.status);
        assert_eq!(json(&wrong)["detail"], json(&unknown)["detail"]);
    }

    #[test]
    fn a_short_password_is_refused_with_a_reason() {
        let app = app();
        let reply = handle(
            &app,
            &Req::with_body("POST", "/v1/signup", None, creds("ana@example.test", "short")),
        );

        assert_eq!(reply.status, 400);
        assert_eq!(json(&reply)["error"], "password_too_short");
    }

    #[test]
    fn accounts_survive_a_restart() {
        let root = std::env::temp_dir()
            .join(format!("brain-server-signin-restart-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);

        let token = {
            let before = App::new(&root).expect("opens");
            let reply = handle(
                &before,
                &Req::with_body(
                    "POST",
                    "/v1/signup",
                    None,
                    creds("ana@example.test", "correct horse battery"),
                ),
            );
            json(&reply)["token"].as_str().expect("a token").to_owned()
        };

        let after = App::new(&root).expect("reopens");
        assert_eq!(handle(&after, &Req::get("/v1/me", "", Some(&token))).status, 200);

        let _ = std::fs::remove_dir_all(&root);
    }

    // ---- entitlement ----

    #[test]
    fn everybody_starts_free() {
        let app = app();
        let me = handle(&app, &Req::get("/v1/me", "", Some(&token_for(&app, "ana"))));
        assert_eq!(json(&me)["tier"], "free");
    }

    #[test]
    fn a_reader_cannot_make_themselves_pro() {
        // The reason entitlement is not an op. The log is client-writable by
        // design, so a `TierChanged` op would have been a free upgrade for
        // anybody who read the schema.
        let app = app().with_admin_token("an operator token, long enough");
        let token = token_for(&app, "ana");
        let user = json(&handle(&app, &Req::get("/v1/me", "", Some(&token))))["user"]
            .as_str()
            .expect("a user")
            .to_owned();

        let reply = handle(
            &app,
            &Req::with_body(
                "PUT",
                "/v1/admin/tier",
                Some(&token),
                serde_json::json!({ "user": user, "tier": "pro" }).to_string().into_bytes(),
            ),
        );

        assert_eq!(reply.status, 403);
        assert_eq!(json(&reply)["error"], "not_the_operator");
        assert_eq!(json(&handle(&app, &Req::get("/v1/me", "", Some(&token))))["tier"], "free");
    }

    #[test]
    fn the_operator_can_grant_pro_and_it_survives_a_restart() {
        let root = std::env::temp_dir().join(format!("brain-tier-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        let admin = "an operator token, long enough";

        let (user, token) = {
            let app = App::new(&root).unwrap().with_admin_token(admin);
            let token = token_for(&app, "ana");
            let user = json(&handle(&app, &Req::get("/v1/me", "", Some(&token))))["user"]
                .as_str()
                .expect("a user")
                .to_owned();

            let granted = handle(
                &app,
                &Req::with_body(
                    "PUT",
                    "/v1/admin/tier",
                    Some(admin),
                    serde_json::json!({ "user": user, "tier": "pro" }).to_string().into_bytes(),
                ),
            );
            assert_eq!(granted.status, 200);
            assert_eq!(
                json(&handle(&app, &Req::get("/v1/me", "", Some(&token))))["tier"],
                "pro"
            );

            (user, token)
        };

        // A tier that did not survive a restart is a customer who paid and then
        // stopped being a customer at the next deploy.
        let after = App::new(&root).unwrap().with_admin_token(admin);
        assert_eq!(json(&handle(&after, &Req::get("/v1/me", "", Some(&token))))["tier"], "pro");

        // And it can be taken away again, which is what a cancelled
        // subscription looks like.
        handle(
            &after,
            &Req::with_body(
                "PUT",
                "/v1/admin/tier",
                Some(admin),
                serde_json::json!({ "user": user, "tier": "free" }).to_string().into_bytes(),
            ),
        );
        assert_eq!(
            json(&handle(&after, &Req::get("/v1/me", "", Some(&token))))["tier"],
            "free"
        );

        let _ = std::fs::remove_dir_all(&root);
    }

    #[test]
    fn the_operator_route_is_off_unless_a_token_is_configured() {
        // An admin route guarded by an unset variable that compares equal to an
        // empty header is not a guard.
        let app = app();
        let reply = handle(
            &app,
            &Req::with_body(
                "PUT",
                "/v1/admin/tier",
                Some(""),
                serde_json::json!({ "user": "u_x", "tier": "pro" }).to_string().into_bytes(),
            ),
        );

        assert_eq!(reply.status, 403);
        assert_eq!(json(&reply)["error"], "no_admin");
    }

    #[test]
    fn granting_a_tier_to_a_user_who_does_not_exist_is_refused() {
        // Otherwise a typo succeeds silently and somebody who paid stays on
        // Free, with a record in the file that looks perfectly fine.
        let admin = "an operator token, long enough";
        let app = app().with_admin_token(admin);

        let reply = handle(
            &app,
            &Req::with_body(
                "PUT",
                "/v1/admin/tier",
                Some(admin),
                serde_json::json!({ "user": "u_typo", "tier": "pro" }).to_string().into_bytes(),
            ),
        );

        assert_eq!(reply.status, 404);
        assert_eq!(json(&reply)["error"], "no_such_user");
    }

    // ---- content ----

    fn app_with_content() -> App {
        app()
            .serving_content(concat!(env!("CARGO_MANIFEST_DIR"), "/../../content"))
            .expect("the repo has content")
    }

    #[test]
    fn the_syllabus_is_served_without_a_token() {
        // Content belongs to nobody. Putting it behind a login would mean a
        // first-run download that cannot happen before signup, and it is
        // shipped inside the app anyway.
        let app = app_with_content();

        let listed = handle(&app, &Req::get("/v1/content", "", None));
        assert_eq!(listed.status, 200);

        let bundles = json(&listed)["bundles"].as_array().cloned().unwrap_or_default();
        assert!(bundles.iter().any(|b| b["name"] == "gmat-quant.json"), "{bundles:?}");

        let fetched = handle(&app, &Req::get("/v1/content/gmat-quant.json", "", None));
        assert_eq!(fetched.status, 200);

        let parsed: serde_json::Value =
            serde_json::from_slice(&fetched.body).expect("valid JSON");
        assert_eq!(parsed["format"], 1);
        assert!(parsed["concepts"].as_array().expect("concepts").len() >= 40);
    }

    #[test]
    fn a_client_that_already_has_this_version_is_told_so_and_sent_nothing() {
        // The entire point of serving content the app already ships: a cold
        // start costs a round trip, not a download, until the syllabus changes.
        let app = app_with_content();

        let first = handle(&app, &Req::get("/v1/content/gmat-quant.json", "", None));
        let version = first.etag.clone().expect("an ETag");

        let mut again = Req::get("/v1/content/gmat-quant.json", "", None);
        again.if_none_match = Some(version.clone());

        let reply = handle(&app, &again);
        assert_eq!(reply.status, 304);
        assert!(reply.body.is_empty(), "304 sent a body");
        assert_eq!(reply.etag.as_deref(), Some(version.as_str()));
    }

    #[test]
    fn a_stale_version_gets_the_new_bytes() {
        let app = app_with_content();

        let mut req = Req::get("/v1/content/gmat-quant.json", "", None);
        req.if_none_match = Some("a version from an older release".into());

        let reply = handle(&app, &req);
        assert_eq!(reply.status, 200);
        assert!(!reply.body.is_empty());
    }

    #[test]
    fn asking_for_a_bundle_that_could_escape_the_directory_is_refused() {
        let app = app_with_content();

        for bad in ["../../accounts.jsonl", "..%2f..%2fetc%2fpasswd", "gmat-quant.json.bak"] {
            let reply = handle(&app, &Req::get(&format!("/v1/content/{bad}"), "", None));
            assert!(reply.status >= 400, "served {bad:?}");
            assert_ne!(reply.status, 200);
        }
    }

    #[test]
    fn a_server_with_no_content_still_answers() {
        // Content is optional. A server that refused to start without a
        // syllabus would make sync depend on curriculum authoring.
        let app = app();

        let listed = handle(&app, &Req::get("/v1/content", "", None));
        assert_eq!(listed.status, 200);
        assert_eq!(json(&listed)["bundles"].as_array().map(Vec::len), Some(0));

        assert_eq!(
            handle(&app, &Req::get("/v1/content/gmat-quant.json", "", None)).status,
            404
        );
    }

    #[test]
    fn an_unknown_route_is_a_404() {
        assert_eq!(handle(&app(), &Req::get("/v1/nope", "", Some("ana"))).status, 404);
    }
}

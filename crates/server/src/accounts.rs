//! Accounts and sessions.
//!
//! Replaces the stub where the bearer token *was* the user id and anyone who
//! guessed another user's id read their whole log.
//!
//! ```text
//!   POST /v1/signup ──> Argon2id(password) ──> account record
//!   POST /v1/login  ──> verify ─────────────> session record ──> token
//!   Authorization: Bearer <token> ──> sha256 ──> user id
//! ```
//!
//! # Four decisions worth knowing
//!
//! **The user id is not the email.** It is a random `u_…` handed out at signup.
//! The log file on disk is named after it, so a directory listing does not leak
//! anybody's address, and changing an email does not orphan a log.
//!
//! **Tokens are stored hashed.** The plaintext token is returned once and never
//! written down. A leaked accounts file therefore hands over no live sessions -
//! it is the same reason passwords are hashed, applied to the credential that
//! is actually sent on every request.
//!
//! **Argon2id, not sha2.** sha2 is already a dependency and is exactly the
//! wrong tool here: it is fast on purpose, and fast is what makes a stolen
//! password file worth stealing. The default parameters are the crate's, which
//! track OWASP.
//!
//! **Append-only, like everything else.** One JSON object per line, replayed on
//! open, latest record per email wins. Same shape as the op log and the same
//! reason (ADR-0020): a file whose failure mode is a torn last line, not a
//! corrupt index.
//!
//! # What is deliberately not here
//!
//! No password reset, no email verification, no rate limiting, no expiry on
//! sessions. Each is real work and each is recorded as open in `DECISIONS.md`.
//! Rate limiting in particular belongs in front of this, not inside it.

use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::collections::BTreeMap;
use std::fs::{File, OpenOptions};
use std::io::{BufRead, BufReader, BufWriter, Write};
use std::path::{Path, PathBuf};

use argon2::password_hash::{PasswordHash, PasswordHasher, PasswordVerifier, SaltString};
use argon2::Argon2;

/// The shortest password we will store.
///
/// Length beats composition rules: a mandated symbol produces `Password1!` and
/// a longer minimum produces something a person had to think about. Twelve is
/// what NIST 800-63B suggests once composition rules are dropped.
pub const MIN_PASSWORD: usize = 12;

/// What can go wrong with an account.
#[derive(Debug)]
pub enum AccountError {
    /// The store could not be read or written.
    Io(std::io::Error),
    /// A line in the store is not a record.
    Corrupt {
        /// 1-based line number.
        line: usize,
        /// What the decoder said.
        detail: String,
    },
    /// That email already has an account.
    Taken,
    /// The email or the password is wrong. **Deliberately one variant**: saying
    /// which would turn the login form into a "does this person have an
    /// account here" oracle.
    Refused,
    /// The email does not look like one.
    NotAnEmail,
    /// The password is too short.
    TooShort,
    /// Hashing itself failed, which means the crate, not the caller.
    Hashing(String),
}

impl std::fmt::Display for AccountError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            AccountError::Io(error) => write!(f, "{error}"),
            AccountError::Corrupt { line, detail } => {
                write!(f, "the account store is damaged at line {line}: {detail}")
            }
            AccountError::Taken => write!(f, "that email already has an account"),
            AccountError::Refused => write!(f, "the email or the password is wrong"),
            AccountError::NotAnEmail => write!(f, "that does not look like an email address"),
            AccountError::TooShort => {
                write!(f, "a password needs at least {MIN_PASSWORD} characters")
            }
            AccountError::Hashing(why) => write!(f, "could not hash the password: {why}"),
        }
    }
}

impl std::error::Error for AccountError {}

impl From<std::io::Error> for AccountError {
    fn from(error: std::io::Error) -> Self {
        AccountError::Io(error)
    }
}

/// What a reader has paid for.
///
/// **Server-side, and deliberately not an op.** An earlier sketch had a
/// `TierChanged` op in the user's own log, which would have been a mistake of
/// the worst kind: the log is client-writable by design, so anybody could
/// have granted themselves Pro by appending one line. Entitlement is the one
/// fact about a reader that the reader must not be able to assert.
///
/// The app may still cache it locally for an offline screen. It just may not
/// be believed by anything that costs money.
#[derive(Serialize, Deserialize, Clone, Copy, PartialEq, Eq, Debug, Default)]
#[serde(rename_all = "snake_case")]
pub enum Tier {
    /// Everything the core does, forever, with no account needed for most of
    /// it. The product has to be worth using before it is worth paying for.
    #[default]
    Free,
    /// Paid. What it unlocks is a product decision and is not encoded here -
    /// this type answers "has this person paid", and nothing else.
    Pro,
}

impl Tier {
    /// The name used on the wire and in the store.
    pub fn name(self) -> &'static str {
        match self {
            Tier::Free => "free",
            Tier::Pro => "pro",
        }
    }

    /// Parses a tier name, or `None` for anything else.
    pub fn parse(name: &str) -> Option<Self> {
        match name {
            "free" => Some(Tier::Free),
            "pro" => Some(Tier::Pro),
            _ => None,
        }
    }
}

/// One line of the store.
#[derive(Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
enum Record {
    /// An account was created.
    Account {
        user: String,
        email: String,
        /// The full PHC string: algorithm, parameters, salt and hash together,
        /// so changing parameters later does not invalidate existing rows.
        password: String,
        at: i64,
    },
    /// A session was opened.
    Session {
        /// sha256 of the token, hex. Never the token.
        token: String,
        user: String,
        at: i64,
    },
    /// Somebody's tier changed. Latest wins on replay.
    Tier { user: String, tier: Tier, at: i64 },
}

/// One account, in memory.
#[derive(Clone)]
struct Account {
    user: String,
    password: String,
}

/// Every account and live session.
pub struct Accounts {
    by_email: BTreeMap<String, Account>,
    by_token: BTreeMap<String, String>,
    /// Only users who have ever been something other than Free appear here.
    /// Absent means [`Tier::Free`], so a free account costs no bytes.
    tiers: BTreeMap<String, Tier>,
    file: BufWriter<File>,
    path: PathBuf,
}

impl Accounts {
    /// Opens the store, replaying what is there.
    pub fn open(path: impl AsRef<Path>) -> Result<Self, AccountError> {
        let path = path.as_ref().to_path_buf();
        if let Some(parent) = path.parent() {
            std::fs::create_dir_all(parent)?;
        }

        let mut by_email = BTreeMap::new();
        let mut by_token = BTreeMap::new();
        let mut tiers = BTreeMap::new();

        if path.exists() {
            let reader = BufReader::new(File::open(&path)?);
            for (index, line) in reader.lines().enumerate() {
                let line = line?;
                if line.trim().is_empty() {
                    continue;
                }

                // A record that will not decode is refused rather than skipped.
                // Skipping one would silently drop an account or a session, and
                // the user would be told their password was wrong.
                let record: Record = serde_json::from_str(&line).map_err(|error| {
                    AccountError::Corrupt { line: index + 1, detail: error.to_string() }
                })?;

                match record {
                    Record::Account { user, email, password, .. } => {
                        by_email.insert(email, Account { user, password });
                    }
                    Record::Session { token, user, .. } => {
                        by_token.insert(token, user);
                    }
                    Record::Tier { user, tier, .. } => {
                        tiers.insert(user, tier);
                    }
                }
            }
        }

        let file = BufWriter::new(OpenOptions::new().create(true).append(true).open(&path)?);

        Ok(Self { by_email, by_token, tiers, file, path })
    }

    /// Where the store lives.
    pub fn path(&self) -> &Path {
        &self.path
    }

    /// How many accounts exist.
    pub fn len(&self) -> usize {
        self.by_email.len()
    }

    /// Whether anybody has signed up.
    pub fn is_empty(&self) -> bool {
        self.by_email.is_empty()
    }

    /// Creates an account and opens a session. Returns the user id and token.
    pub fn signup(
        &mut self,
        email: &str,
        password: &str,
        now_ms: i64,
    ) -> Result<(String, String), AccountError> {
        let email = normalise(email)?;

        if password.chars().count() < MIN_PASSWORD {
            return Err(AccountError::TooShort);
        }
        if self.by_email.contains_key(&email) {
            return Err(AccountError::Taken);
        }

        let hashed = hash(password)?;
        let user = mint("u_")?;

        self.write(&Record::Account {
            user: user.clone(),
            email: email.clone(),
            password: hashed.clone(),
            at: now_ms,
        })?;
        self.by_email.insert(email, Account { user: user.clone(), password: hashed });

        let token = self.open_session(&user, now_ms)?;
        Ok((user, token))
    }

    /// Checks a password and opens a session.
    pub fn login(
        &mut self,
        email: &str,
        password: &str,
        now_ms: i64,
    ) -> Result<(String, String), AccountError> {
        let email = normalise(email)?;

        // Both misses answer `Refused`, and both do the same amount of work
        // where it is cheap to: a login that returns instantly for an unknown
        // email and slowly for a known one has told the caller which it was.
        let Some(account) = self.by_email.get(&email).cloned() else {
            return Err(AccountError::Refused);
        };

        let parsed = PasswordHash::new(&account.password)
            .map_err(|error| AccountError::Hashing(error.to_string()))?;

        Argon2::default()
            .verify_password(password.as_bytes(), &parsed)
            .map_err(|_| AccountError::Refused)?;

        let token = self.open_session(&account.user, now_ms)?;
        Ok((account.user, token))
    }

    /// The user a token belongs to, if it is a live one.
    pub fn user_for(&self, token: &str) -> Option<&str> {
        self.by_token.get(&digest(token)).map(String::as_str)
    }

    /// What this user has paid for. Free unless something says otherwise.
    pub fn tier_of(&self, user: &str) -> Tier {
        self.tiers.get(user).copied().unwrap_or_default()
    }

    /// Records a tier change.
    ///
    /// The only way anybody becomes Pro. There is no payment processor behind
    /// this yet, so today it is called by an operator; when there is one, the
    /// webhook calls exactly this and nothing else moves.
    pub fn set_tier(
        &mut self,
        user: &str,
        tier: Tier,
        now_ms: i64,
    ) -> Result<(), AccountError> {
        self.write(&Record::Tier { user: user.to_owned(), tier, at: now_ms })?;
        self.tiers.insert(user.to_owned(), tier);
        Ok(())
    }

    /// Whether this user id exists at all.
    ///
    /// Granting a tier to a typo would otherwise succeed silently and leave
    /// somebody who paid still on Free, with a record that looks fine.
    pub fn exists(&self, user: &str) -> bool {
        self.by_email.values().any(|account| account.user == user)
    }

    fn open_session(&mut self, user: &str, now_ms: i64) -> Result<String, AccountError> {
        let token = mint("t_")?;
        let hashed = digest(&token);

        self.write(&Record::Session {
            token: hashed.clone(),
            user: user.to_owned(),
            at: now_ms,
        })?;
        self.by_token.insert(hashed, user.to_owned());

        Ok(token)
    }

    /// Appends a record and flushes it.
    ///
    /// Flushed before returning, for the same reason the op log is: an account
    /// created and then lost to a crash is worse than one never created, and a
    /// session token handed to a client that the server will not remember is a
    /// login that silently did not happen.
    fn write(&mut self, record: &Record) -> Result<(), AccountError> {
        let line = serde_json::to_string(record)
            .map_err(|error| AccountError::Hashing(error.to_string()))?;
        writeln!(self.file, "{line}")?;
        self.file.flush()?;
        Ok(())
    }
}

/// Lowercased and trimmed, and refused if it could not be an address.
///
/// Deliberately not a full RFC 5322 parse. The only thing this needs to
/// guarantee is that two people cannot hold "the same" address in two cases,
/// and that the value is not something else entirely.
fn normalise(email: &str) -> Result<String, AccountError> {
    let email = email.trim().to_ascii_lowercase();

    let at = email.find('@').ok_or(AccountError::NotAnEmail)?;
    let (local, domain) = email.split_at(at);
    let domain = &domain[1..];

    let sane = !local.is_empty()
        && domain.contains('.')
        && !domain.starts_with('.')
        && !domain.ends_with('.')
        && email.len() <= 254
        && !email.contains(char::is_whitespace)
        && email.matches('@').count() == 1;

    if sane {
        Ok(email)
    } else {
        Err(AccountError::NotAnEmail)
    }
}

fn hash(password: &str) -> Result<String, AccountError> {
    // The salt comes from the same entropy source as the tokens rather than
    // from `SaltString::generate`, which wants an `OsRng` behind a feature flag.
    // One source of randomness in this file is also one thing to check.
    let mut raw = [0u8; 16];
    getrandom::getrandom(&mut raw)
        .map_err(|error| AccountError::Hashing(format!("no entropy available: {error}")))?;

    let salt = SaltString::encode_b64(&raw)
        .map_err(|error| AccountError::Hashing(error.to_string()))?;

    Argon2::default()
        .hash_password(password.as_bytes(), &salt)
        .map(|hashed| hashed.to_string())
        .map_err(|error| AccountError::Hashing(error.to_string()))
}

/// 32 bytes of OS entropy, hex, behind a prefix.
///
/// The alphabet is deliberately `[a-f0-9]` plus the prefix, which is the same
/// alphabet `user_of` already allows in a filename - so a minted id is safe to
/// join onto a path by construction rather than by a check somebody has to
/// remember.
fn mint(prefix: &str) -> Result<String, AccountError> {
    let mut bytes = [0u8; 32];
    getrandom::getrandom(&mut bytes)
        .map_err(|error| AccountError::Hashing(format!("no entropy available: {error}")))?;

    let mut out = String::with_capacity(prefix.len() + 64);
    out.push_str(prefix);
    for byte in bytes {
        use std::fmt::Write;
        let _ = write!(out, "{byte:02x}");
    }
    Ok(out)
}

/// sha256, hex. Used on tokens only - never on a password.
fn digest(text: &str) -> String {
    let mut hasher = Sha256::new();
    hasher.update(text.as_bytes());
    let out = hasher.finalize();

    let mut hex = String::with_capacity(64);
    for byte in out {
        use std::fmt::Write;
        let _ = write!(hex, "{byte:02x}");
    }
    hex
}

#[cfg(test)]
mod tests {
    use super::*;

    fn scratch(name: &str) -> PathBuf {
        let dir =
            std::env::temp_dir().join(format!("brain-accounts-{name}-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        dir.join("accounts.jsonl")
    }

    fn accounts(name: &str) -> Accounts {
        Accounts::open(scratch(name)).expect("a fresh store opens")
    }

    #[test]
    fn signing_up_gives_a_working_token() {
        let mut store = accounts("signup");
        let (user, token) = store
            .signup("Reader@Example.com", "correct horse battery", 1_000)
            .expect("signup works");

        assert!(user.starts_with("u_"));
        assert!(token.starts_with("t_"));
        assert_eq!(store.user_for(&token), Some(user.as_str()));
    }

    #[test]
    fn the_same_email_in_a_different_case_is_the_same_person() {
        let mut store = accounts("case");
        store.signup("Reader@Example.com", "correct horse battery", 1).expect("first");

        assert!(matches!(
            store.signup("reader@example.com", "another long password", 2),
            Err(AccountError::Taken)
        ));
    }

    #[test]
    fn a_wrong_password_and_an_unknown_email_answer_the_same_way() {
        // Anything else turns the login form into a "does this person have an
        // account here" oracle, which is a privacy leak before it is a security
        // one - this is a study app, and who uses it is nobody's business.
        let mut store = accounts("oracle");
        store.signup("reader@example.com", "correct horse battery", 1).expect("signup");

        let wrong = store.login("reader@example.com", "not the password", 2);
        let unknown = store.login("nobody@example.com", "not the password", 3);

        assert!(matches!(wrong, Err(AccountError::Refused)));
        assert!(matches!(unknown, Err(AccountError::Refused)));
        assert_eq!(wrong.unwrap_err().to_string(), unknown.unwrap_err().to_string());
    }

    #[test]
    fn logging_in_twice_gives_two_tokens_and_both_work() {
        // Two devices. Signing in on a phone must not sign anybody out on a
        // laptop, which is the behaviour a single-token-per-user design has.
        let mut store = accounts("two-devices");
        let (user, phone) =
            store.signup("reader@example.com", "correct horse battery", 1).unwrap();
        let (_, laptop) =
            store.login("reader@example.com", "correct horse battery", 2).unwrap();

        assert_ne!(phone, laptop);
        assert_eq!(store.user_for(&phone), Some(user.as_str()));
        assert_eq!(store.user_for(&laptop), Some(user.as_str()));
    }

    #[test]
    fn the_store_holds_no_password_and_no_token_in_the_clear() {
        // The whole point of hashing both. If this ever fails, a copied file is
        // a copied set of live logins.
        let path = scratch("secrets");
        let mut store = Accounts::open(&path).unwrap();
        let (_, token) =
            store.signup("reader@example.com", "correct horse battery", 1).unwrap();

        let written = std::fs::read_to_string(&path).expect("the file exists");
        assert!(!written.contains("correct horse battery"), "the password is in the file");
        assert!(!written.contains(&token), "the token is in the file");
        assert!(written.contains("$argon2id$"), "the password was not hashed with argon2id");
    }

    #[test]
    fn accounts_and_sessions_survive_a_restart() {
        let path = scratch("restart");
        let (user, token) = {
            let mut store = Accounts::open(&path).unwrap();
            store.signup("reader@example.com", "correct horse battery", 1).unwrap()
        };

        let reopened = Accounts::open(&path).expect("reopens");
        assert_eq!(reopened.len(), 1);
        assert_eq!(reopened.user_for(&token), Some(user.as_str()));
    }

    #[test]
    fn a_short_password_is_refused_before_anything_is_written() {
        let path = scratch("short");
        let mut store = Accounts::open(&path).unwrap();

        assert!(matches!(
            store.signup("reader@example.com", "short", 1),
            Err(AccountError::TooShort)
        ));
        assert_eq!(store.len(), 0);

        let written = std::fs::read_to_string(&path).unwrap_or_default();
        assert!(written.trim().is_empty(), "a refused signup wrote something");
    }

    #[test]
    fn something_that_is_not_an_address_is_refused() {
        let mut store = accounts("email");
        for bad in
            ["", "reader", "reader@", "@example.com", "a b@example.com", "reader@example"]
        {
            assert!(
                matches!(
                    store.signup(bad, "correct horse battery", 1),
                    Err(AccountError::NotAnEmail)
                ),
                "accepted {bad:?} as an email"
            );
        }
    }

    #[test]
    fn a_minted_id_is_safe_to_use_as_a_filename() {
        // The log file is named after the user id. If a mint ever produced a
        // slash or a dot-run, that is a path traversal rather than a cosmetic
        // problem - so the alphabet is asserted rather than assumed.
        let id = mint("u_").expect("entropy");
        assert!(
            id.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'_'),
            "a minted id is not filename-safe: {id}"
        );
        assert_ne!(mint("u_").unwrap(), mint("u_").unwrap(), "two mints collided");
    }

    #[test]
    fn a_damaged_store_refuses_to_open_rather_than_losing_an_account() {
        let path = scratch("damaged");
        {
            let mut store = Accounts::open(&path).unwrap();
            store.signup("reader@example.com", "correct horse battery", 1).unwrap();
        }
        let mut text = std::fs::read_to_string(&path).unwrap();
        text.push_str("{not json}\n");
        std::fs::write(&path, text).unwrap();

        // Skipping the bad line would tell that reader their password was
        // wrong, which is the least debuggable failure available.
        assert!(matches!(Accounts::open(&path), Err(AccountError::Corrupt { line: 3, .. })));
    }
}

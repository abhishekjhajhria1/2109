//! Serving the syllabus.
//!
//! Content, not user data. It belongs to nobody, so it needs no account and no
//! op log - and it is the same bytes for every reader on a release, so it is
//! cacheable by its own hash.
//!
//! ```text
//!   GET /v1/content            ──> what exists, and each one's version
//!   GET /v1/content/<name>     ──> the bundle
//!         If-None-Match: <ver> ──> 304, nothing sent
//! ```
//!
//! # Why this exists at all when the app already ships a copy
//!
//! The app bundles `content/gmat-quant.json` so it works with no network on
//! first launch. That copy is frozen at the release it shipped in. Serving the
//! same file means a corrected prerequisite reaches readers **without an app
//! store review**, which for a syllabus - the part of this product most likely
//! to be wrong and most cheaply fixed - is the difference between a two-day
//! correction and a two-week one.
//!
//! # Why the version is a hash and not a number
//!
//! Nobody has to remember to bump it. A version somebody must increment by hand
//! is a version that is eventually wrong, and a wrong one here means clients
//! caching a syllabus that has changed underneath them.

use serde::Serialize;
use sha2::{Digest, Sha256};
use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

/// What can go wrong serving content.
#[derive(Debug)]
pub enum ContentError {
    /// The directory could not be read.
    Io(std::io::Error),
    /// The name is not one this server would ever have.
    NotAName,
}

impl std::fmt::Display for ContentError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            ContentError::Io(error) => write!(f, "{error}"),
            ContentError::NotAName => {
                write!(f, "a bundle is named with letters, digits and dashes, ending .json")
            }
        }
    }
}

impl std::error::Error for ContentError {}

impl From<std::io::Error> for ContentError {
    fn from(error: std::io::Error) -> Self {
        ContentError::Io(error)
    }
}

/// One bundle, as the listing describes it.
#[derive(Serialize, Clone)]
pub struct Bundle {
    /// The filename, which is also the path segment to fetch it at.
    pub name: String,
    /// sha256 of the bytes, hex. Send it back as `If-None-Match`.
    pub version: String,
    /// How big it is, so a client on a phone can decide whether to wait.
    pub bytes: usize,
}

/// The bundles this server has.
///
/// Read once at startup and held in memory. A syllabus is a few tens of
/// kilobytes and is served on every cold start of every client, so reading it
/// from disk per request would be the silliest possible bottleneck.
///
/// The consequence is that **updating content means restarting the server**.
/// That is a deliberate trade for now, and the alternative - watching the
/// directory - is a background thread and an invalidation bug waiting to be
/// written. It is noted in `DECISIONS.md` rather than pretended away.
#[derive(Clone, Default)]
pub struct Content {
    bundles: BTreeMap<String, (Bundle, Vec<u8>)>,
}

impl Content {
    /// Reads every `.json` in `dir`. A missing directory is empty, not an error:
    /// a server with no content still syncs, and refusing to start would make
    /// content a hard dependency of everything else.
    pub fn open(dir: impl AsRef<Path>) -> Result<Self, ContentError> {
        let dir: PathBuf = dir.as_ref().to_path_buf();
        if !dir.is_dir() {
            return Ok(Self::default());
        }

        let mut bundles = BTreeMap::new();

        for entry in std::fs::read_dir(&dir)? {
            let entry = entry?;
            let name = entry.file_name().to_string_lossy().into_owned();

            if !is_a_name(&name) || !entry.file_type()?.is_file() {
                continue;
            }

            let bytes = std::fs::read(entry.path())?;
            let bundle =
                Bundle { name: name.clone(), version: version_of(&bytes), bytes: bytes.len() };
            bundles.insert(name, (bundle, bytes));
        }

        Ok(Self { bundles })
    }

    /// Every bundle, name order.
    pub fn list(&self) -> Vec<Bundle> {
        self.bundles.values().map(|(bundle, _)| bundle.clone()).collect()
    }

    /// One bundle's description and bytes.
    pub fn get(&self, name: &str) -> Result<Option<(&Bundle, &[u8])>, ContentError> {
        // Checked before the lookup so that a traversal attempt is refused as
        // one rather than answered with a plain "not found" - the caller
        // deserves to know the name was never going to work.
        if !is_a_name(name) {
            return Err(ContentError::NotAName);
        }
        Ok(self.bundles.get(name).map(|(bundle, bytes)| (bundle, bytes.as_slice())))
    }

    /// How many bundles are loaded.
    pub fn len(&self) -> usize {
        self.bundles.len()
    }

    /// Whether there is any content at all.
    pub fn is_empty(&self) -> bool {
        self.bundles.is_empty()
    }
}

/// Letters, digits, dash and underscore, ending `.json`.
///
/// This is what makes `dir.join(name)` safe by construction. `..`, absolute
/// paths, and every character Windows will not accept are all excluded by the
/// alphabet rather than by a check that has to be remembered.
fn is_a_name(name: &str) -> bool {
    let Some(stem) = name.strip_suffix(".json") else {
        return false;
    };

    !stem.is_empty()
        && stem.len() <= 64
        && stem.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_')
}

fn version_of(bytes: &[u8]) -> String {
    let mut hasher = Sha256::new();
    hasher.update(bytes);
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
            std::env::temp_dir().join(format!("brain-content-{name}-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).expect("a scratch directory");
        dir
    }

    #[test]
    fn a_missing_directory_is_empty_rather_than_fatal() {
        let content = Content::open("this/does/not/exist").expect("no directory is fine");
        assert!(content.is_empty());
    }

    #[test]
    fn bundles_are_read_and_versioned_by_their_own_bytes() {
        let dir = scratch("versioned");
        std::fs::write(dir.join("gmat-quant.json"), br#"{"format":1}"#).unwrap();

        let content = Content::open(&dir).unwrap();
        let listed = content.list();

        assert_eq!(listed.len(), 1);
        assert_eq!(listed[0].name, "gmat-quant.json");
        assert_eq!(listed[0].bytes, 12);
        assert_eq!(listed[0].version.len(), 64, "the version is a sha256 in hex");
    }

    #[test]
    fn changing_a_byte_changes_the_version() {
        // The whole caching story rests on this. If it ever stops being true,
        // clients keep a syllabus that has been corrected underneath them.
        let dir = scratch("changed");

        std::fs::write(dir.join("a.json"), br#"{"format":1}"#).unwrap();
        let before = Content::open(&dir).unwrap().list()[0].version.clone();

        std::fs::write(dir.join("a.json"), br#"{"format":2}"#).unwrap();
        let after = Content::open(&dir).unwrap().list()[0].version.clone();

        assert_ne!(before, after);
    }

    #[test]
    fn only_json_bundles_are_served() {
        let dir = scratch("filtered");
        std::fs::write(dir.join("gmat-quant.json"), b"{}").unwrap();
        std::fs::write(dir.join("README.md"), b"# notes").unwrap();
        std::fs::write(dir.join("notes.txt"), b"secrets").unwrap();

        let content = Content::open(&dir).unwrap();
        assert_eq!(content.len(), 1);
        assert!(content.get("README.md").is_err());
    }

    #[test]
    fn a_name_that_could_escape_the_directory_is_refused() {
        let dir = scratch("traversal");
        std::fs::write(dir.join("a.json"), b"{}").unwrap();
        let content = Content::open(&dir).unwrap();

        for bad in [
            "../../../etc/passwd.json",
            "..json",
            "a/b.json",
            "a\\b.json",
            "a.json.json.json.json.json.json.json.json",
        ] {
            // Refused by the alphabet, not by a traversal check - so there is
            // nothing to forget when a new route is added.
            let refused = content.get(bad).is_err() || content.get(bad).unwrap().is_none();
            assert!(refused, "accepted {bad:?}");
        }
    }

    #[test]
    fn the_real_syllabus_loads_from_the_repo() {
        // The bytes this server would actually serve. If `content/` is moved or
        // renamed, this is what says so rather than a client getting a 404.
        let repo = concat!(env!("CARGO_MANIFEST_DIR"), "/../../content");
        let content = Content::open(repo).expect("the repo has a content directory");

        let (bundle, bytes) =
            content.get("gmat-quant.json").unwrap().expect("gmat-quant.json is there");

        assert!(bundle.bytes > 1_000, "suspiciously small syllabus");
        let parsed: serde_json::Value = serde_json::from_slice(bytes).expect("valid JSON");
        assert_eq!(parsed["format"], 1);
    }
}

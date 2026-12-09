//! The blob store.
//!
//! # Why this exists separately from the log
//!
//! The op log carries facts and has never carried bytes: `CaptureSaved` holds a
//! url, a title and a `content_hash`, not the article. That was the right call -
//! ops are two hundred bytes, must be ordered, and are pulled by cursor, while
//! a saved PDF is forty megabytes, has no order, and should be fetched once and
//! never again. Putting them in one store would make the cheap thing expensive.
//!
//! # Content addressing does the security work
//!
//! A blob is named by the SHA-256 of its own bytes, and the op that refers to it
//! already carries that hash. So a recipient hashes what arrives and compares:
//! if it matches, they are the right bytes, **regardless of who sent them or
//! whether the transport was tampered with**.
//!
//! That is what makes peer-to-peer blob transfer safe without any pairing at
//! all. Only op exchange needs an authenticated peer; blobs can come from a
//! stranger's laptop on a hotel network.
//!
//! This store enforces the same rule server-side: an upload whose bytes do not
//! hash to the name it was given is refused, so the store cannot be poisoned
//! even by an authenticated client.

use sha2::{Digest, Sha256};
use std::fs;
use std::io;
use std::path::{Path, PathBuf};

/// The largest blob accepted, in bytes.
///
/// Generous enough for a scanned past paper, small enough that one request
/// cannot exhaust memory. Uploads are read whole rather than streamed, which is
/// the honest reason for the cap.
pub const MAX_BYTES: usize = 64 * 1024 * 1024;

/// A content-addressed store on disk.
#[derive(Clone, Debug)]
pub struct Blobs {
    root: PathBuf,
}

/// What can go wrong storing or fetching bytes.
#[derive(Debug)]
pub enum BlobError {
    /// The name is not a lowercase 64-character hex string.
    NotAHash,
    /// The bytes do not hash to the name they were given.
    HashMismatch {
        /// What the caller claimed.
        claimed: String,
        /// What the bytes actually are.
        actual: String,
    },
    /// Larger than [`MAX_BYTES`].
    TooLarge {
        /// How many bytes arrived.
        bytes: usize,
    },
    /// No such blob.
    Missing,
    /// The disk said no.
    Storage(String),
}

impl std::fmt::Display for BlobError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            BlobError::NotAHash => {
                write!(f, "a blob is named by the lowercase hex sha-256 of its own bytes")
            }
            BlobError::HashMismatch { claimed, actual } => {
                write!(f, "these bytes are {actual}, not {claimed}")
            }
            BlobError::TooLarge { bytes } => {
                write!(f, "{bytes} bytes is larger than a blob may be")
            }
            BlobError::Missing => write!(f, "no such blob"),
            BlobError::Storage(why) => write!(f, "{why}"),
        }
    }
}

impl std::error::Error for BlobError {}

impl From<io::Error> for BlobError {
    fn from(error: io::Error) -> Self {
        BlobError::Storage(error.to_string())
    }
}

/// The hex SHA-256 of some bytes.
pub fn hash_of(bytes: &[u8]) -> String {
    let digest = Sha256::digest(bytes);
    let mut out = String::with_capacity(64);
    for byte in digest {
        out.push_str(&format!("{byte:02x}"));
    }
    out
}

fn is_hash(name: &str) -> bool {
    name.len() == 64 && name.bytes().all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
}

impl Blobs {
    /// Opens (and creates) a store under `root`.
    pub fn open(root: impl Into<PathBuf>) -> Result<Self, BlobError> {
        let root = root.into();
        fs::create_dir_all(&root)?;
        Ok(Self { root })
    }

    /// Two levels of fan-out, so no directory holds a million entries.
    fn path_for(&self, hash: &str) -> PathBuf {
        self.root.join(&hash[0..2]).join(&hash[2..4]).join(hash)
    }

    /// Whether these bytes are already held.
    pub fn has(&self, hash: &str) -> bool {
        is_hash(hash) && self.path_for(hash).exists()
    }

    /// Stores bytes under `claimed`, refusing anything that does not match.
    ///
    /// Returns whether the bytes were already present. Writing the same blob
    /// twice is a no-op rather than an error - two users saving the same PDF is
    /// the normal case, not a collision.
    pub fn put(&self, claimed: &str, bytes: &[u8]) -> Result<bool, BlobError> {
        if !is_hash(claimed) {
            return Err(BlobError::NotAHash);
        }
        if bytes.len() > MAX_BYTES {
            return Err(BlobError::TooLarge { bytes: bytes.len() });
        }

        let actual = hash_of(bytes);
        if actual != claimed {
            return Err(BlobError::HashMismatch { claimed: claimed.to_owned(), actual });
        }

        let path = self.path_for(claimed);
        if path.exists() {
            return Ok(true);
        }

        if let Some(parent) = path.parent() {
            fs::create_dir_all(parent)?;
        }

        // Written beside and renamed: a half-written blob that matched its name
        // by accident would be indistinguishable from a good one, and rename is
        // atomic on every filesystem we care about.
        let staging = path.with_extension("part");
        fs::write(&staging, bytes)?;
        fs::rename(&staging, &path)?;
        Ok(false)
    }

    /// Fetches bytes by hash.
    pub fn get(&self, hash: &str) -> Result<Vec<u8>, BlobError> {
        if !is_hash(hash) {
            return Err(BlobError::NotAHash);
        }
        let path: &Path = &self.path_for(hash);
        if !path.exists() {
            return Err(BlobError::Missing);
        }
        Ok(fs::read(path)?)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// A store of the test's own. Tests run on parallel threads of one
    /// process, so a directory named by the process alone was shared: each
    /// test deleted it as it started, under another test's write
    /// (`Storage("No such file or directory")`, seen on CI twice).
    fn store(test: &str) -> (Blobs, PathBuf) {
        let root =
            std::env::temp_dir().join(format!("brain-blobs-{}-{test}", std::process::id()));
        let _ = fs::remove_dir_all(&root);
        (Blobs::open(&root).expect("opens"), root)
    }

    #[test]
    fn a_blob_round_trips() {
        let (blobs, _root) = store("a_blob_round_trips");
        let bytes = b"the base rate dominates the accuracy".to_vec();
        let hash = hash_of(&bytes);

        assert!(!blobs.put(&hash, &bytes).expect("stores"), "first write is new");
        assert!(blobs.has(&hash));
        assert_eq!(blobs.get(&hash).expect("fetches"), bytes);
    }

    #[test]
    fn storing_the_same_bytes_twice_is_free() {
        let (blobs, _root) = store("storing_the_same_bytes_twice_is_free");
        let bytes = b"two users, one pdf".to_vec();
        let hash = hash_of(&bytes);

        blobs.put(&hash, &bytes).expect("stores");
        assert!(blobs.put(&hash, &bytes).expect("stores again"), "recognised, not rewritten");
    }

    #[test]
    fn bytes_that_do_not_match_their_name_are_refused() {
        // The whole security model of blob transfer in one test. If this can be
        // made to pass with mismatched bytes, a peer can poison a store.
        let (blobs, _root) = store("bytes_that_do_not_match_their_name_are_refused");
        let honest = hash_of(b"what the op says");

        match blobs.put(&honest, b"something else entirely") {
            Err(BlobError::HashMismatch { claimed, actual }) => {
                assert_eq!(claimed, honest);
                assert_ne!(actual, honest);
            }
            other => panic!("expected a hash mismatch, got {other:?}"),
        }
        assert!(!blobs.has(&honest), "nothing may be left behind");
    }

    #[test]
    fn a_name_that_is_not_a_hash_is_refused() {
        let (blobs, _root) = store("a_name_that_is_not_a_hash_is_refused");
        assert!(matches!(blobs.put("../../etc/passwd", b"x"), Err(BlobError::NotAHash)));
        assert!(matches!(blobs.get("nope"), Err(BlobError::NotAHash)));
        assert!(
            matches!(blobs.get(&"A".repeat(64)), Err(BlobError::NotAHash)),
            "hex is lowercase"
        );
    }

    #[test]
    fn a_missing_blob_says_so() {
        let (blobs, _root) = store("a_missing_blob_says_so");
        assert!(matches!(blobs.get(&hash_of(b"never stored")), Err(BlobError::Missing)));
    }
}

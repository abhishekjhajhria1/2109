//! Getting the log out of the app, and back in.
//!
//! The log is the only thing in this system that cannot be rebuilt. Every
//! projection is a disposable fold (I-2), the graph and syllabus arrive with the
//! build, and the fitted curve is derived. Lose the ops and there is nothing to
//! derive anything from. So the log needs a way out that does not depend on us
//! still existing, still being installed, or still being liked.
//!
//! # What an archive is
//!
//! One JSON object: a small envelope, then every op in order.
//!
//! ```json
//! {
//!   "app": "constellation",
//!   "format": 1,
//!   "schema": 5,
//!   "exported_at": 1756400000000,
//!   "ops": [ ... ]
//! }
//! ```
//!
//! Plain JSON rather than anything compact or encrypted, because the promise is
//! *your record of what you know, readable without our app*. A format someone
//! needs our code to open is a hostage, not a backup. It compresses to a tenth
//! of its size in any zip, which is where the size argument ends.
//!
//! # Two version numbers, on purpose
//!
//! `format` is the envelope and `schema` is the ops inside it. They move
//! independently: adding a checksum or a device name to the envelope must not
//! claim the ops changed, and a new op variant must not invalidate every
//! archive ever written. An archive from a *newer* `format` is refused
//! outright, because a build that does not know what a field means cannot know
//! whether ignoring it is safe.
//!
//! Ops from an older `schema` are not refused. They go through [`migrate`], the
//! same path a stored log takes on startup, so an archive written a year ago
//! opens in today's build. See ADR-0007 and ADR-0014.
//!
//! # Import merges, it does not replace
//!
//! Reading an archive never destroys what is already here. Every op is offered
//! to the log as a *pending* op, so the log assigns it a fresh position and
//! recognises any id it already holds (I-1). That gives three behaviours from
//! one code path:
//!
//! - into an empty log, an exact restore;
//! - into a log holding other ops, a union;
//! - the same archive twice, a no-op the second time.
//!
//! Positions are deliberately not preserved. They are local bookkeeping - the
//! server assigns its own on sync, and two devices' logs would collide on them
//! anyway. **Op ids are the identity; sequence numbers are just an order.**
//! Ops therefore arrive with their original timestamps but new positions, which
//! is the case I-13 already covers.
//!
//! See ADR-0018.

use crate::migrate::{migrate, MigrationError};
use crate::op::Op;
use crate::time::Timestamp;
use serde_json::{json, Value};
use std::error::Error;
use std::fmt;

/// The envelope version this build writes and is willing to read.
pub const FORMAT: u32 = 1;

/// Stamped into every archive so a file from another app is refused by name
/// rather than by a confusing decode failure three fields later.
pub const APP: &str = "constellation";

/// What can go wrong reading an archive.
///
/// Every variant names the file's problem rather than ours, because these are
/// shown to someone who has just tried to restore a backup and needs to know
/// whether to look for a different file or give up.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum ArchiveError {
    /// Not an object, or missing a field an archive must have.
    Malformed(String),
    /// A valid file, but not one of ours.
    NotOurs {
        /// What the file said it came from.
        app: String,
    },
    /// Written by a newer build than this one.
    FromTheFuture {
        /// The envelope version in the file.
        found: u32,
        /// The newest this build understands.
        supported: u32,
    },
    /// The envelope read, but the ops inside would not come forward.
    Ops(MigrationError),
}

impl fmt::Display for ArchiveError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            ArchiveError::Malformed(detail) => {
                write!(f, "this does not look like an archive: {detail}")
            }
            ArchiveError::NotOurs { app } => {
                write!(f, "this archive was written by {app}, not {APP}")
            }
            ArchiveError::FromTheFuture { found, supported } => write!(
                f,
                "this archive is format {found} and this build reads up to {supported} - \
                 update the app and try again"
            ),
            ArchiveError::Ops(error) => write!(f, "{error}"),
        }
    }
}

impl Error for ArchiveError {}

impl From<MigrationError> for ArchiveError {
    fn from(error: MigrationError) -> Self {
        ArchiveError::Ops(error)
    }
}

/// What an archive says about itself.
///
/// Read before a single op is touched, so a surface can show someone what they
/// are about to open - how many ops, and how old - and let them decide.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Manifest {
    /// The envelope version.
    pub format: u32,
    /// The op schema the ops were written at.
    pub schema: u32,
    /// When the archive was written.
    pub exported_at: Timestamp,
    /// How many ops it carries.
    pub ops: usize,
}

/// Packs every op into an archive.
///
/// Takes ops rather than a log so the caller decides what goes in - the whole
/// log today, and a date range or a single exam's worth later, without this
/// function needing to know about either.
pub fn write(ops: &[Op], exported_at: Timestamp) -> Value {
    json!({
        "app": APP,
        "format": FORMAT,
        "schema": crate::SCHEMA_VERSION,
        "exported_at": exported_at.as_millis(),
        "ops": ops,
    })
}

/// Reads an archive, bringing its ops forward to this build's schema.
///
/// Refuses the whole file rather than salvaging part of it. A half-imported
/// backup is worse than a refused one: the user believes they have their data
/// back and finds out otherwise months later.
pub fn read(payload: &Value) -> Result<(Manifest, Vec<Op>), ArchiveError> {
    let object = payload
        .as_object()
        .ok_or_else(|| ArchiveError::Malformed("the file is not a JSON object".into()))?;

    let app = object
        .get("app")
        .and_then(Value::as_str)
        .ok_or_else(|| ArchiveError::Malformed("no 'app' field".into()))?;
    if app != APP {
        return Err(ArchiveError::NotOurs { app: app.to_string() });
    }

    let format = object
        .get("format")
        .and_then(Value::as_u64)
        .ok_or_else(|| ArchiveError::Malformed("no 'format' version".into()))?
        as u32;
    if format > FORMAT {
        return Err(ArchiveError::FromTheFuture { found: format, supported: FORMAT });
    }

    let schema = object
        .get("schema")
        .and_then(Value::as_u64)
        .ok_or_else(|| ArchiveError::Malformed("no 'schema' version".into()))?
        as u32;

    let exported_at = object
        .get("exported_at")
        .and_then(Value::as_i64)
        .ok_or_else(|| ArchiveError::Malformed("no 'exported_at' timestamp".into()))?;

    let ops_value =
        object.get("ops").ok_or_else(|| ArchiveError::Malformed("no 'ops' array".into()))?;

    // The ops stay untyped until here so that an archive written at an older
    // schema can be migrated rather than failing to decode. Same path a stored
    // log takes on startup, so there is one migration story and not two.
    let ops = migrate(schema, ops_value)?;

    let manifest = Manifest {
        format,
        schema,
        exported_at: Timestamp::from_millis(exported_at),
        ops: ops.len(),
    };

    Ok((manifest, ops))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{CaptureId, OpId, Seq};
    use crate::op::{CaptureKind, OpKind, PendingOp};

    fn op(n: u64) -> Op {
        PendingOp::new(
            OpId::new(format!("op-{n}")),
            Timestamp::from_millis(n as i64 * 1_000),
            OpKind::CaptureSaved {
                capture: CaptureId::new(format!("cap-{n}")),
                url: format!("https://example.test/{n}"),
                title: format!("Item {n}"),
                kind: CaptureKind::Article,
                content_hash: format!("hash-{n}"),
                words: 400,
                seconds: None,
            },
        )
        .commit(Seq::new(n))
    }

    #[test]
    fn what_goes_out_comes_back() {
        let ops: Vec<Op> = (1..=3).map(op).collect();
        let archive = write(&ops, Timestamp::from_millis(9_000));

        let (manifest, back) = read(&archive).expect("reads");
        assert_eq!(manifest.format, FORMAT);
        assert_eq!(manifest.schema, crate::SCHEMA_VERSION);
        assert_eq!(manifest.exported_at.as_millis(), 9_000);
        assert_eq!(manifest.ops, 3);
        assert_eq!(back, ops, "every op survived the round trip unchanged");
    }

    #[test]
    fn an_archive_is_readable_without_our_code() {
        // The whole promise of the format. If this test needs anything from
        // this crate to make sense of the file, the promise is broken.
        let archive = write(&[op(1)], Timestamp::from_millis(0));
        let text = serde_json::to_string(&archive).expect("encodes");
        let plain: Value = serde_json::from_str(&text).expect("is ordinary JSON");

        assert_eq!(plain["app"], APP);
        assert_eq!(plain["ops"][0]["kind"]["op"], "capture_saved");
        assert_eq!(plain["ops"][0]["kind"]["title"], "Item 1");
    }

    #[test]
    fn an_older_schema_is_brought_forward_rather_than_refused() {
        // A v1 archive: capture_saved with no word count. Someone's backup from
        // before we counted words must still open.
        let old = json!({
            "app": APP,
            "format": 1,
            "schema": 1,
            "exported_at": 0,
            "ops": [{
                "id": "op-1", "seq": 1, "at": 0,
                "kind": {
                    "op": "capture_saved", "capture": "cap-1",
                    "url": "https://example.test/1", "title": "Old",
                    "kind": "article", "content_hash": "hash-1"
                }
            }]
        });

        let (manifest, ops) = read(&old).expect("migrates on the way in");
        assert_eq!(manifest.schema, 1, "the manifest reports what the file said");
        assert_eq!(ops.len(), 1);
        match &ops[0].kind {
            OpKind::CaptureSaved { words, .. } => {
                assert_eq!(*words, 0, "unmeasured, not invented")
            }
            other => panic!("wrong op: {other:?}"),
        }
    }

    #[test]
    fn an_archive_from_a_newer_build_is_refused_by_name() {
        let future = json!({
            "app": APP, "format": FORMAT + 1, "schema": 1,
            "exported_at": 0, "ops": []
        });

        let error = read(&future).expect_err("refuses");
        assert_eq!(error, ArchiveError::FromTheFuture { found: FORMAT + 1, supported: FORMAT });
        assert!(error.to_string().contains("update the app"), "got {error}");
    }

    #[test]
    fn someone_elses_export_is_refused_before_any_op_is_read() {
        let theirs = json!({
            "app": "notion", "format": 1, "schema": 1,
            "exported_at": 0, "ops": [{"total": "nonsense"}]
        });

        match read(&theirs) {
            Err(ArchiveError::NotOurs { app }) => assert_eq!(app, "notion"),
            other => panic!("expected a refusal naming the app, got {other:?}"),
        }
    }

    #[test]
    fn every_missing_envelope_field_is_refused_by_name() {
        // Not pedantry: these are the messages someone reads at the worst
        // possible moment, so each one has to say which field is missing.
        let full = write(&[op(1)], Timestamp::from_millis(0));

        for field in ["app", "format", "schema", "exported_at", "ops"] {
            let mut broken = full.clone();
            broken.as_object_mut().expect("object").remove(field);

            let error = read(&broken).expect_err("refuses a missing {field}");
            assert!(
                error.to_string().contains(field),
                "the error for a missing '{field}' must name it: {error}"
            );
        }
    }

    #[test]
    fn a_file_that_is_not_json_at_all_is_refused_calmly() {
        let error = read(&json!("just a string")).expect_err("refuses");
        assert!(error.to_string().contains("not a JSON object"), "got {error}");
    }

    #[test]
    fn one_bad_op_refuses_the_whole_archive() {
        let half_good = json!({
            "app": APP, "format": 1, "schema": crate::SCHEMA_VERSION,
            "exported_at": 0,
            "ops": [
                {"id": "op-1", "seq": 1, "at": 0, "kind": {"op": "session_started"}},
                {"id": "op-2", "seq": 2, "at": 1, "kind": {"op": "no_such_op"}}
            ]
        });

        assert!(
            matches!(read(&half_good), Err(ArchiveError::Ops(_))),
            "a partial restore is worse than a refused one"
        );
    }
}

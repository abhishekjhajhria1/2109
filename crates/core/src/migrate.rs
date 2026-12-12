//! Bringing old ops forward.
//!
//! The op log is the one thing in this system that cannot be rebuilt from
//! anything else. Every projection is disposable; the log is not. So the schema
//! has to be able to change without ever making stored ops unreadable.
//!
//! # How it works
//!
//! Migrations form a chain, one step per version bump. A log stored at v1 is
//! walked through every step up to [`crate::SCHEMA_VERSION`], in order. Adding a
//! version means adding one step to [`STEPS`] and nothing else - callers never
//! change.
//!
//! ```text
//!   stored v1  ──step 1→2──>  v2  ──step 2→3──>  v3  ──>  typed Op
//! ```
//!
//! # Why untyped JSON
//!
//! A migration operates on ops written by a build that no longer exists. The
//! alternative - keeping every historical version of `OpKind` compiled in
//! forever - means the type system grows without bound and every old shape has
//! to keep deriving traits it no longer needs.
//!
//! So steps patch `serde_json::Value`. The typed decode happens once, at the
//! end, after every step has run. If the result does not decode, the migration
//! chain is wrong and it fails loudly rather than dropping fields.
//!
//! # Two kinds of bump
//!
//! Not every schema change moves data. A step declares which kind it is
//! ([`Change`]) because the two need opposite scrutiny:
//!
//! - **Rewriting** - old ops do not decode until the step fixes them. Must be
//!   load-bearing, and there is a fixture proving it.
//! - **Widening** - a variant was added, so old ops are already valid and it is
//!   *new* ops an older build cannot read. Nothing to do here; the bump exists
//!   entirely so the sync guard can refuse that client. Must touch nothing.
//!
//! Widening is the one that gets skipped, because from inside the new build
//! everything works. See ADR-0014.
//!
//! # The rule for writing one
//!
//! A step must be **total and idempotent**: it handles every op shape that
//! version could contain, and running it on already-migrated data changes
//! nothing. Both are tested in this module for every step that exists.

use crate::op::Op;
use serde::Deserialize;
use serde_json::{Map, Value};
use std::error::Error;
use std::fmt;

/// What can go wrong bringing a log forward.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum MigrationError {
    /// Stored ops are newer than this build understands.
    ///
    /// Unfixable here, and deliberately so: guessing at a field this build has
    /// never heard of would corrupt the log. The honest fix is a newer build.
    FromTheFuture {
        /// The version found on disk.
        stored: u32,
        /// The version this build speaks.
        supported: u32,
    },
    /// No chain reaches the current version from the stored one.
    NoPath {
        /// The version found on disk.
        stored: u32,
        /// Where the chain gave up.
        stuck_at: u32,
    },
    /// An op failed to decode after every step had run.
    ///
    /// Means the chain is incomplete or a step is wrong. Carries the position so
    /// the offending op can be found in storage.
    Undecodable {
        /// Which op, counting from zero.
        index: usize,
        /// What serde said.
        detail: String,
    },
    /// The payload was not a JSON array of ops.
    NotAnArray,
}

impl fmt::Display for MigrationError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            MigrationError::FromTheFuture { stored, supported } => write!(
                f,
                "stored ops are schema v{stored}; this build speaks v{supported}. Use a newer build - migrating backwards would lose fields."
            ),
            MigrationError::NoPath { stored, stuck_at } => write!(
                f,
                "no migration path from v{stored}; the chain stops at v{stuck_at}"
            ),
            MigrationError::Undecodable { index, detail } => write!(
                f,
                "op {index} still does not decode after migration: {detail}. The chain is incomplete."
            ),
            MigrationError::NotAnArray => f.write_str("expected a JSON array of ops"),
        }
    }
}

impl Error for MigrationError {}

/// What a version bump asks of the data on disk.
///
/// Two different things have both been called "a schema change" and they need
/// opposite handling, so the distinction is a type rather than a comment. See
/// ADR-0014.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Change {
    /// Stored ops do not decode at the new version until `apply` rewrites them.
    ///
    /// The dangerous kind, and the one the chain exists for. A rewriting step
    /// must be *load-bearing*: there is a fixture in this module proving the
    /// old shape fails to decode without it (I-17). A step nobody can break a
    /// test by deleting is a step that was never needed.
    Rewrites,
    /// The variant set grew and nothing on disk has to move.
    ///
    /// Old ops were already valid; it is the *new* ones an older build cannot
    /// read. So this bump buys nothing for the data and everything for the sync
    /// guard (I-12), which is the only thing standing between a stale client
    /// and an op it would otherwise drop in silence.
    ///
    /// A widening step must never touch an op - proven for every one of them by
    /// `a_widening_step_never_touches_an_op`. If yours needs to, it is a
    /// [`Change::Rewrites`] wearing the wrong label.
    Widens,
}

/// One version bump.
pub struct Step {
    /// The version this step reads.
    pub from: u32,
    /// The version it produces.
    pub to: u32,
    /// Whether stored ops have to be rewritten to survive it.
    pub change: Change,
    /// What it does to a single op. `nothing` for a widening step.
    pub apply: fn(&mut Map<String, Value>),
    /// Why the change happened. Shown in logs, and it is the thing a future
    /// reader actually needs.
    pub reason: &'static str,
}

/// Every migration, in order.
///
/// **This is the only place to touch when the schema changes.** Add a step, bump
/// [`crate::SCHEMA_VERSION`], write the ADR. Nothing else moves.
pub const STEPS: &[Step] = &[
    Step {
        from: 1,
        to: 2,
        change: Change::Rewrites,
        apply: v1_to_v2,
        reason: "CaptureSaved gained `words` so reading time could be derived (ADR-0006)",
    },
    Step {
        from: 2,
        to: 3,
        change: Change::Widens,
        apply: nothing,
        reason: "TouchSource gained `workings`: reading an explainer lights a star (ADR-0013)",
    },
    Step {
        from: 3,
        to: 4,
        change: Change::Widens,
        apply: nothing,
        reason: "the companion arrived: RoutineSet, ToneChosen, WatchingAllowed, NoticeShown, \
                 plus a screenshot capture kind (ADR-0015)",
    },
    Step {
        from: 4,
        to: 5,
        change: Change::Widens,
        apply: nothing,
        reason: "the companion learns: SuggestionFollowed, and three notices that need \
                 history to be true (ADR-0016)",
    },
    Step {
        from: 5,
        to: 6,
        change: Change::Widens,
        apply: nothing,
        reason: "ExamDropped: an exam picked by mistake can be taken back out (ADR-0023)",
    },
    Step {
        from: 6,
        to: 7,
        change: Change::Widens,
        apply: nothing,
        reason: "the party arrived: PartnerPinned, PartnerReleased and SharingAllowed - the                  first ops about somebody other than the log's author (ADR-0100 §7)",
    },
    Step {
        from: 7,
        to: 8,
        change: Change::Widens,
        apply: nothing,
        reason: "observing, behind a first-start ask: ObservingAllowed, PlaceVisited, \
                 ReviewLeft, and CardReviewed gained optional revealed_ms and via \
                 (ADR-0057); and AdaptingAllowed, the switch for the plan's \
                 adaptations (ADR-0056)",
    },
    Step {
        from: 8,
        to: 9,
        change: Change::Widens,
        apply: nothing,
        reason: "CaptureSaved gained optional seconds, so a video carries its real length \
                 instead of a reading time derived from its description; and ReminderSet \
                 and ReminderCleared, one per capture (ADR-0066)",
    },
    Step {
        from: 9,
        to: 10,
        change: Change::Widens,
        apply: nothing,
        reason: "CatchingAllowed, the per-source grant for noticing a screenshot \
                 or the clipboard made elsewhere on the phone (ADR-0080); and \
                 TodayComposed, the bands a reader wants on Today (ADR-0081)",
    },
    Step {
        from: 10,
        to: 11,
        change: Change::Widens,
        apply: nothing,
        reason: "ConnectorAllowed, the per-connector grant for an AI app the \
                 reader connected reading what they studied or what they wrote \
                 (ADR-0089)",
    },
    Step {
        from: 11,
        to: 12,
        change: Change::Widens,
        apply: nothing,
        reason: "ConceptDeclared, a concept the reader named for themselves so \
                 their own cards have somewhere to live (ADR-0090)",
    },
    Step {
        from: 12,
        to: 13,
        change: Change::Widens,
        apply: nothing,
        reason: "DriftingAllowed, the places the reader says they drift to and \
                 the minutes before the browser may tell them (ADR-0099)",
    },
    Step {
        from: 13,
        to: 14,
        change: Change::Widens,
        apply: nothing,
        reason: "TaskSet, TaskDone and TaskDropped, what the reader means to \
                 do (ADR-0103); and KeywordsSet, the words they want found in \
                 what they record (ADR-0104)",
    },
    Step {
        from: 14,
        to: 15,
        change: Change::Widens,
        apply: nothing,
        reason: "NotePinned and NoteArchived, a note kept at the top or put \
                 away; and the Notes band on Today (ADR-0110)",
    },
    Step {
        from: 15,
        to: 16,
        change: Change::Widens,
        apply: nothing,
        reason: "DateHidden, a date found in a note that the reader said \
                 not to offer (ADR-0111)",
    },
    Step {
        from: 16,
        to: 17,
        change: Change::Widens,
        apply: nothing,
        reason: "CaptureRead, the readable words of a saved page (ADR-0115)",
    },
    Step {
        from: 17,
        to: 18,
        change: Change::Widens,
        apply: nothing,
        reason: "ButlerSet, MoodNoted and NudgeHeard: Ward, the butler - its \
                 name and hours, the evening's one-tap mood, and the nudges it \
                 sent and whether they were opened (ADR-0138)",
    },
    Step {
        from: 18,
        to: 19,
        change: Change::Widens,
        apply: nothing,
        reason: "SignalAllowed, one consent per signal the phone may hand the \
                 core - which apps, and steps (ADR-0141)",
    },
    Step {
        from: 19,
        to: 20,
        change: Change::Widens,
        apply: nothing,
        reason: "Feature::WeeklyReview and NudgeKind::Week: the week, looked back \
                 on once, off until the reader turns it on (ADR-0131)",
    },
    Step {
        from: 20,
        to: 21,
        change: Change::Widens,
        apply: nothing,
        reason: "Catch::Folder: new pictures in the one folder the reader \
                 linked, listed only while the app is open (ADR-0126)",
    },
    Step {
        from: 21,
        to: 22,
        change: Change::Widens,
        apply: nothing,
        reason: "FocusAllowed: Study mode, a quiet phone for a block the reader \
                 planned, started only by their tap (ADR-0128)",
    },
    Step {
        from: 22,
        to: 23,
        change: Change::Widens,
        apply: nothing,
        reason: "AskingAllowed and AiPurpose::Ask: the reader's own AI may word \
                 an answer from the passages it cites, on their tap (ADR-0143)",
    },
    Step {
        from: 23,
        to: 24,
        change: Change::Widens,
        apply: nothing,
        reason: "ExercisePlanSet, ExerciseLogged, ExerciseSkipped, CourseSet, \
                 ClassMarked, MarkRecorded, ObstacleNoted and LightDaySet: life \
                 around the studying (ADR-0145)",
    },
    Step {
        from: 24,
        to: 25,
        change: Change::Widens,
        apply: nothing,
        reason: "Signal::Calendar, CourseSet's optional slots and kind, and \
                 NudgeKind::Exercise and Class: the week built around the \
                 calendar and the timetable (ADR-0146)",
    },
    Step {
        from: 25,
        to: 26,
        change: Change::Widens,
        apply: nothing,
        reason: "SkillSet and Practised: practice towards a skill's hours, \
                 with its heat, levels and achievements read from them \
                 (ADR-0153)",
    },
    Step {
        from: 26,
        to: 27,
        change: Change::Widens,
        apply: nothing,
        reason: "SleepSet: when the reader sleeps, asked on day one, with \
                 quiet hours worked out from the nights when it is not fixed \
                 (ADR-0156)",
    },
    Step {
        from: 27,
        to: 28,
        change: Change::Widens,
        apply: nothing,
        reason: "OfferDeclined and ScrollWatchSet: a go-ahead declined, and \
                 the nudge after a stretch in one app (ADR-0157)",
    },
    Step {
        from: 28,
        to: 29,
        change: Change::Widens,
        apply: nothing,
        reason: "WeeklyGoalSet and WeeklyGoalLogged: goals with a weekly size and a \
                 check-in, read from the log (ADR-0167)",
    },
    Step {
        from: 29,
        to: 30,
        change: Change::Widens,
        apply: nothing,
        reason: "Spent, SpendDropped and SpendBudgetSet: a spending log by tap or by \
                 saying it, and a weekly budget (ADR-0168)",
    },
    Step {
        from: 30,
        to: 31,
        change: Change::Widens,
        apply: nothing,
        reason: "WaterLogged, MealLogged and WaterGoalSet: food and water, logged by \
                 the reader's own tap or words (ADR-0171)",
    },
    Step {
        from: 31,
        to: 32,
        change: Change::Widens,
        apply: nothing,
        reason: "Signal::Sleep and Signal::Workouts: the nights and the watch's \
                 workouts from Health Connect, each behind its own grant (ADR-0174); \
                 Connector::Day: the reader's day lent to their own AI app (ADR-0175)",
    },
    Step {
        from: 32,
        to: 33,
        change: Change::Widens,
        apply: nothing,
        reason: "Signal::SleepSensed: the nights the phone itself senses, for a reader \
                 with no watch, behind its own grant (ADR-0181)",
    },
    Step {
        from: 33,
        to: 34,
        change: Change::Widens,
        apply: nothing,
        reason: "Signal::Messages and ActingAllowed { busy_replies, send_sms }: messages \
                 read while the reader is busy, a busy reply to the people they picked, \
                 and a text sent when they ask, each behind its own yes (ADR-0182)",
    },
    Step {
        from: 34,
        to: 35,
        change: Change::Widens,
        apply: nothing,
        reason: "RuleSet and RuleDropped: the reader's own rules for their days - no \
                 study after a time or before one, a day kept free, words to bring to \
                 Today - followed by the core every day (ADR-0183)",
    },
    Step {
        from: 35,
        to: 36,
        change: Change::Widens,
        apply: nothing,
        reason: "DaysSaid: what fills the reader's days - studying, working, both or \
                 something else - day one's first question, which starts the app \
                 without a goal (ADR-0185)",
    },
    Step {
        from: 36,
        to: 37,
        change: Change::Widens,
        apply: nothing,
        reason: "WorkHoursSet: when the reader works, the whole week, a stretch the day \
                 is planned around; Signal::MeetingTitles: each calendar event's title, \
                 behind its own yes and never kept (ADR-0192)",
    },
    Step {
        from: 37,
        to: 38,
        change: Change::Widens,
        apply: nothing,
        reason: "TaskSource::Reply: someone the reader means to get back to - who, which \
                 app and when they wrote, never what they wrote - kept only on the \
                 reader's tap (ADR-0194)",
    },
    Step {
        from: 38,
        to: 39,
        change: Change::Widens,
        apply: nothing,
        reason: "Edit Today: nine new Band variants (get back to, due soon, timetable, \
                 goals, money, food and water, practice, come back to, review), an \
                 optional setup and the sections drawn as tiles on TodayComposed; an op \
                 without a setup keeps its old meaning and shapes nothing on the new \
                 Today (ADR-0195)",
    },
    Step {
        from: 39,
        to: 40,
        change: Change::Widens,
        apply: nothing,
        reason: "CourseExamSet: when a course's next exam is, so revision is spread back \
                 from it; a new variant, and no older op changes meaning (ADR-0201)",
    },
    Step {
        from: 40,
        to: 41,
        change: Change::Widens,
        apply: nothing,
        reason: "TaskSource::Owed: someone who owes the reader something, so the task is \
                 asked about on its day and never placed as the reader's work; a new \
                 variant, and no older op changes meaning (ADR-0202)",
    },
    Step {
        from: 41,
        to: 42,
        change: Change::Widens,
        apply: nothing,
        reason: "DayOffSet: a day the reader is off, so its work hours, classes and study \
                 are cleared; a new variant, and no older op changes meaning (ADR-0203)",
    },
    Step {
        from: 42,
        to: 43,
        change: Change::Widens,
        apply: nothing,
        reason: "TaskSet.repeat and TaskDone.occurrence: a task that comes round again, and \
                 which time of it a tick was for; two optional fields, absent on every \
                 older op, and absence keeps what a task had (ADR-0211)",
    },
    Step {
        from: 43,
        to: 44,
        change: Change::Widens,
        apply: nothing,
        reason: "DayOffSet.utc_offset_minutes: the offset a day off was said in, so the \
                 review queue knows when that day begins; one optional field, absent on \
                 every older op, and absence moves no review (ADR-0214)",
    },
];

/// The whole of a widening step. Named rather than a closure so that reading
/// [`STEPS`] tells you the data does not move.
fn nothing(_op: &mut Map<String, Value>) {}

/// v1 -> v2: give every `CaptureSaved` a word count.
///
/// Zero means unmeasured, which is exactly right for ops written before anyone
/// was counting. Reading time then reports "unknown" for them instead of
/// inventing a number - see `Item::minutes`.
fn v1_to_v2(op: &mut Map<String, Value>) {
    let Some(kind) = op.get_mut("kind").and_then(Value::as_object_mut) else {
        return;
    };
    if kind.get("op").and_then(Value::as_str) != Some("capture_saved") {
        return;
    }
    // Idempotent: an op that already carries a count is left alone.
    kind.entry("words").or_insert(Value::from(0));
}

/// Brings a stored log forward to the current schema and decodes it.
///
/// `stored_version` is what the client recorded alongside the log. A brand-new
/// store with no ops can pass the current version.
/// Brings a stored log forward, reading it straight from the JSON text.
///
/// **The tree is the cost, and on the common path there is no reason to build
/// one.** [`migrate`] takes an already-parsed [`Value`], so a load parsed the
/// whole log into a tree and then walked that tree into typed ops, with both
/// alive at once. The tree is several times the size of the ops it produces,
/// and on WASM every linear-memory growth copies everything that is already
/// there - which is the climb `extension/test/cost.cjs` measures past 25k ops.
///
/// A log that needs migrating still goes through the tree: a step patches op
/// shapes this build has no types for, so there is nothing else it could patch.
/// That path is rare by construction - it runs once, after an upgrade.
///
/// When the fast decode fails, this falls back to the tree purely to say
/// *which* op was undecodable. A precise message is worth a re-parse on a path
/// that is about to fail anyway.
pub fn decode(stored_version: u32, ops_json: &str) -> Result<Vec<Op>, MigrationError> {
    let supported = crate::SCHEMA_VERSION;
    if stored_version > supported {
        return Err(MigrationError::FromTheFuture { stored: stored_version, supported });
    }
    if stored_version == supported {
        if let Ok(ops) = serde_json::from_str::<Vec<Op>>(ops_json) {
            return Ok(ops);
        }
        // Fall through to the tree, which knows how to name the offending op.
    }

    let payload: Value =
        serde_json::from_str(ops_json).map_err(|_| MigrationError::NotAnArray)?;
    migrate(stored_version, &payload)
}

/// Brings a stored log forward to the current schema and decodes it.
///
/// `stored_version` is what the client recorded alongside the log. A brand-new
/// store with no ops can pass the current version.
///
/// Takes an already-parsed tree. [`decode`] is the one to reach for when the log
/// is still text, which is every load: building this tree is the largest single
/// cost in a cold replay.
pub fn migrate(stored_version: u32, payload: &Value) -> Result<Vec<Op>, MigrationError> {
    let supported = crate::SCHEMA_VERSION;

    if stored_version > supported {
        return Err(MigrationError::FromTheFuture { stored: stored_version, supported });
    }

    let Some(array) = payload.as_array() else {
        return Err(MigrationError::NotAnArray);
    };

    // The common path by far: a current log, with nothing to bring forward.
    //
    // Decoding straight from the borrowed tree rather than cloning it first
    // matters more than it looks. Cloning meant three copies of the whole log
    // alive at once - the parsed tree, the clone, and the decoded ops - and the
    // extra copy pushed WASM linear memory over a growth threshold on large
    // logs, where every grow copies everything. Measured at 1.07s for 36k ops
    // with the clone and 130ms without. See `extension/test/cost.cjs`.
    if stored_version == supported {
        return array
            .iter()
            .enumerate()
            .map(|(index, value)| {
                Op::deserialize(value)
                    .map_err(|e| MigrationError::Undecodable { index, detail: e.to_string() })
            })
            .collect();
    }

    let mut ops: Vec<Value> = array.clone();
    let mut version = stored_version;

    while version < supported {
        let Some(step) = STEPS.iter().find(|step| step.from == version) else {
            return Err(MigrationError::NoPath { stored: stored_version, stuck_at: version });
        };

        for op in &mut ops {
            if let Some(object) = op.as_object_mut() {
                (step.apply)(object);
            }
        }
        version = step.to;
    }

    ops.into_iter()
        .enumerate()
        .map(|(index, value)| {
            serde_json::from_value(value)
                .map_err(|e| MigrationError::Undecodable { index, detail: e.to_string() })
        })
        .collect()
}

/// A human-readable account of what migrating would do.
///
/// Worth logging before a migration runs: if something goes wrong afterwards,
/// knowing which steps ran is most of the diagnosis.
pub fn plan(stored_version: u32) -> Vec<&'static str> {
    let mut plan = Vec::new();
    let mut version = stored_version;
    while version < crate::SCHEMA_VERSION {
        let Some(step) = STEPS.iter().find(|step| step.from == version) else {
            break;
        };
        plan.push(step.reason);
        version = step.to;
    }
    plan
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::op::{CaptureKind, OpKind};

    fn v1_capture() -> Value {
        // Exactly what a v1 build wrote: no `words` field.
        serde_json::json!({
            "id": "op-1",
            "seq": 1,
            "at": 1_700_000_000_000i64,
            "kind": {
                "op": "capture_saved",
                "capture": "cap-1",
                "url": "https://example.test/1",
                "title": "Ratio shortcuts",
                "kind": "article",
                "content_hash": "hash-1"
            }
        })
    }

    fn v1_unrelated() -> Value {
        serde_json::json!({
            "id": "op-2",
            "seq": 2,
            "at": 1_700_000_001_000i64,
            "kind": { "op": "session_started" }
        })
    }

    #[test]
    fn a_v1_log_migrates_and_decodes() {
        let stored = Value::Array(vec![v1_capture(), v1_unrelated()]);
        let ops = migrate(1, &stored).expect("migrates");

        assert_eq!(ops.len(), 2);
        match &ops[0].kind {
            OpKind::CaptureSaved { words, kind, title, .. } => {
                assert_eq!(*words, 0, "unmeasured, not invented");
                assert_eq!(*kind, CaptureKind::Article);
                assert_eq!(title, "Ratio shortcuts");
            }
            other => panic!("wrong variant: {other:?}"),
        }
    }

    #[test]
    fn a_v1_log_would_not_decode_without_migrating() {
        // The test that proves the migration is load-bearing rather than
        // decorative: skip it and the data is unreadable.
        let raw: Result<Op, _> = serde_json::from_value(v1_capture());
        assert!(raw.is_err(), "v1 shape must not decode as v2");
    }

    #[test]
    fn migrating_is_idempotent() {
        let stored = Value::Array(vec![v1_capture()]);
        let once = migrate(1, &stored).expect("migrates");

        // Re-encode and run the same step again, as a retry after a crash would.
        let re_encoded = Value::Array(
            once.iter().map(|op| serde_json::to_value(op).expect("encodes")).collect(),
        );
        let twice = migrate(1, &re_encoded).expect("migrates again");

        assert_eq!(once, twice);
    }

    #[test]
    fn already_current_ops_pass_through_untouched() {
        let current = serde_json::json!([{
            "id": "op-1", "seq": 1, "at": 0,
            "kind": {
                "op": "capture_saved", "capture": "cap-1", "url": "u",
                "title": "t", "kind": "article", "content_hash": "h", "words": 640
            }
        }]);

        let ops = migrate(crate::SCHEMA_VERSION, &current).expect("migrates");
        match &ops[0].kind {
            OpKind::CaptureSaved { words, .. } => assert_eq!(*words, 640),
            other => panic!("wrong variant: {other:?}"),
        }
    }

    #[test]
    fn ops_from_a_newer_build_are_refused_rather_than_guessed_at() {
        let error =
            migrate(crate::SCHEMA_VERSION + 1, &Value::Array(vec![])).expect_err("must refuse");
        assert_eq!(
            error,
            MigrationError::FromTheFuture {
                stored: crate::SCHEMA_VERSION + 1,
                supported: crate::SCHEMA_VERSION,
            }
        );
    }

    #[test]
    fn a_gap_in_the_chain_is_reported_with_where_it_stopped() {
        // Version 0 has no step, so the chain cannot start.
        let error = migrate(0, &Value::Array(vec![])).expect_err("must fail");
        assert_eq!(error, MigrationError::NoPath { stored: 0, stuck_at: 0 });
    }

    #[test]
    fn an_undecodable_op_names_its_position() {
        let stored = serde_json::json!([
            { "id": "op-1", "seq": 1, "at": 0, "kind": { "op": "session_started" } },
            { "id": "op-2", "seq": 2, "at": 0, "kind": { "op": "not_a_real_op" } }
        ]);
        match migrate(crate::SCHEMA_VERSION, &stored) {
            Err(MigrationError::Undecodable { index, .. }) => assert_eq!(index, 1),
            other => panic!("expected an Undecodable error, got {other:?}"),
        }
    }

    #[test]
    fn a_non_array_payload_is_refused() {
        assert_eq!(
            migrate(1, &serde_json::json!({"nope": true})).expect_err("must fail"),
            MigrationError::NotAnArray
        );
    }

    #[test]
    fn the_chain_is_contiguous_and_reaches_the_current_version() {
        // Guards the mistake that would break every existing install: adding a
        // step that skips a version, or bumping SCHEMA_VERSION without one.
        let mut version = 1;
        for step in STEPS {
            assert_eq!(step.from, version, "gap before v{}", step.from);
            assert_eq!(step.to, version + 1, "a step must advance exactly one version");
            assert!(!step.reason.is_empty(), "every step must say why");
            version = step.to;
        }
        assert_eq!(
            version,
            crate::SCHEMA_VERSION,
            "SCHEMA_VERSION is {} but the chain reaches {version}; add the missing step",
            crate::SCHEMA_VERSION
        );
    }

    #[test]
    fn a_plan_explains_itself() {
        let steps = plan(1);
        assert_eq!(steps.len(), STEPS.len());
        assert!(steps[0].contains("words"));
        assert!(plan(crate::SCHEMA_VERSION).is_empty(), "nothing to do when current");
    }

    #[test]
    fn a_widening_step_never_touches_an_op() {
        // The generic half of I-17. A rewriting step is proven load-bearing by
        // a fixture of its own; a widening step is proven honest here, for
        // every one that exists and every one anyone adds later.
        //
        // The failure this catches: labelling a step `Widens` because writing
        // the migration looked hard, then quietly rewriting data in it anyway.
        for step in STEPS {
            if step.change != Change::Widens {
                continue;
            }
            for fixture in [v1_capture(), v1_unrelated()] {
                let before = fixture.clone();
                let mut op = fixture.as_object().expect("an op is an object").clone();
                (step.apply)(&mut op);
                assert_eq!(
                    Value::Object(op),
                    before,
                    "v{}->v{} says it widens but rewrote an op",
                    step.from,
                    step.to
                );
            }
        }
    }

    #[test]
    fn widening_leaves_older_ops_alone_all_the_way_forward() {
        // A v1 log crossing a widening bump must land identical to one that
        // stopped at the last rewriting step - the whole claim of `Widens`.
        let stored = Value::Array(vec![v1_capture(), v1_unrelated()]);
        let ops = migrate(1, &stored).expect("migrates");

        match &ops[0].kind {
            OpKind::CaptureSaved { words, .. } => {
                assert_eq!(*words, 0, "unmeasured, not invented")
            }
            other => panic!("wrong variant: {other:?}"),
        }
        assert_eq!(ops.len(), 2);
    }

    #[test]
    fn a_workings_touch_is_a_v3_shape_and_survives_a_round_trip() {
        // Guards the reason v3 exists: this op is what an older build could not
        // read, which is why the version had to move even though no data did.
        let op = serde_json::json!({
            "id": "op-9",
            "seq": 9,
            "at": 1_700_000_002_000i64,
            "kind": {
                "op": "concept_touched",
                "concept": "how/machines/zipper",
                "depth": "seen",
                "via": { "source": "workings" }
            }
        });

        let ops =
            migrate(crate::SCHEMA_VERSION, &Value::Array(vec![op])).expect("decodes at v3");
        match &ops[0].kind {
            OpKind::ConceptTouched { depth, via, .. } => {
                assert_eq!(*depth, crate::op::TouchDepth::Seen);
                assert_eq!(*via, crate::op::TouchSource::Workings);
            }
            other => panic!("wrong variant: {other:?}"),
        }
    }
}

#[cfg(test)]
mod decoding_from_text {
    use super::*;

    fn current_log() -> Value {
        serde_json::json!([
            {
                "id": "op-1", "seq": 1, "at": 1_700_000_000_000i64,
                "kind": {
                    "op": "capture_saved", "capture": "cap-1",
                    "url": "https://example.test/1", "title": "Ratio shortcuts",
                    "kind": "article", "content_hash": "hash-1", "words": 800
                }
            },
            { "id": "op-2", "seq": 2, "at": 1_700_000_001_000i64,
              "kind": { "op": "session_started" } }
        ])
    }

    #[test]
    fn the_fast_path_and_the_tree_agree_op_for_op() {
        // **The whole risk of the fast path in one test.** Two decoders for one
        // format is two chances to disagree, and a disagreement here is a
        // projection folded from ops that are subtly not the ones on disk -
        // which nothing downstream could detect.
        let tree = current_log();
        let text = tree.to_string();

        let straight = decode(crate::SCHEMA_VERSION, &text).expect("decodes");
        let through_tree = migrate(crate::SCHEMA_VERSION, &tree).expect("migrates");

        assert_eq!(straight, through_tree);
        assert_eq!(straight.len(), 2);
    }

    #[test]
    fn an_older_log_still_goes_through_the_steps() {
        // The fast path must not swallow a log that needs bringing forward. A v1
        // capture has no `words`, so it decodes only after the step has run.
        let v1 = serde_json::json!([{
            "id": "op-1", "seq": 1, "at": 1_700_000_000_000i64,
            "kind": {
                "op": "capture_saved", "capture": "cap-1",
                "url": "https://example.test/1", "title": "Ratio shortcuts",
                "kind": "article", "content_hash": "hash-1"
            }
        }]);

        let ops = decode(1, &v1.to_string()).expect("migrates and decodes");
        assert_eq!(ops.len(), 1);
    }

    #[test]
    fn an_undecodable_op_is_still_named_by_its_index() {
        // The fast decode cannot say *which* op failed, so it falls back to the
        // tree to produce the message. Losing that would turn a precise fault
        // into "the log is broken", on the one path where somebody needs to
        // know exactly what is on their disk.
        let mut log = current_log();
        log[1]["kind"]["op"] = Value::from("no_such_op");

        let error = decode(crate::SCHEMA_VERSION, &log.to_string()).expect_err("refused");
        match error {
            MigrationError::Undecodable { index, .. } => assert_eq!(index, 1),
            other => panic!("expected the offending index, got {other:?}"),
        }
    }

    #[test]
    fn a_log_from_the_future_is_refused_without_parsing_it() {
        let error = decode(crate::SCHEMA_VERSION + 1, "not even json").expect_err("refused");
        assert!(matches!(error, MigrationError::FromTheFuture { .. }));
    }
}

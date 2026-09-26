//! The scene on Today: the reader's study, drawn as a landscape (ADR-0094).
//!
//! The owner asked for Today's top to be scenery, built fresh each time from
//! what the reader does and studies. The surface holds a fixed library of
//! drawn elements - mountains, trees at each stage of growth, mist, stone
//! lanterns, the season's marks - and this module decides which of them
//! appear, where, and in what state. **Every element is a fact the log can
//! prove, except the season, which is a fact about the calendar**:
//!
//! | Element | Is |
//! |---|---|
//! | A mountain | A path the reader follows. Its height is the path's size; its ink is how much of it they could recall now |
//! | A tree | A concept on those paths, at its temperature: a seed (unlit), a sapling (seen), a young pine (encoded), a full pine (mastered), a bare tree shedding leaves (cooling) |
//! | Mist | The share of what they learned that is now slipping. Reviewing clears it |
//! | A lantern | Work done today: one per five cards answered, one per note written, one per page saved |
//! | Snow, blossom, leaves, fireflies | The season, from the solar term (ADR-0092) |
//!
//! # What it refuses
//!
//! Nothing here is earned, unlocked or kept. A tree is a concept's temperature
//! and nothing else, so nothing grows for time spent and nothing dies for a day
//! missed; a slipping concept sheds leaves because memory does, and one review
//! brings them back. Lanterns are only ever lit ones - there are no empty slots
//! to fill, because a row of dark lanterns is a quota. A new day starts with
//! none, which is what a new day is.
//!
//! # Where things stand
//!
//! A tree's `x` and `depth` are the same two hashes the sky places a star by
//! (`app/lib/design/sky.dart`, `extension/src/popup.js`), so a concept's tree
//! grows directly beneath where its star was, and nothing moves when it grows.

use std::collections::BTreeSet;

use crate::ids::{ConceptId, ExamId, NoteId};
use crate::op::{Op, OpKind};
use crate::projection::Temperature;
use crate::season::{term_at, Season, Term};
use crate::session::Session;
use crate::time::Now;

/// At most this many mountains. Past three the range stops reading as paths
/// and starts reading as a wall; a reader following more still sees their
/// first three, and every concept of every path as a tree.
pub const MAX_PEAKS: usize = 3;

/// At most this many trees, the reader's touched concepts first. Past this a
/// hillside is texture rather than a forest anyone could read.
pub const MAX_TREES: usize = 120;

/// At most this many lanterns. A day of work is shown, not measured.
pub const MAX_LANTERNS: u32 = 5;

/// Cards answered per lantern. A short sitting lights one; nobody is counted
/// card by card.
pub const CARDS_PER_LANTERN: u32 = 5;

const DAY_MS: i64 = 86_400_000;

/// The landscape, ready to draw.
#[derive(Clone, PartialEq, Debug)]
pub struct Scene {
    /// The season, or `None` outside the solar-term table.
    pub season: Option<Season>,
    /// One per followed path, at most [`MAX_PEAKS`], left to right.
    pub peaks: Vec<Peak>,
    /// One per concept on the followed paths, farthest first.
    pub trees: Vec<Tree>,
    /// How much mist lies in the valley, 0 to 1.
    pub mist: f64,
    /// What was done today, which is what the lanterns are.
    pub work: Work,
    /// How many lanterns are lit, 0 to [`MAX_LANTERNS`].
    pub lanterns: u32,
}

/// A mountain: one followed path.
#[derive(Clone, PartialEq, Debug)]
pub struct Peak {
    /// The path.
    pub exam: ExamId,
    /// Where its summit stands across the scene, 0 (left) to 1 (right). Kept
    /// clear of the right edge, where the moon is.
    pub x: f64,
    /// How tall, 0 to 1 of the tallest a peak may be: the size of the path,
    /// on a logarithm so a hundred concepts is not ten times nine.
    pub height: f64,
    /// How much of the path the reader could recall now, 0 to 1: its ink.
    pub recall: f64,
    /// Which stored outline: 0 a single cone, 1 twin summits, 2 a long ridge.
    pub form: u8,
}

/// A tree: one concept on a followed path.
#[derive(Clone, PartialEq, Debug)]
pub struct Tree {
    /// The concept.
    pub concept: ConceptId,
    /// Across the scene, 0 to 1 - the star's own `x`.
    pub x: f64,
    /// Into the scene, 0 (far) to 1 (near) - the star's own `y`.
    pub depth: f64,
    /// How it is drawn: its temperature.
    pub stage: Temperature,
}

/// What the reader did today, local time.
#[derive(Clone, Copy, Default, PartialEq, Eq, Debug)]
pub struct Work {
    /// Cards answered.
    pub answered: u32,
    /// Notes written in, each counted once however many edits.
    pub written: u32,
    /// Pages saved.
    pub saved: u32,
}

impl Work {
    /// The lanterns this work lights: one per [`CARDS_PER_LANTERN`] cards
    /// (rounded up, so one card lights one), one per note, one per save,
    /// never more than [`MAX_LANTERNS`].
    pub fn lanterns(self) -> u32 {
        (self.answered.div_ceil(CARDS_PER_LANTERN))
            .saturating_add(self.written)
            .saturating_add(self.saved)
            .min(MAX_LANTERNS)
    }
}

/// One followed path, as the scene needs it.
#[derive(Clone, PartialEq, Debug)]
pub struct PathInput {
    /// The path.
    pub exam: ExamId,
    /// How many concepts it covers.
    pub size: usize,
    /// How much of it could be recalled now, 0 to 1.
    pub recall: f64,
}

/// The reader's scene, from their log (ADR-0094).
///
/// `utc_offset_minutes` places *today*: the lanterns count what happened since
/// the reader's own midnight, not the server's.
pub fn scene(session: &Session, now: Now, utc_offset_minutes: i16) -> Scene {
    let knowledge = session.knowledge();
    let syllabi = session.syllabus();

    let paths: Vec<PathInput> = session
        .exams()
        .into_iter()
        .filter_map(|exam| {
            let syllabus = syllabi.get(&exam)?;
            let mut total = 0.0;
            let mut recalled = 0.0;
            for concept in syllabus.concepts() {
                let factor = syllabus.node(concept).map_or(1.0, |node| node.weight.factor());
                total += factor;
                recalled += factor * knowledge.recalled(concept, now).unwrap_or(0.0);
            }
            let recall = if total > 0.0 { (recalled / total).clamp(0.0, 1.0) } else { 0.0 };
            Some(PathInput { exam, size: syllabus.len(), recall })
        })
        .collect();

    let concepts: Vec<(ConceptId, Temperature)> = session
        .scope()
        .into_keys()
        .map(|concept| {
            let temperature = knowledge.temperature(&concept, now);
            (concept, temperature)
        })
        .collect();

    let work = work_on_day(session.log().iter(), now, utc_offset_minutes);
    compose(&paths, &concepts, work, term_at(now.instant()))
}

/// The scene, from what it is drawn from. Pure: the same inputs give the same
/// scene to the last float, on every surface.
pub fn compose(
    paths: &[PathInput],
    concepts: &[(ConceptId, Temperature)],
    work: Work,
    term: Option<Term>,
) -> Scene {
    let shown = paths.len().min(MAX_PEAKS);
    let peaks: Vec<Peak> = paths
        .iter()
        .take(MAX_PEAKS)
        .enumerate()
        .map(|(i, path)| {
            let id = path.exam.as_str();
            let slot = (i as f64 + 0.5) / shown as f64;
            // Spread across the left three quarters with a little of the
            // path's own character, so two readers on two paths do not get
            // the same range; the right edge is the moon's.
            let jitter = (unit(id, 5) - 0.5) * 0.10 / shown as f64;
            let size = path.size as f64;
            Peak {
                exam: path.exam.clone(),
                x: (0.08 + 0.70 * slot + jitter).clamp(0.05, 0.80),
                height: (0.55 + 0.45 * ((1.0 + size).ln() / 121f64.ln()).min(1.0)).min(1.0),
                recall: path.recall.clamp(0.0, 1.0),
                form: ((unit(id, 7) * 3.0) as u8).min(2),
            }
        })
        .collect();

    // Touched concepts first, so the cap can never drop one the reader has
    // been to; then the rest in id order. Then far to near, the order they are
    // painted in.
    let mut chosen: Vec<&(ConceptId, Temperature)> = concepts.iter().collect();
    chosen.sort_by(|a, b| {
        (a.1 == Temperature::Unlit)
            .cmp(&(b.1 == Temperature::Unlit))
            .then_with(|| a.0.cmp(&b.0))
    });
    let mut trees: Vec<Tree> = chosen
        .into_iter()
        .take(MAX_TREES)
        .map(|(concept, stage)| Tree {
            concept: concept.clone(),
            x: unit(concept.as_str(), 3),
            depth: unit(concept.as_str(), 11),
            stage: *stage,
        })
        .collect();
    trees.sort_by(|a, b| a.depth.total_cmp(&b.depth).then_with(|| a.concept.cmp(&b.concept)));

    // Mist is what was learned and is slipping, over everything learned.
    // Seen is exposure, not memory, so it is on neither side (I-61).
    let learned = concepts
        .iter()
        .filter(|(_, t)| {
            matches!(t, Temperature::Encoded | Temperature::Mastered | Temperature::Cooling)
        })
        .count();
    let slipping = concepts.iter().filter(|(_, t)| *t == Temperature::Cooling).count();
    let mist = if learned == 0 { 0.0 } else { slipping as f64 / learned as f64 };

    Scene {
        season: term.map(Term::season),
        peaks,
        trees,
        mist,
        work,
        lanterns: work.lanterns(),
    }
}

/// What was done on the reader's local day that holds `now`.
///
/// Read from the ops themselves - when each happened, not when it arrived -
/// so a review made on the phone at 23:50 and synced after midnight still
/// lit yesterday's lantern and not today's.
pub fn work_on_day<'a>(
    ops: impl Iterator<Item = &'a Op>,
    now: Now,
    utc_offset_minutes: i16,
) -> Work {
    let offset = i64::from(utc_offset_minutes) * 60_000;
    let day = |ms: i64| (ms + offset).div_euclid(DAY_MS);
    let today = day(now.instant().as_millis());

    let mut work = Work::default();
    let mut notes: BTreeSet<&NoteId> = BTreeSet::new();
    for op in ops {
        if day(op.at.as_millis()) != today {
            continue;
        }
        match &op.kind {
            OpKind::CardReviewed { .. } => work.answered = work.answered.saturating_add(1),
            OpKind::CaptureSaved { .. } => work.saved = work.saved.saturating_add(1),
            OpKind::NoteCreated { note }
            | OpKind::NoteTitled { note, .. }
            | OpKind::BlockUpserted { note, .. } => {
                notes.insert(note);
            }
            _ => {}
        }
    }
    work.written = u32::try_from(notes.len()).unwrap_or(u32::MAX);
    work
}

/// FNV-1a over UTF-16 code units, folded to 0..1.
///
/// **Byte for byte the sky's** - `hashToUnit` in `app/lib/design/sky.dart` and
/// `popup.js` - including the fold, so a tree stands where its star did.
/// UTF-16 rather than bytes because both of those read `codeUnitAt`/
/// `charCodeAt`, and an id in Devanagari must land in the same place on all
/// three.
pub fn unit(text: &str, salt: u32) -> f64 {
    let mut hash: u32 = 2_166_136_261 ^ salt;
    for code in text.encode_utf16() {
        hash ^= u32::from(code);
        hash = hash.wrapping_mul(16_777_619);
    }
    f64::from(hash % 10_000) / 10_000.0
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::fsrs::Grade;
    use crate::ids::{CaptureId, CardId, OpId};
    use crate::op::{CaptureKind, PendingOp};
    use crate::time::Timestamp;

    const DAY: i64 = DAY_MS;

    fn c(id: &str) -> ConceptId {
        ConceptId::new(id)
    }

    fn path(exam: &str, size: usize, recall: f64) -> PathInput {
        PathInput { exam: ExamId::new(exam), size, recall }
    }

    #[test]
    fn the_hash_is_the_skys_to_the_last_digit() {
        // Values from the app's own `hashToUnit`, which the extension shares.
        assert_eq!(unit("tech/frontend/html", 3), 0.9769);
        assert_eq!(unit("tech/frontend/html", 11), 0.1377);
        assert_eq!(unit("quant/arithmetic/integers", 3), 0.4816);
        assert_eq!(unit("quant/arithmetic/integers", 11), 0.3672);
        assert_eq!(unit("empty-0", 3), 0.9366);
        // UTF-16, as `codeUnitAt` reads it: नमस्ते.
        assert_eq!(unit("\u{928}\u{92e}\u{938}\u{94d}\u{924}\u{947}", 3), 0.1622);
    }

    #[test]
    fn day_one_is_mountains_and_seeds_with_no_mist_and_no_lanterns() {
        let concepts = vec![(c("a"), Temperature::Unlit), (c("b"), Temperature::Unlit)];
        let scene = compose(&[path("frontend", 9, 0.0)], &concepts, Work::default(), None);
        assert_eq!(scene.peaks.len(), 1);
        assert_eq!(scene.peaks[0].recall, 0.0);
        assert_eq!(scene.trees.len(), 2);
        assert!(scene.trees.iter().all(|t| t.stage == Temperature::Unlit), "all seeds");
        assert_eq!(scene.mist, 0.0);
        assert_eq!(scene.lanterns, 0);
        assert_eq!(scene.season, None);
    }

    #[test]
    fn a_tree_stands_where_its_star_did_and_does_not_move_as_it_grows() {
        let seed = compose(
            &[],
            &[(c("tech/frontend/html"), Temperature::Unlit)],
            Work::default(),
            None,
        );
        let grown = compose(
            &[],
            &[(c("tech/frontend/html"), Temperature::Mastered)],
            Work::default(),
            None,
        );
        assert_eq!(seed.trees[0].x, unit("tech/frontend/html", 3));
        assert_eq!(seed.trees[0].depth, unit("tech/frontend/html", 11));
        assert_eq!(
            (seed.trees[0].x, seed.trees[0].depth),
            (grown.trees[0].x, grown.trees[0].depth)
        );
    }

    #[test]
    fn mist_is_what_was_learned_and_is_slipping_and_seen_is_on_neither_side() {
        let concepts = vec![
            (c("a"), Temperature::Mastered),
            (c("b"), Temperature::Cooling),
            (c("c"), Temperature::Encoded),
            (c("d"), Temperature::Cooling),
            (c("e"), Temperature::Seen),
            (c("f"), Temperature::Unlit),
        ];
        let scene = compose(&[], &concepts, Work::default(), None);
        assert_eq!(scene.mist, 0.5, "two of the four learned are slipping");
    }

    #[test]
    fn the_cap_never_drops_a_concept_the_reader_has_been_to() {
        let mut concepts: Vec<(ConceptId, Temperature)> =
            (0..200).map(|i| (c(&format!("a-{i:03}")), Temperature::Unlit)).collect();
        concepts.push((c("z-last-by-id"), Temperature::Encoded));
        let scene = compose(&[], &concepts, Work::default(), None);
        assert_eq!(scene.trees.len(), MAX_TREES);
        assert!(scene.trees.iter().any(|t| t.concept == c("z-last-by-id")));
        assert!(
            scene.trees.windows(2).all(|w| w[0].depth <= w[1].depth),
            "painted far to near"
        );
    }

    #[test]
    fn mountains_are_the_paths_at_most_three_and_clear_of_the_moon() {
        let paths: Vec<PathInput> =
            ["gmat", "frontend", "rust", "go"].iter().map(|exam| path(exam, 40, 0.3)).collect();
        let scene = compose(&paths, &[], Work::default(), None);
        assert_eq!(scene.peaks.len(), MAX_PEAKS);
        for peak in &scene.peaks {
            assert!(peak.x <= 0.80, "{} stands under the moon", peak.exam.as_str());
            assert!(peak.form <= 2);
        }
        let small = compose(&[path("tiny", 9, 0.0)], &[], Work::default(), None);
        let large = compose(&[path("huge", 120, 0.0)], &[], Work::default(), None);
        assert!(
            small.peaks[0].height < large.peaks[0].height,
            "a bigger path is a taller peak"
        );
        assert_eq!(large.peaks[0].height, 1.0);
    }

    #[test]
    fn lanterns_are_the_days_work_shown_not_measured() {
        let work = |answered, written, saved| Work { answered, written, saved };
        assert_eq!(work(0, 0, 0).lanterns(), 0);
        assert_eq!(work(1, 0, 0).lanterns(), 1, "one card lights one");
        assert_eq!(work(5, 0, 0).lanterns(), 1);
        assert_eq!(work(6, 0, 0).lanterns(), 2);
        assert_eq!(work(0, 1, 1).lanterns(), 2, "a note and a save");
        assert_eq!(work(100, 9, 9).lanterns(), MAX_LANTERNS);
    }

    #[test]
    fn the_season_follows_the_solar_term() {
        let at = |ms: i64| term_at(Timestamp::from_millis(ms)).map(Term::season);
        assert_eq!(at(1_790_380_800_000), Some(Season::Autumn), "Sat 26 Sep 2026");
        assert_eq!(at(1_768_003_200_000), Some(Season::Winter), "Sat 10 Jan 2026");
        assert_eq!(at(1_770_681_600_000), Some(Season::Spring), "Tue 10 Feb 2026");
        assert_eq!(at(1_782_864_000_000), Some(Season::Summer), "Wed 1 Jul 2026");
    }

    fn op(n: u64, at: i64, kind: OpKind) -> Op {
        let mut log = crate::log::MemoryLog::new();
        crate::log::OpLog::append(
            &mut log,
            PendingOp::new(OpId::new(format!("op-{n}")), Timestamp::from_millis(at), kind),
        )
        .expect("appends");
        let first = log.iter().next().cloned();
        first.expect("one op")
    }

    #[test]
    fn today_is_the_readers_own_day_and_a_note_counts_once() {
        // Delhi, UTC+05:30. Now is 00:30 local on day 10; 23:50 local on day 9
        // is yesterday, however the UTC dates fall.
        let ist: i16 = 330;
        let offset = i64::from(ist) * 60_000;
        let midnight = 10 * DAY - offset;
        let now = Now::at(Timestamp::from_millis(midnight + 30 * 60_000));
        let note = NoteId::new("n-1");
        let ops = [
            op(
                1,
                midnight - 10 * 60_000,
                OpKind::CardReviewed {
                    card: CardId::new("k"),
                    grade: Grade::Good,
                    took_ms: 1,
                    revealed_ms: None,
                    via: None,
                },
            ),
            op(
                2,
                midnight + 60_000,
                OpKind::CardReviewed {
                    card: CardId::new("k"),
                    grade: Grade::Good,
                    took_ms: 1,
                    revealed_ms: None,
                    via: None,
                },
            ),
            op(3, midnight + 2 * 60_000, OpKind::NoteCreated { note: note.clone() }),
            op(
                4,
                midnight + 3 * 60_000,
                OpKind::NoteTitled { note: note.clone(), title: "t".into() },
            ),
            op(
                5,
                midnight + 4 * 60_000,
                OpKind::CaptureSaved {
                    capture: CaptureId::new("cap"),
                    url: "https://example.test/bayes".into(),
                    title: "Bayes".into(),
                    kind: CaptureKind::Article,
                    content_hash: "h".into(),
                    words: 800,
                    seconds: None,
                },
            ),
        ];
        let work = work_on_day(ops.iter(), now, ist);
        assert_eq!(work, Work { answered: 1, written: 1, saved: 1 });
        assert_eq!(work.lanterns(), 3);
    }
}

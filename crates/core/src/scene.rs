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
//! | The light | The hour on the reader's own clock, and the time of year (ADR-0095) |
//! | Clouds | The cards due now: one per five, and the sky clears as they are answered (ADR-0095) |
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
//!
//! # The light is the reader's clock, never their place
//!
//! Since ADR-0095 the scene is painted in colour, as an anime background is,
//! and the colour of its sky is the hour: dawn, day, the golden hour, dusk,
//! night. [`light_at`] works the sun's height out from the reader's clock and
//! the date, at a latitude chosen once for everybody ([`SKY_LATITUDE`]) -
//! **11x never asks where anyone is**, so a reader in Chennai and one in
//! Sapporo see the same sun at the same local time, and both see June's long
//! evenings and December's early dark.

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

/// Cards due per cloud (ADR-0095). One card due is one cloud, so a sky with
/// anything owed is never quite clear.
pub const CARDS_PER_CLOUD: u32 = 5;

/// At most this many clouds. Past six a sky is overcast, and overcast is
/// already the whole message.
pub const MAX_CLOUDS: u32 = 6;

/// The latitude the sky is drawn at, in degrees north (ADR-0095).
///
/// **Not the reader's.** Between Delhi (28.6) and Tokyo (35.7), the two places
/// this product is written for first, and a round number so nobody reads it as
/// somewhere in particular. It gives June a late dusk and December an early
/// dark without the app ever knowing where the phone is.
pub const SKY_LATITUDE: f64 = 30.0;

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
    /// The hour's light (ADR-0095).
    pub light: Light,
    /// Cards due now - the same count the review button carries.
    pub due: u32,
    /// How many clouds are in the sky, 0 to [`MAX_CLOUDS`]: the due cards.
    pub clouds: u32,
}

/// Which part of the day the sky is in (ADR-0095).
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Phase {
    /// The sun well below the horizon.
    Night,
    /// Twilight and sunrise, before noon.
    Dawn,
    /// The sun low: the hours after sunrise and before sunset.
    Golden,
    /// The sun high.
    Day,
    /// Sunset and twilight, after noon.
    Dusk,
}

impl Phase {
    /// The word a surface says and draws by.
    pub fn word(self) -> &'static str {
        match self {
            Phase::Night => "night",
            Phase::Dawn => "dawn",
            Phase::Golden => "golden",
            Phase::Day => "day",
            Phase::Dusk => "dusk",
        }
    }
}

/// The light over the scene: where the sun is on the reader's clock.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Light {
    /// Which part of the day.
    pub phase: Phase,
    /// The sun's height above the horizon in degrees, at [`SKY_LATITUDE`].
    /// Negative below it.
    pub sun: f64,
    /// Where the sun stands across the scene, 0 (east, left) to 1 (west,
    /// right): the scene looks south, as a northern valley does.
    pub across: f64,
    /// The reader's local time, in hours from midnight.
    pub hour: f64,
}

impl Default for Light {
    /// Noon at an equinox: what a scene with no clock is drawn in.
    fn default() -> Self {
        Light { phase: Phase::Day, sun: 60.0, across: 0.5, hour: 12.0 }
    }
}

/// The light at `now` on a clock `utc_offset_minutes` from UTC (ADR-0095).
///
/// The sun's declination comes from the date by the low-precision solar
/// position (good to about a hundredth of a degree, far finer than a sky is
/// drawn); its height from the hour, taking noon as 12:00 on the reader's
/// clock. Real noon is a few minutes either side depending on where in their
/// timezone somebody lives, which is exactly what this does not know.
pub fn light_at(now: Now, utc_offset_minutes: i16) -> Light {
    let ms = now.instant().as_millis();
    let local = (ms + i64::from(utc_offset_minutes) * 60_000).rem_euclid(DAY_MS);
    let hour = local as f64 / 3_600_000.0;
    let hour_angle = (hour - 12.0) * 15.0;

    let latitude = SKY_LATITUDE.to_radians();
    let declination = declination(ms);
    let height = latitude.sin() * declination.sin()
        + latitude.cos() * declination.cos() * hour_angle.to_radians().cos();
    let sun = height.clamp(-1.0, 1.0).asin().to_degrees();

    let phase = if sun < -8.0 {
        Phase::Night
    } else if sun < 4.0 {
        if hour < 12.0 {
            Phase::Dawn
        } else {
            Phase::Dusk
        }
    } else if sun < 14.0 {
        Phase::Golden
    } else {
        Phase::Day
    };

    Light { phase, sun, across: (0.5 + hour_angle / 240.0).clamp(0.0, 1.0), hour }
}

/// The sun's declination at `ms`, in radians.
///
/// The Astronomical Almanac's low-precision formula: the mean longitude and
/// anomaly from days since J2000.0, the ecliptic longitude from those, and
/// the declination from the obliquity.
fn declination(ms: i64) -> f64 {
    const J2000_MS: i64 = 946_728_000_000;
    let n = (ms - J2000_MS) as f64 / DAY_MS as f64;
    let mean_longitude = (280.460 + 0.985_647_4 * n).rem_euclid(360.0);
    let anomaly = (357.528 + 0.985_600_3 * n).rem_euclid(360.0).to_radians();
    let longitude =
        (mean_longitude + 1.915 * anomaly.sin() + 0.020 * (2.0 * anomaly).sin()).to_radians();
    let obliquity = (23.439 - 0.000_000_4 * n).to_radians();
    (obliquity.sin() * longitude.sin()).asin()
}

/// The clouds for `due` cards: one per [`CARDS_PER_CLOUD`], rounded up, at
/// most [`MAX_CLOUDS`].
pub fn clouds_for(due: u32) -> u32 {
    due.div_ceil(CARDS_PER_CLOUD).min(MAX_CLOUDS)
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
    /// Whether [`Tree::stage`] is known. Always, for the reader's own; for a
    /// partner who shares their shape and not its warmth (ADR-0077), never -
    /// and then the stage is not a claim and must not be drawn as one.
    pub known: bool,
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
    let due = u32::try_from(session.due_now(now).len()).unwrap_or(u32::MAX);
    compose(
        &paths,
        &concepts,
        work,
        term_at(now.instant()),
        light_at(now, utc_offset_minutes),
        due,
    )
}

/// The scene, from what it is drawn from. Pure: the same inputs give the same
/// scene to the last float, on every surface.
pub fn compose(
    paths: &[PathInput],
    concepts: &[(ConceptId, Temperature)],
    work: Work,
    term: Option<Term>,
    light: Light,
    due: u32,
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
            known: true,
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
        light,
        due,
        clouds: clouds_for(due),
    }
}

/// A partner's landscape, from what they let the party see (ADR-0096).
///
/// `met` is their shared payload's concepts: each with its temperature at
/// `warmth`, and with none at `shape`, which carries no temperature at all.
/// So their forest is only what they have met - the payload names nothing
/// else - each tree standing where it stands in the reader's own landscape,
/// because the two are placed by the same hash.
///
/// **What is not in it**: no lanterns and no clouds (their day and their
/// queue are not in the payload, and must not be), no moon, and mountains
/// whose ink claims nothing - a mountain is a path of the reader's syllabus
/// that holds some of what they met, drawn at one tone, because how much of
/// it they could recall is not something they shared. The light is the
/// reader's own hour: their landscape, seen from here.
pub fn partner(
    met: &[(ConceptId, Option<Temperature>)],
    paths: &[PathInput],
    term: Option<Term>,
    light: Light,
) -> Scene {
    let known: Vec<(ConceptId, Temperature)> = met
        .iter()
        .map(|(concept, heat)| (concept.clone(), heat.unwrap_or(Temperature::Encoded)))
        .collect();
    let mut scene = compose(paths, &known, Work::default(), term, light, 0);
    for tree in &mut scene.trees {
        tree.known = met.iter().any(|(c, heat)| *c == tree.concept && heat.is_some());
    }
    if met.iter().all(|(_, heat)| heat.is_none()) {
        scene.mist = 0.0;
    }
    for peak in &mut scene.peaks {
        peak.recall = PARTNER_INK;
    }
    scene
}

/// The one tone a partner's mountains are drawn at: a path they are on, with
/// no claim about how much of it they hold.
pub const PARTNER_INK: f64 = 0.35;

/// The paths of the reader's syllabus a partner's concepts fall on, most
/// shared first and the smaller path on a tie, at most [`MAX_PEAKS`] - the
/// mountains of their landscape.
pub fn partner_paths(session: &Session, met: &[ConceptId]) -> Vec<PathInput> {
    let set: BTreeSet<&ConceptId> = met.iter().collect();
    let mut paths: Vec<(usize, PathInput)> = session
        .syllabus()
        .exams()
        .filter_map(|exam| {
            let syllabus = session.syllabus().get(exam)?;
            let overlap = syllabus.concepts().filter(|c| set.contains(c)).count();
            (overlap > 0).then(|| {
                (
                    overlap,
                    PathInput { exam: exam.clone(), size: syllabus.len(), recall: PARTNER_INK },
                )
            })
        })
        .collect();
    // Most of what they met first; on a tie, the path it is more of - the
    // same concepts are all of a small path and part of a large one.
    paths.sort_by(|a, b| {
        b.0.cmp(&a.0)
            .then_with(|| a.1.size.cmp(&b.1.size))
            .then_with(|| a.1.exam.cmp(&b.1.exam))
    });
    paths.into_iter().take(MAX_PEAKS).map(|(_, path)| path).collect()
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
        let scene = compose(
            &[path("frontend", 9, 0.0)],
            &concepts,
            Work::default(),
            None,
            Light::default(),
            0,
        );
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
            Light::default(),
            0,
        );
        let grown = compose(
            &[],
            &[(c("tech/frontend/html"), Temperature::Mastered)],
            Work::default(),
            None,
            Light::default(),
            0,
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
        let scene = compose(&[], &concepts, Work::default(), None, Light::default(), 0);
        assert_eq!(scene.mist, 0.5, "two of the four learned are slipping");
    }

    #[test]
    fn the_cap_never_drops_a_concept_the_reader_has_been_to() {
        let mut concepts: Vec<(ConceptId, Temperature)> =
            (0..200).map(|i| (c(&format!("a-{i:03}")), Temperature::Unlit)).collect();
        concepts.push((c("z-last-by-id"), Temperature::Encoded));
        let scene = compose(&[], &concepts, Work::default(), None, Light::default(), 0);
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
        let scene = compose(&paths, &[], Work::default(), None, Light::default(), 0);
        assert_eq!(scene.peaks.len(), MAX_PEAKS);
        for peak in &scene.peaks {
            assert!(peak.x <= 0.80, "{} stands under the moon", peak.exam.as_str());
            assert!(peak.form <= 2);
        }
        let small =
            compose(&[path("tiny", 9, 0.0)], &[], Work::default(), None, Light::default(), 0);
        let large =
            compose(&[path("huge", 120, 0.0)], &[], Work::default(), None, Light::default(), 0);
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

    /// Midnight UTC, Saturday 26 September 2026.
    const SEP_26: i64 = 1_790_380_800_000;
    const HOUR: i64 = 3_600_000;

    fn light(ms: i64, offset: i16) -> Light {
        light_at(Now::at(Timestamp::from_millis(ms)), offset)
    }

    #[test]
    fn the_declination_is_the_almanacs() {
        // The autumn equinox of 2026 began at 00:05 UTC on 23 September
        // (NAOJ); the June solstice at 08:24 UTC on 21 June.
        let equinox = SEP_26 - 3 * DAY + 5 * 60_000;
        assert!(declination(equinox).to_degrees().abs() < 0.05);
        let solstice = 1_782_000_000_000 + 8 * HOUR + 24 * 60_000;
        assert!((declination(solstice).to_degrees() - 23.44).abs() < 0.05);
    }

    #[test]
    fn noon_is_day_and_midnight_is_night() {
        let noon = light(SEP_26 + 12 * HOUR, 0);
        assert_eq!(noon.phase, Phase::Day);
        assert!((noon.sun - 58.8).abs() < 0.5, "90 - 30 - 1.2: {}", noon.sun);
        assert_eq!(noon.across, 0.5);
        let midnight = light(SEP_26, 0);
        assert_eq!(midnight.phase, Phase::Night);
        assert!(midnight.sun < -55.0);
    }

    #[test]
    fn the_sky_is_the_readers_clock_not_the_servers() {
        // One instant, 12:30 UTC: 18:00 in Delhi, 21:30 in Tokyo, lunch in
        // London.
        let at = SEP_26 + 12 * HOUR + 30 * 60_000;
        assert_eq!(light(at, 330).phase, Phase::Dusk);
        assert_eq!(light(at, 540).phase, Phase::Night);
        assert_eq!(light(at, 0).phase, Phase::Day);
        assert_eq!(light(SEP_26 + 6 * HOUR, 0).phase, Phase::Dawn);
        assert_eq!(light(SEP_26 + 7 * HOUR, 0).phase, Phase::Golden);
        assert!(light(SEP_26 + 8 * HOUR, 0).across < 0.5, "the morning sun is in the east");
        assert!(light(SEP_26 + 16 * HOUR, 0).across > 0.5, "the evening sun is in the west");
    }

    #[test]
    fn a_june_evening_is_still_light_when_a_december_one_is_dark() {
        let june = light(1_782_000_000_000 + 19 * HOUR, 0);
        let december = light(1_797_811_200_000 + 19 * HOUR, 0);
        assert_eq!(june.phase, Phase::Dusk);
        assert_eq!(december.phase, Phase::Night);
        assert!(
            light(1_782_000_000_000 + 12 * HOUR, 0).sun
                > light(1_797_811_200_000 + 12 * HOUR, 0).sun + 45.0,
            "the June sun stands higher at noon"
        );
    }

    #[test]
    fn a_partners_forest_is_what_they_met_and_a_shape_claims_no_warmth() {
        let shape = [(c("a"), None), (c("b"), None)];
        let scene = partner(&shape, &[path("gmat", 40, 0.9)], None, Light::default());
        assert_eq!(scene.trees.len(), 2, "only what they met");
        assert!(scene.trees.iter().all(|t| !t.known), "a shape carries no temperature");
        assert_eq!(scene.mist, 0.0, "nor any mist");
        assert_eq!((scene.lanterns, scene.clouds, scene.due), (0, 0, 0), "nor their day");
        assert_eq!(scene.peaks[0].recall, PARTNER_INK, "a mountain claims nothing");

        let warmth =
            [(c("a"), Some(Temperature::Mastered)), (c("b"), Some(Temperature::Cooling))];
        let scene = partner(&warmth, &[], None, Light::default());
        assert!(scene.trees.iter().all(|t| t.known));
        assert_eq!(scene.mist, 0.5, "one of the two learned is slipping");
        let own = compose(
            &[],
            &[(c("a"), Temperature::Unlit)],
            Work::default(),
            None,
            Light::default(),
            0,
        );
        let theirs = partner(&[(c("a"), None)], &[], None, Light::default());
        assert_eq!(
            (own.trees[0].x, own.trees[0].depth),
            (theirs.trees[0].x, theirs.trees[0].depth),
            "their tree stands where the reader's would"
        );
    }

    #[test]
    fn a_cloud_is_what_is_due_and_nothing_due_is_a_clear_sky() {
        assert_eq!(clouds_for(0), 0);
        assert_eq!(clouds_for(1), 1, "one card due is one cloud");
        assert_eq!(clouds_for(5), 1);
        assert_eq!(clouds_for(6), 2);
        assert_eq!(clouds_for(10_000), MAX_CLOUDS);
        let scene = compose(&[], &[], Work::default(), None, Light::default(), 12);
        assert_eq!((scene.due, scene.clouds), (12, 3));
    }
}

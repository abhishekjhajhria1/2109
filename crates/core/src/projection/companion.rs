//! The companion - what is worth saying, when, and what to do with the next
//! twenty minutes.
//!
//! This is the second engine. It decides nothing about *what is true* - that is
//! [`Knowledge`] and [`Library`], and it stays that way. What it adds is
//! **timing and judgement**: of everything the core could say right now, which
//! one thing is worth saying, and is now the moment to say it.
//!
//! ```text
//!    Knowledge ─┐
//!    Library   ─┼──> Facts ──> Companion ──> Notice ──> (words)
//!    Roadmap   ─┘                  │
//!                                  └────────> Plan   ──> what to do now
//! ```
//!
//! # The three rules
//!
//! 1. **It never invents a fact.** Every [`Notice`] carries the evidence that
//!    produced it, and every one of them is computed from a projection. If you
//!    cannot write the query, it is an opinion, and this engine does not have
//!    opinions. That is what makes a voice this sharp safe to ship.
//! 2. **One thing at a time, once.** Exactly the discipline the disclosure
//!    ladder already enforces for features (I-14). An observation is worth
//!    hearing once; the second time it is nagging.
//! 3. **[`Tone`] changes only the words.** Never which notice fires, never what
//!    is true. Worst case is a badly-worded true thing, never a confidently
//!    worded false one.
//!
//! # Why the sentences live here and not in the surface
//!
//! Offer copy lives in the popup, because an offer is a label on a button.
//! A notice is a *claim about the user's data*, and three surfaces must not be
//! free to disagree about what that data says. So the core ships the sentence.
//!
//! Which also means **the companion works with no AI at all.** A model can make
//! these lines sound like someone; nothing waits on it, nothing breaks without
//! it, and the free tier running out costs personality rather than function.
//! See ADR-0015.

use crate::ids::{CaptureId, ConceptId};
use crate::op::{
    CaptureKind, Category, NoticeKind, Op, OpKind, SuggestionKind, Tone, TriageState, Weekday,
};
use crate::projection::{Knowledge, Library, Projection, Temperature};
use crate::time::{Now, Timestamp};
use serde::{Deserialize, Serialize};
use std::collections::{BTreeMap, BTreeSet};

/// How many recent concepts are remembered for [`Cue::PrincipleTravelled`].
///
/// Small on purpose: the moment being caught is "a principle you hold turned up
/// under the thing you are looking at *now*", and a long memory would let it
/// fire about something from last month, which is not the same feeling at all.
const RECENT_TOUCHES: usize = 5;

/// The most things a plan will ever offer.
///
/// Filling the available minutes is not the goal - *choosing* is. Six things
/// that fit is a list, and a list is what someone opens, reads and closes. The
/// cap lives here rather than in a surface because "how many choices is a
/// plan" is a judgement about the user, and judgements are the core's job.
const PLAN_LIMIT: usize = 4;

/// How well the app knows this person.
///
/// **This is the companion's character, and it is not a costume.** Each step up
/// unlocks observations that literally *cannot be true* about a stranger,
/// because the evidence for them does not exist yet: nobody has a best time of
/// day after four reviews, and nobody has a rhythm after one visit.
///
/// So personality here is not a tone that gets chattier. It is the app becoming
/// able to say more specific true things, which is the only kind of familiarity
/// worth having. Same logic as the disclosure ladder, pointed at what the app
/// knows rather than at what it can do. See ADR-0016.
#[derive(
    Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Default, Serialize, Deserialize,
)]
#[serde(rename_all = "snake_case")]
pub enum Rapport {
    /// Just met. Only the observations any stranger could make.
    #[default]
    New,
    /// Weeks of real use. Enough history for a pattern to be visible.
    Familiar,
    /// Months. Enough for a pattern to be *reliable*, which is a higher bar.
    Known,
}

/// Active days needed before a pattern is worth calling a pattern.
const FAMILIAR_DAYS: usize = 8;

/// And before it is worth relying on.
const KNOWN_DAYS: usize = 25;

/// Reviews needed before hour-of-day accuracy means anything.
///
/// Below this the difference between two slots is one bad evening, and telling
/// someone they are "a morning person" on that basis is astrology.
const HOUR_SAMPLES: u32 = 40;

/// How much better one part of the day has to be before it is worth saying.
const HOUR_EDGE: f64 = 0.15;

/// Half-hour slots in a day. Half rather than whole because several of the
/// timezones this app is built for are offset by thirty minutes.
const SLOTS: i64 = 48;

/// Milliseconds in a day and in half an hour.
const DAY_MS: i64 = 86_400_000;
const HALF_HOUR_MS: i64 = 1_800_000;

/// The shape of how somebody studies.
///
/// **Personality by user type, and it is derived rather than recorded** - there
/// is no op for this, because it is not a fact about the user, it is a reading
/// of their behaviour that should change the moment the behaviour does. Storing
/// it would freeze a label onto somebody who has since stopped deserving it.
///
/// It is deliberately not used to decide *what is true*. It shapes what gets
/// offered and how the companion introduces itself - never which notice fires,
/// and never a claim. Being a Magpie is not evidence of anything except that
/// there is a pile.
#[derive(Clone, Copy, PartialEq, Eq, Debug, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Archetype {
    /// Not enough behaviour to read yet.
    #[default]
    Unknown,
    /// Collects far more than they review. The commonest failure mode, and the
    /// one this whole product is a response to.
    Magpie,
    /// Works in bursts with long gaps between. Not a criticism - it is how most
    /// people with jobs actually study, and the scheduler should meet it.
    Crammer,
    /// Turns up on a rhythm and works through it.
    Steady,
    /// Accurate and unhurried. The one whose risk is the clock, not the recall.
    Deliberate,
}

impl Archetype {
    /// The voice this kind of person is most likely to want.
    ///
    /// A suggestion the setup screen leads with, never a decision - the user
    /// picks, and the picked one is recorded. Guessing a tone and applying it
    /// silently would be the app deciding how to talk to somebody it has met
    /// eight times.
    pub fn suggested_tone(self) -> Tone {
        match self {
            // Somebody being told their pile is a museum is better served by
            // the joke than by sympathy, and the joke is the honest reading.
            Archetype::Magpie => Tone::Roast,
            // Both of these are already working hard and know the gap.
            Archetype::Crammer | Archetype::Deliberate => Tone::Warm,
            Archetype::Steady | Archetype::Unknown => Tone::Plain,
        }
    }

    /// How this reads to a person, if a surface wants to show it.
    pub fn describe(self) -> &'static str {
        match self {
            Archetype::Unknown => "still working you out",
            Archetype::Magpie => "you save more than you review",
            Archetype::Crammer => "you work in bursts",
            Archetype::Steady => "you turn up on a rhythm",
            Archetype::Deliberate => "you are accurate and unhurried",
        }
    }
}

/// Saves per review before somebody is collecting rather than learning.
const MAGPIE_RATIO: u32 = 3;

/// A gap this many times the usual one makes the pattern bursty.
const CRAMMER_SPIKE: i64 = 4;

/// Accuracy at or above which somebody is not struggling to recall.
const DELIBERATE_ACCURACY: f64 = 0.85;

/// Median answer time at or above which somebody is taking their time.
///
/// Absolute rather than relative, unlike `SLOW_MULTIPLE` in `knowledge` - the
/// question here is not "slow for them" but "slow for a timed exam", and twelve
/// seconds a card is slow for a timed exam whoever you are. A first guess, and
/// the most arguable number in this file.
const DELIBERATE_MS: u32 = 12_000;

/// A detectable condition worth remarking on.
///
/// Each carries its own threshold, so the whole policy is readable in
/// [`REPERTOIRE`] rather than buried in branches - the same reason
/// `readiness::Trigger` is shaped this way.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Cue {
    /// Concepts held but answered slowly, against this user's own pace.
    KnownButSlow,
    /// At least `count` things unopened, the oldest waiting `days`.
    SavedAndNeverOpened {
        /// How many unread.
        count: usize,
        /// How long the oldest has waited.
        days: i64,
    },
    /// `saves` things saved and nothing ever reviewed.
    ReadingWithoutReviewing {
        /// Saves needed before this is a pattern rather than a week.
        saves: u32,
    },
    /// Cooling concepts while unread material keeps arriving.
    SlippingWhileSaving {
        /// How many cooling.
        slipping: usize,
        /// How many unread.
        unread: usize,
    },
    /// Nothing due, nothing unread. Genuinely finished.
    NothingDue,
    /// Away for `days` or more, with work waiting.
    BackAfterAbsence {
        /// The gap that counts as away.
        days: i64,
    },
    /// The exam is inside `within_days` and the scope is not covered.
    ExamPace {
        /// How close counts as close.
        within_days: i64,
    },
    /// A principle they hold turned up under something they just looked at.
    PrincipleTravelled,

    /// One part of the day is measurably better than the rest, over `samples`
    /// reviews.
    BestHour {
        /// Reviews needed before the difference is evidence rather than noise.
        samples: u32,
    },
    /// They come back on a rhythm, over at least `visits` of them.
    KnownRhythm {
        /// Visits needed before a median gap means anything.
        visits: usize,
    },
    /// They have taken `taken` suggestions and never once one of some kind that
    /// keeps being available.
    NeverTakesThese {
        /// How much evidence before this is a preference rather than chance.
        taken: u32,
    },
}

/// One entry in the companion's repertoire: a condition, and what it says.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Beat {
    /// Order of precedence. Lower wins when several fire at once.
    pub position: u8,
    /// What must be true.
    pub cue: Cue,
    /// What it says when it is.
    pub notice: NoticeKind,
    /// How well the app must know someone before this is worth saying.
    ///
    /// Not a drip-feed: it is an honesty gate. A notice above [`Rapport::New`]
    /// is one whose evidence does not exist for a stranger, and firing it early
    /// would mean saying something unfounded in a confident voice.
    pub needs: Rapport,
}

/// Everything the companion can say, in order of precedence.
///
/// The order is the judgement, and it is the part worth arguing with. It runs
/// **urgent, then absent, then wrong, then slow, then pleasant** - because a
/// deadline outranks a habit, a habit outranks an inefficiency, and something
/// nice to hear should never crowd out something the user needs to know.
///
/// [`NoticeKind::NothingDue`] is last because it can only fire when nothing
/// else did, which is precisely what makes it worth hearing.
/// The `needs` column is the second thing worth arguing with: it is what makes
/// the companion get *more specific* about someone rather than merely louder.
pub const REPERTOIRE: &[Beat] = &[
    Beat {
        position: 1,
        cue: Cue::ExamPace { within_days: 30 },
        notice: NoticeKind::ExamPace,
        needs: Rapport::New,
    },
    Beat {
        position: 2,
        cue: Cue::BackAfterAbsence { days: 7 },
        notice: NoticeKind::BackAfterAbsence,
        needs: Rapport::New,
    },
    Beat {
        position: 3,
        cue: Cue::SlippingWhileSaving { slipping: 3, unread: 5 },
        notice: NoticeKind::SlippingWhileSaving,
        needs: Rapport::New,
    },
    Beat {
        position: 4,
        cue: Cue::ReadingWithoutReviewing { saves: 5 },
        notice: NoticeKind::ReadingWithoutReviewing,
        needs: Rapport::New,
    },
    // Knowing where someone's good hours are outranks telling them they are
    // slow: it is the same problem with an answer attached.
    Beat {
        position: 5,
        cue: Cue::BestHour { samples: HOUR_SAMPLES },
        notice: NoticeKind::BestHour,
        needs: Rapport::Known,
    },
    Beat {
        position: 6,
        cue: Cue::KnownButSlow,
        notice: NoticeKind::KnownButSlow,
        needs: Rapport::New,
    },
    Beat {
        position: 7,
        cue: Cue::SavedAndNeverOpened { count: 3, days: 14 },
        notice: NoticeKind::SavedAndNeverOpened,
        needs: Rapport::New,
    },
    Beat {
        position: 8,
        cue: Cue::NeverTakesThese { taken: 8 },
        notice: NoticeKind::NeverTakesThese,
        needs: Rapport::Familiar,
    },
    Beat {
        position: 9,
        cue: Cue::KnownRhythm { visits: FAMILIAR_DAYS },
        notice: NoticeKind::KnownRhythm,
        needs: Rapport::Familiar,
    },
    Beat {
        position: 10,
        cue: Cue::PrincipleTravelled,
        notice: NoticeKind::PrincipleTravelled,
        needs: Rapport::New,
    },
    Beat {
        position: 11,
        cue: Cue::NothingDue,
        notice: NoticeKind::NothingDue,
        needs: Rapport::New,
    },
];

/// When the user said they mean to work.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Routine {
    /// Days they mean to work.
    pub days: Vec<Weekday>,
    /// Hour of day, local, 0-23.
    pub hour: u8,
    /// Minutes they can give it.
    pub minutes: u16,
}

/// One observation, with the evidence that produced it.
///
/// The evidence is not decoration. It is what lets a surface show its working,
/// and it is the difference between a companion and a fortune cookie.
#[derive(Clone, PartialEq, Debug)]
pub enum Notice {
    /// Held, and slow.
    KnownButSlow {
        /// The worst offender.
        concept: ConceptId,
        /// Its median answer time.
        pace_ms: u32,
        /// This user's median across everything.
        typical_ms: u32,
    },
    /// A pile of unopened things.
    SavedAndNeverOpened {
        /// How many.
        count: usize,
        /// How long the oldest has waited.
        oldest_days: i64,
    },
    /// Saving without reviewing.
    ReadingWithoutReviewing {
        /// How many saves.
        saved: u32,
    },
    /// Forgetting at one end while adding at the other.
    SlippingWhileSaving {
        /// Concepts cooling.
        slipping: usize,
        /// Things unread.
        unread: usize,
    },
    /// Caught up.
    NothingDue,
    /// Returned after a gap.
    BackAfterAbsence {
        /// How long away.
        days: i64,
        /// Cards waiting.
        due: usize,
    },
    /// Running out of time.
    ExamPace {
        /// Days until the exam.
        days_left: i64,
        /// Concepts in scope never touched.
        uncovered: usize,
    },
    /// A principle paid off somewhere new.
    PrincipleTravelled {
        /// The principle they hold.
        principle: ConceptId,
        /// Where it turned up.
        seen_in: ConceptId,
    },
    /// One part of the day is measurably theirs.
    BestHour {
        /// The local hour it starts at, 0-23.
        hour: u8,
        /// How often they are right then, 0 to 1.
        rate: f64,
        /// How often they are right the rest of the time.
        otherwise: f64,
        /// How many reviews this is drawn from.
        reviews: u32,
    },
    /// They come back on a rhythm.
    KnownRhythm {
        /// The typical gap between visits, in days.
        days: i64,
        /// How many visits that is drawn from.
        visits: usize,
    },
    /// A kind of offer they never take.
    NeverTakesThese {
        /// Which kind.
        kind: SuggestionKind,
        /// How many suggestions they have taken in total.
        taken: u32,
        /// How many of that kind are sitting there.
        waiting: usize,
    },
}

impl Notice {
    /// Which kind this is - the tag that goes in the log.
    pub fn kind(&self) -> NoticeKind {
        match self {
            Notice::KnownButSlow { .. } => NoticeKind::KnownButSlow,
            Notice::SavedAndNeverOpened { .. } => NoticeKind::SavedAndNeverOpened,
            Notice::ReadingWithoutReviewing { .. } => NoticeKind::ReadingWithoutReviewing,
            Notice::SlippingWhileSaving { .. } => NoticeKind::SlippingWhileSaving,
            Notice::NothingDue => NoticeKind::NothingDue,
            Notice::BackAfterAbsence { .. } => NoticeKind::BackAfterAbsence,
            Notice::ExamPace { .. } => NoticeKind::ExamPace,
            Notice::PrincipleTravelled { .. } => NoticeKind::PrincipleTravelled,
            Notice::BestHour { .. } => NoticeKind::BestHour,
            Notice::KnownRhythm { .. } => NoticeKind::KnownRhythm,
            Notice::NeverTakesThese { .. } => NoticeKind::NeverTakesThese,
        }
    }

    /// The observation, in words.
    ///
    /// Three voices over one fact. [`Tone::Roast`] is allowed to be rude about
    /// the *behaviour* and never about the person or their ability - "this pile
    /// is a museum" is fair game, "you are slow" is not, and the difference is
    /// the whole reason the setting can exist at all.
    ///
    /// Every line states the evidence it was built from. A companion that says
    /// "you seem to be struggling" is guessing; one that says "eleven seconds
    /// against your usual six" is not, and only the second is worth trusting.
    pub fn say(&self, tone: Tone) -> String {
        match self {
            Notice::KnownButSlow { concept, pace_ms, typical_ms } => {
                let name = leaf(concept);
                let slow = seconds(*pace_ms);
                let usual = seconds(*typical_ms);
                match tone {
                    Tone::Plain => {
                        format!("You know {name}, but it takes you {slow}s against your usual {usual}s.")
                    }
                    Tone::Warm => {
                        format!("{name} is there - it just takes {slow}s to arrive, against your usual {usual}s. Worth drilling for speed rather than relearning.")
                    }
                    Tone::Roast => {
                        format!("You do know {name}. You take {slow}s to prove it, though, and your usual is {usual}s. The exam will not wait for the dramatic pause.")
                    }
                }
            }

            Notice::SavedAndNeverOpened { count, oldest_days } => match tone {
                Tone::Plain => {
                    format!("{count} saved things are still unopened. The oldest has waited {oldest_days} days.")
                }
                Tone::Warm => {
                    format!("{count} things are still waiting, one of them {oldest_days} days. No rush - but archiving what you will never read is allowed too.")
                }
                Tone::Roast => {
                    format!("{count} unopened, oldest {oldest_days} days. At this point it is not a reading list, it is a museum.")
                }
            },

            Notice::ReadingWithoutReviewing { saved } => match tone {
                Tone::Plain => {
                    format!("{saved} things saved and nothing reviewed yet. Saving is not the part that sticks.")
                }
                Tone::Warm => {
                    format!("You have saved {saved} things - good instinct. The part that makes them stay is the reviewing, and none of that has happened yet.")
                }
                Tone::Roast => {
                    format!("{saved} saves. Zero reviews. You are building a library, not a memory. One of those turns up in the exam hall.")
                }
            },

            Notice::SlippingWhileSaving { slipping, unread } => match tone {
                Tone::Plain => {
                    format!("{slipping} concepts are cooling while {unread} new things wait unread.")
                }
                Tone::Warm => {
                    format!("{slipping} concepts are slipping and {unread} new things are waiting. Shoring up what you had beats adding more, today.")
                }
                Tone::Roast => {
                    format!("{slipping} concepts leaking out, {unread} more queued to come in. The pile is growing at both ends.")
                }
            },

            Notice::NothingDue => match tone {
                Tone::Plain => "Nothing due and nothing unread. You are genuinely caught up.".into(),
                Tone::Warm => "Nothing due, nothing waiting. That is rare - take the evening.".into(),
                Tone::Roast => {
                    "Nothing due. Nothing unread. Suspicious, frankly - but no, you are actually caught up.".into()
                }
            },

            Notice::BackAfterAbsence { days, due } => match tone {
                Tone::Plain => format!("{days} days away. {due} cards are waiting."),
                Tone::Warm => {
                    format!("Been {days} days. {due} cards waiting, and none of them are angry about it - start with five.")
                }
                Tone::Roast => {
                    format!("{days} days. The {due} cards waited. Cards are very patient, unlike the calendar.")
                }
            },

            Notice::ExamPace { days_left, uncovered } => match tone {
                Tone::Plain => {
                    format!("{days_left} days to the exam. {uncovered} concepts in scope you have not touched.")
                }
                Tone::Warm => {
                    format!("{days_left} days left, {uncovered} concepts still untouched. That is a plan, not a panic - the roadmap orders them by what unlocks most.")
                }
                Tone::Roast => {
                    format!("{days_left} days. {uncovered} concepts you have never once looked at. The syllabus is not going to shrink out of politeness.")
                }
            },

            Notice::PrincipleTravelled { principle, seen_in } => {
                let one = leaf(principle);
                let other = leaf(seen_in);
                match tone {
                    Tone::Plain => format!("{one}, which you know, is underneath {other} as well."),
                    Tone::Warm => {
                        format!("{one} turned up again - it is underneath {other} too. That is the same idea paying for itself twice.")
                    }
                    Tone::Roast => {
                        format!("{one} is under {other} as well. You already did the hard part and did not notice.")
                    }
                }
            }

            Notice::BestHour { hour, rate, otherwise, reviews } => {
                let window = format!("{hour:02}:00");
                let good = percent(*rate);
                let rest = percent(*otherwise);
                match tone {
                    Tone::Plain => {
                        format!("Around {window} you get {good}% right. The rest of the day it is {rest}%, over {reviews} reviews.")
                    }
                    Tone::Warm => {
                        format!("{window} is your hour - {good}% right there against {rest}% otherwise, over {reviews} reviews. Worth saving the hard cards for it.")
                    }
                    Tone::Roast => {
                        format!("{good}% right around {window}, {rest}% the rest of the time. {reviews} reviews say you are a {window} person and you have been fighting it.")
                    }
                }
            }

            Notice::KnownRhythm { days, visits } => {
                // "every 1 days" is the kind of sentence that tells a reader
                // nobody was watching. A companion that writes its own copy has
                // to be able to count.
                let cadence = match days {
                    1 => "every day".to_owned(),
                    2 => "every other day".to_owned(),
                    other => format!("about every {other} days"),
                };
                match tone {
                    Tone::Plain => format!("You come back {cadence}, over {visits} visits."),
                    Tone::Warm => {
                        format!("{visits} visits, {cadence}. That is a real habit - the scheduler is built for exactly this.")
                    }
                    Tone::Roast => {
                        format!("{cadence}, {visits} times running. Predictable. Which, for spaced repetition, is the highest compliment available.")
                    }
                }
            }

            Notice::NeverTakesThese { kind, taken, waiting } => {
                let these = plural_kind(*kind);
                match tone {
                    Tone::Plain => {
                        format!("You have taken {taken} suggestions and never a {these}. {waiting} are waiting.")
                    }
                    Tone::Warm => {
                        format!("{taken} suggestions taken, never a {these} - and {waiting} are waiting. Archiving them is a real answer.")
                    }
                    Tone::Roast => {
                        format!("{taken} suggestions taken. Not one {these}. There are {waiting} of them in there and we both know how this ends.")
                    }
                }
            }
        }
    }
}

/// Something to do with the time available.
///
/// Ordered by the core, never by a surface: what is worth doing with twenty
/// minutes is a judgement about this user's state, which is exactly the kind of
/// thing ADR-0002 says does not live in JavaScript.
#[derive(Clone, PartialEq, Debug)]
pub enum Suggestion {
    /// Work the queue.
    Review {
        /// How many are due.
        cards: usize,
        /// Roughly how long.
        minutes: u32,
    },
    /// Watch something saved.
    Watch {
        /// Which capture.
        capture: CaptureId,
        /// Its title.
        title: String,
        /// Its length, when known.
        minutes: Option<u32>,
    },
    /// Read something saved.
    Read {
        /// Which capture.
        capture: CaptureId,
        /// Its title.
        title: String,
        /// Estimated reading time.
        minutes: u32,
    },
    /// Look at something kept as an image.
    Look {
        /// Which capture.
        capture: CaptureId,
        /// Its title.
        title: String,
    },
    /// Open a workings page, with no goal at all.
    ///
    /// Deliberately offered last and only when there is room: curiosity is the
    /// thing that survives the exam (ADR-0013), and an app that only ever
    /// suggests work is an app people stop opening once the exam is over.
    Wander {
        /// What to look at.
        concept: ConceptId,
    },
}

impl Suggestion {
    /// Which kind this is - the tag that goes in the log when it is taken.
    pub fn kind(&self) -> SuggestionKind {
        match self {
            Suggestion::Review { .. } => SuggestionKind::Review,
            Suggestion::Watch { .. } => SuggestionKind::Watch,
            Suggestion::Read { .. } => SuggestionKind::Read,
            Suggestion::Look { .. } => SuggestionKind::Look,
            Suggestion::Wander { .. } => SuggestionKind::Wander,
        }
    }

    /// How long this would take, when that is knowable.
    pub fn minutes(&self) -> Option<u32> {
        match self {
            Suggestion::Review { minutes, .. } => Some(*minutes),
            Suggestion::Watch { minutes, .. } => *minutes,
            Suggestion::Read { minutes, .. } => Some(*minutes),
            // An image and a wander are both "a couple of minutes" and neither
            // is measurable. Saying so beats inventing a number.
            Suggestion::Look { .. } | Suggestion::Wander { .. } => None,
        }
    }

    /// The offer, in words, naming a concept by its id's last segment.
    ///
    /// Prefer [`Suggestion::say_naming`] wherever the concept's real name is to
    /// hand: "factors multiples" is a slug with the hyphen taken out, and a
    /// reader was shown it on the popup until 24 Sep 2026.
    pub fn say(&self) -> String {
        self.say_naming(&leaf)
    }

    /// The offer, in words, with `name` saying what a concept is called.
    ///
    /// The wire passes the lexicon's title, so a wander reads *"how Factors and
    /// multiples works"*. Counts agree with their nouns (*1 minute*, never *1
    /// minutes*), and the offer and its length are joined by the em dash every
    /// other sentence in the core uses, rather than a hyphen.
    pub fn say_naming(&self, name: &dyn Fn(&ConceptId) -> String) -> String {
        match self {
            Suggestion::Review { cards, minutes } => {
                format!(
                    "Review {} \u{2014} about {}.",
                    counted(*cards as u64, "card", "cards"),
                    counted(u64::from(*minutes), "minute", "minutes")
                )
            }
            Suggestion::Watch { title, minutes: Some(minutes), .. } => {
                format!(
                    "Watch \"{title}\" \u{2014} {}, and you saved it for a reason.",
                    counted(u64::from(*minutes), "minute", "minutes")
                )
            }
            Suggestion::Watch { title, minutes: None, .. } => {
                format!("Watch \"{title}\" \u{2014} you saved it and never came back.")
            }
            Suggestion::Read { title, minutes, .. } => {
                format!(
                    "Read \"{title}\" \u{2014} about {}.",
                    counted(u64::from(*minutes), "minute", "minutes")
                )
            }
            Suggestion::Look { title, .. } => {
                format!("Look again at \"{title}\".")
            }
            Suggestion::Wander { concept } => {
                format!("Or just look at how {} works. No reason needed.", name(concept))
            }
        }
    }
}

/// Everything the companion needs to judge the moment.
///
/// A context struct rather than five parameters, because the list will grow and
/// because it makes the one rule visible: the companion **reads** state and
/// never holds it. Assembled by `Session`, which is the only thing that can see
/// the graph and the syllabus at once.
pub struct Facts<'a> {
    /// What the user knows.
    pub knowledge: &'a Knowledge,
    /// What the user has saved.
    pub library: &'a Library,
    /// Cards due right now.
    pub due: usize,
    /// Roughly how long those would take.
    pub review_minutes: u32,
    /// Days until the exam, when one is set.
    pub days_to_exam: Option<i64>,
    /// Concepts in scope that have never been touched.
    pub uncovered: usize,
    /// How far the surface's clock is from UTC, in minutes.
    ///
    /// Enters as a parameter for exactly the reason [`Now`] does: the core
    /// holds no timezone, and anything that needs one takes it as an argument
    /// so replay stays pure. Thirty-minute offsets are real and supported.
    pub utc_offset_minutes: i16,
}

/// How many whole weeks a promise is judged over.
///
/// **Whole weeks, and that is not a detail.** A window of any other length
/// gives some weekdays more chances than others, so "you have never once done a
/// Wednesday" would sometimes mean "Wednesday came round twice and Monday four
/// times". Four weeks is long enough for a weekly promise to have been tested
/// and short enough that a bad month two years ago is not still being cited.
const KEPT_WINDOW_DAYS: i64 = 28;

/// How many chances a weekday needs before "never" is a fact rather than a mood.
const NEVER_AFTER: usize = 3;

/// A promise, and what it came to.
///
/// The join nothing in this system performed until it existed: `RoutineSet` is
/// an **intention** and the op log is a **record**, and they had never been in
/// the same function. `Cue::KnownRhythm` learns the rhythm somebody actually
/// has; this measures the one they said they wanted.
///
/// **It is deliberately not a streak.** There is no consecutive count, nothing
/// resets to zero, and a missed week cannot break it - it is a distribution
/// over a fixed window, so it reports the same fact whether it is read on a
/// good day or a bad one. A chain gets more frightening every morning whether
/// or not anything about the reader changed; this only moves when they do.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Kept {
    /// Occasions the promise asked for inside the window, already past.
    ///
    /// Today is never counted. A day that is not over cannot have been missed,
    /// and telling somebody at nine in the morning that they have failed is the
    /// exact behaviour this whole design refuses.
    pub asked: usize,
    /// How many of those they turned up for.
    pub kept: usize,
    /// The same, split by weekday, in the order the routine names them.
    ///
    /// **The split is the feature.** "9 of 15" is a scold; "9 of 15, and never
    /// once on a Wednesday" is a fact somebody can act on - and the action is
    /// to drop Wednesday, which makes the promise smaller and true.
    pub by_day: Vec<DayKept>,
    /// Weekdays that came round at least [`NEVER_AFTER`] times and were never
    /// once kept. What a surface offers to remove from the routine.
    pub never: Vec<Weekday>,
}

/// One weekday of a promise, and how it went.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct DayKept {
    /// Which day.
    pub day: Weekday,
    /// How many times it came round inside the window, already past.
    pub asked: usize,
    /// How many of those they turned up for.
    pub kept: usize,
}

/// Whether an op is somebody doing something *with the material*, as opposed
/// to telling the app about themselves or the app talking to itself.
///
/// The question [`Companion::kept`] answers is "did you study on the Mondays
/// you promised", and changing your theme on a Monday is not studying. The one
/// that caught this was the drop offer itself: taking it writes a `RoutineSet`,
/// which would have marked the day you gave up on Wednesdays as a day you
/// turned up.
///
/// `active_days` - which feeds rapport and rhythm - deliberately counts **every**
/// op, because "a sign of life" is a different question with a different right
/// answer. These two must not be collapsed.
///
/// Routed through [`OpKind::category`] rather than listing variants, so a new
/// op kind cannot silently start or stop counting: it lands in a category and
/// this follows. See I-15.
fn is_work(kind: &OpKind) -> bool {
    matches!(
        kind.category(),
        Category::Capture
            | Category::Annotation
            | Category::Authoring
            | Category::Knowledge
            | Category::Learning
    )
}

/// Which weekday a day number is.
///
/// Day 0 of the epoch was a Thursday, which is where the 3 comes from. Pure
/// arithmetic on a *local* day number - the localising happens before this.
pub(crate) const fn weekday_of(day: i64) -> Weekday {
    match (day + 3).rem_euclid(7) {
        0 => Weekday::Mon,
        1 => Weekday::Tue,
        2 => Weekday::Wed,
        3 => Weekday::Thu,
        4 => Weekday::Fri,
        5 => Weekday::Sat,
        _ => Weekday::Sun,
    }
}

/// What the companion knows about the user's wishes, and what it has said.
///
/// A projection: pure, no clock. Everything time-dependent is resolved in
/// [`Companion::notice`], which takes [`Now`] and is therefore a Query.
#[derive(Clone, Default, Debug)]
pub struct Companion {
    routine: Option<Routine>,
    tone: Tone,
    watching: bool,
    /// Whether the reader asked for the plain plan (ADR-0056). Stored as the
    /// refusal rather than the grant so the derived default - false - is the
    /// adaptations being on, which is what no op means.
    plain_plan: bool,
    shown: BTreeSet<NoticeKind>,
    saves: u32,
    reviews: u32,
    last_op_at: Option<Timestamp>,
    recent_touches: Vec<ConceptId>,
    goal: Option<Timestamp>,
    /// The date named for each exam, latest naming winning.
    ///
    /// `goal` is the most recent date named for anything, which is all a reader
    /// with one path needs. Somebody following two needs to know *which* of
    /// them has a date before anything can say "its exam is 38 days out".
    goals: BTreeMap<crate::ids::ExamId, Timestamp>,
    /// Every day this person did anything, as a day number. The raw material
    /// for both rapport and rhythm.
    active_days: BTreeSet<i64>,
    /// Every half-hour of the epoch in which they did anything.
    ///
    /// Coarser than the ops and finer than `active_days`, and the granularity
    /// is the entire point: **a day number cannot be moved into somebody's
    /// local time after the fact**, and "did you turn up on the Wednesdays you
    /// promised" is a question about *their* Wednesday, not about UTC's. A
    /// reader at -08:00 studying at seven in the evening is logged on the
    /// following UTC day, so a routine checked against day numbers would score
    /// every single kept Wednesday as a missed one.
    ///
    /// Half-hours because several real offsets are `:30`, and because it bounds
    /// the cost - somebody active two hours a day for a decade is fourteen
    /// thousand entries. The two `:45` offsets that exist (Nepal, Chatham) can
    /// misplace activity within a quarter hour of local midnight, which is the
    /// one hour nobody's routine names.
    ///
    /// **Only work counts here** - see [`is_work`]. `active_days` counts every
    /// op; this counts the ones where somebody did something with the material.
    /// A promise to study is not kept by opening the settings.
    active_half_hours: BTreeSet<i64>,
    /// When each weekday of the standing routine was first promised.
    ///
    /// **Per weekday, not per routine**, and the difference is the whole
    /// behaviour of the one action this feature offers. Dropping Wednesday does
    /// not change the Monday commitment, so the Monday record is still evidence
    /// about it - and a single date for the whole routine would reset on every
    /// edit, which means **taking the app's own advice would erase your track
    /// record**. An app whose only suggestion punishes you for following it is
    /// worse than one that suggests nothing.
    ///
    /// A weekday that leaves the routine is forgotten, so adding it back later
    /// starts its record fresh rather than resurrecting a stale one.
    ///
    /// Attendance *before* a promise is still not evidence about keeping it:
    /// somebody who sets a routine on Friday is not told they kept it all week.
    promised: BTreeMap<Weekday, Timestamp>,
    /// What they actually pick, by kind. The only feedback in the system.
    taken: BTreeMap<SuggestionKind, u32>,
    /// Review outcomes by half-hour slot of the UTC day, as (right, total).
    ///
    /// Bucketed rather than kept per review, so a decade of study costs 48
    /// entries. Half-hours because several of the timezones this is built for
    /// are offset by thirty minutes, and rotating whole hours would smear an
    /// Indian evening across two slots.
    slots: BTreeMap<i64, (u32, u32)>,
}

impl Projection for Companion {
    fn apply(&mut self, op: &Op) {
        // Every op is a sign of life, and "when did they last do anything" is
        // the whole of Cue::BackAfterAbsence. Taken from the op, never a clock.
        self.last_op_at = Some(op.at);
        self.active_days.insert(op.at.as_millis().div_euclid(DAY_MS));
        if is_work(&op.kind) {
            self.active_half_hours.insert(op.at.as_millis().div_euclid(HALF_HOUR_MS));
        }

        match &op.kind {
            OpKind::RoutineSet { days, hour, minutes } => {
                // A later routine supersedes an earlier one, the way every
                // correction in this log does. Nothing is edited.
                // Days that stayed keep the date they were first promised;
                // days that left are forgotten. See `promised`.
                self.promised.retain(|day, _| days.contains(day));
                for day in days {
                    self.promised.entry(*day).or_insert(op.at);
                }
                self.routine =
                    Some(Routine { days: days.clone(), hour: *hour, minutes: *minutes });
            }

            OpKind::ToneChosen { tone } => self.tone = *tone,

            // The exam date has been in the schema since v1 and nothing has
            // ever read it. Pacing is the first thing that needs it, and it
            // lands here rather than in a projection of its own because the
            // companion is the only thing that acts on a deadline.
            OpKind::GoalSet { exam, target } => {
                self.goal = Some(*target);
                self.goals.insert(exam.clone(), *target);
            }

            OpKind::WatchingAllowed { granted } => self.watching = *granted,

            OpKind::AdaptingAllowed { granted } => self.plain_plan = !granted,

            OpKind::NoticeShown { notice } => {
                self.shown.insert(*notice);
            }

            OpKind::CaptureSaved { .. } => self.saves = self.saves.saturating_add(1),

            OpKind::CardReviewed { grade, .. } => {
                self.reviews = self.reviews.saturating_add(1);

                // Which half-hour of the day, and whether it went well. The
                // slot is UTC here and rotated into local time at query time,
                // because the core has no timezone and should not acquire one.
                let slot = op.at.as_millis().div_euclid(HALF_HOUR_MS).rem_euclid(SLOTS);
                let tally = self.slots.entry(slot).or_insert((0, 0));
                tally.1 = tally.1.saturating_add(1);
                if !grade.is_lapse() {
                    tally.0 = tally.0.saturating_add(1);
                }
            }

            OpKind::SuggestionFollowed { kind } => {
                *self.taken.entry(*kind).or_insert(0) += 1;
            }

            OpKind::ConceptTouched { concept, .. } => {
                // Newest last, bounded. A concept touched twice moves to the
                // front rather than occupying two slots.
                self.recent_touches.retain(|seen| seen != concept);
                self.recent_touches.push(concept.clone());
                if self.recent_touches.len() > RECENT_TOUCHES {
                    self.recent_touches.remove(0);
                }
            }

            _ => {}
        }
    }
}

impl Companion {
    /// When the user said they mean to work, if they ever said.
    pub fn routine(&self) -> Option<&Routine> {
        self.routine.as_ref()
    }

    /// What the standing routine came to, over the last four weeks.
    ///
    /// `None` when nothing was ever promised - and the default routine, which
    /// has no days in it, counts as nothing promised. A surface must draw that
    /// absence rather than a zero: "you have kept 0 of 0" is a sentence about
    /// somebody who never made a promise, and it reads as an accusation.
    ///
    /// A Query, not a projection method, for the usual reason: it takes [`Now`]
    /// and an offset, and neither may touch `apply`.
    pub fn kept(&self, now: Now, utc_offset_minutes: i16) -> Option<Kept> {
        let routine = self.routine.as_ref()?;
        if routine.days.is_empty() {
            return None;
        }

        let offset_ms = i64::from(utc_offset_minutes) * 60_000;
        let local_day = |millis: i64| (millis + offset_ms).div_euclid(DAY_MS);

        // Yesterday, not today. Today is not over, and a day that is not over
        // cannot have been missed.
        let last = local_day(now.instant().as_millis()) - 1;

        let window = last - KEPT_WINDOW_DAYS + 1;

        // Each weekday starts counting the day *after* it was promised: the
        // hour it names may already have passed when somebody set it.
        let from = |day: &Weekday| {
            self.promised
                .get(day)
                .map_or(window, |at| window.max(local_day(at.as_millis()) + 1))
        };

        let showed_up: BTreeSet<i64> =
            self.active_half_hours.iter().map(|slot| local_day(slot * HALF_HOUR_MS)).collect();

        let mut counting: Vec<(DayKept, i64)> = routine
            .days
            .iter()
            .map(|day| (DayKept { day: *day, asked: 0, kept: 0 }, from(day)))
            .collect();

        let first = counting.iter().map(|(_, from)| *from).min().unwrap_or(window);
        for day in first..=last {
            let weekday = weekday_of(day);
            let Some((row, from)) = counting.iter_mut().find(|(row, _)| row.day == weekday)
            else {
                continue;
            };
            // This weekday may have joined the routine later than another.
            if day < *from {
                continue;
            }
            row.asked += 1;
            if showed_up.contains(&day) {
                row.kept += 1;
            }
        }

        let by_day: Vec<DayKept> = counting.into_iter().map(|(row, _)| row).collect();

        Some(Kept {
            asked: by_day.iter().map(|row| row.asked).sum(),
            kept: by_day.iter().map(|row| row.kept).sum(),
            never: by_day
                .iter()
                .filter(|row| row.asked >= NEVER_AFTER && row.kept == 0)
                .map(|row| row.day)
                .collect(),
            by_day,
        })
    }

    /// How the user asked to be spoken to.
    pub fn tone(&self) -> Tone {
        self.tone
    }

    /// When the exam is, if one has been named.
    pub fn exam_date(&self) -> Option<Timestamp> {
        self.goal
    }

    /// When one particular exam is, if the reader named a date for it.
    ///
    /// [`Companion::exam_date`] is the most recent date named for anything,
    /// which is right for a reader with one path. Somebody following two needs
    /// to know which of them has a date - see `Session::mix`.
    pub fn goal_for(&self, exam: &crate::ids::ExamId) -> Option<Timestamp> {
        self.goals.get(exam).copied()
    }

    /// Whether the user allowed activity signals to be used.
    ///
    /// **Defaults to false and is never inferred.** Nothing in the core reads
    /// an activity signal without this returning true, and a surface that
    /// collects one anyway is breaking rule 4 of `AGENTS.md`, not this type.
    pub fn may_watch(&self) -> bool {
        self.watching
    }

    /// Whether the plan may adapt to how the reader studies (ADR-0056).
    ///
    /// **True with no op**, the opposite default from [`Companion::may_watch`]:
    /// this is a preference over the reader's own log, not consent to read a
    /// new signal, and every adaptation is silent until it has evidence anyway.
    pub fn may_adapt(&self) -> bool {
        !self.plain_plan
    }

    /// Whether a notice has already been made.
    pub fn already_said(&self, notice: NoticeKind) -> bool {
        self.shown.contains(&notice)
    }

    /// How well the app knows this person.
    ///
    /// Counted in days they actually showed up, not days since install. Someone
    /// who installed it in March and opened it twice is a stranger in August,
    /// and telling them what their best hour is would be a lie with a number in
    /// it.
    pub fn rapport(&self) -> Rapport {
        match self.active_days.len() {
            days if days >= KNOWN_DAYS => Rapport::Known,
            days if days >= FAMILIAR_DAYS => Rapport::Familiar,
            _ => Rapport::New,
        }
    }

    /// How this person studies, read from what they have done.
    ///
    /// Ordered, and the order is the judgement: collecting-without-reviewing is
    /// the loudest signal there is, so it is checked first even for somebody who
    /// is also bursty. Nothing here is a diagnosis - see [`Archetype`].
    pub fn archetype(&self, facts: &Facts) -> Archetype {
        // Reading a personality off four actions is how an app tells somebody
        // who they are on their second day and gets it wrong in public.
        if self.rapport() == Rapport::New || self.saves + self.reviews < 20 {
            return Archetype::Unknown;
        }

        if self.saves >= 10 && self.saves >= MAGPIE_RATIO * self.reviews.max(1) {
            return Archetype::Magpie;
        }

        let right: u32 = self.slots.values().map(|(right, _)| right).sum();
        let asked: u32 = self.slots.values().map(|(_, all)| all).sum();
        let accurate = asked > 0 && rate(right, asked) >= DELIBERATE_ACCURACY;
        let unhurried = match facts.knowledge.typical_pace() {
            Some(pace) => pace >= DELIBERATE_MS,
            None => false,
        };

        if accurate && unhurried {
            return Archetype::Deliberate;
        }

        if self.is_bursty() {
            return Archetype::Crammer;
        }

        Archetype::Steady
    }

    /// Whether the gaps between visits are spiky rather than even.
    ///
    /// Compares the longest gap against the usual one. Somebody who studies
    /// daily for a week and then vanishes for a month is a different learner
    /// from somebody who studies every third day forever, and the two want
    /// different things offered to them.
    fn is_bursty(&self) -> bool {
        let usual = match self.rhythm(FAMILIAR_DAYS) {
            Some(usual) => usual,
            None => return false,
        };

        let days: Vec<i64> = self.active_days.iter().copied().collect();
        let longest = days.windows(2).map(|pair| pair[1] - pair[0]).max().unwrap_or(0);

        longest >= usual * CRAMMER_SPIKE
    }

    /// The typical gap between visits, in days.
    ///
    /// Median, so one holiday does not become the rhythm. `None` until there
    /// are enough visits for the word to mean anything.
    pub fn rhythm(&self, visits: usize) -> Option<i64> {
        if self.active_days.len() < visits {
            return None;
        }

        let days: Vec<i64> = self.active_days.iter().copied().collect();
        let mut gaps: Vec<i64> = days.windows(2).map(|pair| pair[1] - pair[0]).collect();
        if gaps.is_empty() {
            return None;
        }

        gaps.sort_unstable();
        Some(gaps[(gaps.len() - 1) / 2].max(1))
    }

    /// How long away counts as away, for *this* person.
    ///
    /// The self-learning half of `BackAfterAbsence`, and the reason it is not a
    /// constant: someone who studies daily has vanished after four days, and
    /// someone who studies every other Sunday has not. A fixed threshold would
    /// nag the second person constantly and never notice the first one leaving.
    ///
    /// `floor` is the shortest gap that could ever count, so a brand-new user
    /// with no rhythm yet is not told they have been away after one day.
    pub fn absence_after(&self, floor: i64) -> i64 {
        match self.rhythm(FAMILIAR_DAYS) {
            Some(usual) => (usual * 3).max(2),
            None => floor,
        }
    }

    /// The best half-hour slot of the local day, if one stands out.
    ///
    /// `utc_offset_minutes` is what the surface's clock is offset by - passed
    /// in for the same reason [`Now`] is, so that the core keeps no timezone
    /// and this stays a pure function of the log plus its arguments.
    ///
    /// Returns the local hour, the pass rate in the best two-hour window, the
    /// rate over the rest of the day, and how many reviews that is drawn from.
    pub fn best_hour(
        &self,
        samples: u32,
        utc_offset_minutes: i16,
    ) -> Option<(u8, f64, f64, u32)> {
        let total: u32 = self.slots.values().map(|(_, all)| all).sum();
        if total < samples {
            return None;
        }

        let shift = i64::from(utc_offset_minutes).div_euclid(30);
        let mut local = vec![(0u32, 0u32); SLOTS as usize];
        for (slot, (right, all)) in &self.slots {
            let at = (slot + shift).rem_euclid(SLOTS) as usize;
            local[at].0 += right;
            local[at].1 += all;
        }

        // A two-hour window, because nobody is good at 19:00 and bad at 19:30,
        // and four adjacent slots is enough to be a time of day rather than a
        // coincidence.
        let mut best: Option<(usize, u32, u32)> = None;
        for start in 0..SLOTS as usize {
            let (mut right, mut all) = (0, 0);
            for step in 0..4 {
                let (r, a) = local[(start + step) % SLOTS as usize];
                right += r;
                all += a;
            }
            if all * 4 < total {
                // Fewer than a quarter of their reviews: too thin to compare.
                continue;
            }
            // Spelled out rather than `is_none_or`, which is newer than the
            // MSRV this repo pins - and `map_or(true, ..)` is what the current
            // clippy tells you to replace with `is_none_or`, so the loop closes.
            let better = match best {
                None => true,
                Some((_, best_right, best_all)) => {
                    rate(right, all) > rate(best_right, best_all)
                }
            };
            if better {
                best = Some((start, right, all));
            }
        }

        let (start, right, all) = best?;
        let elsewhere_right = self.slots.values().map(|(r, _)| r).sum::<u32>() - right;
        let elsewhere_all = total - all;

        let here = rate(right, all);
        let there = rate(elsewhere_right, elsewhere_all);

        // The hour to *name* is where the reviews actually are, not where the
        // window happens to begin - a two-hour window can start ninety minutes
        // before anything happened and still win, and "you are good at 00:00"
        // is a strange thing to tell someone who studies at 02:00.
        let densest = (0..4)
            .map(|step| (start + step) % SLOTS as usize)
            .max_by_key(|slot| local[*slot].1)
            .unwrap_or(start);

        // Only worth saying if the difference is a difference.
        (here - there >= HOUR_EDGE)
            .then(|| ((densest as i64 / 2).rem_euclid(24) as u8, here, there, total))
    }

    /// A kind of suggestion this person has never once taken.
    ///
    /// Needs no record of what was *offered*: having taken plenty of other
    /// things while never taking this one, with several of them sitting there,
    /// is evidence enough. Recording every offer would put a line in the log
    /// every time the popup opened, which is a high price for a slightly
    /// tidier denominator.
    pub fn never_taken(&self, after: u32) -> Option<SuggestionKind> {
        let total: u32 = self.taken.values().sum();
        if total < after {
            return None;
        }

        [SuggestionKind::Watch, SuggestionKind::Read, SuggestionKind::Look]
            .into_iter()
            .find(|kind| !self.taken.contains_key(kind))
    }

    /// How often this person takes a kind of offer. Zero is meaningful.
    pub fn appetite(&self, kind: SuggestionKind) -> u32 {
        self.taken.get(&kind).copied().unwrap_or(0)
    }

    /// The one thing worth saying right now, if anything is.
    ///
    /// At most one, ever - the same rule the disclosure ladder enforces, for
    /// the same reason: two observations in one sitting reads as a lecture, and
    /// a companion that lectures gets closed.
    pub fn notice(&self, facts: &Facts, now: Now) -> Option<Notice> {
        let rapport = self.rapport();

        REPERTOIRE
            .iter()
            // Not a drip-feed. A beat above `New` is one whose evidence does
            // not exist yet for this person, so firing it early would mean
            // saying something unfounded in a confident voice.
            .filter(|beat| beat.needs <= rapport)
            .filter(|beat| !self.already_said(beat.notice))
            .find_map(|beat| self.fires(beat.cue, facts, now))
    }

    /// Whether one cue holds, and the evidence if it does.
    ///
    /// Public so a surface can show its working. *"Eleven seconds against your
    /// usual six"* is worth infinitely more than an unexplained nudge, and this
    /// is what makes that possible.
    pub fn fires(&self, cue: Cue, facts: &Facts, now: Now) -> Option<Notice> {
        match cue {
            Cue::ExamPace { within_days } => {
                let days_left = facts.days_to_exam?;
                (days_left <= within_days && days_left >= 0 && facts.uncovered > 0)
                    .then_some(Notice::ExamPace { days_left, uncovered: facts.uncovered })
            }

            Cue::BackAfterAbsence { days } => {
                let last = self.last_op_at?;
                let away = last.days_until(now.instant()) as i64;
                // `days` is a floor, not the threshold. What counts as away is
                // learned from this person's own rhythm - see `absence_after`.
                (away >= self.absence_after(days) && facts.due > 0)
                    .then_some(Notice::BackAfterAbsence { days: away, due: facts.due })
            }

            Cue::SlippingWhileSaving { slipping, unread } => {
                let cooling = facts
                    .knowledge
                    .concepts()
                    .filter(|concept| {
                        facts.knowledge.temperature(concept, now) == Temperature::Cooling
                    })
                    .count();
                let waiting = facts.library.in_state(TriageState::Inbox).len();

                (cooling >= slipping && waiting >= unread).then_some(
                    Notice::SlippingWhileSaving { slipping: cooling, unread: waiting },
                )
            }

            Cue::ReadingWithoutReviewing { saves } => (self.saves >= saves
                && self.reviews == 0)
                .then_some(Notice::ReadingWithoutReviewing { saved: self.saves }),

            Cue::KnownButSlow => {
                let typical = facts.knowledge.typical_pace()?;
                let (concept, pace) = facts.knowledge.known_but_slow(now).into_iter().next()?;
                Some(Notice::KnownButSlow { concept, pace_ms: pace, typical_ms: typical })
            }

            Cue::SavedAndNeverOpened { count, days } => {
                let unopened: Vec<&crate::projection::Item> = facts
                    .library
                    .in_state(TriageState::Inbox)
                    .into_iter()
                    .filter(|item| item.highlights.is_empty())
                    .collect();

                if unopened.len() < count {
                    return None;
                }

                let oldest = unopened
                    .iter()
                    .map(|item| item.saved_at.days_until(now.instant()) as i64)
                    .max()?;

                (oldest >= days).then_some(Notice::SavedAndNeverOpened {
                    count: unopened.len(),
                    oldest_days: oldest,
                })
            }

            Cue::PrincipleTravelled => {
                // Walk the newest touch first: the feeling being caught is
                // about the thing in front of them right now.
                for seen_in in self.recent_touches.iter().rev() {
                    for principle in facts.knowledge.prerequisites_of(seen_in) {
                        if &principle == seen_in {
                            continue;
                        }
                        if facts.knowledge.temperature(&principle, now) == Temperature::Mastered
                        {
                            return Some(Notice::PrincipleTravelled {
                                principle,
                                seen_in: seen_in.clone(),
                            });
                        }
                    }
                }
                None
            }

            Cue::BestHour { samples } => {
                let (hour, rate, otherwise, reviews) =
                    self.best_hour(samples, facts.utc_offset_minutes)?;
                Some(Notice::BestHour { hour, rate, otherwise, reviews })
            }

            Cue::KnownRhythm { visits } => {
                let days = self.rhythm(visits)?;
                // A rhythm of one day is "you use it daily", which is a nice
                // thing to be told once. A rhythm of thirty is not a rhythm.
                (days <= 14)
                    .then_some(Notice::KnownRhythm { days, visits: self.active_days.len() })
            }

            Cue::NeverTakesThese { taken } => {
                let kind = self.never_taken(taken)?;
                let waiting = facts
                    .library
                    .in_state(TriageState::Inbox)
                    .into_iter()
                    .filter(|item| family_of(item.kind) == kind)
                    .count();

                // Only worth saying if there is actually a pile of them. "You
                // never watch videos" to someone with no videos is noise.
                (waiting >= 3).then_some(Notice::NeverTakesThese {
                    kind,
                    taken: self.taken.values().sum(),
                    waiting,
                })
            }

            Cue::NothingDue => {
                let waiting = facts.library.in_state(TriageState::Inbox).len();
                // Never to someone who has done nothing: an empty app is not an
                // achievement, and congratulating it is how an app gets deleted
                // on day one.
                (facts.due == 0 && waiting == 0 && self.reviews > 0)
                    .then_some(Notice::NothingDue)
            }
        }
    }

    /// What to do with `minutes`, best first.
    ///
    /// The order is the judgement: **due work first**, because a queue that
    /// slips is the one failure this whole app exists to prevent; then the
    /// longest-waiting saved thing that actually fits; then, if there is room
    /// left, somewhere to wander.
    ///
    /// Nothing that does not fit is offered. Suggesting a forty-minute video to
    /// someone with fifteen minutes is how a companion teaches you to ignore it.
    pub fn plan(&self, facts: &Facts, minutes: u32, now: Now) -> Vec<Suggestion> {
        let mut plan = Vec::new();
        let mut left = minutes;

        if facts.due > 0 && facts.review_minutes <= left {
            plan.push(Suggestion::Review { cards: facts.due, minutes: facts.review_minutes });
            left -= facts.review_minutes;
        }

        // Longest-waiting first, then by what this person actually takes.
        //
        // The learning half of the plan, and it needs no survey: of the things
        // offered, which get opened is free to collect and impossible to answer
        // dishonestly. Someone who has taken nine reads and never a video stops
        // being led with videos - not banned from them, just moved down, since
        // one taken video would immediately promote them again.
        let mut waiting = facts.library.in_state(TriageState::Inbox);
        waiting.sort_by_key(|item| item.saved_at.as_millis());
        waiting.sort_by_key(|item| std::cmp::Reverse(self.appetite(family_of(item.kind))));

        // At most one of each kind. Without this the cap and the oldest-first
        // order conspire: an inbox with twenty articles and one video offers
        // three articles forever and never once mentions the video - which is
        // the single most abandoned kind of save there is. A choice between
        // three similar things is not really a choice.
        let mut offered: BTreeSet<SuggestionKind> = BTreeSet::new();

        for item in waiting {
            // One slot is held back for somewhere to wander, so a plan never
            // becomes a wall of homework with no way out of it.
            if left == 0 || plan.len() >= PLAN_LIMIT - 1 {
                break;
            }

            let family = family_of(item.kind);
            if offered.contains(&family) {
                continue;
            }

            let suggestion = match item.kind {
                CaptureKind::Video => {
                    // A saved video with no measured length is still worth
                    // offering - it is the single most commonly abandoned kind
                    // of save, and refusing to mention it because nobody
                    // counted its minutes would be silly.
                    match item.minutes() {
                        Some(length) if length > left => continue,
                        length => Suggestion::Watch {
                            capture: item.capture.clone(),
                            title: item.title.clone(),
                            minutes: length,
                        },
                    }
                }
                CaptureKind::Screenshot => Suggestion::Look {
                    capture: item.capture.clone(),
                    title: item.title.clone(),
                },
                _ => match item.minutes() {
                    Some(length) if length <= left => Suggestion::Read {
                        capture: item.capture.clone(),
                        title: item.title.clone(),
                        minutes: length,
                    },
                    _ => continue,
                },
            };

            offered.insert(family);
            left = left.saturating_sub(suggestion.minutes().unwrap_or(2));
            plan.push(suggestion);
        }

        // Somewhere to be curious, when there is room and the map has anything
        // warm enough to be worth opening.
        //
        // Except for somebody who works in bursts with an exam close: browsing
        // is the right offer on an ordinary Tuesday and the wrong one when the
        // burst is the last one before the exam. This is the whole of what the
        // archetype changes - what gets offered, never what is true.
        let cramming = self.archetype(facts) == Archetype::Crammer
            && matches!(facts.days_to_exam, Some(days) if (0..=30).contains(&days));

        if left >= 2 && !cramming {
            if let Some(concept) = facts
                .knowledge
                .concepts()
                .find(|concept| facts.knowledge.temperature(concept, now) != Temperature::Unlit)
            {
                plan.push(Suggestion::Wander { concept: concept.clone() });
            }
        }

        plan
    }
}

/// The last segment of a namespaced concept id, as a human would say it.
///
/// `quant/arithmetic/ratio-proportion` is filing; "ratio proportion" is the
/// name. The surface does this too, for ids it renders itself - this exists
/// because the core writes whole sentences and cannot hand a slug to a reader.
fn leaf(concept: &ConceptId) -> String {
    concept.as_str().rsplit('/').next().unwrap_or(concept.as_str()).replace('-', " ")
}

/// A count and the noun that agrees with it: "1 minute", "5 minutes".
fn counted(n: u64, one: &str, many: &str) -> String {
    format!("{n} {}", if n == 1 { one } else { many })
}

/// Milliseconds as whole seconds, for a sentence.
fn seconds(ms: u32) -> u32 {
    ms.div_ceil(1_000)
}

/// Which kind of offer a saved thing would become.
///
/// One place, so the plan and `NeverTakesThese` can never disagree about
/// whether a PDF counts as a read.
fn family_of(kind: CaptureKind) -> SuggestionKind {
    match kind {
        CaptureKind::Video => SuggestionKind::Watch,
        CaptureKind::Screenshot => SuggestionKind::Look,
        _ => SuggestionKind::Read,
    }
}

/// A share, as a whole percentage, for a sentence.
fn percent(share: f64) -> u32 {
    (share * 100.0).round() as u32
}

/// Right out of total, or zero when nothing was asked.
fn rate(right: u32, total: u32) -> f64 {
    if total == 0 {
        return 0.0;
    }
    f64::from(right) / f64::from(total)
}

/// What to call a kind of offer in a sentence about several of them.
fn plural_kind(kind: SuggestionKind) -> &'static str {
    match kind {
        SuggestionKind::Review => "review",
        SuggestionKind::Watch => "video",
        SuggestionKind::Read => "read",
        SuggestionKind::Look => "screenshot",
        SuggestionKind::Wander => "wander",
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::fsrs::Grade;
    use crate::ids::{CardId, OpId, Seq};
    use crate::op::{EdgeKind, PendingOp, TouchDepth, TouchSource};
    use crate::projection::Library;

    const DAY: i64 = 86_400_000;

    fn now(day: i64) -> Now {
        Now::at(Timestamp::from_millis(day * DAY))
    }

    #[derive(Default)]
    struct Ops {
        ops: Vec<Op>,
        next: u64,
    }

    impl Ops {
        fn push(mut self, day: i64, kind: OpKind) -> Self {
            self.next += 1;
            self.ops.push(
                PendingOp::new(
                    OpId::new(format!("op-{}", self.next)),
                    Timestamp::from_millis(day * DAY),
                    kind,
                )
                .commit(Seq::new(self.next)),
            );
            self
        }

        /// An op at an exact instant rather than at a midnight. The whole of
        /// the timezone question lives in the hours, so a test that can only
        /// place things at 00:00 UTC cannot ask it.
        fn push_at(mut self, millis: i64, kind: OpKind) -> Self {
            self.next += 1;
            self.ops.push(
                PendingOp::new(
                    OpId::new(format!("op-{}", self.next)),
                    Timestamp::from_millis(millis),
                    kind,
                )
                .commit(Seq::new(self.next)),
            );
            self
        }

        fn saved(self, day: i64, n: u64, kind: CaptureKind) -> Self {
            self.push(
                day,
                OpKind::CaptureSaved {
                    capture: CaptureId::new(format!("cap-{n}")),
                    url: format!("https://example.test/{n}"),
                    title: format!("Item {n}"),
                    kind,
                    content_hash: format!("hash-{n}"),
                    // 440 words is two minutes at the reading constant.
                    words: 440,
                    seconds: None,
                },
            )
        }

        fn card(self, day: i64, id: &str, concept: &str) -> Self {
            self.push(
                day,
                OpKind::CardCreated {
                    card: CardId::new(id),
                    concept: ConceptId::new(concept),
                    source: None,
                    prompt: "q".into(),
                    answer: "a".into(),
                },
            )
        }

        fn reviewed(self, day: i64, id: &str, grade: Grade, took_ms: u32) -> Self {
            self.push(
                day,
                OpKind::CardReviewed {
                    card: CardId::new(id),
                    grade,
                    took_ms,
                    revealed_ms: None,
                    via: None,
                },
            )
        }

        fn companion(&self) -> Companion {
            Companion::rebuild(self.ops.iter())
        }

        fn knowledge(&self) -> Knowledge {
            Knowledge::rebuild(self.ops.iter())
        }

        fn library(&self) -> Library {
            Library::rebuild(self.ops.iter())
        }
    }

    /// Facts with nothing going on, for cues that do not need any.
    fn facts<'a>(knowledge: &'a Knowledge, library: &'a Library) -> Facts<'a> {
        Facts {
            knowledge,
            library,
            due: 0,
            review_minutes: 0,
            days_to_exam: None,
            uncovered: 0,
            // UTC, so a test asserting an hour is asserting the hour it wrote.
            utc_offset_minutes: 0,
        }
    }

    #[test]
    fn watching_is_never_granted_by_default() {
        // Rule 4 of AGENTS.md, asserted. A fresh companion must not believe it
        // has permission it was never given, and no sequence of ordinary use
        // may grant it either - only the op can.
        let quiet = Ops::default().saved(0, 1, CaptureKind::Article).companion();
        assert!(!quiet.may_watch());

        let asked =
            Ops::default().push(0, OpKind::WatchingAllowed { granted: true }).companion();
        assert!(asked.may_watch());

        let withdrawn = Ops::default()
            .push(0, OpKind::WatchingAllowed { granted: true })
            .push(1, OpKind::WatchingAllowed { granted: false })
            .companion();
        assert!(!withdrawn.may_watch(), "consent must be withdrawable");
    }

    #[test]
    fn adapting_is_on_until_the_reader_asks_for_the_plain_plan() {
        // A preference, not a consent, so it defaults the other way from the
        // grant above - and switching it off must be as reversible as on.
        assert!(Ops::default().companion().may_adapt());

        let plain =
            Ops::default().push(0, OpKind::AdaptingAllowed { granted: false }).companion();
        assert!(!plain.may_adapt());

        let back = Ops::default()
            .push(0, OpKind::AdaptingAllowed { granted: false })
            .push(1, OpKind::AdaptingAllowed { granted: true })
            .companion();
        assert!(back.may_adapt());
    }

    #[test]
    fn the_tone_defaults_to_plain_and_the_user_owns_it() {
        assert_eq!(Companion::default().tone(), Tone::Plain);

        let chosen =
            Ops::default().push(0, OpKind::ToneChosen { tone: Tone::Roast }).companion();
        assert_eq!(chosen.tone(), Tone::Roast);
    }

    #[test]
    fn a_routine_supersedes_rather_than_edits() {
        let ops = Ops::default()
            .push(0, OpKind::RoutineSet { days: vec![Weekday::Mon], hour: 7, minutes: 20 })
            .push(
                5,
                OpKind::RoutineSet {
                    days: vec![Weekday::Sat, Weekday::Sun],
                    hour: 19,
                    minutes: 45,
                },
            );

        let routine = ops.companion().routine().cloned().expect("a routine");
        assert_eq!(routine.hour, 19);
        assert_eq!(routine.minutes, 45);
        assert_eq!(routine.days, vec![Weekday::Sat, Weekday::Sun]);
    }

    #[test]
    fn a_promise_nobody_made_is_not_a_promise_kept_badly() {
        // The default routine has no days in it - it means "never speak first"
        // - and a surface handed `0 of 0` would draw an accusation at somebody
        // who never said anything.
        assert_eq!(
            Ops::default().saved(0, 1, CaptureKind::Article).companion().kept(now(40), 0),
            None
        );

        let empty = Ops::default()
            .push(0, OpKind::RoutineSet { days: vec![], hour: 19, minutes: 20 })
            .companion();
        assert_eq!(empty.kept(now(40), 0), None, "an empty routine promises nothing");
    }

    #[test]
    fn the_weekday_they_never_do_is_named_and_the_rest_is_not_a_scold() {
        // Day 0 of the epoch is a Thursday, so day 4 is a Monday and day 6 a
        // Wednesday. Four weeks of turning up every Monday and never once on a
        // Wednesday.
        let mut ops = Ops::default().push(
            0,
            OpKind::RoutineSet {
                days: vec![Weekday::Mon, Weekday::Wed],
                hour: 19,
                minutes: 20,
            },
        );
        for monday in [18, 25, 32, 39] {
            ops = ops.saved(monday, monday as u64, CaptureKind::Article);
        }

        let kept = ops.companion().kept(now(40), 0).expect("a promise was made");

        assert_eq!(kept.asked, 8, "four Mondays and four Wednesdays in a four-week window");
        assert_eq!(kept.kept, 4);
        assert_eq!(kept.never, vec![Weekday::Wed], "the actionable half");
        assert_eq!(
            kept.by_day,
            vec![
                DayKept { day: Weekday::Mon, asked: 4, kept: 4 },
                DayKept { day: Weekday::Wed, asked: 4, kept: 0 },
            ],
            "the split is the feature; the total alone is a scold"
        );
    }

    #[test]
    fn the_window_is_whole_weeks_so_no_weekday_gets_more_chances_than_another() {
        // If the window were 30 days, two weekdays would come round five times
        // and the rest four - and "never once on a Wednesday" would sometimes
        // mean "Wednesday came round twice".
        let ops = Ops::default().push(
            0,
            OpKind::RoutineSet {
                days: vec![
                    Weekday::Mon,
                    Weekday::Tue,
                    Weekday::Wed,
                    Weekday::Thu,
                    Weekday::Fri,
                    Weekday::Sat,
                    Weekday::Sun,
                ],
                hour: 19,
                minutes: 20,
            },
        );

        let kept = ops.companion().kept(now(400), 0).expect("a promise was made");
        assert!(
            kept.by_day.iter().all(|row| row.asked == 4),
            "every weekday must come round the same number of times: {:?}",
            kept.by_day
        );
    }

    #[test]
    fn a_promise_is_measured_from_the_day_after_it_was_made() {
        // Set a routine on a Monday evening and the Monday it names has already
        // gone. Counting it would open the mirror on a failure nobody could
        // have avoided.
        let ops = Ops::default()
            .push(4, OpKind::RoutineSet { days: vec![Weekday::Mon], hour: 19, minutes: 20 });

        let kept = ops.companion().kept(now(6), 0).expect("a promise was made");
        assert_eq!(kept.asked, 0, "the Monday it was set on is not a Monday it was missed on");
        assert_eq!(kept.never, vec![], "and nothing is 'never' after no chances at all");
    }

    #[test]
    fn dropping_a_day_does_not_erase_the_record_of_the_days_that_stayed() {
        // **Found on a device, not by a test.** Dropping Wednesday is the one
        // action this feature offers, and with a single promise date for the
        // whole routine, taking it reset everything: four weeks of kept Mondays
        // vanished the instant somebody followed the app's own advice.
        let mut ops = Ops::default().push(
            0,
            OpKind::RoutineSet {
                days: vec![Weekday::Mon, Weekday::Wed],
                hour: 19,
                minutes: 20,
            },
        );
        for monday in [18, 25, 32] {
            ops = ops.saved(monday, monday as u64, CaptureKind::Article);
        }
        // On day 39, having never managed a Wednesday, they drop it.
        ops = ops
            .push(39, OpKind::RoutineSet { days: vec![Weekday::Mon], hour: 19, minutes: 20 });

        let kept = ops.companion().kept(now(40), 0).expect("a promise was made");

        assert_eq!(kept.asked, 4, "Monday still came round four times");
        assert_eq!(kept.kept, 3, "and three of them are still kept");
        assert_eq!(kept.by_day, vec![DayKept { day: Weekday::Mon, asked: 4, kept: 3 }]);
        assert_eq!(kept.never, vec![], "Wednesday is gone, so it is nothing to report");
    }

    #[test]
    fn a_weekday_added_later_is_only_judged_from_when_it_was_added() {
        // The other half of the same rule. Adding Friday today must not report
        // four missed Fridays from before anybody promised one.
        let ops = Ops::default()
            .push(0, OpKind::RoutineSet { days: vec![Weekday::Mon], hour: 19, minutes: 20 })
            .push(
                38,
                OpKind::RoutineSet {
                    days: vec![Weekday::Mon, Weekday::Fri],
                    hour: 19,
                    minutes: 20,
                },
            );

        let kept = ops.companion().kept(now(40), 0).expect("a promise was made");

        let friday = kept.by_day.iter().find(|row| row.day == Weekday::Fri).expect("Friday");
        assert_eq!(friday.asked, 0, "no Friday has come round since it was promised");
        let monday = kept.by_day.iter().find(|row| row.day == Weekday::Mon).expect("Monday");
        assert_eq!(monday.asked, 4, "and Monday's own record is untouched by the edit");
    }

    #[test]
    fn a_day_taken_out_and_put_back_starts_again_rather_than_resuming() {
        // Forgetting a departed weekday is deliberate: resurrecting a stale
        // start date would report failures from a stretch when nobody had
        // promised anything.
        let ops = Ops::default()
            .push(0, OpKind::RoutineSet { days: vec![Weekday::Mon], hour: 19, minutes: 20 })
            .push(5, OpKind::RoutineSet { days: vec![Weekday::Tue], hour: 19, minutes: 20 })
            .push(38, OpKind::RoutineSet { days: vec![Weekday::Mon], hour: 19, minutes: 20 });

        let kept = ops.companion().kept(now(40), 0).expect("a promise was made");
        assert_eq!(kept.asked, 1, "only the Monday since it was put back, not the four before");
    }

    #[test]
    fn today_is_never_counted_as_a_day_they_missed() {
        // Day 39 is a Monday. Asked at nine in the morning on it, with nothing
        // done yet, the honest answer is that Monday has not happened.
        let ops = Ops::default()
            .push(11, OpKind::RoutineSet { days: vec![Weekday::Mon], hour: 19, minutes: 20 });

        let kept = ops
            .companion()
            .kept(Now::at(Timestamp::from_millis(39 * DAY + 9 * 3_600_000)), 0)
            .expect("a promise was made");

        assert_eq!(kept.asked, 3, "days 18, 25 and 32 - not today");
    }

    #[test]
    fn a_reader_west_of_utc_studying_in_the_evening_is_not_marked_absent() {
        // The bug this whole design exists to avoid, and it is invisible at
        // offset zero. At -08:00, seven in the evening on a Monday is three in
        // the morning on a UTC Tuesday - so a routine checked against UTC day
        // numbers would score every kept Monday as a missed one, for everybody
        // in the Americas.
        const OFFSET: i16 = -480;
        const EVENING: i64 = 27 * 3_600_000; // 19:00 local, the next UTC day

        let mut ops = Ops::default()
            .push_at(0, OpKind::RoutineSet { days: vec![Weekday::Mon], hour: 19, minutes: 20 });
        for monday in [11_i64, 18, 25, 32] {
            ops = ops.push_at(
                monday * DAY + EVENING,
                OpKind::ConceptTouched {
                    concept: ConceptId::new("quant/arithmetic/fractions"),
                    depth: TouchDepth::Seen,
                    via: TouchSource::Capture { capture: CaptureId::new("cap-1") },
                },
            );
        }

        let kept = ops.companion().kept(now(40), OFFSET).expect("a promise was made");

        assert_eq!(kept.asked, 4);
        assert_eq!(
            kept.kept, 4,
            "every Monday was kept, in the only timezone that matters here"
        );
        assert_eq!(kept.never, vec![], "and no weekday is 'never'");
    }

    #[test]
    fn only_one_notice_is_ever_offered_at_once() {
        // Several cues hold at the same time on purpose: five saves with no
        // reviews, and a stale pile. Only the higher-precedence one may speak.
        let mut ops = Ops::default();
        for n in 1..=6 {
            ops = ops.saved(0, n, CaptureKind::Article);
        }

        let knowledge = ops.knowledge();
        let library = ops.library();
        let facts = facts(&knowledge, &library);

        let notice = ops.companion().notice(&facts, now(40)).expect("something to say");
        assert_eq!(notice.kind(), NoticeKind::ReadingWithoutReviewing);

        // And the one it beat really was available.
        assert!(ops
            .companion()
            .fires(Cue::SavedAndNeverOpened { count: 3, days: 14 }, &facts, now(40))
            .is_some());
    }

    #[test]
    fn a_notice_is_never_said_twice() {
        let mut ops = Ops::default();
        for n in 1..=6 {
            ops = ops.saved(0, n, CaptureKind::Article);
        }
        let ops =
            ops.push(1, OpKind::NoticeShown { notice: NoticeKind::ReadingWithoutReviewing });

        let knowledge = ops.knowledge();
        let library = ops.library();
        let facts = facts(&knowledge, &library);

        let notice = ops.companion().notice(&facts, now(40)).expect("something else to say");
        assert_ne!(
            notice.kind(),
            NoticeKind::ReadingWithoutReviewing,
            "an observation is worth hearing once"
        );
    }

    #[test]
    fn slow_is_measured_against_this_user_and_not_a_constant() {
        // Four concepts answered in six seconds, one in eighteen. The slow one
        // is slow *for them*; the same eighteen seconds in a uniformly slow
        // log must not be a finding at all.
        let mut ops = Ops::default();
        for (n, concept) in ["a", "b", "c", "d"].iter().enumerate() {
            let card = format!("card-{concept}");
            ops = ops.card(0, &card, concept);
            for day in 0..3 {
                ops = ops.reviewed(day, &card, Grade::Good, 6_000);
            }
            let _ = n;
        }
        ops = ops.card(0, "card-slow", "slow-one");
        for day in 0..3 {
            ops = ops.reviewed(day, "card-slow", Grade::Good, 18_000);
        }

        let knowledge = ops.knowledge();
        let slow = knowledge.known_but_slow(now(3));
        assert_eq!(slow.len(), 1, "one concept stands out: {slow:?}");
        assert_eq!(slow[0].0, ConceptId::new("slow-one"));

        // The same person, uniformly deliberate. Nothing stands out.
        let mut steady = Ops::default();
        for concept in ["a", "b", "c"] {
            let card = format!("card-{concept}");
            steady = steady.card(0, &card, concept);
            for day in 0..3 {
                steady = steady.reviewed(day, &card, Grade::Good, 18_000);
            }
        }
        assert!(
            steady.knowledge().known_but_slow(now(3)).is_empty(),
            "being consistently careful is a temperament, not a finding"
        );
    }

    #[test]
    fn pace_keeps_only_the_recent_answers() {
        // Somebody who was slow and got faster is fast. An unbounded history
        // would hold their old self against them forever.
        let mut ops = Ops::default().card(0, "card-1", "ratio");
        for day in 0..8 {
            ops = ops.reviewed(day, "card-1", Grade::Good, 20_000);
        }
        for day in 8..16 {
            ops = ops.reviewed(day, "card-1", Grade::Good, 3_000);
        }

        assert_eq!(
            ops.knowledge().pace(&ConceptId::new("ratio")),
            Some(3_000),
            "only the last few answers count"
        );
    }

    #[test]
    fn the_exam_outranks_everything_else() {
        let mut ops = Ops::default();
        for n in 1..=6 {
            ops = ops.saved(0, n, CaptureKind::Article);
        }

        let knowledge = ops.knowledge();
        let library = ops.library();
        let facts =
            Facts { days_to_exam: Some(12), uncovered: 40, ..facts(&knowledge, &library) };

        let notice = ops.companion().notice(&facts, now(1)).expect("something to say");
        assert_eq!(notice.kind(), NoticeKind::ExamPace);
    }

    #[test]
    fn an_exam_already_sat_is_not_a_deadline() {
        let ops = Ops::default().saved(0, 1, CaptureKind::Article);
        let knowledge = ops.knowledge();
        let library = ops.library();
        let facts =
            Facts { days_to_exam: Some(-3), uncovered: 40, ..facts(&knowledge, &library) };

        assert!(ops
            .companion()
            .fires(Cue::ExamPace { within_days: 30 }, &facts, now(1))
            .is_none());
    }

    #[test]
    fn nothing_due_is_never_said_to_someone_who_has_done_nothing() {
        // An empty app is not an achievement, and congratulating it on day one
        // is how an app gets deleted on day one.
        let empty = Ops::default();
        let knowledge = empty.knowledge();
        let library = empty.library();
        assert!(empty
            .companion()
            .fires(Cue::NothingDue, &facts(&knowledge, &library), now(1))
            .is_none());

        let worked =
            Ops::default().card(0, "card-1", "ratio").reviewed(0, "card-1", Grade::Easy, 3_000);
        let knowledge = worked.knowledge();
        let library = worked.library();
        assert!(worked
            .companion()
            .fires(Cue::NothingDue, &facts(&knowledge, &library), now(1))
            .is_some());
    }

    #[test]
    fn a_principle_is_noticed_under_the_thing_just_looked_at() {
        let ops = Ops::default()
            .push(
                0,
                OpKind::EdgeAsserted {
                    from: ConceptId::new("inclined-plane"),
                    to: ConceptId::new("zipper"),
                    kind: EdgeKind::Requires,
                },
            )
            .card(0, "card-1", "inclined-plane")
            .reviewed(0, "card-1", Grade::Good, 4_000)
            .reviewed(1, "card-1", Grade::Good, 4_000)
            .reviewed(3, "card-1", Grade::Good, 4_000)
            .push(
                4,
                OpKind::ConceptTouched {
                    concept: ConceptId::new("zipper"),
                    depth: TouchDepth::Seen,
                    via: TouchSource::Workings,
                },
            );

        let knowledge = ops.knowledge();
        let library = ops.library();

        let notice = ops
            .companion()
            .fires(Cue::PrincipleTravelled, &facts(&knowledge, &library), now(4))
            .expect("the cross-reference");

        match notice {
            Notice::PrincipleTravelled { principle, seen_in } => {
                assert_eq!(principle, ConceptId::new("inclined-plane"));
                assert_eq!(seen_in, ConceptId::new("zipper"));
            }
            other => panic!("wrong notice: {other:?}"),
        }
    }

    #[test]
    fn tone_changes_the_words_and_never_the_finding() {
        let notice = Notice::SavedAndNeverOpened { count: 14, oldest_days: 31 };

        let voices = [notice.say(Tone::Plain), notice.say(Tone::Warm), notice.say(Tone::Roast)];

        for line in &voices {
            assert!(line.contains("14"), "every voice states the evidence: {line}");
            assert!(line.contains("31"), "every voice states the evidence: {line}");
        }
        assert_ne!(voices[0], voices[1]);
        assert_ne!(voices[1], voices[2]);
        assert_eq!(notice.kind(), NoticeKind::SavedAndNeverOpened, "the finding is one thing");
    }

    #[test]
    fn a_plan_never_suggests_what_does_not_fit() {
        // A forty-minute video offered to someone with fifteen minutes is how a
        // companion teaches you to ignore it.
        let ops = Ops::default().push(
            0,
            OpKind::CaptureSaved {
                capture: CaptureId::new("cap-long"),
                url: "https://example.test/long".into(),
                title: "A very long read".into(),
                kind: CaptureKind::Article,
                content_hash: "hash-long".into(),
                // 8800 words is forty minutes.
                words: 8_800,
                seconds: None,
            },
        );

        let knowledge = ops.knowledge();
        let library = ops.library();
        let facts = facts(&knowledge, &library);

        let plan = ops.companion().plan(&facts, 15, now(1));
        assert!(
            !plan.iter().any(|step| matches!(step, Suggestion::Read { .. })),
            "a forty-minute read does not fit fifteen minutes: {plan:?}"
        );

        let roomy = ops.companion().plan(&facts, 60, now(1));
        assert!(roomy.iter().any(|step| matches!(step, Suggestion::Read { .. })));
    }

    #[test]
    fn a_plan_stays_a_plan_and_does_not_become_a_list() {
        // Twelve things fit in two hours. Offering all twelve is not a plan,
        // and a wall of homework is what someone reads once and closes.
        let mut ops = Ops::default();
        for n in 1..=12 {
            ops = ops.saved(0, n, CaptureKind::Article);
        }

        let knowledge = ops.knowledge();
        let library = ops.library();
        let plan = ops.companion().plan(&facts(&knowledge, &library), 120, now(1));

        assert!(plan.len() <= PLAN_LIMIT, "{} steps is a list: {plan:?}", plan.len());
    }

    #[test]
    fn a_plan_offers_a_choice_and_not_three_of_the_same_thing() {
        // Ten articles saved before the video. Oldest-first plus a cap would
        // bury the video forever, and a video saved and never watched is the
        // most commonly abandoned thing in the whole library.
        let mut ops = Ops::default();
        for n in 1..=10 {
            ops = ops.saved(0, n, CaptureKind::Article);
        }
        ops = ops.saved(1, 11, CaptureKind::Video);

        let knowledge = ops.knowledge();
        let library = ops.library();
        let plan = ops.companion().plan(&facts(&knowledge, &library), 120, now(2));

        assert!(
            plan.iter().any(|step| matches!(step, Suggestion::Watch { .. })),
            "the video must survive the cap: {plan:?}"
        );
        assert_eq!(
            plan.iter().filter(|step| matches!(step, Suggestion::Read { .. })).count(),
            1,
            "one of each kind, not three of one: {plan:?}"
        );
    }

    #[test]
    fn due_work_comes_before_anything_saved() {
        let ops = Ops::default().saved(0, 1, CaptureKind::Video);
        let knowledge = ops.knowledge();
        let library = ops.library();
        let facts = Facts { due: 12, review_minutes: 9, ..facts(&knowledge, &library) };

        let plan = ops.companion().plan(&facts, 30, now(1));
        assert!(matches!(plan.first(), Some(Suggestion::Review { cards: 12, .. })), "{plan:?}");
        assert!(plan.iter().any(|step| matches!(step, Suggestion::Watch { .. })));
    }

    #[test]
    fn a_count_agrees_with_its_noun() {
        // "about 1 minutes" was on the popup until 24 Sep 2026.
        let one = Suggestion::Review { cards: 1, minutes: 1 };
        assert_eq!(one.say(), "Review 1 card \u{2014} about 1 minute.");
        let many = Suggestion::Review { cards: 10, minutes: 5 };
        assert_eq!(many.say(), "Review 10 cards \u{2014} about 5 minutes.");
        let read = Suggestion::Read {
            capture: CaptureId::new("cap-1"),
            title: "Ratios".to_owned(),
            minutes: 1,
        };
        assert_eq!(read.say(), "Read \"Ratios\" \u{2014} about 1 minute.");
    }

    #[test]
    fn a_wander_is_named_by_whoever_knows_the_name() {
        // The slug is the fallback; the wire passes the lexicon's title.
        let wander = Suggestion::Wander {
            concept: ConceptId::new("quant/arithmetic/factors-multiples"),
        };
        assert_eq!(
            wander.say(),
            "Or just look at how factors multiples works. No reason needed."
        );
        assert_eq!(
            wander.say_naming(&|_| "Factors and multiples".to_owned()),
            "Or just look at how Factors and multiples works. No reason needed."
        );
    }

    #[test]
    fn a_saved_video_is_offered_even_though_nobody_measured_it() {
        // The most commonly abandoned kind of save. Refusing to mention it
        // because its length is unknown would be silly.
        let ops = Ops::default().push(
            0,
            OpKind::CaptureSaved {
                capture: CaptureId::new("cap-v"),
                url: "https://example.test/v".into(),
                title: "CAT quant walkthrough".into(),
                kind: CaptureKind::Video,
                content_hash: "hash-v".into(),
                words: 0,
                seconds: None,
            },
        );

        let knowledge = ops.knowledge();
        let library = ops.library();
        let plan = ops.companion().plan(&facts(&knowledge, &library), 20, now(1));

        let said = plan.iter().find_map(|step| match step {
            Suggestion::Watch { .. } => Some(step.say()),
            _ => None,
        });
        assert_eq!(
            said,
            Some(
                "Watch \"CAT quant walkthrough\" \u{2014} you saved it and never came back."
                    .to_owned()
            )
        );
    }

    #[test]
    fn every_notice_in_the_repertoire_can_be_said_in_every_tone() {
        // Guards the failure that ships a mute companion: a variant added to
        // NoticeKind with no line written for it. The match in `say` is
        // exhaustive, so this catches an empty or duplicated line instead.
        let all = [
            Notice::KnownButSlow {
                concept: ConceptId::new("ratio"),
                pace_ms: 11_000,
                typical_ms: 6_000,
            },
            Notice::SavedAndNeverOpened { count: 4, oldest_days: 20 },
            Notice::ReadingWithoutReviewing { saved: 9 },
            Notice::SlippingWhileSaving { slipping: 3, unread: 6 },
            Notice::NothingDue,
            Notice::BackAfterAbsence { days: 12, due: 40 },
            Notice::ExamPace { days_left: 20, uncovered: 31 },
            Notice::PrincipleTravelled {
                principle: ConceptId::new("inclined-plane"),
                seen_in: ConceptId::new("zipper"),
            },
            Notice::BestHour { hour: 7, rate: 0.82, otherwise: 0.61, reviews: 240 },
            Notice::KnownRhythm { days: 3, visits: 40 },
            Notice::NeverTakesThese { kind: SuggestionKind::Watch, taken: 14, waiting: 6 },
        ];

        assert_eq!(all.len(), REPERTOIRE.len(), "one notice per beat");

        let mut seen = BTreeSet::new();
        for notice in &all {
            for tone in [Tone::Plain, Tone::Warm, Tone::Roast] {
                let line = notice.say(tone);
                assert!(
                    line.len() > 20,
                    "{:?}/{tone:?} is not a sentence: {line}",
                    notice.kind()
                );
                assert!(
                    seen.insert(line.clone()),
                    "{:?}/{tone:?} repeats another line: {line}",
                    notice.kind()
                );
            }
            assert!(
                REPERTOIRE.iter().any(|beat| beat.notice == notice.kind()),
                "{:?} can be said but never fires",
                notice.kind()
            );
        }
    }

    #[test]
    fn the_repertoire_is_ordered_and_has_no_duplicates() {
        let mut positions: Vec<u8> = REPERTOIRE.iter().map(|beat| beat.position).collect();
        let ordered = positions.clone();
        positions.sort_unstable();
        positions.dedup();

        assert_eq!(positions.len(), REPERTOIRE.len(), "two beats share a position");
        assert_eq!(ordered, positions, "the table must read in precedence order");
    }

    #[test]
    fn a_stranger_is_never_told_what_their_best_hour_is() {
        // The honesty gate, and the whole point of Rapport. The evidence for a
        // best hour does not exist after two days, so a confident sentence
        // about one would be astrology with a percentage attached.
        let mut ops = Ops::default().card(0, "card-1", "ratio");
        for day in 0..3 {
            ops = ops.reviewed(day, "card-1", Grade::Good, 4_000);
        }

        assert_eq!(ops.companion().rapport(), Rapport::New);

        let knowledge = ops.knowledge();
        let library = ops.library();
        assert!(
            ops.companion()
                .fires(
                    Cue::BestHour { samples: HOUR_SAMPLES },
                    &facts(&knowledge, &library),
                    now(3)
                )
                .is_none(),
            "not enough history to have a best hour"
        );
    }

    #[test]
    fn rapport_is_counted_in_days_shown_up_not_days_since_install() {
        // Someone who installed it in March and opened it twice is a stranger
        // in August. Elapsed time is not acquaintance.
        let mut sparse = Ops::default();
        for day in [0, 200] {
            sparse = sparse.saved(day, day as u64 + 1, CaptureKind::Article);
        }
        assert_eq!(sparse.companion().rapport(), Rapport::New, "two visits is two visits");

        let mut regular = Ops::default();
        for day in 0..FAMILIAR_DAYS as i64 {
            regular = regular.saved(day, day as u64 + 1, CaptureKind::Article);
        }
        assert_eq!(regular.companion().rapport(), Rapport::Familiar);

        let mut long = Ops::default();
        for day in 0..KNOWN_DAYS as i64 {
            long = long.saved(day, day as u64 + 1, CaptureKind::Article);
        }
        assert_eq!(long.companion().rapport(), Rapport::Known);
    }

    #[test]
    fn what_counts_as_away_is_learned_from_this_person() {
        // The self-learning threshold. Someone who studies daily has vanished
        // after four days; someone who studies every other Sunday has not. A
        // constant would nag the second person and never notice the first.
        let mut daily = Ops::default();
        for day in 0..FAMILIAR_DAYS as i64 {
            daily = daily.saved(day, day as u64 + 1, CaptureKind::Article);
        }
        assert_eq!(
            daily.companion().absence_after(7),
            3,
            "a daily user is away after three days"
        );

        let mut weekly = Ops::default();
        for week in 0..FAMILIAR_DAYS as i64 {
            weekly = weekly.saved(week * 7, week as u64 + 1, CaptureKind::Article);
        }
        assert_eq!(
            weekly.companion().absence_after(7),
            21,
            "a weekly user is not away until three weeks"
        );

        // And with no rhythm yet, the floor stands rather than something invented.
        assert_eq!(Ops::default().companion().absence_after(7), 7);
    }

    #[test]
    fn a_rhythm_is_a_median_so_one_holiday_does_not_become_the_pattern() {
        let mut ops = Ops::default();
        let mut day = 0;
        for n in 0..FAMILIAR_DAYS as u64 {
            ops = ops.saved(day, n + 1, CaptureKind::Article);
            // Every two days, except one three-week gap in the middle.
            day += if n == 4 { 21 } else { 2 };
        }

        assert_eq!(
            ops.companion().rhythm(FAMILIAR_DAYS),
            Some(2),
            "the holiday is not the rhythm"
        );
    }

    #[test]
    fn a_best_hour_needs_a_real_edge_and_reports_it_in_local_time() {
        // Right in the morning slot, wrong the rest of the time, over enough
        // reviews for the difference to be evidence.
        let mut ops = Ops::default().card(0, "card-1", "ratio");
        let mut n = 0;
        for day in 0..30 {
            // 02:00 UTC - which is 07:30 in a +5:30 timezone.
            ops = ops.push(
                day,
                OpKind::CardReviewed {
                    card: CardId::new("card-1"),
                    grade: Grade::Good,
                    took_ms: 4_000,
                    revealed_ms: None,
                    via: None,
                },
            );
            ops.ops.last_mut().unwrap().at = Timestamp::from_millis(day * DAY + 2 * 3_600_000);

            // And a failure in the evening.
            ops = ops.push(
                day,
                OpKind::CardReviewed {
                    card: CardId::new("card-1"),
                    grade: Grade::Again,
                    took_ms: 9_000,
                    revealed_ms: None,
                    via: None,
                },
            );
            ops.ops.last_mut().unwrap().at = Timestamp::from_millis(day * DAY + 16 * 3_600_000);
            n += 2;
        }
        assert!(n >= HOUR_SAMPLES);

        let companion = ops.companion();

        let (hour, good, rest, reviews) =
            companion.best_hour(HOUR_SAMPLES, 0).expect("a best hour in UTC");
        assert_eq!(hour, 2, "reported where the reviews actually happened");
        assert!(good > rest, "{good} should beat {rest}");
        assert_eq!(reviews, n);

        // The same log, read from India. Half-hour offsets are the reason the
        // slots are half-hours.
        let (local, _, _, _) =
            companion.best_hour(HOUR_SAMPLES, 330).expect("a best hour in +5:30");
        assert_eq!(local, 7, "02:00 UTC is 07:30 local, which is the 07:00 hour");
    }

    #[test]
    fn an_even_day_has_no_best_hour_worth_mentioning() {
        // Equally good everywhere is not a finding, and saying it anyway is how
        // a companion becomes noise.
        let mut ops = Ops::default().card(0, "card-1", "ratio");
        for day in 0..30 {
            for hour in [2, 16] {
                ops = ops.push(
                    day,
                    OpKind::CardReviewed {
                        card: CardId::new("card-1"),
                        grade: Grade::Good,
                        took_ms: 4_000,
                        revealed_ms: None,
                        via: None,
                    },
                );
                ops.ops.last_mut().unwrap().at =
                    Timestamp::from_millis(day * DAY + hour * 3_600_000);
            }
        }

        assert!(ops.companion().best_hour(HOUR_SAMPLES, 0).is_none());
    }

    #[test]
    fn the_plan_learns_from_what_is_actually_taken() {
        // No survey, no rating. Of the things offered, which get opened is free
        // to collect and impossible to answer dishonestly.
        let ops =
            Ops::default().saved(0, 1, CaptureKind::Video).saved(1, 2, CaptureKind::Article);

        let knowledge = ops.knowledge();
        let library = ops.library();

        // Oldest-first, so the video leads.
        let before = ops.companion().plan(&facts(&knowledge, &library), 60, now(2));
        assert!(matches!(before.first(), Some(Suggestion::Watch { .. })), "{before:?}");

        // Three reads taken, never a watch. The order should follow.
        let mut learned = ops;
        for n in 0..3 {
            learned =
                learned.push(2 + n, OpKind::SuggestionFollowed { kind: SuggestionKind::Read });
        }

        let after = learned.companion().plan(&facts(&knowledge, &library), 60, now(6));
        assert!(matches!(after.first(), Some(Suggestion::Read { .. })), "{after:?}");
        assert!(
            after.iter().any(|step| matches!(step, Suggestion::Watch { .. })),
            "moved down, never banned - one taken video would promote them again"
        );
    }

    #[test]
    fn never_taking_something_is_only_worth_saying_if_there_is_a_pile_of_it() {
        let mut ops = Ops::default();
        for n in 0..10 {
            ops = ops.push(n, OpKind::SuggestionFollowed { kind: SuggestionKind::Read });
        }

        // Nothing waiting: silence, because "you never watch videos" to someone
        // with no videos is noise.
        let knowledge = ops.knowledge();
        let library = ops.library();
        assert!(ops
            .companion()
            .fires(Cue::NeverTakesThese { taken: 8 }, &facts(&knowledge, &library), now(11))
            .is_none());

        // Four videos waiting: now it is a finding.
        let mut piled = ops;
        for n in 1..=4 {
            piled = piled.saved(10, 100 + n, CaptureKind::Video);
        }
        let knowledge = piled.knowledge();
        let library = piled.library();

        match piled.companion().fires(
            Cue::NeverTakesThese { taken: 8 },
            &facts(&knowledge, &library),
            now(11),
        ) {
            Some(Notice::NeverTakesThese { kind, taken, waiting }) => {
                assert_eq!(kind, SuggestionKind::Watch);
                assert_eq!(taken, 10);
                assert_eq!(waiting, 4);
            }
            other => panic!("expected a finding: {other:?}"),
        }
    }

    #[test]
    fn every_beat_that_needs_rapport_is_one_a_stranger_could_not_prove() {
        // The rule the `needs` column encodes, asserted rather than trusted:
        // a gated beat must be gated *because its evidence takes time*, so
        // every one of them must be silent on a log with almost nothing in it.
        let thin = Ops::default()
            .saved(0, 1, CaptureKind::Article)
            .card(0, "card-1", "ratio")
            .reviewed(0, "card-1", Grade::Good, 4_000);

        let knowledge = thin.knowledge();
        let library = thin.library();
        let facts = facts(&knowledge, &library);
        let companion = thin.companion();

        for beat in REPERTOIRE.iter().filter(|beat| beat.needs > Rapport::New) {
            assert!(
                companion.fires(beat.cue, &facts, now(1)).is_none(),
                "{:?} claims to need history but fires without any",
                beat.notice
            );
        }
    }

    #[test]
    fn nobody_is_given_an_archetype_on_their_second_day() {
        let ops = Ops::default().saved(0, 1, CaptureKind::Article);
        let knowledge = ops.knowledge();
        let library = ops.library();

        assert_eq!(ops.companion().archetype(&facts(&knowledge, &library)), Archetype::Unknown);
        assert_eq!(Archetype::Unknown.suggested_tone(), Tone::Plain);
    }

    #[test]
    fn somebody_who_only_collects_reads_as_a_magpie() {
        let mut ops = Ops::default();
        for day in 0..FAMILIAR_DAYS as i64 {
            for n in 0..3 {
                ops = ops.saved(day, (day * 3 + n) as u64 + 1, CaptureKind::Article);
            }
        }

        let knowledge = ops.knowledge();
        let library = ops.library();

        assert_eq!(ops.companion().archetype(&facts(&knowledge, &library)), Archetype::Magpie);
        assert_eq!(
            Archetype::Magpie.suggested_tone(),
            Tone::Roast,
            "the joke is the honest reading, and it is only ever a suggestion"
        );
    }

    #[test]
    fn showing_up_evenly_reads_as_steady_and_in_bursts_as_a_crammer() {
        // Even: every other day, all the way through.
        let mut even = Ops::default().card(0, "card-1", "ratio");
        for day in 0..FAMILIAR_DAYS as i64 * 3 {
            if day % 2 == 0 {
                even = even.reviewed(day, "card-1", Grade::Good, 4_000);
                even = even.saved(day, day as u64 + 1, CaptureKind::Article);
            }
        }
        let knowledge = even.knowledge();
        let library = even.library();
        assert_eq!(even.companion().archetype(&facts(&knowledge, &library)), Archetype::Steady);

        // Bursty: a week of daily work, then a month off, then more.
        let mut bursty = Ops::default().card(0, "card-1", "ratio");
        for day in [0, 1, 2, 3, 4, 5, 6, 40, 41, 42] {
            bursty = bursty.reviewed(day, "card-1", Grade::Good, 4_000);
            bursty = bursty.saved(day, day as u64 + 1, CaptureKind::Article);
        }
        let knowledge = bursty.knowledge();
        let library = bursty.library();
        assert_eq!(
            bursty.companion().archetype(&facts(&knowledge, &library)),
            Archetype::Crammer
        );
    }

    #[test]
    fn a_crammer_close_to_the_exam_is_not_offered_a_wander() {
        // Browsing is the right offer on an ordinary Tuesday and the wrong one
        // when this burst is the last before the exam.
        let mut ops = Ops::default().card(0, "card-1", "ratio");
        for day in [0, 1, 2, 3, 4, 5, 6, 40, 41, 42] {
            ops = ops.reviewed(day, "card-1", Grade::Good, 4_000);
            ops = ops.saved(day, day as u64 + 1, CaptureKind::Article);
        }

        let knowledge = ops.knowledge();
        let library = ops.library();

        let calm = Facts { days_to_exam: None, ..facts(&knowledge, &library) };
        assert!(
            ops.companion()
                .plan(&calm, 60, now(43))
                .iter()
                .any(|step| matches!(step, Suggestion::Wander { .. })),
            "curiosity is fine when nothing is imminent"
        );

        let close = Facts { days_to_exam: Some(9), ..facts(&knowledge, &library) };
        assert!(
            !ops.companion()
                .plan(&close, 60, now(43))
                .iter()
                .any(|step| matches!(step, Suggestion::Wander { .. })),
            "nine days out, browsing is not the offer"
        );
    }

    #[test]
    fn rebuilding_twice_gives_the_same_answer() {
        // I-2, for this projection.
        let ops = Ops::default()
            .saved(0, 1, CaptureKind::Article)
            .push(1, OpKind::ToneChosen { tone: Tone::Warm })
            .push(2, OpKind::WatchingAllowed { granted: true })
            .card(2, "card-1", "ratio")
            .reviewed(3, "card-1", Grade::Good, 5_000);

        let once = Companion::rebuild(ops.ops.iter());
        let twice = Companion::rebuild(ops.ops.iter());

        assert_eq!(format!("{once:?}"), format!("{twice:?}"));
    }
}

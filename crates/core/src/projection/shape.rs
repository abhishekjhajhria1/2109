//! The shape the reader has asked this app to take.
//!
//! Two things, and they are here together because they are the same kind of
//! thing: not a fact about what somebody knows, but an instruction about how
//! this app should behave towards them.
//!
//! - **What it may notice** - [`Shape::may_catch`], the per-source grant for a
//!   screenshot or the clipboard made elsewhere on the phone (ADR-0080).
//! - **What it may lend** - [`Shape::may_connect`], the per-connector grant for
//!   an AI app the reader connected (ADR-0089).
//! - **Where it may notice a drift** - [`Shape::may_notice_drift`], the places
//!   the reader named and the minutes before the browser may say so
//!   (ADR-0099).
//! - **What Today draws** - [`Shape::today`], the reader's own Edit Today
//!   (ADR-0195, after ADR-0081).
//! - **What to listen for** - [`Shape::keywords`], the words the reader wants
//!   found in what they record and keep (ADR-0104).
//!
//! # Both default to the safe answer, and they are opposite answers
//!
//! A grant absent means **no**. A composition absent means **the setup that
//! follows what the reader said fills their days** (ADR-0195). That asymmetry is not an inconsistency: a
//! consent nobody gave must not be assumed, and a layout nobody chose must not
//! leave the reader with an empty screen.
//!
//! # Nothing here reads a clock
//!
//! Both questions are present-tense folds over the log and neither has ever
//! needed a `Now`. Keeping it that way is what lets `today()` be called during
//! a draw without the projection rules being bent (I-4).

use crate::drift;
use crate::op::{Band, Catch, Connector, Op, OpKind, Setup};
use crate::projection::Projection;
use std::collections::BTreeMap;

/// Every section Edit Today can offer (ADR-0195), in the order its list shows
/// the ones the reader has not switched on.
///
/// **The old Today's bands are not here.** `Noticed`, `Missing`, `Fading`,
/// `Day`, `Asked`, `Waiting` and `Curiosity` still decode, so every log
/// written since ADR-0081 loads, and none is ever offered or drawn.
pub const SECTIONS: &[Band] = &[
    Band::GetBackTo,
    Band::DueSoon,
    Band::Timetable,
    Band::Review,
    Band::Goals,
    Band::Money,
    Band::FoodWater,
    Band::Practice,
    Band::ComeBack,
    Band::Notes,
    Band::Next,
];

/// Every setup, in the order Edit Today offers them.
pub const SETUPS: [Setup; 4] = [Setup::Student, Setup::Work, Setup::Learner, Setup::JustTheDay];

/// A setup's sections, in order (ADR-0195 §2, `dec-today-setups`).
///
/// **Just the day is the Today of 7 Dec 2026 exactly**, so a reader who
/// never chooses and never said what fills their days sees no change.
/// Changing a list here changes the Today of every reader who has not
/// changed theirs, so it is a design decision, not a list to tidy.
pub fn preset(setup: Setup) -> &'static [Band] {
    match setup {
        Setup::JustTheDay => &[Band::GetBackTo, Band::DueSoon],
        Setup::Student => {
            &[Band::DueSoon, Band::Timetable, Band::GetBackTo, Band::Review, Band::Money]
        }
        Setup::Work => &[Band::GetBackTo, Band::DueSoon, Band::Goals, Band::Money],
        Setup::Learner => &[
            Band::Review,
            Band::Next,
            Band::Practice,
            Band::DueSoon,
            Band::ComeBack,
            Band::Notes,
            Band::Goals,
        ],
    }
}

/// Whether a section draws as a tile until the reader says otherwise
/// (ADR-0195 §6, `q-in-app-tiles`): **one number or one thing to do is a
/// tile**, with its own name and button, as a home-screen widget is; a list
/// the reader ticks stays rows. The reader can turn any section either way
/// in Edit Today.
pub fn tile_by_default(band: Band) -> bool {
    match band {
        Band::Timetable
        | Band::Review
        | Band::Goals
        | Band::Money
        | Band::FoodWater
        | Band::Practice
        | Band::Next => true,
        Band::GetBackTo | Band::DueSoon | Band::ComeBack | Band::Notes => false,
        Band::Noticed
        | Band::Missing
        | Band::Fading
        | Band::Day
        | Band::Asked
        | Band::Waiting
        | Band::Curiosity => false,
    }
}

/// The sections of `bands` that draw as tiles by default, in their order.
pub fn default_tiles(bands: &[Band]) -> Vec<Band> {
    bands.iter().copied().filter(|band| tile_by_default(*band)).collect()
}

/// The reader's own Today, as their last Edit Today wrote it.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Composed {
    /// The setup the list started from.
    pub setup: Setup,
    /// The sections, in order.
    pub bands: Vec<Band>,
    /// The sections of `bands` drawn as tiles.
    pub tiles: Vec<Band>,
}

/// What the reader has asked for.
#[derive(Clone, Default, Debug, PartialEq, Eq)]
pub struct Shape {
    /// The last answer given for each source. Absent means never asked.
    ///
    /// A map rather than two bools so that adding a third source is a variant
    /// and not a field - and so that "never answered" stays distinguishable
    /// from "answered no", which is the difference between a screen that asks
    /// and a screen that nags.
    catching: BTreeMap<Catch, bool>,

    /// The last answer given for each connector. Absent means never asked, for
    /// the same reason as [`Shape::catching`].
    connectors: BTreeMap<Connector, bool>,

    /// The last answer for each signal (ADR-0141). Absent is not allowed.
    signals: BTreeMap<crate::op::Signal, bool>,
    /// What the reader lets Saekhi do for them (ADR-0182), the last word on
    /// each.
    acts: BTreeMap<crate::op::Act, bool>,

    /// The last answer about Study mode (ADR-0128). Absent is not allowed.
    focus: Option<bool>,

    /// The last answer about lending cited passages to the reader's own AI
    /// (ADR-0143). Absent is not allowed.
    asking: Option<bool>,

    /// The reader's own Edit Today, if they have ever set one (ADR-0195): the
    /// setup it started from and the sections, in order.
    ///
    /// `None` follows what the reader said fills their days, *as it
    /// changes*: a reader who has never chosen should not be frozen in the
    /// first guess, and one who chose should not move.
    today: Option<Composed>,

    /// Where the reader says they drift, if they have allowed it. `None` is
    /// never asked or withdrawn - both mean the browser looks at nothing.
    drifting: Option<Drifting>,

    /// The words the reader wants found in what they record and keep
    /// (ADR-0104), cleaned by [`crate::keywords::clean`]. Empty is none.
    keywords: Vec<String>,
}

/// Where the reader drifts, and after how long they want to be told
/// (ADR-0099).
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Drifting {
    /// Hosts, normalised by [`crate::drift::place`]. Never empty.
    pub places: Vec<String>,
    /// Minutes on them in one sitting before a notice may come.
    pub minutes: u32,
}

impl Projection for Shape {
    fn apply(&mut self, op: &Op) {
        match &op.kind {
            OpKind::CatchingAllowed { source, granted } => {
                self.catching.insert(*source, *granted);
            }

            OpKind::ConnectorAllowed { connector, granted } => {
                self.connectors.insert(*connector, *granted);
            }

            // The whole composition, so a later op supersedes rather than
            // merges (ADR-0081). **Only an op with a setup shapes the new
            // Today** (ADR-0195): one without was written for the old
            // Today's bands, which the new Today does not draw.
            OpKind::TodayComposed { bands, setup: Some(setup), tiles } => {
                let mut wanted = Vec::with_capacity(bands.len());
                for band in bands {
                    // A duplicate would draw a section twice and an old band
                    // draws nothing. Surfaces cannot send either; the
                    // projection is the wrong place to trust that they did not.
                    if SECTIONS.contains(band) && !wanted.contains(band) {
                        wanted.push(*band);
                    }
                }
                // A tile is a look of a section on Today, so one that is not
                // on Today is nothing; kept in the list's own order.
                let tiles =
                    wanted.iter().copied().filter(|band| tiles.contains(band)).collect();
                self.today = Some(Composed { setup: *setup, bands: wanted, tiles });
            }
            OpKind::TodayComposed { setup: None, .. } => {}

            // The whole list, superseding the last, and cleaned again here
            // for the reason the drift places below are: an op from an import
            // or an older build is not trusted to have been.
            OpKind::KeywordsSet { words } => {
                self.keywords = crate::keywords::clean(words);
            }

            // The whole setting, superseding the last. **Normalised again
            // here**, because an op can arrive from an import or another
            // device's older build: a place the core would not have built is
            // dropped rather than trusted, and a grant left with no place in
            // it is no grant at all.
            OpKind::SignalAllowed { signal, allowed } => {
                self.signals.insert(*signal, *allowed);
                // Turning the calendar off takes meeting names with it
                // (ADR-0192): turned on again, the calendar reads times only
                // until the reader says yes to names a second time.
                if *signal == crate::op::Signal::Calendar && !*allowed {
                    self.signals.insert(crate::op::Signal::MeetingTitles, false);
                }
            }
            OpKind::ActingAllowed { act, allowed } => {
                self.acts.insert(*act, *allowed);
            }
            OpKind::FocusAllowed { granted } => self.focus = Some(*granted),
            OpKind::AskingAllowed { granted } => self.asking = Some(*granted),
            OpKind::DriftingAllowed { granted, places, minutes } => {
                let mut kept: Vec<String> = Vec::new();
                for place in places.iter().filter_map(|p| drift::place(p)) {
                    if !kept.contains(&place) && kept.len() < drift::MOST_PLACES {
                        kept.push(place);
                    }
                }
                self.drifting = (*granted && !kept.is_empty()).then(|| Drifting {
                    places: kept,
                    minutes: (*minutes).clamp(drift::FEWEST_MINUTES, drift::MOST_MINUTES),
                });
            }

            _ => {}
        }
    }
}

impl Shape {
    /// Whether the app may notice this source.
    ///
    /// **False until an op says otherwise**, and it never becomes true by
    /// inference. A surface that watches a source without this returning true
    /// is breaking rule 4 of `AGENTS.md`, not this type.
    ///
    /// This authorises *noticing*, not recording. Nothing about a caught thing
    /// may be read, hashed or written to the log before the reader taps Keep -
    /// ADR-0080 section 1 is the whole argument and it is what keeps this
    /// feature inside rule 4.
    pub fn may_catch(&self, source: Catch) -> bool {
        self.catching.get(&source).copied().unwrap_or(false)
    }

    /// Whether the reader has ever answered about this source.
    ///
    /// Distinguishes "no" from "not asked", which is what stops a screen
    /// offering the same thing to somebody who already declined it. The ladder
    /// makes the same distinction for features, for the same reason.
    pub fn answered_about(&self, source: Catch) -> bool {
        self.catching.contains_key(&source)
    }

    /// Whether an app the reader connected may read this connector.
    ///
    /// **False until an op says otherwise**, and one grant never answers for
    /// the other: allowing what was studied says nothing about what was
    /// written. Everything that leaves through a connector is built in
    /// `connect.rs`, which asks this first.
    pub fn may_connect(&self, connector: Connector) -> bool {
        self.connectors.get(&connector).copied().unwrap_or(false)
    }

    /// Whether the reader allowed this signal to be read (ADR-0141). Never
    /// assumed: absent is no.
    pub fn may_read(&self, signal: crate::op::Signal) -> bool {
        self.signals.get(&signal).copied().unwrap_or(false)
    }

    /// Whether the reader lets Saekhi do `act` for them (ADR-0182). Never
    /// assumed.
    pub fn may_act(&self, act: crate::op::Act) -> bool {
        self.acts.get(&act).copied().unwrap_or(false)
    }

    /// Whether Study mode may be offered (ADR-0128). Never assumed.
    pub fn may_focus(&self) -> bool {
        self.focus.unwrap_or(false)
    }

    /// Whether the reader's own AI may word an answer from the passages a
    /// question cites (ADR-0143). Never assumed.
    pub fn may_lend_to_ask(&self) -> bool {
        self.asking.unwrap_or(false)
    }

    /// Whether the reader ever answered about Study mode.
    pub fn answered_focus(&self) -> bool {
        self.focus.is_some()
    }

    /// The words the reader wants found (ADR-0104).
    pub fn keywords(&self) -> &[String] {
        &self.keywords
    }

    /// Where the reader drifts and when to say so, if they allowed it.
    pub fn drifting(&self) -> Option<&Drifting> {
        self.drifting.as_ref()
    }

    /// Whether the browser may time this tab's host at all.
    ///
    /// **False until an op names a place the host is**, and a host that is
    /// not one of the reader's places is never timed, kept or compared again
    /// (ADR-0099 section 2). A surface that times a tab without this returning
    /// true is breaking rule 4 of `AGENTS.md`.
    pub fn may_notice_drift(&self, host: &str) -> bool {
        self.drift_place(host).is_some()
    }

    /// Which of the reader's places this host is, if any - the name a notice
    /// uses, so `m.youtube.com` is spoken of as the reader wrote it.
    pub fn drift_place(&self, host: &str) -> Option<&str> {
        self.drifting
            .as_ref()?
            .places
            .iter()
            .find(|place| drift::matches(place, host))
            .map(String::as_str)
    }

    /// The reader's own Edit Today (ADR-0195): the setup it started from,
    /// the sections in order, and which of them are tiles. `None` when they have never chosen, and then
    /// [`crate::today::setup_for`] picks the setup from what fills their days.
    ///
    /// **Not filtered by what can show** - that needs the rest of the
    /// session, so it is a query: [`crate::today::sections`].
    pub fn today(&self) -> Option<&Composed> {
        self.today.as_ref()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::PendingOp;
    use crate::time::Timestamp;

    const DAY: i64 = 86_400_000;

    /// The local op builder every projection test in this crate has its own
    /// copy of. Kept local for the same reason as the others: a shared one
    /// would need every projection's fixtures, and these need almost none.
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

        fn shape(&self) -> Shape {
            Shape::rebuild(&self.ops)
        }
    }

    fn drifting(granted: bool, places: &[&str], minutes: u32) -> OpKind {
        OpKind::DriftingAllowed {
            granted,
            places: places.iter().map(|p| (*p).to_owned()).collect(),
            minutes,
        }
    }

    #[test]
    fn the_words_to_listen_for_are_the_last_list_cleaned() {
        let words = |list: &[&str]| OpKind::KeywordsSet {
            words: list.iter().map(|w| (*w).to_owned()).collect(),
        };
        assert!(Ops::default().shape().keywords().is_empty(), "absence is no words");

        let ops = Ops::default()
            .push(0, words(&["exam", "assignment"]))
            .push(1, words(&["  Exam ", "exam", "", "due date"]));
        assert_eq!(ops.shape().keywords(), &["Exam".to_owned(), "due date".to_owned()]);
        assert_eq!(ops.shape(), ops.shape(), "the same log rebuilds the same");

        let cleared = ops.push(2, words(&[]));
        assert!(cleared.shape().keywords().is_empty(), "an empty list takes them all away");
    }

    #[test]
    fn no_place_is_noticed_until_the_reader_names_it() {
        // I-75: nothing is timed without the op, and nothing but the places in
        // it - watching granted in August does not mean this (ADR-0057).
        let quiet = Ops::default().push(0, OpKind::WatchingAllowed { granted: true }).shape();
        assert!(!quiet.may_notice_drift("youtube.com"));
        assert_eq!(quiet.drifting(), None);

        let named = Ops::default().push(0, drifting(true, &["youtube.com"], 30)).shape();
        assert!(named.may_notice_drift("www.youtube.com"));
        assert!(named.may_notice_drift("m.youtube.com"));
        assert!(!named.may_notice_drift("reddit.com"), "only what was named");
        assert!(!named.may_notice_drift("notyoutube.com"));
        assert_eq!(named.drift_place("m.youtube.com"), Some("youtube.com"));
    }

    #[test]
    fn a_later_setting_replaces_the_whole_of_the_last() {
        let changed = Ops::default()
            .push(0, drifting(true, &["youtube.com", "reddit.com"], 30))
            .push(1, drifting(true, &["x.com"], 45))
            .shape();
        assert!(!changed.may_notice_drift("youtube.com"), "not merged: replaced");
        assert!(changed.may_notice_drift("x.com"));
        assert_eq!(changed.drifting().map(|d| d.minutes), Some(45));

        let withdrawn = Ops::default()
            .push(0, drifting(true, &["youtube.com"], 30))
            .push(1, drifting(false, &["youtube.com"], 30))
            .shape();
        assert!(!withdrawn.may_notice_drift("youtube.com"), "withdrawing is one op");
        assert_eq!(withdrawn.drifting(), None);
    }

    #[test]
    fn an_op_the_core_would_not_have_built_is_not_trusted() {
        // From an import or an older device: bad places dropped, duplicates
        // folded, the wait clamped, and a grant with nothing left in it is none.
        let odd = Ops::default()
            .push(
                0,
                drifting(
                    true,
                    &["https://www.YouTube.com/feed", "youtube.com", "localhost", "?"],
                    1,
                ),
            )
            .shape();
        let d = odd.drifting().expect("one good place");
        assert_eq!(d.places, vec!["youtube.com".to_owned()]);
        assert_eq!(d.minutes, crate::drift::FEWEST_MINUTES);

        let empty = Ops::default().push(0, drifting(true, &["not a host"], 30)).shape();
        assert_eq!(empty.drifting(), None);

        let many: Vec<String> = (0..20).map(|i| format!("site{i}.com")).collect();
        let many: Vec<&str> = many.iter().map(String::as_str).collect();
        let capped = Ops::default().push(0, drifting(true, &many, 30)).shape();
        assert_eq!(capped.drifting().map(|d| d.places.len()), Some(crate::drift::MOST_PLACES));
    }

    #[test]
    fn a_grant_nobody_gave_is_no() {
        let quiet = Ops::default().shape();
        assert!(!quiet.may_catch(Catch::Screenshot));
        assert!(!quiet.may_catch(Catch::Clipboard));
        assert!(
            !quiet.answered_about(Catch::Screenshot),
            "and not answering is different from saying no"
        );
    }

    #[test]
    fn each_source_is_granted_on_its_own() {
        let one = Ops::default()
            .push(0, OpKind::CatchingAllowed { source: Catch::Screenshot, granted: true })
            .shape();

        assert!(one.may_catch(Catch::Screenshot));
        assert!(
            !one.may_catch(Catch::Clipboard),
            "saying yes to screenshots must never say yes to the clipboard"
        );
    }

    #[test]
    fn a_grant_can_be_withdrawn() {
        let withdrawn = Ops::default()
            .push(0, OpKind::CatchingAllowed { source: Catch::Clipboard, granted: true })
            .push(1, OpKind::CatchingAllowed { source: Catch::Clipboard, granted: false })
            .shape();

        assert!(!withdrawn.may_catch(Catch::Clipboard));
        assert!(
            withdrawn.answered_about(Catch::Clipboard),
            "withdrawing is an answer, so nothing should ask again unprompted"
        );
    }

    #[test]
    fn a_folder_grant_is_its_own_consent_and_an_old_screenshot_grant_is_not_one() {
        let old = Ops::default()
            .push(0, OpKind::CatchingAllowed { source: Catch::Screenshot, granted: true })
            .shape();
        assert!(!old.may_catch(Catch::Folder), "ADR-0126: the watcher's grant is not this one");
        assert!(!old.answered_about(Catch::Folder));

        let linked = Ops::default()
            .push(0, OpKind::CatchingAllowed { source: Catch::Folder, granted: true })
            .shape();
        assert!(linked.may_catch(Catch::Folder));
        assert!(!linked.may_catch(Catch::Screenshot));
        assert!(!linked.may_catch(Catch::Clipboard));
    }

    #[test]
    fn withdrawing_the_folder_stops_may_catch() {
        let stopped = Ops::default()
            .push(0, OpKind::CatchingAllowed { source: Catch::Folder, granted: true })
            .push(1, OpKind::CatchingAllowed { source: Catch::Folder, granted: false })
            .shape();
        assert!(!stopped.may_catch(Catch::Folder));
        assert!(stopped.answered_about(Catch::Folder));
    }

    #[test]
    fn study_mode_is_off_until_allowed_and_withdrawable() {
        let quiet = Ops::default().shape();
        assert!(!quiet.may_focus());
        assert!(!quiet.answered_focus());
        let allowed = Ops::default().push(0, OpKind::FocusAllowed { granted: true }).shape();
        assert!(allowed.may_focus());
        let withdrawn = Ops::default()
            .push(0, OpKind::FocusAllowed { granted: true })
            .push(1, OpKind::FocusAllowed { granted: false })
            .shape();
        assert!(!withdrawn.may_focus());
        assert!(withdrawn.answered_focus());
    }

    #[test]
    fn no_connector_is_open_until_the_reader_opens_it() {
        let quiet = Ops::default().shape();
        assert!(!quiet.may_connect(Connector::Studied));
        assert!(!quiet.may_connect(Connector::Notes));
    }

    #[test]
    fn what_was_studied_and_what_was_written_are_granted_apart() {
        // ADR-0089: a grant given so an assistant can plan tonight's revision
        // must never hand it the reader's notes, and the reverse.
        let studied = Ops::default()
            .push(0, OpKind::ConnectorAllowed { connector: Connector::Studied, granted: true })
            .shape();
        assert!(studied.may_connect(Connector::Studied));
        assert!(!studied.may_connect(Connector::Notes));

        let notes = Ops::default()
            .push(0, OpKind::ConnectorAllowed { connector: Connector::Notes, granted: true })
            .shape();
        assert!(notes.may_connect(Connector::Notes));
        assert!(!notes.may_connect(Connector::Studied));
    }

    #[test]
    fn a_connector_closes_the_moment_it_is_withdrawn() {
        let closed = Ops::default()
            .push(0, OpKind::ConnectorAllowed { connector: Connector::Notes, granted: true })
            .push(1, OpKind::ConnectorAllowed { connector: Connector::Notes, granted: false })
            .shape();
        assert!(!closed.may_connect(Connector::Notes));
    }

    fn composed(setup: Option<Setup>, bands: &[Band]) -> OpKind {
        OpKind::TodayComposed { bands: bands.to_vec(), setup, tiles: Vec::new() }
    }

    /// The setup and the sections a shape holds, without the tiles.
    fn chosen(shape: &Shape) -> Option<(Setup, &[Band])> {
        shape.today().map(|c| (c.setup, c.bands.as_slice()))
    }

    #[test]
    fn no_edit_today_until_the_reader_chooses() {
        assert_eq!(Ops::default().shape().today(), None);
    }

    #[test]
    fn the_readers_order_is_kept() {
        let ops = Ops::default().push(
            0,
            composed(Some(Setup::Work), &[Band::Money, Band::GetBackTo, Band::DueSoon]),
        );
        assert_eq!(
            chosen(&ops.shape()),
            Some((Setup::Work, &[Band::Money, Band::GetBackTo, Band::DueSoon][..]))
        );
        assert_eq!(ops.shape(), ops.shape(), "the same log rebuilds the same");
    }

    #[test]
    fn a_later_edit_replaces_the_whole_of_the_last() {
        let ops = Ops::default()
            .push(0, composed(Some(Setup::Student), preset(Setup::Student)))
            .push(1, composed(Some(Setup::Learner), &[Band::Review]));
        assert_eq!(chosen(&ops.shape()), Some((Setup::Learner, &[Band::Review][..])));
    }

    #[test]
    fn switching_everything_off_is_a_choice_and_not_never_having_chosen() {
        let ops = Ops::default().push(0, composed(Some(Setup::JustTheDay), &[]));
        assert_eq!(chosen(&ops.shape()), Some((Setup::JustTheDay, &[][..])));
    }

    #[test]
    fn an_op_from_the_old_today_does_not_shape_the_new_one() {
        // ADR-0195: written in September for the old Today's bands, with no
        // setup. Ignored - before an edit and after it.
        let old = Ops::default().push(0, composed(None, &[Band::Waiting, Band::Notes]));
        assert_eq!(chosen(&old.shape()), None);
        let after = old
            .push(1, composed(Some(Setup::Work), &[Band::Goals]))
            .push(2, composed(None, &[Band::Curiosity]));
        assert_eq!(chosen(&after.shape()), Some((Setup::Work, &[Band::Goals][..])));
    }

    #[test]
    fn an_old_band_or_a_repeat_is_never_drawn() {
        let ops = Ops::default().push(
            0,
            composed(
                Some(Setup::Learner),
                &[Band::Next, Band::Fading, Band::Next, Band::Review],
            ),
        );
        assert_eq!(
            chosen(&ops.shape()),
            Some((Setup::Learner, &[Band::Next, Band::Review][..]))
        );
    }

    #[test]
    fn every_preset_names_only_sections_that_can_be_offered_and_each_once() {
        for setup in SETUPS {
            let bands = preset(setup);
            assert!(bands.iter().all(|b| SECTIONS.contains(b)), "{setup:?}");
            for (i, band) in bands.iter().enumerate() {
                assert!(!bands[..i].contains(band), "{setup:?} names {band:?} twice");
            }
        }
    }

    #[test]
    fn just_the_day_is_the_today_of_seven_december() {
        // dec-today-setups: nobody's screen changes until they choose.
        assert_eq!(preset(Setup::JustTheDay), &[Band::GetBackTo, Band::DueSoon]);
    }

    #[test]
    fn a_tile_is_kept_in_the_lists_order_and_only_for_a_section_on_today() {
        let ops = Ops::default().push(
            0,
            OpKind::TodayComposed {
                bands: vec![Band::DueSoon, Band::Money, Band::Review],
                setup: Some(Setup::Student),
                // Out of order, and Goals is not on this Today at all.
                tiles: vec![Band::Review, Band::Goals, Band::DueSoon],
            },
        );
        let shape = ops.shape();
        let today = shape.today().expect("chosen");
        assert_eq!(today.tiles, vec![Band::DueSoon, Band::Review]);
        assert_eq!(ops.shape(), ops.shape(), "the same log rebuilds the same");
    }

    #[test]
    fn one_number_or_one_thing_to_do_is_a_tile_and_a_list_to_tick_is_rows() {
        assert_eq!(
            default_tiles(SECTIONS),
            vec![
                Band::Timetable,
                Band::Review,
                Band::Goals,
                Band::Money,
                Band::FoodWater,
                Band::Practice,
                Band::Next
            ]
        );
        // q-in-app-tiles: Just the day holds only lists, so the Today of a
        // reader who never chose stays exactly as it was.
        assert!(default_tiles(preset(Setup::JustTheDay)).is_empty());
    }
}

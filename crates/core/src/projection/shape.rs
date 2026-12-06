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
//! - **What Today draws** - [`Shape::bands`], the reader's own composition of
//!   the screen (ADR-0081).
//! - **What to listen for** - [`Shape::keywords`], the words the reader wants
//!   found in what they record and keep (ADR-0104).
//!
//! # Both default to the safe answer, and they are opposite answers
//!
//! A grant absent means **no**. A composition absent means **the default
//! Today**, which is everything. That asymmetry is not an inconsistency: a
//! consent nobody gave must not be assumed, and a layout nobody chose must not
//! leave the reader with an empty screen.
//!
//! # Nothing here reads a clock
//!
//! Both questions are present-tense folds over the log and neither has ever
//! needed a `Now`. Keeping it that way is what lets `bands()` be called during
//! a draw without the projection rules being bent (I-4).

use crate::drift;
use crate::op::{Band, Catch, Connector, Feature, Op, OpKind};
use crate::projection::{Projection, Readiness};
use std::collections::BTreeMap;

/// Every band, in the order the screen draws them and the composer lists
/// them.
///
/// **The composer iterates this, never [`DEFAULT_BANDS`]**, so taking a band
/// out of the default never takes it out of the reader's reach: a band that
/// is not drawn by default is still one switch away in *What Today shows*.
pub const BAND_ORDER: &[Band] = &[
    Band::Noticed,
    Band::Missing,
    Band::Fading,
    Band::Day,
    Band::Asked,
    Band::Waiting,
    // What the reader wrote, after what they saved (ADR-0110).
    Band::Notes,
    Band::Next,
    Band::Curiosity,
];

/// Today's bands for a reader who never composed it.
///
/// **This is the argument the design book makes**, and a reader who never
/// opens the composer sees exactly this forever. Changing it changes what
/// every such reader sees, so it is a design decision rather than a list to
/// tidy.
///
/// **The Notes band is not here** (ADR-0117, 20 Oct 2026). The reader's notes
/// live on You, in the Desk; Today keeps one object, and a reader who wants
/// their pinned notes on it turns the band on. It was here from 17 Oct
/// (ADR-0110), and a reader who composed Today in that time keeps exactly
/// what they chose.
///
/// **Today answers what to do now, and only that** (ADR-0158, 9 Nov 2026).
/// The owner found it "no where minimal or cool", so what is about learning
/// moved to Grow - what is fading and what to learn next, which Grow already
/// draws as *Slipping back* and its route - and what was saved to read moved
/// to You. Curiosity went with them. Each is still one switch away in *What
/// Today shows*, and a reader who composed Today keeps what they chose.
pub const DEFAULT_BANDS: &[Band] = &[Band::Noticed, Band::Missing, Band::Day, Band::Asked];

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

    /// The reader's own composition, if they have ever set one.
    ///
    /// `None` is the default Today. Deliberately not `DEFAULT_BANDS` eagerly:
    /// a reader who has never chosen should follow the default *as it changes*
    /// in later builds, and one who chose should not.
    composed: Option<Vec<Band>>,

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
            // merges. See ADR-0081: one op per band would make ordering across
            // two devices a merge with no right answer.
            OpKind::TodayComposed { bands } => {
                let mut wanted = Vec::with_capacity(bands.len());
                for band in bands {
                    // A duplicate would draw the band twice. Surfaces should
                    // not send one; the projection is the wrong place to be
                    // trusting about it.
                    if !wanted.contains(band) {
                        wanted.push(*band);
                    }
                }
                self.composed = Some(wanted);
            }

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

    /// The bands the reader wants, in draw order.
    ///
    /// The default composition when they have never chosen. **Not filtered by
    /// what has arrived** - that needs [`Readiness`] and so it is a query, not
    /// a projection. Use [`Shape::drawable`] to draw a screen.
    pub fn bands(&self) -> &[Band] {
        match &self.composed {
            Some(chosen) => chosen,
            None => DEFAULT_BANDS,
        }
    }

    /// Whether Today is still the default composition.
    ///
    /// The composer says so in a line rather than drawing seven switches that
    /// all happen to be on.
    pub fn is_default(&self) -> bool {
        self.composed.is_none()
    }

    /// The bands to actually draw: wanted, and arrived.
    ///
    /// **A band whose feature has not arrived is not drawn and is not listed
    /// anywhere.** ADR-0100 §5: there is no list of what you cannot have. A band
    /// the reader turned on before it arrived stays on in the log and simply
    /// appears when it does - turning something off is not the same as never
    /// having had it, and the log keeps both.
    pub fn drawable(&self, readiness: &Readiness) -> Vec<Band> {
        self.bands().iter().copied().filter(|band| arrived(*band, readiness)).collect()
    }

    /// What the composer draws: every band that has arrived, and whether it is
    /// currently wanted.
    ///
    /// In [`BAND_ORDER`] rather than the reader's order, because a list that
    /// reorders itself as you switch things off is a list you cannot use, and
    /// over every band rather than the default ones, so a band left out of the
    /// default is never left out of reach.
    pub fn composable(&self, readiness: &Readiness) -> Vec<(Band, bool)> {
        let wanted = self.bands();
        BAND_ORDER
            .iter()
            .copied()
            .filter(|band| arrived(*band, readiness))
            .map(|band| (band, wanted.contains(&band)))
            .collect()
    }
}

/// Whether a band's feature has arrived for this reader.
///
/// Most bands gate on nothing: the inbox, what is next and the curious half
/// are there from the first day and there is no rung that could earn them. Two
/// are features on the ladder, and they are the two that would be noise before
/// there is any history to draw them from.
fn arrived(band: Band, readiness: &Readiness) -> bool {
    match needs(band) {
        None => true,
        Some(feature) => readiness.is_enabled(feature),
    }
}

/// The feature a band needs, if any.
///
/// Kept as a function rather than a field on `Band` so the mapping is in one
/// readable place beside the rule that uses it.
pub fn needs(band: Band) -> Option<Feature> {
    match band {
        Band::Missing => Some(Feature::PrerequisiteDiagnosis),
        Band::Fading => Some(Feature::DecayView),
        // A note is written from the first day, so its band has nothing to
        // wait for. Whether there is a note to draw is the band's own
        // business, answered by `note_shelf`: an empty shelf draws nothing.
        Band::Noticed
        | Band::Day
        | Band::Asked
        | Band::Waiting
        | Band::Notes
        | Band::Next
        | Band::Curiosity => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::{Feature, PendingOp};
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

        fn readiness(&self) -> Readiness {
            Readiness::rebuild(&self.ops)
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

    #[test]
    fn today_with_no_op_is_the_default_composition() {
        let quiet = Ops::default().shape();
        assert_eq!(quiet.bands(), DEFAULT_BANDS);
        assert!(quiet.is_default());
    }

    #[test]
    fn the_default_today_is_what_to_do_now_and_the_rest_is_one_switch_away() {
        // ADR-0158: learning moved to Grow, reading to You. Nothing left the
        // composer: every band taken out of the default is still offered.
        for band in [Band::Fading, Band::Waiting, Band::Next, Band::Curiosity] {
            assert!(!DEFAULT_BANDS.contains(&band), "{band:?} is not on the default Today");
            assert!(BAND_ORDER.contains(&band), "{band:?} is still composable");
        }
        assert!(DEFAULT_BANDS.contains(&Band::Day));
    }

    #[test]
    fn notes_are_not_on_the_default_today_but_are_one_switch_away() {
        // ADR-0117: the notes live on You; a reader who never composed Today
        // does not see the band, and the composer still offers it, switched
        // off, after what was saved.
        let ops = Ops::default();
        let shape = ops.shape();
        assert!(!shape.drawable(&ops.readiness()).contains(&Band::Notes));
        let listed = shape.composable(&ops.readiness());
        let at = |band: Band| listed.iter().position(|(b, _)| *b == band);
        assert!(listed.contains(&(Band::Notes, false)));
        assert_eq!(at(Band::Notes), at(Band::Waiting).map(|waiting| waiting + 1));
        assert_eq!(needs(Band::Notes), None);
    }

    #[test]
    fn a_today_composed_with_notes_keeps_them() {
        // A choice made stays made (ADR-0081): taking the band out of the
        // default does not take it off a Today the reader composed with it.
        let ops = Ops::default().push(
            0,
            OpKind::TodayComposed { bands: vec![Band::Waiting, Band::Notes, Band::Next] },
        );
        assert_eq!(
            ops.shape().drawable(&ops.readiness()),
            vec![Band::Waiting, Band::Notes, Band::Next]
        );
    }

    #[test]
    fn a_today_the_reader_composed_does_not_gain_notes_but_is_offered_them() {
        // A choice made stays made (ADR-0081): the band joins the composer's
        // list, switched off, and the drawn screen is the one they chose.
        let ops = Ops::default()
            .push(0, OpKind::TodayComposed { bands: vec![Band::Waiting, Band::Next] });
        let shape = ops.shape();
        assert_eq!(shape.drawable(&ops.readiness()), vec![Band::Waiting, Band::Next]);
        assert!(shape.composable(&ops.readiness()).contains(&(Band::Notes, false)));
    }

    #[test]
    fn a_composition_supersedes_entirely_rather_than_merging() {
        let composed = Ops::default()
            .push(0, OpKind::TodayComposed { bands: vec![Band::Waiting, Band::Next] })
            .push(1, OpKind::TodayComposed { bands: vec![Band::Curiosity] })
            .shape();

        assert_eq!(
            composed.bands(),
            &[Band::Curiosity],
            "the later op is the whole answer, not an addition to the earlier one"
        );
        assert!(!composed.is_default());
    }

    #[test]
    fn an_empty_composition_is_allowed_and_is_not_the_default() {
        // A reader who wants only the lead and the capture key. The spine is
        // not in this list at all, so an empty one is still a usable screen.
        let bare = Ops::default().push(0, OpKind::TodayComposed { bands: vec![] }).shape();

        assert!(bare.bands().is_empty());
        assert!(
            !bare.is_default(),
            "choosing nothing is a choice, and must not fall back to everything"
        );
    }

    #[test]
    fn order_is_the_readers_and_is_kept() {
        let backwards = Ops::default()
            .push(
                0,
                OpKind::TodayComposed {
                    bands: vec![Band::Curiosity, Band::Waiting, Band::Noticed],
                },
            )
            .shape();

        assert_eq!(backwards.bands(), &[Band::Curiosity, Band::Waiting, Band::Noticed]);
    }

    #[test]
    fn a_band_sent_twice_is_drawn_once() {
        let doubled = Ops::default()
            .push(0, OpKind::TodayComposed { bands: vec![Band::Waiting, Band::Waiting] })
            .shape();

        assert_eq!(doubled.bands(), &[Band::Waiting]);
    }

    #[test]
    fn a_band_whose_feature_has_not_arrived_is_not_drawn() {
        let ops = Ops::default().push(0, OpKind::TodayComposed { bands: BAND_ORDER.to_vec() });
        let shape = ops.shape();
        let readiness = ops.readiness();

        let drawn = shape.drawable(&readiness);
        assert!(
            !drawn.contains(&Band::Fading),
            "the decay view has not been earned, so it is not on the screen"
        );
        assert!(!drawn.contains(&Band::Missing), "and neither has the diagnosis");
        assert!(drawn.contains(&Band::Waiting), "the inbox needs no rung");
    }

    #[test]
    fn it_appears_once_its_feature_arrives_without_being_chosen_again() {
        let ops = Ops::default()
            .push(0, OpKind::TodayComposed { bands: vec![Band::Fading, Band::Waiting] })
            .push(1, OpKind::FeatureEnabled { feature: Feature::DecayView });

        assert_eq!(
            ops.shape().drawable(&ops.readiness()),
            vec![Band::Fading, Band::Waiting],
            "wanting something before it arrives is remembered, not discarded"
        );
    }

    #[test]
    fn the_composer_lists_only_what_has_arrived() {
        let ops = Ops::default()
            .push(0, OpKind::TodayComposed { bands: vec![Band::Waiting] })
            .push(1, OpKind::FeatureEnabled { feature: Feature::DecayView });

        let listed = ops.shape().composable(&ops.readiness());
        let names: Vec<Band> = listed.iter().map(|(band, _)| *band).collect();

        assert!(names.contains(&Band::Fading), "arrived, so it is offered");
        assert!(
            !names.contains(&Band::Missing),
            "not arrived, so there is no row saying it is unavailable"
        );

        for (band, wanted) in listed {
            assert_eq!(wanted, band == Band::Waiting, "{band:?} was wrong");
        }
    }

    #[test]
    fn the_composer_keeps_one_order_whatever_the_reader_chose() {
        let ops = Ops::default()
            .push(0, OpKind::TodayComposed { bands: vec![Band::Curiosity, Band::Waiting] });

        let listed: Vec<Band> =
            ops.shape().composable(&ops.readiness()).iter().map(|(b, _)| *b).collect();
        let expected: Vec<Band> =
            BAND_ORDER.iter().copied().filter(|b| needs(*b).is_none()).collect();

        assert_eq!(
            listed, expected,
            "a list that reorders itself as you switch things off is unusable"
        );
    }
}

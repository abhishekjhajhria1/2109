//! The library - what has been saved, and what is waiting.
//!
//! The second-brain half of the product. Deliberately the plainest projection in
//! the crate: a queue's job is to be got through, not admired.
//!
//! # Why the backlog is measured, not counted
//!
//! "23 unread" tells a user nothing they can act on. "4h 20m waiting" tells
//! them whether tonight is realistic. Read-it-later queues become graveyards
//! precisely when their true size is invisible, so time is the unit here and
//! count is the afterthought. See ADR-0006.

use crate::dates::FoundDate;
use crate::ids::{CaptureId, ConceptId, HighlightId};
use crate::memo::Memo;
use crate::op::{
    CaptureKind, HighlightColour, Op, OpKind, TextAnchor, TouchSource, TriageState,
};
use crate::projection::knowledge::Temperature;
use crate::projection::Projection;
use crate::time::Timestamp;
use std::collections::{BTreeMap, BTreeSet};

/// Words a minute, for turning a length into an estimate.
///
/// Adult non-fiction reading sits around here. Deliberately a constant rather
/// than something stored in the log - it should become a per-user fit from
/// observed pace, and baking it into ops would make that impossible.
const WORDS_PER_MINUTE: u32 = 220;

/// One saved thing.
#[derive(Clone, PartialEq, Debug)]
pub struct Item {
    /// Its id.
    pub capture: CaptureId,
    /// Where it came from.
    pub url: String,
    /// Title as found.
    pub title: String,
    /// What kind of thing it is.
    pub kind: CaptureKind,
    /// Where it sits in the queue.
    pub state: TriageState,
    /// When it was saved.
    pub saved_at: Timestamp,
    /// Length of the extracted content, in words. Zero when unmeasured.
    pub words: u32,
    /// How long it actually runs, in seconds. Present for a video (ADR-0066).
    pub seconds: Option<u32>,
    /// Live highlights inside it.
    pub highlights: BTreeSet<HighlightId>,
    /// When the reader asked to be brought back to this, if they ever did.
    ///
    /// One per item: setting it again moves it, and clearing puts it back to
    /// `None`. The log is ordered, so the last op wins with nothing to merge.
    pub remind_at: Option<Timestamp>,
    /// Its readable words, when a device read the page (ADR-0115). `None` for
    /// a page nobody read - a bookmark, a video, a page that would not load.
    pub page: Option<String>,
}

impl Item {
    /// Estimated minutes to read.
    ///
    /// Rounds up with a one-minute floor: nothing worth saving takes zero
    /// minutes, and rounding down would let a queue quietly under-report itself.
    /// Returns `None` for unmeasured items rather than guessing - an invented
    /// estimate is worse than an absent one, because it silently corrupts the
    /// queue total.
    pub fn minutes(&self) -> Option<u32> {
        // A real running time beats a derived one. `words` on a video page is
        // its description and channel name, so reading-time arithmetic files a
        // forty-five minute lecture as six - and the backlog total, which
        // exists because a count of unread items tells nobody anything, is then
        // wrong by hours without anything failing. ADR-0066.
        if let Some(seconds) = self.seconds {
            return Some(seconds.div_ceil(60).max(1));
        }
        // A link shared to the phone is saved with no length (ADR-0102), and
        // gains one when its words are read (ADR-0115).
        let words = if self.words > 0 { self.words } else { self.page_words() };
        (words > 0).then(|| words.div_ceil(WORDS_PER_MINUTE).max(1))
    }

    /// How many words of the page were read and kept. Zero when none were.
    pub fn page_words(&self) -> u32 {
        self.page.as_deref().map_or(0, |page| {
            u32::try_from(page.split_whitespace().count()).unwrap_or(u32::MAX)
        })
    }

    /// How far this item has been worked, as a temperature.
    ///
    /// **An item's warmth is not its concept's warmth.** A concept is warm
    /// because you can recall it; a capture is warm because you did something
    /// with it. Marking it up is the act that turns reading into keeping, so
    /// the ladder is the count of live highlights - none, some, enough to have
    /// built cards from.
    ///
    /// This lives here rather than on a screen because three surfaces draw
    /// this row and a rule invented in one of them is a rule the other two
    /// will disagree with. It was invented on the phone once, silently, and
    /// the popup drew the same item a different colour.
    ///
    /// Never returns [`Temperature::Cooling`]: a saved page does not decay.
    /// Only memory does, and the item is not the memory.
    pub fn temperature(&self) -> Temperature {
        match self.highlights.len() {
            0 => Temperature::Seen,
            1..=2 => Temperature::Encoded,
            _ => Temperature::Mastered,
        }
    }
}

/// A marked range inside a capture.
#[derive(Clone, PartialEq, Debug)]
pub struct Highlight {
    /// Its id.
    pub highlight: HighlightId,
    /// What it lives in.
    pub capture: CaptureId,
    /// How to find it again after a re-render.
    pub anchor: TextAnchor,
    /// What the colour means.
    pub colour: HighlightColour,
    /// A note attached when it was made.
    pub note: Option<String>,
    /// When it was made.
    pub made_at: Timestamp,
}

/// Everything saved, folded from the log.
#[derive(Clone, Default, Debug)]
pub struct Library {
    items: BTreeMap<CaptureId, Item>,
    highlights: BTreeMap<HighlightId, Highlight>,
    /// Content hash to the captures carrying it, for duplicate detection.
    by_content: BTreeMap<String, BTreeSet<CaptureId>>,
    /// Which saves speak of each concept (ADR-0090).
    ///
    /// Folded from `ConceptTouched { via: Capture }`, the op that has meant
    /// "something was saved about it" since the schema was written and that no
    /// surface wrote until the saves were read against the syllabus. Kept both
    /// ways round, because a concept's page asks "what did I save about this"
    /// and a saved page's row asks "what is this about".
    about: BTreeMap<ConceptId, BTreeSet<CaptureId>>,
    /// The same pairs, by capture.
    mentions: BTreeMap<CaptureId, BTreeSet<ConceptId>>,
    /// The dates read out of each kept page, kept until its words change
    /// (ADR-0160). Not part of what the library is: see [`crate::memo`].
    dates: Memo<(CaptureId, i16), Vec<FoundDate>>,
}

impl Projection for Library {
    fn apply(&mut self, op: &Op) {
        match &op.kind {
            OpKind::CaptureSaved {
                capture,
                url,
                title,
                kind,
                content_hash,
                words,
                seconds,
            } => {
                // Captures are immutable, so a repeat save of the same id keeps
                // the first. Re-saving is not editing.
                if self.items.contains_key(capture) {
                    return;
                }

                self.by_content
                    .entry(content_hash.clone())
                    .or_default()
                    .insert(capture.clone());

                self.items.insert(
                    capture.clone(),
                    Item {
                        capture: capture.clone(),
                        url: url.clone(),
                        title: title.clone(),
                        kind: *kind,
                        state: TriageState::Inbox,
                        saved_at: op.at,
                        words: *words,
                        seconds: *seconds,
                        highlights: BTreeSet::new(),
                        remind_at: None,
                        page: None,
                    },
                );
            }

            // The last reading of a page is what it says. A reading of a
            // capture not yet here is dropped, as a triage of one is: the
            // capture's own op always comes first on the device that read it.
            OpKind::CaptureRead { capture, text } => {
                if let Some(item) = self.items.get_mut(capture) {
                    item.page = (!text.trim().is_empty()).then(|| text.clone());
                }
            }

            OpKind::CaptureTriaged { capture, state } => {
                if let Some(item) = self.items.get_mut(capture) {
                    item.state = *state;
                }
            }

            // Both are no-ops on a capture that does not exist. A reminder for
            // something unsaved is not a thing this schema can express, and
            // clearing one that was never set ends up true either way.
            OpKind::ReminderSet { capture, at } => {
                if let Some(item) = self.items.get_mut(capture) {
                    item.remind_at = Some(*at);
                }
            }

            OpKind::ReminderCleared { capture } => {
                if let Some(item) = self.items.get_mut(capture) {
                    item.remind_at = None;
                }
            }

            OpKind::HighlightAdded { highlight, capture, anchor, colour, note } => {
                self.highlights.insert(
                    highlight.clone(),
                    Highlight {
                        highlight: highlight.clone(),
                        capture: capture.clone(),
                        anchor: anchor.clone(),
                        colour: *colour,
                        note: note.clone(),
                        made_at: op.at,
                    },
                );
                if let Some(item) = self.items.get_mut(capture) {
                    item.highlights.insert(highlight.clone());
                }
            }

            OpKind::ConceptTouched {
                concept, via: TouchSource::Capture { capture }, ..
            } => {
                self.about.entry(concept.clone()).or_default().insert(capture.clone());
                self.mentions.entry(capture.clone()).or_default().insert(concept.clone());
            }

            OpKind::HighlightRemoved { highlight } => {
                // Removed from the projection, never from the log. The original
                // HighlightAdded op stays forever - invariant I-1.
                if let Some(removed) = self.highlights.remove(highlight) {
                    if let Some(item) = self.items.get_mut(&removed.capture) {
                        item.highlights.remove(highlight);
                    }
                }
            }

            _ => {}
        }
    }
}

impl Library {
    /// Everything saved that speaks of `concept`, newest first.
    ///
    /// Only saves that exist: a touch can in principle arrive for a capture
    /// this log has not seen yet, mid-sync, and a row for nothing would be a
    /// row that opens nothing.
    pub fn about(&self, concept: &ConceptId) -> Vec<&Item> {
        let mut items: Vec<&Item> = self
            .about
            .get(concept)
            .into_iter()
            .flatten()
            .filter_map(|capture| self.items.get(capture))
            .collect();
        items.sort_by(|a, b| {
            b.saved_at.cmp(&a.saved_at).then_with(|| a.capture.cmp(&b.capture))
        });
        items
    }

    /// The concepts one save speaks of, in id order.
    pub fn concepts_of(&self, capture: &CaptureId) -> Vec<&ConceptId> {
        self.mentions.get(capture).into_iter().flatten().collect()
    }

    /// How many saves speak of each concept that any save speaks of.
    pub fn about_counts(&self) -> BTreeMap<&ConceptId, usize> {
        self.about
            .iter()
            .map(|(concept, captures)| {
                (concept, captures.iter().filter(|c| self.items.contains_key(*c)).count())
            })
            .filter(|(_, n)| *n > 0)
            .collect()
    }

    /// What reading a kept page for its dates found, remembered until its
    /// words change (ADR-0160). [`crate::things::dates_in`] is the way in.
    pub(crate) fn dates_memo(&self) -> &Memo<(CaptureId, i16), Vec<FoundDate>> {
        &self.dates
    }

    /// Every kept item, in id order: all three triage states, since an
    /// archived page is still kept (ADR-0159's counts on You).
    pub fn items(&self) -> Vec<&Item> {
        self.items.values().collect()
    }

    /// Items in one triage state, newest first.
    ///
    /// Newest first because an inbox read oldest-first is a guilt list. The
    /// thing saved an hour ago is the thing still worth reading.
    pub fn in_state(&self, state: TriageState) -> Vec<&Item> {
        let mut items: Vec<&Item> =
            self.items.values().filter(|item| item.state == state).collect();
        items.sort_by(|a, b| {
            b.saved_at.cmp(&a.saved_at).then_with(|| a.capture.cmp(&b.capture))
        });
        items
    }

    /// Everything waiting to be dealt with.
    pub fn inbox(&self) -> Vec<&Item> {
        self.in_state(TriageState::Inbox)
    }

    /// Total reading time for a set of items, in minutes.
    ///
    /// Unmeasured items contribute nothing, so the total is a floor rather than
    /// a guess. Under-promising here is the safe direction.
    pub fn minutes_in(&self, state: TriageState) -> u32 {
        self.in_state(state).iter().filter_map(|item| item.minutes()).sum()
    }

    /// What was saved in `[from, until)`, oldest first (ADR-0131).
    pub fn saved_between(&self, from: Timestamp, until: Timestamp) -> Vec<&Item> {
        let mut items: Vec<&Item> = self
            .items
            .values()
            .filter(|item| item.saved_at >= from && item.saved_at < until)
            .collect();
        items.sort_by(|a, b| {
            a.saved_at.cmp(&b.saved_at).then_with(|| a.capture.cmp(&b.capture))
        });
        items
    }

    /// One item, by id.
    pub fn item(&self, capture: &CaptureId) -> Option<&Item> {
        self.items.get(capture)
    }

    /// One highlight.
    pub fn highlight(&self, highlight: &HighlightId) -> Option<&Highlight> {
        self.highlights.get(highlight)
    }

    /// Live highlights inside a capture, in the order they were made.
    pub fn highlights_in(&self, capture: &CaptureId) -> Vec<&Highlight> {
        let mut found: Vec<&Highlight> = self
            .highlights
            .values()
            .filter(|highlight| highlight.capture == *capture)
            .collect();
        found.sort_by(|a, b| {
            a.made_at.cmp(&b.made_at).then_with(|| a.highlight.cmp(&b.highlight))
        });
        found
    }

    /// Highlights of one colour, across everything.
    ///
    /// [`HighlightColour::Confusing`] is the interesting query: it is a
    /// user-authored list of what they did not understand, which is exactly
    /// what should become cards first.
    pub fn highlights_coloured(&self, colour: HighlightColour) -> Vec<&Highlight> {
        self.highlights.values().filter(|highlight| highlight.colour == colour).collect()
    }

    /// Everything already saved carrying exactly this content.
    ///
    /// **Asked before a save rather than after one.** [`Self::duplicates_of`]
    /// needs a capture that already exists, which is one capture too late for
    /// the only caller that matters: the extension, deciding whether to write a
    /// second `CaptureSaved` for an article the reader already has. Until this
    /// existed there was no way to ask, so re-saving an article from a
    /// newsletter and again from a search result made two of it, forever.
    pub fn with_content_hash(&self, hash: &str) -> Vec<&Item> {
        self.by_content
            .get(hash)
            .map(|group| group.iter().filter_map(|id| self.items.get(id)).collect())
            .unwrap_or_default()
    }

    /// The saved thing at exactly this address, if any.
    ///
    /// A link shared from another app has no body to hash (ADR-0102), so the
    /// address is the only thing a second share of it can be recognised by.
    /// Exact, not normalised: two addresses differing in a query string are
    /// two things as far as anybody can prove from here.
    pub fn with_url(&self, url: &str) -> Option<&Item> {
        self.items.values().find(|item| item.url == url)
    }

    /// Captures sharing content with something already saved.
    ///
    /// Matched on content hash rather than URL, so the same article saved from a
    /// newsletter, a share link and a search result is recognised once.
    pub fn duplicates_of(&self, capture: &CaptureId) -> Vec<CaptureId> {
        let Some(item) = self.items.get(capture) else {
            return Vec::new();
        };
        let Some(hash) = self.hash_of(&item.capture) else {
            return Vec::new();
        };
        self.by_content
            .get(&hash)
            .map(|group| group.iter().filter(|id| *id != capture).cloned().collect())
            .unwrap_or_default()
    }

    fn hash_of(&self, capture: &CaptureId) -> Option<String> {
        self.by_content
            .iter()
            .find(|(_, group)| group.contains(capture))
            .map(|(hash, _)| hash.clone())
    }

    /// How many things are saved, in any state.
    pub fn len(&self) -> usize {
        self.items.len()
    }

    /// Whether nothing is saved.
    pub fn is_empty(&self) -> bool {
        self.items.is_empty()
    }

    /// How many live highlights exist.
    pub fn highlight_count(&self) -> usize {
        self.highlights.len()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::PendingOp;

    const DAY: i64 = 86_400_000;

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

        fn library(&self) -> Library {
            Library::rebuild(self.ops.iter())
        }
    }

    fn saved(n: u64, words: u32) -> OpKind {
        OpKind::CaptureSaved {
            capture: CaptureId::new(format!("cap-{n}")),
            url: format!("https://example.test/{n}"),
            title: format!("Item {n}"),
            kind: CaptureKind::Article,
            content_hash: format!("hash-{n}"),
            words,
            seconds: None,
        }
    }

    fn anchor() -> TextAnchor {
        TextAnchor {
            exact: "a:b = 3:4".into(),
            prefix: "given ".into(),
            suffix: " find".into(),
            start_hint: 12,
        }
    }

    fn highlighted(n: u64, capture: u64, colour: HighlightColour) -> OpKind {
        OpKind::HighlightAdded {
            highlight: HighlightId::new(format!("hl-{n}")),
            capture: CaptureId::new(format!("cap-{capture}")),
            anchor: anchor(),
            colour,
            note: None,
        }
    }

    #[test]
    fn saving_puts_something_in_the_inbox() {
        let library = Ops::default().push(0, saved(1, 440)).library();
        assert_eq!(library.inbox().len(), 1);
        assert_eq!(library.inbox()[0].state, TriageState::Inbox);
    }

    #[test]
    fn reading_time_rounds_up_with_a_one_minute_floor() {
        let library = Ops::default()
            .push(0, saved(1, 440)) // exactly 2 minutes
            .push(0, saved(2, 441)) // 3 minutes, rounded up
            .push(0, saved(3, 5)) // floored at 1
            .library();

        assert_eq!(library.item(&CaptureId::new("cap-1")).unwrap().minutes(), Some(2));
        assert_eq!(library.item(&CaptureId::new("cap-2")).unwrap().minutes(), Some(3));
        assert_eq!(library.item(&CaptureId::new("cap-3")).unwrap().minutes(), Some(1));
    }

    #[test]
    fn a_video_is_as_long_as_it_runs_not_as_long_as_its_description() {
        // The failure this exists to stop: a lecture whose page carries 1,320
        // words of description and comments is 45 minutes of watching and six
        // minutes of reading, and before ADR-0066 the library said six.
        let lecture = OpKind::CaptureSaved {
            capture: CaptureId::new("cap-video"),
            url: "https://example.test/watch".into(),
            title: "A lecture".into(),
            kind: CaptureKind::Video,
            content_hash: "hash-video".into(),
            words: 1_320,
            seconds: Some(45 * 60),
        };

        let library = Ops::default().push(0, lecture).library();
        assert_eq!(library.item(&CaptureId::new("cap-video")).unwrap().minutes(), Some(45));
    }

    #[test]
    fn a_running_time_rounds_up_with_the_same_one_minute_floor() {
        let clip = |n: u64, seconds: u32| OpKind::CaptureSaved {
            capture: CaptureId::new(format!("cap-{n}")),
            url: format!("https://example.test/{n}"),
            title: format!("Clip {n}"),
            kind: CaptureKind::Video,
            content_hash: format!("hash-{n}"),
            words: 0,
            seconds: Some(seconds),
        };

        let library = Ops::default()
            .push(0, clip(1, 120)) // exactly 2 minutes
            .push(0, clip(2, 121)) // 3 minutes, rounded up
            .push(0, clip(3, 4)) // floored at 1, because it is not nothing
            .library();

        assert_eq!(library.item(&CaptureId::new("cap-1")).unwrap().minutes(), Some(2));
        assert_eq!(library.item(&CaptureId::new("cap-2")).unwrap().minutes(), Some(3));
        assert_eq!(library.item(&CaptureId::new("cap-3")).unwrap().minutes(), Some(1));
    }

    #[test]
    fn a_video_whose_page_did_not_say_falls_back_to_what_it_always_did() {
        // An absent duration has to behave exactly as it did before the field
        // existed, or every video saved by an older build changes length.
        let library = Ops::default().push(0, saved(1, 440)).library();
        assert_eq!(library.item(&CaptureId::new("cap-1")).unwrap().minutes(), Some(2));
    }

    #[test]
    fn a_reminder_is_set_moved_and_cleared() {
        let capture = CaptureId::new("cap-1");
        let at = |ms: i64| Timestamp::from_millis(ms);

        let library = Ops::default().push(0, saved(1, 440)).library();
        assert_eq!(library.item(&capture).unwrap().remind_at, None, "none until asked for");

        let library = Ops::default()
            .push(0, saved(1, 440))
            .push(1, OpKind::ReminderSet { capture: capture.clone(), at: at(9_000) })
            .library();
        assert_eq!(library.item(&capture).unwrap().remind_at, Some(at(9_000)));

        // Setting it again moves it. The log is ordered, so the last one wins
        // and there is nothing to reconcile - which is why there is no id.
        let library = Ops::default()
            .push(0, saved(1, 440))
            .push(1, OpKind::ReminderSet { capture: capture.clone(), at: at(9_000) })
            .push(2, OpKind::ReminderSet { capture: capture.clone(), at: at(20_000) })
            .library();
        assert_eq!(library.item(&capture).unwrap().remind_at, Some(at(20_000)));

        let library = Ops::default()
            .push(0, saved(1, 440))
            .push(1, OpKind::ReminderSet { capture: capture.clone(), at: at(9_000) })
            .push(2, OpKind::ReminderCleared { capture: capture.clone() })
            .library();
        assert_eq!(library.item(&capture).unwrap().remind_at, None, "clearing is a later fact");
    }

    #[test]
    fn a_reminder_for_something_unsaved_changes_nothing() {
        // Not an error, and not a stored orphan waiting for a capture that may
        // never arrive. The schema cannot express a reminder without a capture.
        let library = Ops::default()
            .push(0, saved(1, 440))
            .push(
                1,
                OpKind::ReminderSet {
                    capture: CaptureId::new("cap-never"),
                    at: Timestamp::from_millis(9_000),
                },
            )
            .push(2, OpKind::ReminderCleared { capture: CaptureId::new("cap-never") })
            .library();

        assert_eq!(library.inbox().len(), 1);
        assert_eq!(library.item(&CaptureId::new("cap-never")), None);
    }

    #[test]
    fn an_unmeasured_item_declines_to_guess() {
        let library = Ops::default().push(0, saved(1, 0)).library();
        assert_eq!(library.item(&CaptureId::new("cap-1")).unwrap().minutes(), None);
        // And contributes nothing to the total, so the queue under-promises.
        assert_eq!(library.minutes_in(TriageState::Inbox), 0);
    }

    #[test]
    fn the_backlog_is_measured_in_time() {
        let library = Ops::default()
            .push(0, saved(1, 2_200)) // 10 min
            .push(0, saved(2, 1_100)) // 5 min
            .library();
        assert_eq!(library.minutes_in(TriageState::Inbox), 15);
    }

    #[test]
    fn triaging_moves_an_item_and_its_time_out_of_the_inbox() {
        let library = Ops::default()
            .push(0, saved(1, 2_200))
            .push(0, saved(2, 1_100))
            .push(
                1,
                OpKind::CaptureTriaged {
                    capture: CaptureId::new("cap-1"),
                    state: TriageState::Later,
                },
            )
            .library();

        assert_eq!(library.minutes_in(TriageState::Inbox), 5);
        assert_eq!(library.minutes_in(TriageState::Later), 10);
    }

    #[test]
    fn the_inbox_reads_newest_first() {
        // Oldest-first turns an inbox into a guilt list.
        let library = Ops::default()
            .push(0, saved(1, 100))
            .push(5, saved(2, 100))
            .push(2, saved(3, 100))
            .library();

        let order: Vec<&str> =
            library.inbox().iter().map(|item| item.capture.as_str()).collect();
        assert_eq!(order, vec!["cap-2", "cap-3", "cap-1"]);
    }

    #[test]
    fn highlights_attach_to_their_capture() {
        let library = Ops::default()
            .push(0, saved(1, 500))
            .push(1, highlighted(1, 1, HighlightColour::Important))
            .push(2, highlighted(2, 1, HighlightColour::Confusing))
            .library();

        let item = library.item(&CaptureId::new("cap-1")).unwrap();
        assert_eq!(item.highlights.len(), 2);
        assert_eq!(library.highlights_in(&CaptureId::new("cap-1")).len(), 2);
    }

    #[test]
    fn removing_a_highlight_detaches_it_from_both_sides() {
        let library = Ops::default()
            .push(0, saved(1, 500))
            .push(1, highlighted(1, 1, HighlightColour::Important))
            .push(2, OpKind::HighlightRemoved { highlight: HighlightId::new("hl-1") })
            .library();

        assert_eq!(library.highlight_count(), 0);
        assert!(library.item(&CaptureId::new("cap-1")).unwrap().highlights.is_empty());
        assert!(library.highlight(&HighlightId::new("hl-1")).is_none());
    }

    #[test]
    fn confusing_highlights_can_be_pulled_out_across_everything() {
        // The best source of first flashcards: what the user said they did not
        // understand.
        let library = Ops::default()
            .push(0, saved(1, 500))
            .push(0, saved(2, 500))
            .push(1, highlighted(1, 1, HighlightColour::Confusing))
            .push(1, highlighted(2, 2, HighlightColour::Important))
            .push(1, highlighted(3, 2, HighlightColour::Confusing))
            .library();

        assert_eq!(library.highlights_coloured(HighlightColour::Confusing).len(), 2);
        assert_eq!(library.highlights_coloured(HighlightColour::Known).len(), 0);
    }

    #[test]
    fn what_is_already_saved_can_be_asked_before_anything_is_saved() {
        // **The question the extension actually has**, and could not ask until
        // 12 Sep 2026: not "what else shares this capture's content" - that
        // needs the capture, which is one capture too late - but "do I already
        // hold this", answered before a second `CaptureSaved` is written.
        let same_content = |n: u64, url: &str| OpKind::CaptureSaved {
            capture: CaptureId::new(format!("cap-{n}")),
            url: url.into(),
            title: "Ratio shortcuts".into(),
            kind: CaptureKind::Article,
            content_hash: "shared-hash".into(),
            words: 800,
            seconds: None,
        };
        let library = Ops::default()
            .push(0, same_content(1, "https://a.test/x?utm=news"))
            .push(1, saved(2, 400))
            .library();

        let held = library.with_content_hash("shared-hash");
        assert_eq!(held.len(), 1);
        assert_eq!(held[0].capture, CaptureId::new("cap-1"));
        assert_eq!(held[0].url, "https://a.test/x?utm=news", "so a caller can say which");

        // The absence is the half that matters: a hash nobody holds must answer
        // nothing, or every first save of an article would look like a repeat.
        assert!(library.with_content_hash("never-seen").is_empty());
    }

    #[test]
    fn duplicates_are_found_by_content_not_url() {
        // The same article from a newsletter and from search is one article.
        let same_content = |n: u64, url: &str| OpKind::CaptureSaved {
            capture: CaptureId::new(format!("cap-{n}")),
            url: url.into(),
            title: "Ratio shortcuts".into(),
            kind: CaptureKind::Article,
            content_hash: "shared-hash".into(),
            words: 800,
            seconds: None,
        };

        let library = Ops::default()
            .push(0, same_content(1, "https://a.test/x?utm=news"))
            .push(1, same_content(2, "https://a.test/x"))
            .push(2, saved(3, 400))
            .library();

        assert_eq!(
            library.duplicates_of(&CaptureId::new("cap-1")),
            vec![CaptureId::new("cap-2")]
        );
        assert!(library.duplicates_of(&CaptureId::new("cap-3")).is_empty());
    }

    #[test]
    fn re_saving_the_same_capture_keeps_the_original() {
        // Captures are immutable; a repeat save is not an edit.
        let library = Ops::default()
            .push(0, saved(1, 500))
            .push(5, {
                let mut op = saved(1, 9_999);
                if let OpKind::CaptureSaved { title, .. } = &mut op {
                    *title = "Rewritten".into();
                }
                op
            })
            .library();

        let item = library.item(&CaptureId::new("cap-1")).unwrap();
        assert_eq!(item.title, "Item 1");
        assert_eq!(item.words, 500);
        assert_eq!(item.saved_at, Timestamp::from_millis(0));
    }

    #[test]
    fn triaging_an_unknown_capture_is_ignored_rather_than_panicking() {
        let library = Ops::default()
            .push(
                0,
                OpKind::CaptureTriaged {
                    capture: CaptureId::new("never-saved"),
                    state: TriageState::Archived,
                },
            )
            .library();
        assert!(library.is_empty());
    }

    #[test]
    fn rebuilding_gives_the_same_library() {
        let ops = Ops::default()
            .push(0, saved(1, 440))
            .push(1, highlighted(1, 1, HighlightColour::Important))
            .push(
                2,
                OpKind::CaptureTriaged {
                    capture: CaptureId::new("cap-1"),
                    state: TriageState::Later,
                },
            );

        let first = ops.library();
        let second = ops.library();
        assert_eq!(first.inbox().len(), second.inbox().len());
        assert_eq!(first.item(&CaptureId::new("cap-1")), second.item(&CaptureId::new("cap-1")));
    }
}

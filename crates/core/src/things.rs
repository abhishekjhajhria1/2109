//! Your things (ADR-0159): what the reader kept, counted by kind, the dates
//! found across it that are still ahead, and what came in most recently.
//!
//! You's first section and the Your things screen draw this answer. The
//! counts are by what a reader would call a thing - notes; screenshots and
//! pictures; links and pages; PDFs - and the dates are read the way a note's
//! are (ADR-0111), from notes and from every kept page the phone read, so a
//! fee notice kept as a PDF says "Hostel fee by 15 Nov" without being opened.

use crate::dates::FoundDate;
use crate::ids::{CaptureId, NoteId};
use crate::op::CaptureKind;
use crate::projection::library::{Item, Library};
use crate::projection::Notes;
use crate::time::{Now, Timestamp};

/// How many found dates are offered at once.
pub const FOUND: usize = 3;

/// How many recent things are listed.
pub const RECENT: usize = 5;

/// What the reader kept, read for You.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Things {
    /// Notes, archived ones left out.
    pub notes: usize,
    /// Screenshots and pictures kept.
    pub pictures: usize,
    /// Links, pages, passages and videos kept.
    pub links: usize,
    /// PDFs kept.
    pub documents: usize,
    /// Kept and not yet looked at.
    pub new: usize,
    /// Dates still ahead, found in what was kept, soonest first.
    pub found: Vec<Found>,
    /// The most recent things, newest first.
    pub recent: Vec<Recent>,
}

/// A date found in something kept.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Found {
    /// What it is: `Hostel fee`.
    pub title: String,
    /// When, as written: `15 Nov`.
    pub said: String,
    /// Where it was found: `From a PDF: Fee notice`.
    pub from: String,
    /// When it starts.
    pub at: Timestamp,
    /// The note it is in, when it is in a note.
    pub note: Option<NoteId>,
    /// The kept page it is in, when it is in one.
    pub capture: Option<CaptureId>,
}

/// One recent thing.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Recent {
    /// Its title, or its opening words.
    pub title: String,
    /// What kind of thing: `Note`, `Screenshot`, `PDF`, `Page`, `Video`.
    pub kind: &'static str,
    /// When it was kept or last written.
    pub at: Timestamp,
    /// The note, when it is one.
    pub note: Option<NoteId>,
    /// The kept page, when it is one.
    pub capture: Option<CaptureId>,
}

/// The word for a kind of kept page.
pub fn kind_word(kind: CaptureKind) -> &'static str {
    match kind {
        CaptureKind::Screenshot => "Screenshot",
        CaptureKind::Pdf => "PDF",
        CaptureKind::Video => "Video",
        CaptureKind::Article | CaptureKind::Bookmark => "Page",
        CaptureKind::Selection => "Passage",
    }
}

/// A kind of kept page with its article, for "From a PDF: Fee notice".
fn a_kind(kind: CaptureKind) -> &'static str {
    match kind {
        CaptureKind::Screenshot => "a screenshot",
        CaptureKind::Pdf => "a PDF",
        CaptureKind::Video => "a video",
        CaptureKind::Article | CaptureKind::Bookmark => "a page",
        CaptureKind::Selection => "a passage",
    }
}

/// The dates said in a kept page, read once and remembered until its words
/// change (ADR-0160).
///
/// **Dated from the day the page was kept, not from today.** A fee notice
/// kept in November that says *15 Nov* means that November. Read against
/// today it would, a few months on, be taken for next November and offered
/// as coming up - a year after it was due. A note's dates are anchored the
/// same way, on the instant each line was written (ADR-0111).
pub fn dates_in(library: &Library, item: &Item, utc_offset_minutes: i16) -> Vec<FoundDate> {
    let Some(text) = item.page.as_deref() else { return Vec::new() };
    let fingerprint =
        crate::memo::print(&[text.as_bytes(), &item.saved_at.as_millis().to_le_bytes()]);
    library.dates_memo().get((item.capture.clone(), utc_offset_minutes), fingerprint, || {
        crate::facts::read(text, Now::at(item.saved_at), utc_offset_minutes).dates
    })
}

/// Reads the reader's things.
pub fn read(notes: &Notes, library: &Library, now: Now, utc_offset_minutes: i16) -> Things {
    let pages: Vec<_> = notes.pages().into_iter().filter(|p| !p.archived).collect();
    let items = library.items();
    let count = |want: &[CaptureKind]| items.iter().filter(|i| want.contains(&i.kind)).count();

    let today = crate::butler::local_day(now.instant(), utc_offset_minutes);
    let mut found: Vec<Found> = Vec::new();
    for (page, date) in crate::dates::coming(notes, now, utc_offset_minutes, None) {
        found.push(Found {
            title: date.title.clone(),
            said: date.said.clone(),
            from: format!(
                "From your note: {}",
                page.title.clone().unwrap_or_else(|| "Untitled".to_owned())
            ),
            at: date.start(),
            note: Some(page.note.clone()),
            capture: None,
        });
    }
    for item in &items {
        let dates = dates_in(library, item, utc_offset_minutes);
        let ahead: Vec<&FoundDate> = dates.iter().filter(|d| d.last_day >= today).collect();
        if let Some(date) = ahead.first() {
            found.push(Found {
                title: date.title.clone(),
                said: date.said.clone(),
                from: format!("From {}: {}", a_kind(item.kind), item.title),
                at: date.start(),
                note: None,
                capture: Some(item.capture.clone()),
            });
        }
    }
    found.sort_by(|a, b| a.at.cmp(&b.at).then_with(|| a.title.cmp(&b.title)));
    found.dedup_by(|a, b| a.title == b.title && a.said == b.said);
    found.truncate(FOUND);

    let mut recent: Vec<Recent> = pages
        .iter()
        .map(|p| Recent {
            title: p
                .title
                .clone()
                .or_else(|| p.opening(48))
                .unwrap_or_else(|| "A note".to_owned()),
            kind: "Note",
            at: p.edited,
            note: Some(p.note.clone()),
            capture: None,
        })
        .chain(items.iter().map(|i| Recent {
            title: i.title.clone(),
            kind: kind_word(i.kind),
            at: i.saved_at,
            note: None,
            capture: Some(i.capture.clone()),
        }))
        .collect();
    recent.sort_by(|a, b| b.at.cmp(&a.at).then_with(|| a.title.cmp(&b.title)));
    recent.truncate(RECENT);

    Things {
        notes: pages.len(),
        pictures: count(&[CaptureKind::Screenshot]),
        links: count(&[
            CaptureKind::Article,
            CaptureKind::Bookmark,
            CaptureKind::Selection,
            CaptureKind::Video,
        ]),
        documents: count(&[CaptureKind::Pdf]),
        new: library.inbox().len(),
        found,
        recent,
    }
}

#[cfg(test)]
mod tests {
    use crate::butler::local_instant;
    use crate::dates::civil_day;
    use crate::ids::{CaptureId, OpId};
    use crate::op::{CaptureKind, OpKind, PendingOp};
    use crate::session::Session;
    use crate::time::{Now, Timestamp};

    const IST: i16 = 330;

    fn at(day: u32, minute: i64) -> Timestamp {
        local_instant(civil_day(2026, 11, day).expect("a day"), minute, IST)
    }

    fn record(session: &mut Session, n: u32, when: Timestamp, kind: OpKind) {
        session
            .record(PendingOp::new(OpId::new(format!("op-{n}")), when, kind))
            .expect("recorded");
    }

    fn kept(session: &mut Session, n: u32, when: Timestamp, kind: CaptureKind, title: &str) {
        record(
            session,
            n,
            when,
            OpKind::CaptureSaved {
                capture: CaptureId::new(format!("cap-{n}")),
                url: format!("https://example.test/{n}"),
                title: title.to_owned(),
                kind,
                content_hash: format!("hash-{n}"),
                words: 120,
                seconds: None,
            },
        );
    }

    fn student() -> Session {
        let mut s = Session::new();
        kept(&mut s, 1, at(5, 600), CaptureKind::Pdf, "Fee notice");
        record(
            &mut s,
            2,
            at(5, 601),
            OpKind::CaptureRead {
                capture: CaptureId::new("cap-1"),
                text: "Hostel office\n\nHostel fee due 15 Nov".to_owned(),
            },
        );
        kept(&mut s, 3, at(6, 600), CaptureKind::Screenshot, "Class group");
        kept(&mut s, 4, at(7, 600), CaptureKind::Article, "Ratios, explained");
        kept(&mut s, 5, at(8, 600), CaptureKind::Bookmark, "Interview handbook");
        s
    }

    #[test]
    fn things_are_counted_by_what_a_reader_calls_them() {
        let s = student();
        let things = s.things(Now::at(at(9, 620)), IST);
        assert_eq!(things.documents, 1);
        assert_eq!(things.pictures, 1);
        assert_eq!(things.links, 2);
        assert_eq!(things.notes, 0);
        assert_eq!(things.new, 4, "nothing looked at yet");
    }

    #[test]
    fn a_date_in_a_kept_pdf_is_found_without_opening_it() {
        let s = student();
        let things = s.things(Now::at(at(9, 620)), IST);
        let found = things.found.first().expect("the fee is found");
        assert!(found.title.contains("Hostel fee"), "{}", found.title);
        assert_eq!(found.said, "15 Nov");
        assert_eq!(found.from, "From a PDF: Fee notice");
        assert_eq!(found.capture.as_ref().map(CaptureId::as_str), Some("cap-1"));
    }

    #[test]
    fn a_date_that_has_passed_is_not_offered() {
        let s = student();
        let things = s.things(Now::at(at(16, 620)), IST);
        assert!(things.found.is_empty(), "{:?}", things.found);
    }

    #[test]
    fn a_notice_is_dated_from_the_day_it_was_kept() {
        // Kept on 5 Nov 2026 saying "15 Nov". Four months on, read against
        // today, that would be next November - offered a year after it was
        // due. It is that November's, and it has passed.
        let s = student();
        let march = local_instant(civil_day(2027, 3, 1).expect("a day"), 620, IST);
        let things = s.things(Now::at(march), IST);
        assert!(things.found.is_empty(), "{:?}", things.found);
    }

    #[test]
    fn a_warm_memo_answers_as_a_fresh_replay_does() {
        // Asked twice, the second answer comes from the memo; a session that
        // has never been asked reads everything afresh. All three agree.
        let warm = student();
        let now = Now::at(at(9, 620));
        let first = warm.things(now, IST);
        let second = warm.things(now, IST);
        let fresh = student().things(now, IST);
        assert_eq!(first, second);
        assert_eq!(second, fresh);
    }

    #[test]
    fn new_words_for_a_page_are_read_again() {
        let mut s = student();
        let now = Now::at(at(9, 620));
        assert_eq!(s.things(now, IST).found[0].said, "15 Nov");
        // The phone reads the PDF again and the date in it is different.
        record(
            &mut s,
            9,
            at(9, 610),
            OpKind::CaptureRead {
                capture: CaptureId::new("cap-1"),
                text: "Hostel office\n\nHostel fee due 20 Nov".to_owned(),
            },
        );
        assert_eq!(s.things(now, IST).found[0].said, "20 Nov");
    }

    #[test]
    fn the_newest_things_come_first() {
        let s = student();
        let recent = s.things(Now::at(at(9, 620)), IST).recent;
        let titles: Vec<&str> = recent.iter().map(|r| r.title.as_str()).collect();
        assert_eq!(
            titles,
            ["Interview handbook", "Ratios, explained", "Class group", "Fee notice"]
        );
        assert_eq!(recent[2].kind, "Screenshot");
        assert_eq!(recent[3].kind, "PDF");
    }
}

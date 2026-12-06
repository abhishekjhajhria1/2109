//! Messages while the reader is busy (ADR-0182).
//!
//! A student in a lecture, at the gym or asleep gets a message from home and
//! cannot answer. With the reader's two yeses - `SignalAllowed { messages }`
//! to read message notifications, `ActingAllowed { busy_replies }` to answer
//! them - the phone tells the people the reader picked that they are busy,
//! in the reader's own words, and Today says afterwards who wrote and about
//! what, with replies to send in one tap.
//!
//! This module decides the three things the phone may not:
//!
//! - **When the reader is busy** ([`windows`]): a class, the gym or a busy
//!   hour in the calendar from today's plan, and the hours they said they
//!   sleep. Study mode and a running practice clock are known only to the
//!   phone, which adds them, worded by [`Busy::open`].
//! - **What a busy reply says** ([`words`]): the reader's own sentence with
//!   the time filled in - never where they are, never what the class is
//!   called, never anything from the message it answers.
//! - **What the reader is told afterwards** ([`digest`]): who wrote, how
//!   many, what each message is (a question, a request, a meeting), and the
//!   replies [`crate::replies`] offers for it.
//!
//! **A message's words never drive anything automatic.** The only thing sent
//! without a tap is the reader's own busy sentence, once per person per busy
//! stretch; what a message says is read only to show the reader and to offer
//! replies, which they send themselves. Nobody can text Saekhi into acting.
//! What the phone reads is an argument here and never an op.

use crate::day::{BlockKind, Plan};
use crate::projection::life::SleepSaid;
use crate::time::{Now, Timestamp};

/// The reply when the reader wrote none.
pub const DEFAULT_WORDS: &str =
    "Can't reply right now - I'm busy till {until}. I'll get back to you.";

/// The reply for a busy stretch with no end the phone knows (a practice
/// clock running): the reader's sentence without its time.
const OPEN_WORDS: &str = "Can't reply right now. I'll get back to you soon.";

/// The longest reply: one SMS.
pub const LONGEST: usize = 160;

/// Why the reader is busy. Never said in a reply; the reader sees it.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Why {
    /// A class from the timetable.
    Class,
    /// The exercise session.
    Exercise,
    /// A busy time in the phone's calendar.
    Calendar,
    /// The hours the reader said they sleep.
    Sleep,
}

impl Why {
    /// The word a surface shows the reader.
    pub fn word(self) -> &'static str {
        match self {
            Why::Class => "class",
            Why::Exercise => "exercise",
            Why::Calendar => "calendar",
            Why::Sleep => "sleep",
        }
    }
}

/// One stretch of time the reader is busy.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Window {
    /// When it starts.
    pub starts: Timestamp,
    /// When it ends.
    pub ends: Timestamp,
    /// Why.
    pub why: Why,
    /// The reply sent in it, already worded.
    pub words: String,
}

/// The busy stretches from now, and the reply for one with no known end.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Busy {
    /// Today's and tonight's stretches still to end, in time order.
    pub windows: Vec<Window>,
    /// The reply while Study mode or a practice clock runs with no end the
    /// plan knows.
    pub open: String,
}

/// The reader's sentence, cleaned: one line, at most [`LONGEST`] characters
/// once the time is in, and [`DEFAULT_WORDS`] when empty.
fn cleaned(template: &str) -> String {
    let line = template.split_whitespace().collect::<Vec<_>>().join(" ");
    if line.is_empty() {
        DEFAULT_WORDS.to_owned()
    } else {
        line.chars().take(LONGEST).collect()
    }
}

/// The reply for a stretch ending at `until`: the reader's sentence with
/// `{until}` as a clock reads - `11:00 am`, or `tomorrow 7:00 am` past
/// midnight. A sentence with no `{until}` is sent as written.
pub fn words(template: &str, until: Option<Timestamp>, now: Now, offset: i16) -> String {
    let template = cleaned(template);
    let Some(until) = until else {
        return if template.contains("{until}") { OPEN_WORDS.to_owned() } else { template };
    };
    let today = crate::butler::local_day(now.instant(), offset);
    let day = crate::butler::local_day(until, offset);
    let clock = crate::life::clock(crate::life::local_minute_of(until, offset));
    let when = if day > today { format!("tomorrow {clock}") } else { clock };
    template.replace("{until}", &when).chars().take(LONGEST).collect()
}

/// The stretches the reader is busy from `now`: the plan's classes, exercise
/// and calendar-busy blocks still to end, and the sleep hours they said -
/// tonight's, or the night they are in.
pub fn windows(
    plan: &Plan,
    sleep: Option<SleepSaid>,
    template: &str,
    now: Now,
    offset: i16,
) -> Busy {
    let mut out: Vec<(Timestamp, Timestamp, Why)> = plan
        .blocks
        .iter()
        .filter_map(|b| {
            let why = match b.kind {
                BlockKind::Class => Why::Class,
                BlockKind::Exercise => Why::Exercise,
                BlockKind::Busy => Why::Calendar,
                _ => return None,
            };
            let ends = b.ends();
            (ends > now.instant()).then_some((b.starts, ends, why))
        })
        .collect();
    if let Some(sleep) = sleep {
        let today = crate::butler::local_day(now.instant(), offset);
        let (bed, wake) = (i64::from(sleep.bed), i64::from(sleep.wake));
        // The night that began yesterday and the one that begins today: a
        // reader reading this at 1 am is in the first.
        for day in [today - 1, today] {
            let starts = crate::butler::local_instant(day, bed, offset);
            let wake_day = if wake <= bed { day + 1 } else { day };
            let ends = crate::butler::local_instant(wake_day, wake, offset);
            if ends > now.instant() && ends > starts {
                out.push((starts, ends, Why::Sleep));
            }
        }
    }
    // Calendar times that touch or overlap are one stretch (ADR-0192):
    // back-to-back meetings drawn as two rows still say one "busy till" and
    // send one reply, whatever else falls between them.
    let (mut calendar, mut out): (Vec<_>, Vec<_>) =
        out.into_iter().partition(|(_, _, why)| *why == Why::Calendar);
    calendar.sort_by_key(|(starts, _, _)| *starts);
    let mut joined: Vec<(Timestamp, Timestamp, Why)> = Vec::new();
    for (starts, ends, why) in calendar {
        match joined.last_mut() {
            Some(last) if starts <= last.1 => last.1 = last.1.max(ends),
            _ => joined.push((starts, ends, why)),
        }
    }
    out.extend(joined);
    out.sort_by_key(|(starts, _, _)| *starts);
    Busy {
        windows: out
            .into_iter()
            .map(|(starts, ends, why)| Window {
                starts,
                ends,
                why,
                words: words(template, Some(ends), now, offset),
            })
            .collect(),
        open: words(template, None, now, offset),
    }
}

/// A WhatsApp chat with `number`, `words` in its box, as an address the
/// phone opens like any page - or `None` for a number too short to be one.
/// WhatsApp wants the whole number with its country code: a bare ten-digit
/// number is given India's 91, the country Saekhi is built for first. The
/// reader still presses Send in WhatsApp; this only writes the draft.
pub fn chat_link(number: &str, words: &str) -> Option<String> {
    let digits: String = number.chars().filter(char::is_ascii_digit).collect();
    let international =
        number.trim_start().starts_with('+') || number.trim_start().starts_with("00");
    let digits = digits.strip_prefix("00").map_or(digits.clone(), str::to_owned);
    let full = match digits.len() {
        10 if !international => format!("91{digits}"),
        // A leading 0 before ten digits is a trunk prefix: drop it.
        11 if !international && digits.starts_with('0') => format!("91{}", &digits[1..]),
        8..=15 => digits,
        _ => return None,
    };
    Some(format!("https://wa.me/{full}?text={}", encoded(words)))
}

/// Percent-encodes `text` for a URL's query: letters, digits and `-_.~`
/// stay; everything else, spaces included, becomes `%XX` of its UTF-8.
fn encoded(text: &str) -> String {
    let mut out = String::new();
    for byte in text.bytes() {
        if byte.is_ascii_alphanumeric() || matches!(byte, b'-' | b'_' | b'.' | b'~') {
            out.push(char::from(byte));
        } else {
            out.push_str(&format!("%{byte:02X}"));
        }
    }
    out
}

/// One message the phone caught while the reader was busy.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Caught {
    /// Who wrote, as the notification names them.
    pub who: String,
    /// Which app, as the phone names it.
    pub app: String,
    /// What it said, as the notification showed it.
    pub text: String,
    /// When.
    pub at: Timestamp,
    /// Whether the reader's busy reply went to them.
    pub replied: bool,
    /// Whether it was in a group.
    pub group: bool,
}

/// One message, for the reader: what it is and what they might send back.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Row {
    /// Who wrote.
    pub who: String,
    /// Which app.
    pub app: String,
    /// What it said, cut to a line.
    pub said: String,
    /// When.
    pub at: Timestamp,
    /// What kind of message it is: `meeting`, `request`, `question`,
    /// `thanks` or `note`.
    pub kind: &'static str,
    /// What Saekhi did: `replied` (the busy reply went), or `waiting`.
    pub done: &'static str,
    /// Replies the reader can send in one tap, the likeliest first.
    pub replies: Vec<String>,
    /// A line for the list, when the message asks for something.
    pub task: Option<String>,
}

/// What the reader is told after a busy stretch.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Digest {
    /// One sentence: how many wrote, and what Saekhi did.
    pub said: String,
    /// The messages, newest first, at most one per person and conversation:
    /// the newest of each.
    pub rows: Vec<Row>,
}

/// The longest a message is shown in the digest.
const LINE: usize = 140;

/// What the reader is told about the messages caught while they were busy,
/// or `None` when there were none.
pub fn digest(caught: &[Caught], now: Now, offset: i16) -> Option<Digest> {
    if caught.is_empty() {
        return None;
    }
    let mut newest: Vec<&Caught> = Vec::new();
    for c in caught {
        match newest.iter_mut().find(|n| n.who == c.who && n.app == c.app) {
            Some(n) if c.at > n.at => *n = c,
            Some(_) => {}
            None => newest.push(c),
        }
    }
    newest.sort_by_key(|c| std::cmp::Reverse(c.at));
    let people = newest.len();
    let replied: Vec<&str> = newest
        .iter()
        .filter(|c| caught.iter().any(|d| d.who == c.who && d.app == c.app && d.replied))
        .map(|c| c.who.as_str())
        .collect();
    let messages = caught.len();
    let who = if people == 1 { "1 person".to_owned() } else { format!("{people} people") };
    let mut said = format!(
        "{who} wrote while you were busy{}.",
        if messages > people { format!(", {messages} messages") } else { String::new() }
    );
    match replied.len() {
        0 => {}
        1 => said.push_str(&format!(" {} was told you'd reply later.", replied[0])),
        n => said.push_str(&format!(" {n} were told you'd reply later.")),
    }
    let rows = newest
        .iter()
        .map(|c| {
            let read = crate::replies::read(&c.text, now, offset);
            Row {
                who: c.who.clone(),
                app: c.app.clone(),
                said: c
                    .text
                    .split_whitespace()
                    .collect::<Vec<_>>()
                    .join(" ")
                    .chars()
                    .take(LINE)
                    .collect(),
                at: c.at,
                kind: read.as_ref().map_or("note", |r| match r.kind {
                    crate::replies::Kind::Meeting => "meeting",
                    crate::replies::Kind::Request => "request",
                    crate::replies::Kind::Question => "question",
                    crate::replies::Kind::Thanks => "thanks",
                    crate::replies::Kind::Note => "note",
                }),
                done: if replied.contains(&c.who.as_str()) { "replied" } else { "waiting" },
                // A group's replies go to everyone in it: offered only for
                // one person.
                replies: if c.group {
                    Vec::new()
                } else {
                    read.as_ref().map(|r| r.choices.clone()).unwrap_or_default()
                },
                task: read.and_then(|r| r.task),
            }
        })
        .collect();
    Some(Digest { said, rows })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::day::Block;

    const IST: i16 = 330;

    /// Wednesday 4 Nov 2026, local `hour:min` in India.
    fn at(hour: i64, min: i64) -> Timestamp {
        crate::butler::local_instant(
            crate::butler::local_day(Timestamp::from_millis(1_793_775_600_000), IST),
            hour * 60 + min,
            IST,
        )
    }

    fn block(kind: BlockKind, starts: Timestamp, minutes: u32) -> Block {
        Block {
            kind,
            starts,
            minutes,
            title: "Physics".to_owned(),
            why: String::new(),
            task: None,
            concept: None,
            chosen: false,
            skill: None,
            course: None,
        }
    }

    fn plan(blocks: Vec<Block>) -> Plan {
        Plan { blocks, ..Plan::default() }
    }

    #[test]
    fn a_chat_link_is_the_whole_number_and_the_words_encoded() {
        assert_eq!(
            chat_link("98765 43210", "I'll be late, 10 min").as_deref(),
            Some("https://wa.me/919876543210?text=I%27ll%20be%20late%2C%2010%20min")
        );
        assert_eq!(
            chat_link("098765-43210", "hi").as_deref(),
            Some("https://wa.me/919876543210?text=hi")
        );
        assert_eq!(
            chat_link("+1 (415) 555-0100", "hi").as_deref(),
            Some("https://wa.me/14155550100?text=hi")
        );
        assert_eq!(
            chat_link("0044 20 7946 0958", "hi").as_deref(),
            Some("https://wa.me/442079460958?text=hi")
        );
        assert_eq!(chat_link("12345", "hi"), None, "too short to be a number");
        assert!(chat_link("9876543210", "नमस्ते").unwrap().contains("%E0%A4%A8"));
    }

    #[test]
    fn the_reply_says_until_when_and_nothing_else() {
        let now = Now::at(at(10, 0));
        assert_eq!(
            words("", Some(at(11, 0)), now, IST),
            "Can't reply right now - I'm busy till 11:00 am. I'll get back to you."
        );
        assert_eq!(
            words(
                "In a lecture till {until}, will call you back",
                Some(Timestamp::from_millis(at(23, 0).as_millis() + 9 * 3_600_000)),
                now,
                IST
            ),
            "In a lecture till tomorrow 8:00 am, will call you back"
        );
        // No end known: the sentence without its time.
        assert_eq!(words("", None, now, IST), OPEN_WORDS);
        assert_eq!(words("Busy, text later", None, now, IST), "Busy, text later");
        // One line, one SMS at most.
        let long = words(&"word ".repeat(80), Some(at(11, 0)), now, IST);
        assert!(long.chars().count() <= LONGEST && !long.contains('\n'));
    }

    #[test]
    fn busy_is_a_class_the_gym_a_calendar_hour_or_sleep_and_never_study() {
        let now = Now::at(at(10, 30));
        let p = plan(vec![
            block(BlockKind::Class, at(9, 0), 60),     // over
            block(BlockKind::Class, at(10, 0), 60),    // on now
            block(BlockKind::Learn, at(11, 15), 45),   // study: not busy
            block(BlockKind::Exercise, at(18, 0), 60), // later
            block(BlockKind::Busy, at(20, 0), 30),     // a calendar hour
        ]);
        let sleep = SleepSaid { fixed: true, bed: 23 * 60, wake: 7 * 60 };
        let busy = windows(&p, Some(sleep), "", now, IST);
        let whys: Vec<Why> = busy.windows.iter().map(|w| w.why).collect();
        assert_eq!(whys, vec![Why::Class, Why::Exercise, Why::Calendar, Why::Sleep]);
        assert_eq!(busy.windows[0].ends, at(11, 0));
        assert!(busy.windows[0].words.contains("till 11:00 am"));
        // Tonight's sleep ends tomorrow morning.
        assert!(
            busy.windows[3].words.contains("tomorrow 7:00 am"),
            "{}",
            busy.windows[3].words
        );
        // At 1 am the reader is in last night's sleep.
        let small_hours = windows(&plan(vec![]), Some(sleep), "", Now::at(at(1, 0)), IST);
        assert_eq!(
            small_hours.windows[0].starts,
            Timestamp::from_millis(at(23, 0).as_millis() - 86_400_000)
        );
        assert!(
            small_hours.windows[0].starts < at(1, 0) && small_hours.windows[0].ends > at(1, 0)
        );
    }

    #[test]
    fn back_to_back_meetings_are_one_busy_stretch_for_replies() {
        // Two named meetings are two rows on Today (ADR-0192); a reply goes
        // once per stretch, so they are one stretch here - with a class
        // between them in time order too.
        let now = Now::at(at(9, 0));
        let mut first = block(BlockKind::Busy, at(10, 0), 30);
        first.title = "Standup".to_owned();
        let mut second = block(BlockKind::Busy, at(10, 30), 60);
        second.title = "Design review".to_owned();
        let mut overlapping = block(BlockKind::Busy, at(11, 15), 30);
        overlapping.title = "1:1 with Sam".to_owned();
        let p = plan(vec![
            first,
            second,
            block(BlockKind::Class, at(11, 0), 30),
            overlapping,
            block(BlockKind::Busy, at(15, 0), 30),
        ]);
        let busy = windows(&p, None, "", now, IST);
        let spans: Vec<(Timestamp, Timestamp, Why)> =
            busy.windows.iter().map(|w| (w.starts, w.ends, w.why)).collect();
        assert_eq!(
            spans,
            vec![
                (at(10, 0), at(11, 45), Why::Calendar),
                (at(11, 0), at(11, 30), Why::Class),
                (at(15, 0), at(15, 30), Why::Calendar),
            ]
        );
        assert!(busy.windows[0].words.contains("till 11:45 am"));
    }

    #[test]
    fn the_busy_window_carries_no_title() {
        let mut meeting = block(BlockKind::Busy, at(10, 0), 60);
        meeting.title = "Design review".to_owned();
        let busy = windows(&plan(vec![meeting]), None, "{until}", Now::at(at(9, 0)), IST);
        assert_eq!(busy.windows.len(), 1);
        // The reader's own sentence, worded with the time and nothing else.
        assert_eq!(busy.windows[0].words, "11:00 am");
        assert!(!format!("{busy:?}").contains("Design review"));
    }

    #[test]
    fn the_digest_says_who_wrote_and_offers_replies_but_never_to_a_group() {
        let now = Now::at(at(11, 5));
        let caught = vec![
            Caught {
                who: "Mom".into(),
                app: "WhatsApp".into(),
                text: "Did you eat?".into(),
                at: at(10, 10),
                replied: true,
                group: false,
            },
            Caught {
                who: "Mom".into(),
                app: "WhatsApp".into(),
                text: "Call me when free".into(),
                at: at(10, 20),
                replied: false,
                group: false,
            },
            Caught {
                who: "Riya".into(),
                app: "WhatsApp".into(),
                text: "Can you send me the lab report by Friday?".into(),
                at: at(10, 40),
                replied: false,
                group: false,
            },
            Caught {
                who: "CSE 2nd year".into(),
                app: "WhatsApp".into(),
                text: "Is the quiz tomorrow?".into(),
                at: at(10, 50),
                replied: false,
                group: true,
            },
        ];
        let d = digest(&caught, now, IST).expect("a digest");
        assert_eq!(
            d.said,
            "3 people wrote while you were busy, 4 messages. Mom was told you'd reply later."
        );
        assert_eq!(d.rows.len(), 3, "the newest of each");
        assert_eq!(d.rows[0].who, "CSE 2nd year");
        assert!(d.rows[0].replies.is_empty(), "never a reply offered to a group");
        let riya = &d.rows[1];
        assert_eq!(riya.kind, "request");
        assert_eq!(riya.done, "waiting");
        assert!(!riya.replies.is_empty());
        assert!(
            riya.task.as_deref().is_some_and(|t| t.to_lowercase().contains("lab report")),
            "{:?}",
            riya.task
        );
        assert_eq!(d.rows[2].who, "Mom");
        assert_eq!(d.rows[2].said, "Call me when free");
        assert_eq!(d.rows[2].done, "replied");
        assert_eq!(digest(&[], now, IST), None);
    }
}

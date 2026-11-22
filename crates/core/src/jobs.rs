//! Give it the job (ADR-0157).
//!
//! Raven's phone takes a job in words and comes back with the work done and
//! waiting for a go-ahead. Saekhi does the part it can do on the phone, with
//! no account and no model: words in Ask that ask for **a message**, **an
//! event** or **a plan** are read into a draft, an event or a plan, with a
//! short receipt of what was done to get there, and the reader sends, adds
//! or dismisses it. Nothing leaves the phone and nothing is written until
//! they tap (rule 4); sending opens their own mail or messaging app with the
//! draft in it.
//!
//! **The steps are a receipt, not a show.** Each is a thing the core actually
//! did - read who it is for, found the time - said after the fact. Nothing
//! here pretends to be working while it is not.
//!
//! The wording is the core's (I-9): a few honest frames - an absence, an
//! extension, a meeting, thanks, a follow-up - around the reader's own words.
//! A reader's own AI may reword the draft later; the core decides what it is.

use crate::intentions;
use crate::time::{Now, Timestamp};

/// How a draft is sent.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Channel {
    /// The mail app.
    Email,
    /// A messaging app, through the share sheet.
    Message,
}

/// What a message is for, which picks its frame.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Purpose {
    /// Not coming to something.
    Absence,
    /// Asking for more time.
    Extension,
    /// Finding a time to meet or talk.
    Meeting,
    /// Saying thank you.
    Thanks,
    /// Chasing something already asked.
    FollowUp,
    /// Anything else.
    General,
}

impl Purpose {
    fn word(self) -> &'static str {
        match self {
            Purpose::Absence => "an absence",
            Purpose::Extension => "asking for more time",
            Purpose::Meeting => "finding a time to meet",
            Purpose::Thanks => "a thank-you",
            Purpose::FollowUp => "a follow-up",
            Purpose::General => "a message",
        }
    }
}

/// What the job came to.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum Work {
    /// A message, ready to send.
    Draft {
        /// How it goes.
        channel: Channel,
        /// Who it is for, as the reader said it: `Professor Rao`.
        to: String,
        /// The subject line (email only reads it).
        subject: String,
        /// The body.
        body: String,
    },
    /// An event, ready for the calendar.
    Event {
        /// What it is.
        title: String,
        /// When it starts.
        starts: Timestamp,
        /// How long, in minutes.
        minutes: u32,
    },
    /// The day or week, planned: what the plan did, as facts.
    Plan,
    /// An alarm on the phone's own clock (ADR-0186), at a local time.
    Alarm {
        /// The hour, 0-23.
        hour: u8,
        /// The minute.
        minute: u8,
        /// What it is for, or empty.
        label: String,
    },
    /// A timer on the phone's own clock.
    Timer {
        /// How long.
        seconds: u32,
        /// What it is for, or empty.
        label: String,
    },
    /// Directions in the reader's maps app.
    Directions {
        /// Where to, as said.
        place: String,
    },
    /// A call, handed to the phone's dialler with the number in it.
    Call {
        /// Who, as said: `Riya`, or the number.
        who: String,
        /// The digits, when the reader said a number; else the surface looks
        /// `who` up among the people the reader picked (ADR-0182).
        number: Option<String>,
    },
}

/// A job, read and done.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Job {
    /// What it came to.
    pub work: Work,
    /// What was done to get there, in order, said after the fact.
    pub steps: Vec<String>,
}

impl Job {
    /// Who did it, as the go-ahead list signs its offers: the Writer for a
    /// draft, the Planner for an event or a plan.
    pub fn helper(&self) -> crate::ready::Helper {
        match self.work {
            Work::Draft { .. } | Work::Call { .. } => crate::ready::Helper::Writer,
            Work::Event { .. } | Work::Plan | Work::Directions { .. } => {
                crate::ready::Helper::Planner
            }
            Work::Alarm { .. } | Work::Timer { .. } => crate::ready::Helper::Keeper,
        }
    }
}

/// The facts a plan job reports, from the core's own reading of the week.
#[derive(Clone, Copy, PartialEq, Eq, Debug, Default)]
pub struct PlanFacts {
    /// Tasks due in the next seven days.
    pub due_this_week: usize,
    /// Classes in today's plan.
    pub classes_today: usize,
    /// Blocks of study or tasks placed today.
    pub placed_today: usize,
    /// Gym sessions placed this week.
    pub gym_this_week: usize,
    /// Quiet hours: bed and waking, local minutes.
    pub bed: i64,
    /// Waking.
    pub wake: i64,
}

const MESSAGE_VERBS: &[(&str, Channel)] = &[
    ("email ", Channel::Email),
    ("mail ", Channel::Email),
    ("write to ", Channel::Email),
    ("write an email to ", Channel::Email),
    ("send an email to ", Channel::Email),
    ("message ", Channel::Message),
    ("text ", Channel::Message),
    ("whatsapp ", Channel::Message),
    ("tell ", Channel::Message),
];

const JOINS: &[&str] =
    &[" that ", " saying ", " about ", " to say ", " regarding ", ": ", " to ask "];

const EVENT_VERBS: &[&str] = &["schedule ", "book ", "set up ", "arrange ", "put "];

const PLAN_PHRASES: &[&str] = &[
    "plan my day",
    "plan my week",
    "plan my exams",
    "plan my study",
    "plan my studies",
    "plan today",
    "plan the week",
];

/// Reads a job from what was typed or said, or `None` when the words are not
/// one. A spoken correction ("at 7, actually 6:30") is taken first.
pub fn read(text: &str, now: Now, utc_offset_minutes: i16, plan: PlanFacts) -> Option<Job> {
    let corrected = crate::voice::corrected(text);
    let words = corrected.trim();
    let lower = words.to_lowercase();
    let lower = lower.trim_start_matches("please ").trim_start_matches("can you ").to_owned();
    let start = words.len() - lower.len().min(words.len());
    let original = &words[start..];

    if PLAN_PHRASES.iter().any(|p| lower.starts_with(p)) {
        return Some(plan_job(plan));
    }
    if let Some(job) = handoff(&lower, original, now, utc_offset_minutes) {
        return Some(job);
    }
    for (verb, channel) in MESSAGE_VERBS {
        if let Some(rest) = lower.strip_prefix(verb) {
            let rest_original = &original[original.len() - rest.len()..];
            return draft(rest_original, *channel, now, utc_offset_minutes);
        }
    }
    for verb in EVENT_VERBS {
        if let Some(rest) = lower.strip_prefix(verb) {
            let rest_original = &original[original.len() - rest.len()..];
            return event(rest_original, now, utc_offset_minutes);
        }
    }
    None
}

/// The phone's own things, done by the app that does them (ADR-0186): an
/// alarm or a timer on the clock, directions in maps, a call in the dialler.
/// Read here so the three surfaces agree on what was asked; carried out by
/// the surface with the platform's own intent, on a tap.
fn handoff(lower: &str, original: &str, now: Now, utc_offset_minutes: i16) -> Option<Job> {
    let rest_of = |rest: &str| original[original.len() - rest.len()..].trim().to_owned();
    const ALARM: &[&str] = &[
        "wake me up at ",
        "wake me at ",
        "wake me up by ",
        "set an alarm for ",
        "set an alarm at ",
        "set my alarm for ",
        "set alarm for ",
        "set alarm at ",
        "alarm for ",
        "alarm at ",
    ];
    for p in ALARM {
        if let Some(rest) = lower.strip_prefix(p) {
            return alarm(&rest_of(rest), now, utc_offset_minutes);
        }
    }
    const TIMER: &[&str] = &[
        "set a timer for ",
        "set timer for ",
        "start a timer for ",
        "timer for ",
        "set a timer of ",
        "timer of ",
        "a timer for ",
    ];
    for p in TIMER {
        if let Some(rest) = lower.strip_prefix(p) {
            return timer(&rest_of(rest));
        }
    }
    if let Some(head) = lower.strip_suffix(" timer") {
        let head = head.trim_start_matches("set a ").trim_start_matches("start a ");
        if let Some(job) = timer(head) {
            return Some(job);
        }
    }
    const WAY: &[&str] = &[
        "navigate to ",
        "directions to ",
        "get directions to ",
        "take me to ",
        "how do i get to ",
        "route to ",
        "show me the way to ",
    ];
    for p in WAY {
        if let Some(rest) = lower.strip_prefix(p) {
            let place = rest_of(rest).trim_end_matches(['.', '?', '!']).trim().to_owned();
            if place.is_empty() {
                return None;
            }
            return Some(Job {
                steps: vec![
                    format!("Read where to: {place}"),
                    "Opens your maps app. Nothing is shared until you go.".to_owned(),
                ],
                work: Work::Directions { place },
            });
        }
    }
    const CALL: &[&str] = &["call ", "phone ", "ring ", "dial "];
    for p in CALL {
        if let Some(rest) = lower.strip_prefix(p) {
            return call(&rest_of(rest));
        }
    }
    None
}

/// A clock time from words: `7`, `7am`, `7 pm`, `6:30`, `6.30 pm`, `18:45`,
/// `noon`, `midnight`. Without am or pm, an hour up to 12 is the next one
/// to come from `now_minutes` (local minutes since midnight). Returns the
/// hour and minute, and the words left after the time.
fn clock_time(words: &str, now_minutes: i64) -> Option<(u8, u8, String)> {
    let w = words.trim();
    let lower = w.to_lowercase();
    for (word, h) in [("noon", 12u8), ("midnight", 0u8)] {
        if let Some(rest) = lower.strip_prefix(word) {
            return Some((h, 0, w[w.len() - rest.len()..].trim().to_owned()));
        }
    }
    let end = lower
        .find(|c: char| !(c.is_ascii_digit() || c == ':' || c == '.'))
        .unwrap_or(lower.len());
    let digits = lower[..end].trim_end_matches('.');
    if digits.is_empty() {
        return None;
    }
    let (h, m) = match digits.split_once([':', '.']) {
        Some((h, m)) => (h.parse::<u32>().ok()?, m.parse::<u32>().ok()?),
        None if digits.len() >= 3 => {
            let n: u32 = digits.parse().ok()?;
            (n / 100, n % 100)
        }
        None => (digits.parse::<u32>().ok()?, 0),
    };
    if h > 23 || m > 59 {
        return None;
    }
    let mut rest = lower[end..].trim_start();
    let mut hour = h;
    let mut said_meridiem = false;
    for (mark, pm) in [("a.m.", false), ("p.m.", true), ("am", false), ("pm", true)] {
        if let Some(r) = rest.strip_prefix(mark) {
            if !(1..=12).contains(&h) {
                return None;
            }
            hour = match (pm, h) {
                (false, 12) => 0,
                (true, 12) => 12,
                (true, h) => h + 12,
                (false, h) => h,
            };
            rest = r;
            said_meridiem = true;
            break;
        }
    }
    // "0545" and "07:00" are a 24-hour clock, said as such.
    let twenty_four =
        digits.starts_with('0') || (digits.len() == 4 && !digits.contains([':', '.']));
    if !said_meridiem && !twenty_four && (1..=12).contains(&h) {
        // The next one to come: 7 at 08:00 is 19:00, at 05:00 it is 07:00.
        let morning = i64::from(h % 12) * 60 + i64::from(m);
        let evening = morning + 12 * 60;
        hour =
            if morning > now_minutes || evening <= now_minutes { h % 12 } else { h % 12 + 12 };
    }
    let rest_original = w[w.len() - rest.len()..].trim().to_owned();
    Some((u8::try_from(hour).ok()?, u8::try_from(m).ok()?, rest_original))
}

/// What an alarm or a timer is for, from the words after it: "to go to the
/// gym" -> "Go to the gym".
fn label_of(rest: &str) -> String {
    let r = rest.trim().trim_end_matches(['.', '!']);
    let lower = r.to_lowercase();
    for lead in ["to ", "for ", "so i can ", "called ", "- "] {
        if lower.starts_with(lead) {
            return capital(r[lead.len()..].trim());
        }
    }
    capital(r)
}

fn alarm(rest: &str, now: Now, utc_offset_minutes: i16) -> Option<Job> {
    let local = (now.instant().as_millis() / 60_000 + i64::from(utc_offset_minutes))
        .rem_euclid(24 * 60);
    let (hour, minute, after) = clock_time(rest, local)?;
    let label = label_of(&after);
    let mut steps = vec![format!("Read the time: {:02}:{:02}", hour, minute)];
    if !label.is_empty() {
        steps.push(format!("Read what it's for: {label}"));
    }
    steps.push("Set on your phone's clock when you tap. Saekhi keeps nothing.".to_owned());
    Some(Job { work: Work::Alarm { hour, minute, label }, steps })
}

fn timer(rest: &str) -> Option<Job> {
    let lower = rest.to_lowercase();
    let words: Vec<&str> = lower.split_whitespace().collect();
    let mut seconds = 0u32;
    let mut used = 0usize;
    let mut i = 0;
    while i < words.len() {
        let w = words[i];
        // "10", "10min", "1.5" with the unit attached or next.
        let mut num_end =
            w.find(|c: char| !(c.is_ascii_digit() || c == '.')).unwrap_or(w.len());
        let number = match &w[..num_end] {
            "" if w == "an" || w == "a" || w == "half" => {
                num_end = w.len();
                Some(if w == "half" { 0.5 } else { 1.0 })
            }
            n => n.parse::<f64>().ok(),
        };
        let Some(n) = number else { break };
        let (unit, step) = if num_end < w.len() {
            (&w[num_end..], 1)
        } else {
            (words.get(i + 1).copied().unwrap_or(""), 2)
        };
        let mut unit = unit.trim_end_matches([',', '.']);
        let mut step = step;
        // "half an hour".
        if unit == "an" && step == 2 {
            unit = words.get(i + 2).copied().unwrap_or("");
            step = 3;
        }
        let per = match unit {
            "s" | "sec" | "secs" | "second" | "seconds" => 1.0,
            "m" | "min" | "mins" | "minute" | "minutes" => 60.0,
            "h" | "hr" | "hrs" | "hour" | "hours" => 3600.0,
            _ => break,
        };
        seconds += (n * per).round() as u32;
        i += step;
        if words.get(i) == Some(&"and") {
            i += 1;
        }
        used = i;
    }
    if seconds == 0 || seconds > 24 * 3600 {
        return None;
    }
    let original_words: Vec<&str> = rest.split_whitespace().collect();
    let label = label_of(&original_words[used.min(original_words.len())..].join(" "));
    let (h, m, s) = (seconds / 3600, seconds / 60 % 60, seconds % 60);
    let mut said = Vec::new();
    if h > 0 {
        said.push(format!("{h} h"));
    }
    if m > 0 {
        said.push(format!("{m} min"));
    }
    if s > 0 {
        said.push(format!("{s} s"));
    }
    let mut steps = vec![format!("Read how long: {}", said.join(" "))];
    if !label.is_empty() {
        steps.push(format!("Read what it's for: {label}"));
    }
    steps.push("Started on your phone's clock when you tap.".to_owned());
    Some(Job { work: Work::Timer { seconds, label }, steps })
}

fn call(rest: &str) -> Option<Job> {
    let lower = rest.to_lowercase();
    // Who, up to "about" / "to say" and the like: what to say is not the call's.
    let cut = JOINS.iter().filter_map(|j| lower.find(j)).min().unwrap_or(rest.len());
    let who_raw = rest[..cut].trim().trim_end_matches(['.', '!', '?']);
    let digits: String = who_raw.chars().filter(|c| c.is_ascii_digit() || *c == '+').collect();
    let only_number = who_raw.chars().all(|c| c.is_ascii_digit() || " +-()".contains(c));
    if only_number && digits.chars().filter(char::is_ascii_digit).count() >= 6 {
        return Some(Job {
            steps: vec![
                format!("Read the number: {digits}"),
                "Opens your dialler with it. Nothing is dialled until you call.".to_owned(),
            ],
            work: Work::Call { who: digits.clone(), number: Some(digits) },
        });
    }
    let who = recipient(who_raw);
    let blocked = ["Me", "It", "Back", "Him", "Her", "Them", "You", "This", "That"];
    if who.is_empty() || who.split_whitespace().count() > 4 || blocked.contains(&who.as_str()) {
        return None;
    }
    Some(Job {
        steps: vec![
            format!("Read who: {who}"),
            "Opens your dialler. Nothing is dialled until you call.".to_owned(),
        ],
        work: Work::Call { who, number: None },
    })
}

fn capital(s: &str) -> String {
    let mut c = s.chars();
    match c.next() {
        Some(first) => first.to_uppercase().collect::<String>() + c.as_str(),
        None => String::new(),
    }
}

fn sentence(s: &str) -> String {
    let s = capital(s.trim().trim_end_matches(['.', '!', ' ']));
    if s.is_empty() {
        s
    } else {
        format!("{s}.")
    }
}

/// Who a message is for, from the words before the join: "my professor"
/// becomes "Professor"; a name keeps its own capitals.
fn recipient(raw: &str) -> String {
    let raw = raw.trim();
    let raw = raw.strip_prefix("my ").unwrap_or(raw);
    raw.split_whitespace().map(capital).collect::<Vec<_>>().join(" ")
}

fn purpose_of(what: &str) -> Purpose {
    let w = what.to_lowercase();
    let has = |words: &[&str]| words.iter().any(|x| w.contains(x));
    if has(&["extension", "more time", "extend", "late submission", "submit late"]) {
        Purpose::Extension
    } else if has(&[
        "miss ",
        "missing",
        "absent",
        "can't come",
        "cannot come",
        "won't come",
        "can't make",
        "cannot make",
        "won't make",
        "sick",
        "unwell",
        "on leave",
        "skip",
    ]) {
        Purpose::Absence
    } else if has(&["meet", "call", "catch up", "appointment", "talk", "free"]) {
        Purpose::Meeting
    } else if has(&["thank"]) {
        Purpose::Thanks
    } else if has(&[
        "follow up",
        "following up",
        "reminder",
        "update on",
        "status of",
        "any news",
    ]) {
        Purpose::FollowUp
    } else {
        Purpose::General
    }
}

fn draft(rest: &str, channel: Channel, now: Now, utc_offset_minutes: i16) -> Option<Job> {
    let lower = rest.to_lowercase();
    let (who, what) = JOINS
        .iter()
        .filter_map(|j| lower.find(j).map(|i| (i, j.len())))
        .min_by_key(|(i, _)| *i)
        .map(|(i, len)| (&rest[..i], &rest[i + len..]))?;
    let to = recipient(who);
    if to.is_empty() || what.trim().is_empty() {
        return None;
    }
    let purpose = purpose_of(what);
    let when = intentions::read(what, now.instant(), utc_offset_minutes).and_then(|i| i.said);
    let line = sentence(what);
    let (subject, body) = match purpose {
        Purpose::Absence => (
            match &when {
                Some(w) => format!("Absence {w}"),
                None => "Absence".to_owned(),
            },
            format!("Dear {to},\n\n{line} I'll catch up on what I miss.\n\nThank you,"),
        ),
        Purpose::Extension => (
            "Request for more time".to_owned(),
            format!(
                "Dear {to},\n\n{line} Could I have a little more time? I can share what I have \
                 so far.\n\nThank you,"
            ),
        ),
        Purpose::Meeting => (
            "Time to meet".to_owned(),
            format!(
                "Hi {to},\n\n{line} Would {} work for you?\n\nThanks,",
                when.clone().unwrap_or_else(|| "a time this week".to_owned())
            ),
        ),
        Purpose::Thanks => {
            ("Thank you".to_owned(), format!("Hi {to},\n\n{line}\n\nThanks again,"))
        }
        Purpose::FollowUp => (
            "Following up".to_owned(),
            format!("Hi {to},\n\nFollowing up on my last message. {line}\n\nThanks,"),
        ),
        Purpose::General => {
            let subject: String = what.split_whitespace().take(6).collect::<Vec<_>>().join(" ");
            (capital(&subject), format!("Hi {to},\n\n{line}\n\nThanks,"))
        }
    };
    let mut steps = vec![
        format!("Read who it's for: {to}"),
        format!("Read what it's for: {}", purpose.word()),
    ];
    if let Some(w) = &when {
        steps.push(format!("Found when: {w}"));
    }
    steps.push(match channel {
        Channel::Email => "Wrote the email. Nothing is sent until you tap Send.".to_owned(),
        Channel::Message => "Wrote the message. Nothing is sent until you tap Send.".to_owned(),
    });
    Some(Job { work: Work::Draft { channel, to, subject, body }, steps })
}

fn event(rest: &str, now: Now, utc_offset_minutes: i16) -> Option<Job> {
    let read = intentions::read(rest, now.instant(), utc_offset_minutes)?;
    let starts = read.planned(now).or_else(|| read.due())?;
    let title = capital(read.title.trim());
    if title.is_empty() {
        return None;
    }
    let steps = vec![
        format!("Read what it is: {title}"),
        format!("Found when: {}", read.said.clone().unwrap_or_default()),
        "Made it an hour long. Change it in your calendar if you need to.".to_owned(),
    ];
    Some(Job { work: Work::Event { title, starts, minutes: 60 }, steps })
}

fn clock(minutes: i64) -> String {
    let m = minutes.rem_euclid(24 * 60);
    format!("{:02}:{:02}", m / 60, m % 60)
}

fn plan_job(f: PlanFacts) -> Job {
    let plural = |n: usize, one: &str, many: &str| {
        if n == 1 {
            format!("1 {one}")
        } else {
            format!("{n} {many}")
        }
    };
    Job {
        work: Work::Plan,
        steps: vec![
            format!(
                "Read what's due this week: {}",
                plural(f.due_this_week, "thing", "things")
            ),
            format!("Built today around {}", plural(f.classes_today, "class", "classes")),
            format!("Placed {} in the time left", plural(f.placed_today, "block", "blocks")),
            format!(
                "Kept {} at the gym this week",
                plural(f.gym_this_week, "session", "sessions")
            ),
            format!("Kept your quiet hours, {} to {}", clock(f.bed), clock(f.wake)),
        ],
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const IST: i16 = 330;
    // Wednesday 4 November 2026, 12:30 IST.
    fn noon() -> Now {
        Now::at(Timestamp::from_millis(1_793_775_600_000))
    }

    #[test]
    fn an_absence_email_is_framed_around_the_readers_words() {
        let job = read(
            "email my professor that I'll miss class tomorrow",
            noon(),
            IST,
            PlanFacts::default(),
        )
        .expect("a job");
        match &job.work {
            Work::Draft { channel, to, subject, body } => {
                assert_eq!(*channel, Channel::Email);
                assert_eq!(to, "Professor");
                assert!(subject.starts_with("Absence"), "{subject}");
                assert!(body.starts_with("Dear Professor,"), "{body}");
                assert!(body.contains("I'll miss class tomorrow."), "{body}");
                assert!(body.contains("catch up"));
            }
            other => panic!("{other:?}"),
        }
        assert_eq!(job.steps[0], "Read who it's for: Professor");
        assert!(job.steps.last().unwrap().contains("Nothing is sent"));
    }

    #[test]
    fn a_message_to_a_name_asking_to_meet_offers_the_time_said() {
        let job =
            read("message Asha about meeting tomorrow at 5", noon(), IST, PlanFacts::default())
                .unwrap();
        match &job.work {
            Work::Draft { channel, to, body, .. } => {
                assert_eq!(*channel, Channel::Message);
                assert_eq!(to, "Asha");
                assert!(body.contains("Would tomorrow at 5 work for you?"), "{body}");
            }
            other => panic!("{other:?}"),
        }
    }

    #[test]
    fn an_event_reads_its_title_and_time() {
        let job =
            read("schedule coffee with Max tomorrow at 2", noon(), IST, PlanFacts::default())
                .unwrap();
        match job.work {
            Work::Event { title, starts, minutes } => {
                assert_eq!(title, "Coffee with Max");
                assert_eq!(minutes, 60);
                // Tomorrow, 14:00 IST: 25.5 hours on from 12:30.
                assert_eq!(starts.as_millis(), 1_793_775_600_000 + 51 * 1_800_000);
            }
            other => panic!("{other:?}"),
        }
    }

    #[test]
    fn a_plan_job_reports_what_the_plan_did_and_nothing_else_is_a_job() {
        let facts = PlanFacts {
            due_this_week: 3,
            classes_today: 2,
            placed_today: 4,
            gym_this_week: 1,
            bed: 1500,
            wake: 480,
        };
        let job = read("Plan my week", noon(), IST, facts).unwrap();
        assert_eq!(job.work, Work::Plan);
        assert_eq!(job.steps[0], "Read what's due this week: 3 things");
        assert_eq!(job.steps[3], "Kept 1 session at the gym this week");
        assert_eq!(job.steps[4], "Kept your quiet hours, 01:00 to 08:00");
        for not_a_job in ["what is due today", "explain ratios", "email", "schedule"] {
            assert!(read(not_a_job, noon(), IST, facts).is_none(), "{not_a_job}");
        }
    }

    // 12:30 IST on the test day, as local minutes.
    fn at(text: &str) -> Option<Work> {
        read(text, noon(), IST, PlanFacts::default()).map(|j| j.work)
    }

    #[test]
    fn an_alarm_reads_its_time_its_purpose_and_the_next_hour_to_come() {
        assert_eq!(
            at("set an alarm for 6:30 am to go to the gym"),
            Some(Work::Alarm { hour: 6, minute: 30, label: "Go to the gym".into() })
        );
        assert_eq!(
            at("wake me up at 7"),
            Some(Work::Alarm { hour: 19, minute: 0, label: String::new() })
        );
        assert_eq!(
            at("Wake me at 11"),
            Some(Work::Alarm { hour: 23, minute: 0, label: String::new() })
        );
        assert_eq!(
            at("alarm at 9pm"),
            Some(Work::Alarm { hour: 21, minute: 0, label: String::new() })
        );
        assert_eq!(
            at("alarm for 0545"),
            Some(Work::Alarm { hour: 5, minute: 45, label: String::new() })
        );
        assert_eq!(
            at("set an alarm for noon"),
            Some(Work::Alarm { hour: 12, minute: 0, label: String::new() })
        );
        // Said, then corrected: the second time wins.
        assert_eq!(
            at("set an alarm for 7 am, actually 6:30 am"),
            Some(Work::Alarm { hour: 6, minute: 30, label: String::new() })
        );
        for not_one in ["alarm for later", "set an alarm for 25", "wake me at 13pm"] {
            assert!(at(not_one).is_none(), "{not_one}");
        }
    }

    #[test]
    fn a_timer_adds_up_what_was_said() {
        assert_eq!(
            at("set a timer for 10 minutes"),
            Some(Work::Timer { seconds: 600, label: String::new() })
        );
        assert_eq!(
            at("timer for 1 hour and 30 minutes for the pasta"),
            Some(Work::Timer { seconds: 5400, label: "The pasta".into() })
        );
        assert_eq!(
            at("25 min timer"),
            Some(Work::Timer { seconds: 1500, label: String::new() })
        );
        assert_eq!(
            at("set a timer for 90 seconds"),
            Some(Work::Timer { seconds: 90, label: String::new() })
        );
        assert_eq!(
            at("set a timer for an hour"),
            Some(Work::Timer { seconds: 3600, label: String::new() })
        );
        assert_eq!(
            at("set a timer for half an hour"),
            Some(Work::Timer { seconds: 1800, label: String::new() })
        );
        assert!(at("set a timer for later").is_none());
        let job =
            read("set a timer for 25 minutes", noon(), IST, PlanFacts::default()).unwrap();
        assert_eq!(job.steps[0], "Read how long: 25 min");
        assert_eq!(job.helper(), crate::ready::Helper::Keeper);
    }

    #[test]
    fn directions_and_calls_are_read_and_handed_on() {
        assert_eq!(
            at("navigate to Connaught Place"),
            Some(Work::Directions { place: "Connaught Place".into() })
        );
        assert_eq!(
            at("take me to the library."),
            Some(Work::Directions { place: "the library".into() })
        );
        assert_eq!(at("call Riya"), Some(Work::Call { who: "Riya".into(), number: None }));
        assert_eq!(
            at("call my mom about dinner on Sunday"),
            Some(Work::Call { who: "Mom".into(), number: None })
        );
        assert_eq!(
            at("dial 98765 43210"),
            Some(Work::Call { who: "9876543210".into(), number: Some("9876543210".into()) })
        );
        for not_one in
            ["call me", "call it a day maybe later today", "navigate to", "call back"]
        {
            assert!(at(not_one).is_none(), "{not_one}");
        }
    }
}

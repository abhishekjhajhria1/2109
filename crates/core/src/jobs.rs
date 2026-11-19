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
            Work::Draft { .. } => crate::ready::Helper::Writer,
            Work::Event { .. } | Work::Plan => crate::ready::Helper::Planner,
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

/// Reads a job from what was typed, or `None` when the words are not one.
pub fn read(text: &str, now: Now, utc_offset_minutes: i16, plan: PlanFacts) -> Option<Job> {
    let words = text.trim();
    let lower = words.to_lowercase();
    let lower = lower.trim_start_matches("please ").trim_start_matches("can you ").to_owned();
    let start = words.len() - lower.len().min(words.len());
    let original = &words[start..];

    if PLAN_PHRASES.iter().any(|p| lower.starts_with(p)) {
        return Some(plan_job(plan));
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
}

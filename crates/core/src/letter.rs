//! A letter from Saekhi: a month of the reader's own record, written to
//! them (ADR-0170, plan step M44, `dec-growth-view`).
//!
//! Growth is shown three ways - the Atlas, plain facts from the record, and
//! this letter - and never as ranks, badges or streaks. The letter is plain
//! facts put into sentences, in the tone the reader chose: what they
//! practised and for how long, how often they exercised, the days they
//! studied, what they finished, what they spent, and their classes so far.
//!
//! **Only the reader's own record**, and only to say what is there. A month
//! is compared with nothing but the reader's own month before it, and only
//! when it is more: a quieter month is said plainly and never scolded.
//! Every word is the core's (I-9).

use crate::about::span;
use crate::butler::{local_day, MONTHS};
use crate::dates::{civil_day, civil_of};
use crate::op::{CourseKind, SpendKind, Tone};
use crate::projection::life::Life;
use crate::time::{Now, Timestamp};

/// Which month a letter is about.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Month {
    /// The last whole month.
    Last,
    /// This month, so far.
    This,
}

/// A letter, ready to read.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Letter {
    /// The month it is about: *October*.
    pub month: String,
    /// Whether it is the month so far rather than a whole one.
    pub so_far: bool,
    /// Its first line.
    pub opening: String,
    /// One sentence per part of the record that has something in it.
    pub lines: Vec<String>,
    /// Its last line.
    pub closing: String,
    /// Who it is from: the name the reader gave Saekhi.
    pub signed: String,
    /// Whether the month had anything in it at all.
    pub empty: bool,
}

/// Everything a letter reads that is not in [`Life`].
pub struct Record<'a> {
    /// What the reader keeps day to day.
    pub life: &'a Life,
    /// When each task on the list was finished.
    pub done: Vec<Timestamp>,
    /// How the reader asked to be spoken to.
    pub tone: Tone,
    /// What they call Saekhi.
    pub name: &'a str,
    /// The currency their spending is kept in.
    pub currency: String,
    /// When each thing they kept - a note, a page, a screenshot, a PDF -
    /// was saved.
    pub kept: Vec<Timestamp>,
}

/// The local days `[from, until)` a month covers, and its name.
fn bounds(today: i64, which: Month) -> (i64, i64, String) {
    let (year, month, _) = civil_of(today);
    let this_start = civil_day(year, month, 1).unwrap_or(today);
    match which {
        Month::This => (this_start, today + 1, MONTHS[(month - 1) as usize].to_owned()),
        Month::Last => {
            let (y, m) = if month == 1 { (year - 1, 12) } else { (year, month - 1) };
            let start = civil_day(y, m, 1).unwrap_or(this_start - 30);
            (start, this_start, MONTHS[(m - 1) as usize].to_owned())
        }
    }
}

/// Minutes of practice in `[from, until)`.
fn practised(life: &Life, from: i64, until: i64, offset: i16) -> u64 {
    life.practice()
        .iter()
        .filter(|s| (from..until).contains(&local_day(s.at, offset)))
        .map(|s| u64::from(s.minutes))
        .sum()
}

/// Writes the letter for `which` month.
pub fn write(record: &Record<'_>, now: Now, offset: i16, which: Month) -> Letter {
    let life = record.life;
    let today = local_day(now.instant(), offset);
    let (from, until, month) = bounds(today, which);
    let within = |at: Timestamp| (from..until).contains(&local_day(at, offset));
    let so_far = which == Month::This;
    let mut lines: Vec<String> = Vec::new();

    // ---- practice, by skill ----
    let mut by_skill: Vec<(String, u64)> = life
        .skills()
        .map(|skill| {
            let minutes: u64 = life
                .practice()
                .iter()
                .filter(|s| s.skill == skill.skill && within(s.at))
                .map(|s| u64::from(s.minutes))
                .sum();
            (skill.name.clone(), minutes)
        })
        .filter(|(_, m)| *m > 0)
        .collect();
    by_skill.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(&b.0)));
    let total = practised(life, from, until, offset);
    if total > 0 {
        let named: Vec<String> =
            by_skill.iter().take(3).map(|(name, m)| format!("{name} {}", span(*m))).collect();
        let mut line = if named.len() > 1 {
            format!("You practised for {}: {}.", span(total), named.join(", "))
        } else {
            match by_skill.first() {
                Some((name, _)) => format!("You practised {name} for {}.", span(total)),
                None => format!("You practised for {}.", span(total)),
            }
        };
        // Only the reader's own month before, and only when this is more.
        let (before_from, before_until, before_name) = bounds(from - 1, Month::This);
        let before = practised(life, before_from, before_until.min(from), offset);
        if !so_far && before > 0 && total > before {
            line.push_str(&format!(" More than {before_name}'s {}.", span(before)));
        }
        lines.push(line);
    }

    // ---- exercise ----
    let sessions: Vec<u16> =
        life.sessions().iter().filter(|(at, _)| within(*at)).map(|(_, m)| *m).collect();
    match sessions.len() {
        0 => {}
        1 => lines.push(format!("You worked out once, {}.", span(u64::from(sessions[0])))),
        n => lines.push(format!(
            "You worked out {n} times, {} in all.",
            span(sessions.iter().map(|m| u64::from(*m)).sum())
        )),
    }

    // ---- study: days with reviews in them ----
    let reviews: Vec<i64> = life
        .reviews()
        .iter()
        .filter(|at| within(**at))
        .map(|at| local_day(*at, offset))
        .collect();
    if !reviews.is_empty() {
        let mut days = reviews.clone();
        days.dedup();
        let days = days.len();
        lines.push(format!(
            "You studied on {} {}, {} {} in all.",
            days,
            if days == 1 { "day" } else { "days" },
            reviews.len(),
            if reviews.len() == 1 { "card" } else { "cards" },
        ));
    }

    // ---- water (ADR-0171): days logged, and glasses a day on them ----
    let mut water_days: std::collections::BTreeMap<i64, i32> =
        std::collections::BTreeMap::new();
    for (at, glasses) in life.water().iter().filter(|(at, _)| within(*at)) {
        *water_days.entry(local_day(*at, offset)).or_default() += i32::from(*glasses);
    }
    let days: Vec<i32> = water_days.values().copied().filter(|g| *g > 0).collect();
    if !days.is_empty() {
        let per_day = (f64::from(days.iter().sum::<i32>()) / days.len() as f64).round() as i32;
        lines.push(format!(
            "You logged water on {} {}, about {per_day} {} a day.",
            days.len(),
            if days.len() == 1 { "day" } else { "days" },
            if per_day == 1 { "glass" } else { "glasses" },
        ));
    }

    // ---- what was kept ----
    match record.kept.iter().filter(|at| within(**at)).count() {
        0 => {}
        1 => lines.push("You kept 1 thing worth coming back to.".to_owned()),
        n => lines.push(format!("You kept {n} things worth coming back to.")),
    }

    // ---- the list ----
    let done = record.done.iter().filter(|at| within(**at)).count();
    match done {
        0 => {}
        1 => lines.push("You finished 1 thing on your list.".to_owned()),
        n => lines.push(format!("You finished {n} things on your list.")),
    }

    // ---- money ----
    let mut spent = 0u64;
    let mut kinds = [0u64; 8];
    for spend in life.spends().filter(|s| s.currency == record.currency && within(s.at)) {
        spent += u64::from(spend.minor);
        let k = SpendKind::ALL.iter().position(|k| *k == spend.kind).unwrap_or(7);
        kinds[k] += u64::from(spend.minor);
    }
    if spent > 0 {
        let amount = crate::money::money(spent, &record.currency);
        let most = SpendKind::ALL
            .iter()
            .zip(kinds)
            .filter(|(k, m)| *m > 0 && **k != SpendKind::Other)
            .max_by(|a, b| a.1.cmp(&b.1).then(b.0.cmp(a.0)))
            .map(|(k, _)| k.word());
        lines.push(match most {
            Some(kind) => format!("You logged {amount} of spending, most of it on {kind}."),
            None => format!("You logged {amount} of spending."),
        });
    }

    // ---- classes, so far: attendance is kept as counts, not dates ----
    let (attended, held) = life
        .courses()
        .filter(|c| c.kind == CourseKind::Class)
        .fold((0u32, 0u32), |(a, h), c| (a + c.attended, h + c.held));
    if held > 0 && !lines.is_empty() {
        lines.push(format!("Across your classes, {attended} of {held} attended so far."));
    }

    let empty = lines.is_empty();
    let tone = record.tone;
    let opening = match (tone, so_far) {
        (Tone::Plain, false) => format!("Here is {month}, from your own record."),
        (Tone::Plain, true) => format!("Here is {month} so far, from your own record."),
        (Tone::Warm, false) => {
            format!("{month} was yours. Here is some of what you did with it.")
        }
        (Tone::Warm, true) => format!("{month} is still going. Here is what it holds so far."),
        (Tone::Roast, false) => format!("{month}, by numbers you cannot argue with."),
        (Tone::Roast, true) => format!("{month} so far, by numbers you cannot argue with."),
    };
    if empty {
        lines.push(match tone {
            Tone::Roast => format!("{month} left almost nothing in the record. Bold."),
            _ => format!(
                "Little of {month} is in the record, and that is all right: a month can be quiet."
            ),
        });
    }
    let next = MONTHS[(civil_of(until).1 - 1) as usize];
    let closing = match (tone, so_far) {
        (_, true) => "The rest of the month is still to come.".to_owned(),
        (Tone::Plain, false) => format!("{next} starts fresh."),
        (Tone::Warm, false) => {
            format!("Be kind to yourself in {next}. Nothing you did is lost.")
        }
        (Tone::Roast, false) => format!("{next} is blank. Make it interesting."),
    };
    Letter { month, so_far, opening, lines, closing, signed: record.name.to_owned(), empty }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{CourseId, OpId, Seq, SkillId};
    use crate::op::{Op, OpKind, PendingOp};
    use crate::projection::Projection;

    const DAY: i64 = 86_400_000;

    fn day(year: i64, month: u32, date: u32) -> i64 {
        civil_day(year, month, date).unwrap()
    }

    fn at(d: i64, hour: i64) -> Timestamp {
        Timestamp::from_millis(d * DAY + hour * 3_600_000)
    }

    fn op(n: usize, when: Timestamp, kind: OpKind) -> Op {
        PendingOp::new(OpId::new(format!("op-{n}")), when, kind).commit(Seq::new(n as u64 + 1))
    }

    fn skill(life: &mut Life, n: usize, id: &str, name: &str) {
        life.apply(&op(
            n,
            at(day(2026, 9, 1), 8),
            OpKind::SkillSet {
                skill: SkillId::new(id),
                name: name.to_owned(),
                target_hours: 0,
                per_week: 3,
                minutes: 30,
                dropped: false,
            },
        ));
    }

    fn practised(life: &mut Life, n: usize, d: i64, id: &str, minutes: u16) {
        life.apply(&op(
            n,
            at(d, 18),
            OpKind::Practised {
                skill: SkillId::new(id),
                minutes,
                focus: None,
                next: None,
                lesson: None,
            },
        ));
    }

    fn record(life: &Life, tone: Tone) -> Record<'_> {
        Record {
            life,
            done: vec![
                at(day(2026, 10, 3), 9),
                at(day(2026, 10, 20), 9),
                at(day(2026, 11, 2), 9),
            ],
            tone,
            name: "Saekhi",
            currency: "INR".to_owned(),
            kept: vec![at(day(2026, 10, 12), 20), at(day(2026, 10, 30), 20)],
        }
    }

    #[test]
    fn last_month_is_written_from_the_record_and_compared_only_upward() {
        let mut life = Life::default();
        skill(&mut life, 0, "g", "Guitar");
        skill(&mut life, 1, "s", "Sketching");
        practised(&mut life, 2, day(2026, 9, 10), "g", 60);
        practised(&mut life, 3, day(2026, 10, 2), "g", 120);
        practised(&mut life, 4, day(2026, 10, 9), "g", 90);
        practised(&mut life, 5, day(2026, 10, 15), "s", 45);
        practised(&mut life, 6, day(2026, 11, 3), "g", 30);
        life.apply(&op(20, at(day(2026, 10, 4), 9), OpKind::WaterLogged { glasses: 5 }));
        life.apply(&op(21, at(day(2026, 10, 6), 9), OpKind::WaterLogged { glasses: 8 }));
        life.apply(&op(7, at(day(2026, 10, 5), 7), OpKind::ExerciseLogged { minutes: 45 }));
        life.apply(&op(8, at(day(2026, 10, 7), 7), OpKind::ExerciseLogged { minutes: 60 }));
        life.apply(&op(
            9,
            at(day(2026, 10, 8), 13),
            OpKind::Spent {
                minor: 12_000,
                currency: "INR".to_owned(),
                on: "lunch".to_owned(),
                kind: SpendKind::Food,
            },
        ));
        life.apply(&op(
            10,
            at(day(2026, 9, 2), 8),
            OpKind::CourseSet {
                course: CourseId::new("phy"),
                name: "Physics".to_owned(),
                credits: 4,
                min_attendance: 75,
                target: None,
                points: None,
                slots: Vec::new(),
                kind: CourseKind::Class,
                dropped: false,
            },
        ));
        life.apply(&op(
            11,
            at(day(2026, 10, 8), 11),
            OpKind::ClassMarked { course: CourseId::new("phy"), attended: true },
        ));

        let now = Now::at(at(day(2026, 11, 12), 12));
        let letter = write(&record(&life, Tone::Plain), now, 0, Month::Last);
        assert_eq!(letter.month, "October");
        assert_eq!(letter.opening, "Here is October, from your own record.");
        assert_eq!(
            letter.lines,
            vec![
                "You practised for 4 h 15 min: Guitar 3 h 30 min, Sketching 45 min. More than \
                 September's 1 h."
                    .to_owned(),
                "You worked out 2 times, 1 h 45 min in all.".to_owned(),
                "You logged water on 2 days, about 7 glasses a day.".to_owned(),
                "You kept 2 things worth coming back to.".to_owned(),
                "You finished 2 things on your list.".to_owned(),
                "You logged ₹120 of spending, most of it on food.".to_owned(),
                "Across your classes, 1 of 1 attended so far.".to_owned(),
            ]
        );
        assert_eq!(letter.closing, "November starts fresh.");
        assert_eq!(letter.signed, "Saekhi");
        assert!(!letter.empty);

        let so_far = write(&record(&life, Tone::Warm), now, 0, Month::This);
        assert_eq!(so_far.month, "November");
        assert_eq!(so_far.lines[0], "You practised Guitar for 30 min.");
        assert_eq!(so_far.closing, "The rest of the month is still to come.");
        assert!(so_far.opening.starts_with("November is still going"));
    }

    #[test]
    fn a_quiet_month_is_said_kindly_and_never_compared_downward() {
        let mut life = Life::default();
        skill(&mut life, 0, "g", "Guitar");
        practised(&mut life, 1, day(2026, 9, 10), "g", 600);
        practised(&mut life, 2, day(2026, 10, 10), "g", 30);
        let now = Now::at(at(day(2026, 11, 12), 12));
        let letter = write(&record(&life, Tone::Plain), now, 0, Month::Last);
        assert_eq!(letter.lines[0], "You practised Guitar for 30 min.", "no 'less than'");

        let empty = Life::default();
        let mut quiet = record(&empty, Tone::Warm);
        quiet.done.clear();
        quiet.kept.clear();
        let letter = write(&quiet, now, 0, Month::Last);
        assert!(letter.empty);
        assert_eq!(
            letter.lines,
            vec!["Little of October is in the record, and that is all right: a month can be quiet."
                .to_owned()]
        );
        assert_eq!(letter.closing, "Be kind to yourself in November. Nothing you did is lost.");
    }

    #[test]
    fn january_looks_back_on_december_of_the_year_before() {
        let life = Life::default();
        let mut r = record(&life, Tone::Roast);
        r.done = vec![at(day(2025, 12, 20), 9)];
        r.kept.clear();
        let letter = write(&r, Now::at(at(day(2026, 1, 3), 12)), 0, Month::Last);
        assert_eq!(letter.month, "December");
        assert_eq!(letter.lines, vec!["You finished 1 thing on your list.".to_owned()]);
        assert_eq!(letter.closing, "January is blank. Make it interesting.");
    }
}

//! Practice towards a skill: hours, heat, levels, achievements and the
//! calendar of days practised (ADR-0153).
//!
//! The owner saw Goated, a 10,000-hour tracker, and asked for all of it, with
//! one change: **a streak must never break** (5 Nov 2026). So there is no
//! count that falls to zero. A skill has **heat** instead, read from the
//! sessions the way a concept's temperature is read from reviews: practice
//! warms it, a quiet week cools it, one session warms it back - and the hours
//! never drop, because a session is a fact.
//!
//! Everything here is a query over the life projection's skills and
//! sessions: the clock arrives as [`Now`], the day boundary as the reader's
//! offset, and nothing is stored. Levels and achievements are thresholds on
//! what the log already says, so every phone gives the same answer.

use std::collections::BTreeMap;

use crate::butler::{local_day, weekday_of};
use crate::ids::SkillId;
use crate::projection::life::{Life, Session, Skill};
use crate::time::{Now, Timestamp};

/// Days the calendar of practice covers: 26 weeks, as GitHub's does in half.
pub const CALENDAR_DAYS: i64 = 26 * 7;

/// Days over which a skill's heat halves without practice.
const HALF_LIFE_DAYS: f64 = 7.0;

/// Weeks the pace is read over.
const PACE_WEEKS: i64 = 4;

/// The levels, by hours practised.
pub const LEVELS: [(Level, u32); 7] = [
    (Level::Beginner, 0),
    (Level::Apprentice, 20),
    (Level::Practitioner, 100),
    (Level::Skilled, 500),
    (Level::Expert, 2_000),
    (Level::Master, 5_000),
    (Level::Goated, 10_000),
];

/// How far along a skill is, by its hours.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug)]
pub enum Level {
    /// Under 20 hours.
    Beginner,
    /// 20 hours.
    Apprentice,
    /// 100 hours.
    Practitioner,
    /// 500 hours.
    Skilled,
    /// 2,000 hours.
    Expert,
    /// 5,000 hours.
    Master,
    /// 10,000 hours.
    Goated,
}

impl Level {
    /// The level's name.
    pub const fn word(self) -> &'static str {
        match self {
            Self::Beginner => "Beginner",
            Self::Apprentice => "Apprentice",
            Self::Practitioner => "Practitioner",
            Self::Skilled => "Skilled",
            Self::Expert => "Expert",
            Self::Master => "Master",
            Self::Goated => "Goated",
        }
    }
}

/// How alive a skill is: warmed by practice, cooled by time.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug)]
pub enum Heat {
    /// Not practised for weeks, or never.
    Cold,
    /// A little, lately.
    Cool,
    /// About a session a week.
    Warm,
    /// Most days.
    Hot,
    /// Long sessions most days.
    Glowing,
}

impl Heat {
    /// The heat's word.
    pub const fn word(self) -> &'static str {
        match self {
            Self::Cold => "cold",
            Self::Cool => "cool",
            Self::Warm => "warm",
            Self::Hot => "hot",
            Self::Glowing => "glowing",
        }
    }

    /// The heat for a decayed sum of minutes: about a session a week keeps a
    /// skill warm, most days keeps it hot.
    fn of(score: f64) -> Self {
        if score >= 600.0 {
            Self::Glowing
        } else if score >= 240.0 {
            Self::Hot
        } else if score >= 90.0 {
            Self::Warm
        } else if score >= 15.0 {
            Self::Cool
        } else {
            Self::Cold
        }
    }
}

/// A moment the log proves, worth saying once.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug)]
pub enum Achievement {
    /// The first session.
    FirstSession,
    /// An hour in all.
    FirstHour,
    /// Ten hours.
    TenHours,
    /// A hundred hours.
    HundredHours,
    /// A thousand hours.
    ThousandHours,
    /// Ten thousand hours.
    TenThousandHours,
    /// Two hours in one session.
    LongSession,
    /// A session done before eight in the morning.
    EarlyBird,
    /// A session done after ten at night.
    NightOwl,
    /// Practised on seven different days within one Monday-to-Sunday week.
    EveryDayOfAWeek,
    /// Practised in each of four weeks in a row.
    FourWeeks,
}

impl Achievement {
    /// Its name.
    pub const fn word(self) -> &'static str {
        match self {
            Self::FirstSession => "First session",
            Self::FirstHour => "First hour",
            Self::TenHours => "Ten hours",
            Self::HundredHours => "A hundred hours",
            Self::ThousandHours => "A thousand hours",
            Self::TenThousandHours => "Ten thousand hours",
            Self::LongSession => "Two hours in one go",
            Self::EarlyBird => "Early bird",
            Self::NightOwl => "Night owl",
            Self::EveryDayOfAWeek => "Every day of a week",
            Self::FourWeeks => "Four weeks in a row",
        }
    }
}

/// Where one skill stands.
#[derive(Clone, PartialEq, Debug)]
pub struct Standing {
    /// Which skill.
    pub skill: SkillId,
    /// What it is called.
    pub name: String,
    /// Minutes practised, ever.
    pub minutes: u64,
    /// The hours worked towards.
    pub target_hours: u32,
    /// Its level by hours.
    pub level: Level,
    /// The next level and the minutes still to go, until Goated.
    pub next_level: Option<(Level, u64)>,
    /// How alive it is.
    pub heat: Heat,
    /// Minutes this Monday-to-Sunday week.
    pub week_minutes: u64,
    /// Days practised this week.
    pub week_days: u32,
    /// Sessions a week the reader means to put in.
    pub per_week: u8,
    /// Minutes a session.
    pub session_minutes: u16,
    /// When it was last practised.
    pub last: Option<Timestamp>,
    /// What the last session said to work on next, offered when the next
    /// one starts.
    pub next: Option<String>,
    /// The pace towards the target, worded: `At 5 hours a week, 1,000 hours
    /// in March 2030.` None until a few weeks have a pace.
    pub pace: Option<String>,
    /// What the log proves, with when each was earned.
    pub achievements: Vec<(Achievement, Timestamp)>,
    /// Minutes on each of the last [`CALENDAR_DAYS`] local days, oldest first.
    pub calendar: Vec<u32>,
    /// The skill's journal (ADR-0159): the latest sessions, newest first,
    /// each with what it worked on, what was next and the lesson counted.
    pub journal: Vec<Entry>,
}

/// How many sessions a skill's journal shows.
pub const JOURNAL: usize = 6;

/// One session in a skill's journal.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Entry {
    /// When it ended.
    pub at: Timestamp,
    /// How long, in minutes.
    pub minutes: u16,
    /// What it worked on, in the reader's words.
    pub focus: Option<String>,
    /// What it said to work on next time.
    pub next: Option<String>,
    /// A saved lesson - a video or a Reel - counted as this practice.
    pub lesson: Option<crate::ids::CaptureId>,
}

/// A practice session the day should hold (ADR-0172).
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Due {
    /// Which skill.
    pub skill: SkillId,
    /// Its name, the block's title.
    pub name: String,
    /// How long a session is, from the skill's own plan.
    pub minutes: u16,
    /// Why today, in a sentence the log proves.
    pub why: String,
    /// When the reader usually begins practising it, in local minutes,
    /// once there are enough sessions to say.
    pub usual: Option<i64>,
}

/// Sessions of a skill before its usual time is read from them.
const SESSIONS_FOR_USUAL: usize = 3;

/// Practice sessions on one day, at most: two skills is a full evening.
const MOST_PRACTICE_A_DAY: usize = 2;

/// The skills whose week needs a session today (ADR-0172), most behind
/// first.
///
/// A skill with sessions a week planned is due today when it was not
/// practised today, its week still wants sessions, and either the days left
/// are only just enough for them, or as many days have passed since the
/// last session as the week spreads them (seven days over the sessions).
/// Never more than two a day; never a make-up pile. A skill with no
/// sessions planned is never placed: its practice is the reader's to start.
pub fn due_today(life: &Life, now: Now, utc_offset_minutes: i16) -> Vec<Due> {
    let offset = utc_offset_minutes;
    let today = local_day(now.instant(), offset);
    let monday = today - weekday_of(today) as i64;
    let days_left = 7 - weekday_of(today) as i64;
    let mut due: Vec<(f64, Due)> = Vec::new();
    for skill in life.skills().filter(|s| s.per_week > 0) {
        let sessions: Vec<&Session> =
            life.practice().iter().filter(|s| s.skill == skill.skill).collect();
        let mut days: Vec<i64> = sessions.iter().map(|s| local_day(s.at, offset)).collect();
        days.sort_unstable();
        days.dedup();
        if days.contains(&today) {
            continue;
        }
        let done = days.iter().filter(|d| (monday..today).contains(d)).count() as i64;
        let left = i64::from(skill.per_week) - done;
        if left <= 0 {
            continue;
        }
        let gap = (7 / i64::from(skill.per_week)).max(1);
        let last = days.iter().rev().find(|d| **d < today).copied();
        let tight = left >= days_left;
        if !tight && last.is_some_and(|d| today - d < gap) {
            continue;
        }
        let mut starts: Vec<i64> = sessions
            .iter()
            .map(|s| crate::life::local_minute_of(s.at, offset) - i64::from(s.minutes))
            .filter(|m| *m >= 0)
            .collect();
        starts.sort_unstable();
        let usual = (starts.len() >= SESSIONS_FOR_USUAL).then(|| starts[starts.len() / 2]);
        let why = if tight && left > 1 {
            format!(
                "{} of {} this week, and the week has just enough days left",
                done + 1,
                skill.per_week
            )
        } else {
            format!("{} of {} this week, from your plan for it", done + 1, skill.per_week)
        };
        due.push((
            left as f64 / days_left as f64,
            Due {
                skill: skill.skill.clone(),
                name: skill.name.clone(),
                minutes: skill.minutes.max(10),
                why,
                usual,
            },
        ));
    }
    due.sort_by(|a, b| b.0.total_cmp(&a.0).then_with(|| a.1.name.cmp(&b.1.name)));
    due.into_iter().take(MOST_PRACTICE_A_DAY).map(|(_, d)| d).collect()
}

/// Every practice, across all skills.
#[derive(Clone, PartialEq, Debug)]
pub struct Practice {
    /// The skills on the list, most practised this week first, then by name.
    pub skills: Vec<Standing>,
    /// The local day the calendars begin on (a Monday), so a surface can lay
    /// out weeks as GitHub does.
    pub first_day: i64,
    /// Minutes on each day across every skill, oldest first.
    pub calendar: Vec<u32>,
    /// Minutes this week across every skill.
    pub week_minutes: u64,
}

/// Where every skill stands, as of `now`.
pub fn read(life: &Life, now: Now, utc_offset_minutes: i16) -> Practice {
    let today = local_day(now.instant(), utc_offset_minutes);
    let monday = today - weekday_of(today) as i64;
    // The calendar ends with this week, and starts on a Monday.
    let first_day = monday + 7 - CALENDAR_DAYS;

    let mut by_skill: BTreeMap<&SkillId, Vec<&Session>> = BTreeMap::new();
    for session in life.practice() {
        by_skill.entry(&session.skill).or_default().push(session);
    }

    let mut skills: Vec<Standing> = life
        .skills()
        .map(|skill| {
            let sessions = by_skill.get(&skill.skill).map(Vec::as_slice).unwrap_or(&[]);
            standing(skill, sessions, now, utc_offset_minutes, first_day, monday)
        })
        .collect();
    skills
        .sort_by(|a, b| b.week_minutes.cmp(&a.week_minutes).then_with(|| a.name.cmp(&b.name)));

    let mut calendar = vec![0u32; CALENDAR_DAYS as usize];
    let mut week_minutes = 0;
    for skill in &skills {
        for (day, minutes) in skill.calendar.iter().enumerate() {
            calendar[day] += minutes;
        }
        week_minutes += skill.week_minutes;
    }
    Practice { skills, first_day, calendar, week_minutes }
}

fn standing(
    skill: &Skill,
    sessions: &[&Session],
    now: Now,
    offset: i16,
    first_day: i64,
    monday: i64,
) -> Standing {
    let today = local_day(now.instant(), offset);
    let minutes: u64 = sessions.iter().map(|s| u64::from(s.minutes)).sum();
    let hours = minutes / 60;

    let level = LEVELS
        .iter()
        .rev()
        .find(|(_, at)| hours >= u64::from(*at))
        .map_or(Level::Beginner, |(level, _)| *level);
    let next_level = LEVELS
        .iter()
        .find(|(l, _)| *l > level)
        .map(|(l, at)| (*l, u64::from(*at) * 60 - minutes));

    // Heat: every session's minutes, halved for each week since.
    let score: f64 = sessions
        .iter()
        .filter(|s| s.at <= now.instant())
        .map(|s| {
            let days = s.at.days_until(now.instant()).max(0.0);
            f64::from(s.minutes) * 0.5_f64.powf(days / HALF_LIFE_DAYS)
        })
        .sum();

    let mut calendar = vec![0u32; CALENDAR_DAYS as usize];
    let mut week_minutes = 0;
    let mut week_days = std::collections::BTreeSet::new();
    for s in sessions {
        let day = local_day(s.at, offset);
        if day >= first_day && day < first_day + CALENDAR_DAYS {
            calendar[(day - first_day) as usize] += u32::from(s.minutes);
        }
        if day >= monday && day <= today {
            week_minutes += u64::from(s.minutes);
            week_days.insert(day);
        }
    }

    Standing {
        skill: skill.skill.clone(),
        name: skill.name.clone(),
        minutes,
        target_hours: skill.target_hours,
        level,
        next_level,
        // A session today always reads as at least warm: the reader who
        // just practised is never told the skill is cool.
        heat: if week_days.contains(&today) {
            Heat::of(score).max(Heat::Warm)
        } else {
            Heat::of(score)
        },
        week_minutes,
        week_days: week_days.len() as u32,
        per_week: skill.per_week,
        session_minutes: skill.minutes,
        last: sessions.iter().map(|s| s.at).max(),
        next: sessions.iter().max_by_key(|s| s.at).and_then(|s| s.next.clone()),
        pace: pace(skill, sessions, minutes, today, offset),
        achievements: achievements(sessions, offset),
        journal: {
            let mut latest: Vec<&&Session> = sessions.iter().collect();
            latest.sort_by_key(|s| std::cmp::Reverse(s.at));
            latest
                .into_iter()
                .take(JOURNAL)
                .map(|s| Entry {
                    at: s.at,
                    minutes: s.minutes,
                    focus: s.focus.clone(),
                    next: s.next.clone(),
                    lesson: s.lesson.clone(),
                })
                .collect()
        },
        calendar,
    }
}

/// The pace over the last four weeks towards the target, worded, once the
/// skill has been practised in at least two of them.
fn pace(
    skill: &Skill,
    sessions: &[&Session],
    minutes: u64,
    today: i64,
    offset: i16,
) -> Option<String> {
    let since = today - PACE_WEEKS * 7;
    let recent: Vec<&&Session> =
        sessions.iter().filter(|s| local_day(s.at, offset) > since).collect();
    let weeks_with: std::collections::BTreeSet<i64> =
        recent.iter().map(|s| (local_day(s.at, offset) - since) / 7).collect();
    if weeks_with.len() < 2 {
        return None;
    }
    let per_week = recent.iter().map(|s| u64::from(s.minutes)).sum::<u64>() / PACE_WEEKS as u64;
    if per_week == 0 {
        return None;
    }
    let target = u64::from(skill.target_hours) * 60;
    let hours_week = per_week as f64 / 60.0;
    let rate = if hours_week >= 10.0 {
        format!("{:.0} hours a week", hours_week)
    } else if (hours_week - hours_week.round()).abs() < 0.05 {
        format!("{:.0} hours a week", hours_week.round())
    } else {
        format!("{hours_week:.1} hours a week")
    };
    let rate = rate.replace(" 1 hours", " 1 hour");
    if minutes >= target {
        return Some(format!(
            "At {rate}, and past your {} hours.",
            thousands(skill.target_hours)
        ));
    }
    let weeks = (target - minutes).div_ceil(per_week);
    let day = today + (weeks as i64) * 7;
    let (year, month) = year_month(day);
    Some(format!(
        "At {rate}, {} hours in {} {year}.",
        thousands(skill.target_hours),
        MONTHS[month as usize - 1]
    ))
}

/// Achievements the sessions prove, with when each was earned, in the order
/// they were earned.
fn achievements(sessions: &[&Session], offset: i16) -> Vec<(Achievement, Timestamp)> {
    let mut ordered: Vec<&&Session> = sessions.iter().collect();
    ordered.sort_by_key(|s| s.at);
    let mut earned: BTreeMap<Achievement, Timestamp> = BTreeMap::new();
    let mut total: u64 = 0;
    let mut days_by_week: BTreeMap<i64, std::collections::BTreeSet<i64>> = BTreeMap::new();
    for s in ordered {
        let mut earn = |a: Achievement| {
            earned.entry(a).or_insert(s.at);
        };
        earn(Achievement::FirstSession);
        total += u64::from(s.minutes);
        for (a, hours) in [
            (Achievement::FirstHour, 1),
            (Achievement::TenHours, 10),
            (Achievement::HundredHours, 100),
            (Achievement::ThousandHours, 1_000),
            (Achievement::TenThousandHours, 10_000),
        ] {
            if total >= hours * 60 {
                earn(a);
            }
        }
        if s.minutes >= 120 {
            earn(Achievement::LongSession);
        }
        let minute =
            (s.at.as_millis() + i64::from(offset) * 60_000).rem_euclid(86_400_000) / 60_000;
        if minute < 8 * 60 {
            earn(Achievement::EarlyBird);
        }
        if minute >= 22 * 60 {
            earn(Achievement::NightOwl);
        }
        let day = local_day(s.at, offset);
        let week = (day - weekday_of(day) as i64).div_euclid(7);
        let days = days_by_week.entry(week).or_default();
        days.insert(day);
        if days.len() == 7 {
            earn(Achievement::EveryDayOfAWeek);
        }
        let run = (0..4).all(|back| days_by_week.contains_key(&(week - back)));
        if run {
            earn(Achievement::FourWeeks);
        }
    }
    let mut list: Vec<(Achievement, Timestamp)> = earned.into_iter().collect();
    list.sort_by_key(|(a, at)| (*at, *a));
    list
}

const MONTHS: [&str; 12] = [
    "January",
    "February",
    "March",
    "April",
    "May",
    "June",
    "July",
    "August",
    "September",
    "October",
    "November",
    "December",
];

fn thousands(n: u32) -> String {
    let digits = n.to_string();
    let mut out = String::new();
    for (i, c) in digits.chars().enumerate() {
        if i > 0 && (digits.len() - i) % 3 == 0 {
            out.push(',');
        }
        out.push(c);
    }
    out
}

/// The year and month of a day counted from 1 January 1970 (Howard Hinnant's
/// civil-from-days).
fn year_month(day: i64) -> (i64, u32) {
    let z = day + 719_468;
    let era = z.div_euclid(146_097);
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1_460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let month = if mp < 10 { mp + 3 } else { mp - 9 } as u32;
    let year = yoe + era * 400 + i64::from(month <= 2);
    (year, month)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq, SkillId};
    use crate::op::{Op, OpKind, PendingOp};
    use crate::projection::Projection;

    const DAY: i64 = 86_400_000;
    const IST: i16 = 330;
    /// Friday 6 November 2026, about 10:00 IST.
    const NOW: i64 = 1_793_939_400_000;

    fn op(n: u64, at: i64, kind: OpKind) -> Op {
        PendingOp::new(OpId::new(format!("op-{n}")), Timestamp::from_millis(at), kind)
            .commit(Seq::new(n + 1))
    }

    fn guitar(target: u32) -> OpKind {
        OpKind::SkillSet {
            skill: SkillId::new("guitar"),
            name: "Guitar".into(),
            target_hours: target,
            per_week: 4,
            minutes: 45,
            dropped: false,
        }
    }

    fn played(minutes: u16) -> OpKind {
        OpKind::Practised {
            skill: SkillId::new("guitar"),
            minutes,
            focus: None,
            next: None,
            lesson: None,
        }
    }

    fn life(ops: &[Op]) -> Life {
        let mut life = Life::default();
        for op in ops {
            life.apply(op);
        }
        life
    }

    fn now() -> Now {
        Now::at(Timestamp::from_millis(NOW))
    }

    #[test]
    fn hours_make_levels_and_the_next_level_says_how_far() {
        let mut ops = vec![op(0, NOW - 400 * DAY, guitar(0))];
        // 25 hours across a hundred days.
        for n in 0..50u64 {
            ops.push(op(n + 1, NOW - 300 * DAY + n as i64 * 2 * DAY, played(30)));
        }
        let p = read(&life(&ops), now(), IST);
        let g = &p.skills[0];
        assert_eq!(g.minutes, 1_500);
        assert_eq!(g.target_hours, 10_000);
        assert_eq!(g.level, Level::Apprentice);
        assert_eq!(g.next_level, Some((Level::Practitioner, 100 * 60 - 1_500)));
    }

    #[test]
    fn heat_cools_with_quiet_weeks_and_one_session_warms_it_back() {
        let busy: Vec<Op> = std::iter::once(op(0, NOW - 60 * DAY, guitar(0)))
            .chain((0..6u64).map(|n| op(n + 1, NOW - (n as i64 + 1) * DAY, played(60))))
            .collect();
        assert_eq!(read(&life(&busy), now(), IST).skills[0].heat, Heat::Hot);

        // The same practice, a month ago: cold, and the hours unchanged.
        let quiet: Vec<Op> = std::iter::once(op(0, NOW - 60 * DAY, guitar(0)))
            .chain((0..6u64).map(|n| op(n + 1, NOW - (n as i64 + 40) * DAY, played(60))))
            .collect();
        let cold = read(&life(&quiet), now(), IST);
        assert_eq!(cold.skills[0].heat, Heat::Cold);
        assert_eq!(cold.skills[0].minutes, 360);

        // One session today warms it back.
        let mut back = quiet.clone();
        back.push(op(99, NOW - 3_600_000, played(90)));
        assert_eq!(read(&life(&back), now(), IST).skills[0].heat, Heat::Warm);
    }

    #[test]
    fn the_calendar_ends_this_week_on_a_monday_grid() {
        let ops = vec![
            op(0, NOW - 10 * DAY, guitar(0)),
            op(1, NOW - 3_600_000, played(40)),
            op(2, NOW - DAY, played(20)),
        ];
        let p = read(&life(&ops), now(), IST);
        assert_eq!(p.calendar.len(), CALENDAR_DAYS as usize);
        assert_eq!(weekday_of(p.first_day), 0, "the grid starts on a Monday");
        let today = local_day(Timestamp::from_millis(NOW), IST);
        assert_eq!(p.calendar[(today - p.first_day) as usize], 40);
        assert_eq!(p.calendar[(today - 1 - p.first_day) as usize], 20);
        // Friday: Monday to today is this week.
        assert_eq!(p.week_minutes, 60);
        assert_eq!(p.skills[0].week_days, 2);
    }

    #[test]
    fn achievements_are_what_the_log_proves_in_the_order_earned() {
        let ops = vec![
            op(0, NOW - 30 * DAY, guitar(0)),
            // 06:30 IST, 70 minutes: first session, first hour, early bird.
            op(1, NOW - 20 * DAY - (3 * 60 + 30) * 60_000, played(70)),
            // 23:00 IST the next day, two hours: night owl, long session.
            op(2, NOW - 19 * DAY + 13 * 3_600_000, played(120)),
        ];
        let got: Vec<Achievement> = read(&life(&ops), now(), IST).skills[0]
            .achievements
            .iter()
            .map(|(a, _)| *a)
            .collect();
        assert_eq!(
            got,
            vec![
                Achievement::FirstSession,
                Achievement::FirstHour,
                Achievement::EarlyBird,
                Achievement::LongSession,
                Achievement::NightOwl,
            ]
        );
    }

    #[test]
    fn a_pace_is_said_once_there_is_one() {
        let mut ops = vec![op(0, NOW - 60 * DAY, guitar(1_000))];
        for n in 0..20u64 {
            ops.push(op(n + 1, NOW - (n as i64 + 1) * DAY, played(45)));
        }
        let pace = read(&life(&ops), now(), IST).skills[0].pace.clone().unwrap();
        assert!(pace.starts_with("At 3.8 hours a week, 1,000 hours in "), "{pace}");
        // One week of practice is not a pace yet.
        let early = vec![op(0, NOW - 3 * DAY, guitar(0)), op(1, NOW - DAY, played(45))];
        assert_eq!(read(&life(&early), now(), IST).skills[0].pace, None);
    }

    #[test]
    fn a_dropped_skill_comes_back_with_its_hours_and_notes_are_trimmed() {
        let ops = vec![
            op(0, NOW - 10 * DAY, guitar(0)),
            op(
                1,
                NOW - 5 * DAY,
                OpKind::Practised {
                    skill: SkillId::new("guitar"),
                    minutes: 30,
                    focus: Some("  barre chords ".into()),
                    next: Some("F major, slowly".into()),
                    lesson: None,
                },
            ),
            op(
                2,
                NOW - 4 * DAY,
                OpKind::SkillSet {
                    skill: SkillId::new("guitar"),
                    name: "Guitar".into(),
                    target_hours: 0,
                    per_week: 4,
                    minutes: 45,
                    dropped: true,
                },
            ),
        ];
        assert!(read(&life(&ops), now(), IST).skills.is_empty());
        let mut back = ops.clone();
        back.push(op(3, NOW - DAY, guitar(0)));
        let p = read(&life(&back), now(), IST);
        assert_eq!(p.skills[0].minutes, 30);
        assert_eq!(p.skills[0].next.as_deref(), Some("F major, slowly"));
        assert_eq!(life(&back).practice()[0].focus.as_deref(), Some("barre chords"));
    }

    #[test]
    fn a_session_of_no_minutes_is_not_a_session() {
        let ops = vec![op(0, NOW - DAY, guitar(0)), op(1, NOW - 3_600_000, played(0))];
        assert!(life(&ops).practice().is_empty());
    }

    #[test]
    fn the_same_log_gives_the_same_practice() {
        let ops = vec![op(0, NOW - 10 * DAY, guitar(0)), op(1, NOW - DAY, played(25))];
        assert_eq!(read(&life(&ops), now(), IST), read(&life(&ops), now(), IST));
    }

    #[test]
    fn months_and_thousands_are_worded_plainly() {
        assert_eq!(year_month(0), (1970, 1));
        assert_eq!(year_month(20_397), (2025, 11));
        assert_eq!(thousands(10_000), "10,000");
        assert_eq!(thousands(500), "500");
    }

    #[test]
    fn practice_is_due_on_the_days_its_week_spreads_it_and_never_twice() {
        use crate::ids::{OpId, Seq};
        use crate::op::{Op, OpKind, PendingOp};
        use crate::projection::Projection;
        const DAY: i64 = 86_400_000;
        // A Wednesday (day 20404 since 1970).
        let today = 20_404_i64;
        let monday = today - 2;
        let op = |n: usize, at: i64, kind: OpKind| -> Op {
            PendingOp::new(OpId::new(format!("op-{n}")), Timestamp::from_millis(at), kind)
                .commit(Seq::new(n as u64 + 1))
        };
        let set = |n: usize, id: &str, name: &str, per_week: u8| {
            op(
                n,
                (monday - 20) * DAY,
                OpKind::SkillSet {
                    skill: SkillId::new(id),
                    name: name.to_owned(),
                    target_hours: 0,
                    per_week,
                    minutes: 30,
                    dropped: false,
                },
            )
        };
        let practised = |n: usize, id: &str, day: i64, hour: i64| {
            op(
                n,
                day * DAY + hour * 3_600_000,
                OpKind::Practised {
                    skill: SkillId::new(id),
                    minutes: 30,
                    focus: None,
                    next: None,
                    lesson: None,
                },
            )
        };
        let mut life = Life::default();
        life.apply(&set(0, "g", "Guitar", 3));
        life.apply(&set(1, "s", "Sketching", 1));
        life.apply(&set(2, "c", "Chess", 0));
        // Guitar yesterday: with three a week the gap is two days, so not
        // today. Sketching never: due. Chess has no sessions planned.
        life.apply(&practised(3, "g", today - 1, 19));
        let noon = Now::at(Timestamp::from_millis(today * DAY + 12 * 3_600_000));
        let due = due_today(&life, noon, 0);
        let names: Vec<&str> = due.iter().map(|d| d.name.as_str()).collect();
        assert_eq!(names, vec!["Sketching"]);
        assert_eq!(due[0].why, "1 of 1 this week, from your plan for it");

        // Practised today already: not again.
        life.apply(&practised(4, "s", today, 9));
        assert!(due_today(&life, noon, 0).is_empty());

        // On Saturday with two Guitar sessions still owed, the week is tight.
        let saturday = Now::at(Timestamp::from_millis((monday + 5) * DAY + 12 * 3_600_000));
        let due = due_today(&life, saturday, 0);
        assert_eq!(due[0].name, "Guitar");
        assert_eq!(due[0].why, "2 of 3 this week, and the week has just enough days left");
        // Its usual time needs three sessions to read.
        assert_eq!(due[0].usual, None);
    }
}

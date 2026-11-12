//! Practice towards a skill, for a surface (ADR-0153). The reading is
//! `brain_core::practice`; this shapes it. The ops are built by
//! [`super::life::life_op`]'s `skill` and `practised` kinds.

use super::{at, encode};
use brain_core::practice::{self, Standing};
use brain_core::session::Session;
use serde::Serialize;

/// Every skill on the list, with its hours, heat, level, achievements and
/// calendar, as of `now_ms`.
pub fn practice_with(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    let read = practice::read(session.life(), at(now_ms), utc_offset_minutes);
    encode(&PracticeDto {
        skills: read.skills.iter().map(|s| skill_dto(s, session)).collect(),
        first_day: read.first_day,
        calendar: read.calendar,
        week_minutes: read.week_minutes,
    })
}

fn skill_dto(s: &Standing, session: &Session) -> SkillDto {
    SkillDto {
        skill: s.skill.as_str().to_owned(),
        name: s.name.clone(),
        minutes: s.minutes,
        target_hours: s.target_hours,
        level: s.level.word(),
        next_level: s
            .next_level
            .map(|(level, minutes)| NextDto { level: level.word(), minutes }),
        heat: s.heat.word(),
        week_minutes: s.week_minutes,
        week_days: s.week_days,
        per_week: s.per_week,
        session_minutes: s.session_minutes,
        last_ms: s.last.map(|t| t.as_millis()),
        next: s.next.clone(),
        pace: s.pace.clone(),
        achievements: s
            .achievements
            .iter()
            .map(|(a, at)| AchievementDto { name: a.word(), at_ms: at.as_millis() })
            .collect(),
        calendar: s.calendar.clone(),
        journal: s
            .journal
            .iter()
            .map(|e| EntryDto {
                at_ms: e.at.as_millis(),
                minutes: e.minutes,
                focus: e.focus.clone(),
                next: e.next.clone(),
                lesson: e.lesson.as_ref().map(|c| c.as_str().to_owned()),
                lesson_title: e
                    .lesson
                    .as_ref()
                    .and_then(|c| session.library().item(c))
                    .map(|item| item.title.clone()),
            })
            .collect(),
    }
}

/// One session in a skill's journal (ADR-0159), with the counted lesson's
/// own title when it is still kept.
#[derive(Serialize)]
struct EntryDto {
    at_ms: i64,
    minutes: u16,
    focus: Option<String>,
    next: Option<String>,
    lesson: Option<String>,
    lesson_title: Option<String>,
}

#[derive(Serialize)]
struct PracticeDto {
    skills: Vec<SkillDto>,
    /// The local day number the calendars begin on, a Monday.
    first_day: i64,
    /// Minutes on each day across every skill, oldest first.
    calendar: Vec<u32>,
    week_minutes: u64,
}

#[derive(Serialize)]
struct SkillDto {
    skill: String,
    name: String,
    minutes: u64,
    target_hours: u32,
    level: &'static str,
    next_level: Option<NextDto>,
    heat: &'static str,
    week_minutes: u64,
    week_days: u32,
    per_week: u8,
    session_minutes: u16,
    last_ms: Option<i64>,
    /// What the last session said to work on next.
    next: Option<String>,
    pace: Option<String>,
    achievements: Vec<AchievementDto>,
    calendar: Vec<u32>,
    journal: Vec<EntryDto>,
}

#[derive(Serialize)]
struct NextDto {
    level: &'static str,
    /// Minutes still to go.
    minutes: u64,
}

#[derive(Serialize)]
struct AchievementDto {
    name: &'static str,
    at_ms: i64,
}

/// The reader's goals this week (ADR-0167): `[{goal, title, unit (minutes |
/// sessions | days | times), toward (skill | exercise | study | own), skill,
/// by_ms, own, per_week, done, weeks: [four full weeks,
/// oldest first], suggested, said, check_in, weeks_left}]`. Read-only.
pub fn goals_with(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    encode(
        &session
            .goals(at(now_ms), utc_offset_minutes)
            .into_iter()
            .map(|g| GoalDto {
                goal: g.goal.as_str().to_owned(),
                title: g.title,
                unit: g.unit.word(),
                toward: match &g.toward {
                    brain_core::op::GoalToward::Skill { .. } => "skill",
                    brain_core::op::GoalToward::Exercise => "exercise",
                    brain_core::op::GoalToward::Study => "study",
                    brain_core::op::GoalToward::Own => "own",
                },
                skill: match &g.toward {
                    brain_core::op::GoalToward::Skill { skill } => {
                        Some(skill.as_str().to_owned())
                    }
                    _ => None,
                },
                by_ms: g.by.map(|t| t.as_millis()),
                own: g.own,
                per_week: g.per_week,
                done: g.done,
                weeks: g.weeks,
                suggested: g.suggested,
                said: g.said,
                check_in: g.check_in,
                weeks_left: g.weeks_left,
            })
            .collect::<Vec<_>>(),
    )
}

/// This week's spending (ADR-0168): `{currency, total, total_said,
/// last_week, by_kind: [{kind, minor, said}], days: [seven, Monday first],
/// budget, budget_said, left, said, lines, recent: [{id, at_ms, minor,
/// currency, amount, on, kind}]}`. Every amount comes written as well as
/// counted, so a surface never formats money itself (I-9). Read-only.
pub fn spending_with(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    let week = session.spending(at(now_ms), utc_offset_minutes);
    let say = |m: u64| brain_core::money::money(m, &week.currency);
    encode(&SpendingDto {
        total_said: say(week.total),
        budget_said: week.budget.map(say),
        by_kind: week
            .by_kind
            .iter()
            .map(|(k, m)| KindDto { kind: k.word(), minor: *m, said: say(*m) })
            .collect(),
        recent: week
            .recent
            .iter()
            .map(|s| SpendDto {
                id: s.id.as_str().to_owned(),
                at_ms: s.at.as_millis(),
                minor: s.minor,
                currency: s.currency.clone(),
                amount: brain_core::money::money(u64::from(s.minor), &s.currency),
                on: s.on.clone(),
                kind: s.kind.word(),
            })
            .collect(),
        total: week.total,
        last_week: week.last_week,
        days: week.days,
        budget: week.budget,
        left: week.left,
        said: week.said.clone(),
        lines: week.lines.clone(),
        currency: week.currency.clone(),
    })
}

/// A letter from Saekhi about a month (ADR-0170): `{month, so_far,
/// opening, lines, closing, signed, empty}`. `this_month` asks for the month
/// so far; otherwise the last whole month. Every sentence is the core's.
/// Read-only.
pub fn letter_with(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    this_month: bool,
) -> Result<String, String> {
    let which = if this_month {
        brain_core::letter::Month::This
    } else {
        brain_core::letter::Month::Last
    };
    let letter = session.letter(at(now_ms), utc_offset_minutes, which);
    encode(&LetterDto {
        month: letter.month,
        so_far: letter.so_far,
        opening: letter.opening,
        lines: letter.lines,
        closing: letter.closing,
        signed: letter.signed,
        empty: letter.empty,
    })
}

/// Food and water (ADR-0171): `{today: {glasses, goal, meals: [{meal, ate:
/// true|false|null}], said}, week: {glasses: [7, Monday first], water_days,
/// per_day, skipped: [3], eaten: [3], said, lines}}`. Read-only.
pub fn health_with(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    let (today, week) = session.health(at(now_ms), utc_offset_minutes);
    encode(&serde_json::json!({
        "today": {
            "glasses": today.glasses,
            "goal": today.goal,
            "meals": today.meals.iter().map(|(meal, ate)| serde_json::json!({
                "meal": meal.word(),
                "ate": ate,
            })).collect::<Vec<_>>(),
            "said": today.said,
        },
        "week": {
            "glasses": week.glasses,
            "water_days": week.water_days,
            "per_day": week.per_day,
            "skipped": week.skipped,
            "eaten": week.eaten,
            "said": week.said,
            "lines": week.lines,
        },
    }))
}

#[derive(Serialize)]
struct LetterDto {
    month: String,
    so_far: bool,
    opening: String,
    lines: Vec<String>,
    closing: String,
    signed: String,
    empty: bool,
}

#[derive(Serialize)]
struct SpendingDto {
    currency: String,
    total: u64,
    total_said: String,
    last_week: u64,
    by_kind: Vec<KindDto>,
    days: [u64; 7],
    budget: Option<u64>,
    budget_said: Option<String>,
    left: Option<i64>,
    said: String,
    lines: Vec<String>,
    recent: Vec<SpendDto>,
}

#[derive(Serialize)]
struct KindDto {
    kind: &'static str,
    minor: u64,
    said: String,
}

#[derive(Serialize)]
struct SpendDto {
    id: String,
    at_ms: i64,
    minor: u32,
    currency: String,
    amount: String,
    on: String,
    kind: &'static str,
}

#[derive(Serialize)]
struct GoalDto {
    goal: String,
    title: String,
    unit: &'static str,
    toward: &'static str,
    skill: Option<String>,
    by_ms: Option<i64>,
    own: bool,
    per_week: u32,
    done: u32,
    weeks: Vec<u32>,
    suggested: Option<u32>,
    said: String,
    check_in: Option<String>,
    weeks_left: Option<u32>,
}

#[cfg(test)]
mod tests {
    use super::super::life::life_op;
    use super::*;
    use brain_core::op::PendingOp;
    use serde_json::Value;

    #[test]
    fn a_skill_and_its_sessions_come_back_shaped_for_a_surface() {
        // Friday 6 November 2026, about 10:00 in India.
        let now = 1_793_939_400_000.0;
        let mut session = Session::new();
        for (n, (kind, fields, at)) in [
            ("skill", r#"{"skill":"guitar","name":"Guitar","target_hours":0,"per_week":4,"minutes":45}"#, now - 86_400_000.0 * 3.0),
            ("practised", r#"{"skill":"guitar","minutes":70,"focus":"barre chords","next":"F major"}"#, now - 3_600_000.0),
        ]
        .into_iter()
        .enumerate()
        {
            let json = life_op(&format!("op-{n}"), at, kind, fields).unwrap();
            let op: PendingOp = serde_json::from_str(&json).unwrap();
            session.record(op).unwrap();
        }
        let raw = practice_with(&session, now, 330).unwrap();
        println!("PRACTICE_JSON={raw}");
        let v: Value = serde_json::from_str(&raw).unwrap();
        let g = &v["skills"][0];
        assert_eq!(g["name"], "Guitar");
        assert_eq!(g["minutes"], 70);
        assert_eq!(g["target_hours"], 10_000);
        assert_eq!(g["level"], "Beginner");
        // Seventy minutes is only cool by the sum, but it was today.
        assert_eq!(g["heat"], "warm");
        assert_eq!(g["next_level"]["level"], "Apprentice");
        assert_eq!(g["next"], "F major");
        assert_eq!(g["achievements"][0]["name"], "First session");
        assert_eq!(v["calendar"].as_array().unwrap().len(), 182);
        assert_eq!(v["week_minutes"], 70);
        // The session is the skill's journal (ADR-0159).
        assert_eq!(g["journal"][0]["focus"], "barre chords");
        assert_eq!(g["journal"][0]["next"], "F major");
        assert_eq!(g["journal"][0]["minutes"], 70);
    }

    #[test]
    fn a_session_with_no_minutes_or_a_skill_with_no_name_is_refused() {
        assert!(life_op("a", 0.0, "practised", r#"{"skill":"guitar","minutes":0}"#).is_err());
        assert!(life_op(
            "b",
            0.0,
            "skill",
            r#"{"skill":"g","name":" ","per_week":1,"minutes":1}"#
        )
        .is_err());
    }

    #[test]
    fn a_goal_is_set_counted_and_ticked_through_the_wire() {
        let mut session = Session::new();
        let mut write = |n: usize, kind: &str, fields: &str, at_ms: f64| {
            let json =
                super::super::life::life_op(&format!("op-g{n}"), at_ms, kind, fields).unwrap();
            session
                .record(serde_json::from_str::<brain_core::op::PendingOp>(&json).unwrap())
                .unwrap();
        };
        let now = 1_793_775_600_000.0;
        write(
            0,
            "weekly_goal",
            r#"{"goal":"read","title":"Read 20 pages","toward":"own","per_week":4}"#,
            now - 60_000.0,
        );
        write(1, "weekly_goal_logged", r#"{"goal":"read"}"#, now - 30_000.0);
        let goals: serde_json::Value =
            serde_json::from_str(&goals_with(&session, now, 330).unwrap()).unwrap();
        assert_eq!(goals[0]["said"], "Read 20 pages: 1 of 4 times this week.");
        assert_eq!(goals[0]["unit"], "times");
        assert_eq!(goals[0]["own"], true);

        for bad in [
            r#"{"goal":"g","title":"","toward":"own","per_week":3}"#,
            r#"{"goal":"g","title":"Run","toward":"flying","per_week":3}"#,
            r#"{"goal":"g","title":"Run","toward":"own","per_week":0}"#,
        ] {
            assert!(
                super::super::life::life_op("op-x", now, "weekly_goal", bad).is_err(),
                "{bad}"
            );
        }
    }

    #[test]
    fn spending_is_logged_taken_back_and_added_up_through_the_wire() {
        let mut session = Session::new();
        let mut write = |id: &str, kind: &str, fields: &str, at_ms: f64| {
            let json = super::super::life::life_op(id, at_ms, kind, fields).unwrap();
            session
                .record(serde_json::from_str::<brain_core::op::PendingOp>(&json).unwrap())
                .unwrap();
        };
        let now = 1_793_775_600_000.0;
        write("op-b", "spend_budget", r#"{"minor":150000,"currency":"inr"}"#, now - 90_000.0);
        write(
            "op-s1",
            "spent",
            r#"{"minor":12000,"on":"Lunch at the canteen"}"#,
            now - 60_000.0,
        );
        write("op-s2", "spent", r#"{"minor":99900,"on":"typo"}"#, now - 50_000.0);
        write("op-d", "spend_dropped", r#"{"spent":"op-s2"}"#, now - 40_000.0);
        write(
            "op-s3",
            "spent",
            r#"{"minor":4000,"on":"auto","kind":"travel"}"#,
            now - 30_000.0,
        );
        let week: serde_json::Value =
            serde_json::from_str(&spending_with(&session, now, 330).unwrap()).unwrap();
        assert_eq!(week["said"], "₹160 of ₹1,500 this week. ₹1,340 left.");
        assert_eq!(week["total_said"], "₹160");
        assert_eq!(week["by_kind"][0]["kind"], "food", "read from the words");
        assert_eq!(week["recent"].as_array().unwrap().len(), 2);
        assert_eq!(week["recent"][0]["amount"], "₹40");

        for (kind, bad) in [
            ("spent", r#"{"minor":0,"on":"tea"}"#),
            ("spent", r#"{"minor":100,"on":"tea","kind":"rockets"}"#),
            ("spent", r#"{"minor":100,"on":"tea","currency":"rupees"}"#),
            ("spend_dropped", r#"{}"#),
        ] {
            assert!(super::super::life::life_op("op-x", now, kind, bad).is_err(), "{bad}");
        }
    }

    #[test]
    fn a_letter_comes_through_the_wire() {
        let mut session = Session::new();
        let json = super::super::life::life_op(
            "op-s",
            1_700_000_000_000.0,
            "spent",
            r#"{"minor":25000,"on":"books"}"#,
        )
        .unwrap();
        session
            .record(serde_json::from_str::<brain_core::op::PendingOp>(&json).unwrap())
            .unwrap();
        // 1_700_000_000_000 is 14 Nov 2023; a fortnight later is still November.
        let now = 1_700_000_000_000.0 + 14.0 * 86_400_000.0;
        let letter: serde_json::Value =
            serde_json::from_str(&letter_with(&session, now, 330, true).unwrap()).unwrap();
        assert_eq!(letter["month"], "November");
        assert_eq!(letter["so_far"], true);
        assert_eq!(letter["lines"][0], "You logged ₹250 of spending, most of it on study.");
        assert_eq!(letter["signed"], "Saekhi");
        let last: serde_json::Value =
            serde_json::from_str(&letter_with(&session, now, 330, false).unwrap()).unwrap();
        assert_eq!(last["month"], "October");
        assert_eq!(last["empty"], true);
    }

    #[test]
    fn food_and_water_are_logged_and_told_through_the_wire() {
        let mut session = Session::new();
        let mut write = |id: &str, kind: &str, fields: &str, at_ms: f64| {
            let json = super::super::life::life_op(id, at_ms, kind, fields).unwrap();
            session
                .record(serde_json::from_str::<brain_core::op::PendingOp>(&json).unwrap())
                .unwrap();
        };
        let now = 1_793_775_600_000.0;
        write("op-w1", "water", r#"{"glasses":3}"#, now - 60_000.0);
        write("op-w2", "water", r#"{"glasses":-1}"#, now - 50_000.0);
        write("op-m", "meal", r#"{"meal":"lunch","ate":true}"#, now - 40_000.0);
        write("op-g", "water_goal", r#"{"glasses":8}"#, now - 30_000.0);
        let told: serde_json::Value =
            serde_json::from_str(&health_with(&session, now, 330).unwrap()).unwrap();
        assert_eq!(told["today"]["said"], "2 of 8 glasses of water today. Lunch eaten.");
        assert_eq!(told["today"]["meals"][1]["ate"], true);
        assert_eq!(told["today"]["meals"][0]["ate"], serde_json::Value::Null);
        for (kind, bad) in [
            ("water", r#"{"glasses":0}"#),
            ("water", r#"{"glasses":99}"#),
            ("meal", r#"{"meal":"brunch","ate":true}"#),
            ("water_goal", r#"{"glasses":200}"#),
        ] {
            assert!(super::super::life::life_op("op-x", now, kind, bad).is_err(), "{bad}");
        }
    }
}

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
}

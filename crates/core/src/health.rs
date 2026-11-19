//! Food and water, logged by the reader (ADR-0171, plan step M45,
//! `dec-health-four`).
//!
//! Sleep, movement, the phone and mood already shape the day; this adds the
//! last of the four a hostel day runs on: water, and whether the meals were
//! eaten. Only what the reader taps or says is recorded - nothing is read
//! from a device - and **nothing is said about a condition**: no number of
//! glasses is the right one unless the reader sets it, and a skipped meal is
//! a fact, never a diagnosis.
//!
//! Habits the reader picks are goals of their own (ADR-0167): *"meditate,
//! 7 times a week"* is already counted there, so there is no second way to
//! keep one here.
//!
//! Every word is the core's (I-9).

use crate::butler::{local_day, weekday_of};
use crate::op::Meal;
use crate::projection::life::Life;
use crate::time::Now;

/// Something said about food or water, before it is written.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Heard {
    /// Glasses of water drunk.
    Water(i8),
    /// A meal eaten (true) or skipped (false).
    Meal(Meal, bool),
}

/// Words that open a question, which is never a log.
const ASKING: &[&str] = &[
    "how", "what", "whats", "did", "do", "does", "when", "where", "is", "am", "should", "can",
];

const ATE: &[&str] = &["had", "ate", "eaten", "finished", "done", "having", "got"];
const SKIPPED: &[&str] = &["skipped", "skip", "missed", "no", "didnt", "without", "skipping"];
const DRANK: &[&str] = &["drank", "drink", "drunk", "had", "finished", "log", "add", "another"];

const NUMBERS: &[(&str, i8)] = &[
    ("a", 1),
    ("an", 1),
    ("one", 1),
    ("two", 2),
    ("three", 3),
    ("four", 4),
    ("five", 5),
    ("six", 6),
    ("seven", 7),
    ("eight", 8),
];

/// Reads `text` as food or water logged, or `None`.
pub fn heard(text: &str) -> Option<Heard> {
    let lower = text.trim().to_lowercase();
    if lower.is_empty() || lower.contains('?') {
        return None;
    }
    let words: Vec<String> = lower
        .split(|c: char| !c.is_alphanumeric())
        .filter(|w| !w.is_empty())
        .map(str::to_owned)
        .collect();
    if words.is_empty() || words.len() > 9 || ASKING.contains(&words[0].as_str()) {
        return None;
    }
    let has = |w: &str| words.iter().any(|x| x == w);
    let any = |list: &[&str]| list.iter().any(|w| has(w));

    // Water: "drank 2 glasses of water", "had water", "a litre of water".
    if has("water") && words[0] != "water" {
        let unit_at = words.iter().position(|w| {
            matches!(
                w.as_str(),
                "glass"
                    | "glasses"
                    | "bottle"
                    | "bottles"
                    | "litre"
                    | "liter"
                    | "litres"
                    | "liters"
            )
        });
        let count = unit_at.and_then(|i| i.checked_sub(1)).and_then(|i| {
            let w = words[i].as_str();
            w.parse::<i8>()
                .ok()
                .or_else(|| NUMBERS.iter().find(|(n, _)| *n == w).map(|(_, v)| *v))
        });
        let per = match unit_at.map(|i| words[i].as_str()) {
            Some("bottle" | "bottles") => 2,
            Some("litre" | "liter" | "litres" | "liters") => 4,
            _ => 1,
        };
        if count.is_some() || any(DRANK) {
            let glasses = count.unwrap_or(1).clamp(1, 12).saturating_mul(per).min(20);
            return Some(Heard::Water(glasses));
        }
        return None;
    }

    // A meal: "had lunch", "skipped breakfast", "no dinner today".
    let meal = if has("breakfast") {
        Meal::Breakfast
    } else if has("lunch") {
        Meal::Lunch
    } else if has("dinner") || has("supper") {
        Meal::Dinner
    } else {
        return None;
    };
    if any(SKIPPED) {
        Some(Heard::Meal(meal, false))
    } else if any(ATE) {
        Some(Heard::Meal(meal, true))
    } else {
        None
    }
}

/// Today's food and water.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Today {
    /// Glasses today.
    pub glasses: u32,
    /// Glasses a day the reader means to drink; 0 is none.
    pub goal: u32,
    /// Each meal, and whether it was eaten, skipped, or not logged.
    pub meals: Vec<(Meal, Option<bool>)>,
    /// Today in a sentence.
    pub said: String,
}

/// The week's food and water, Monday to today.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Week {
    /// Glasses each day, Monday first; days ahead are 0.
    pub glasses: [u32; 7],
    /// Days with any water logged.
    pub water_days: u32,
    /// Glasses a day, on the days logged, rounded.
    pub per_day: u32,
    /// Days each meal was skipped, in the order of a day.
    pub skipped: [u32; 3],
    /// Days each meal was eaten.
    pub eaten: [u32; 3],
    /// The week in a sentence.
    pub said: String,
    /// A few lines under it.
    pub lines: Vec<String>,
}

fn glasses_word(n: u32) -> &'static str {
    if n == 1 {
        "glass"
    } else {
        "glasses"
    }
}

/// Glasses on one local day.
fn glasses_on(life: &Life, day: i64, offset: i16) -> u32 {
    let sum: i32 = life
        .water()
        .iter()
        .filter(|(at, _)| local_day(*at, offset) == day)
        .map(|(_, g)| i32::from(*g))
        .sum();
    u32::try_from(sum.max(0)).unwrap_or(0)
}

/// Each meal on one local day: the latest log for it stands.
fn meals_on(life: &Life, day: i64, offset: i16) -> [Option<bool>; 3] {
    let mut out = [None; 3];
    for (at, meal, ate) in life.meals() {
        if local_day(*at, offset) == day {
            let i = Meal::ALL.iter().position(|m| m == meal).unwrap_or(0);
            out[i] = Some(*ate);
        }
    }
    out
}

/// Joins words as a reader says them: `a`, `a and b`, `a, b and c`.
fn and(items: &[&str]) -> String {
    match items {
        [] => String::new(),
        [one] => (*one).to_owned(),
        [rest @ .., last] => format!("{} and {last}", rest.join(", ")),
    }
}

fn capital(s: &str) -> String {
    let mut c = s.chars();
    c.next().map_or_else(String::new, |f| f.to_uppercase().collect::<String>() + c.as_str())
}

/// Today's food and water.
pub fn today(life: &Life, now: Now, offset: i16) -> Today {
    let day = local_day(now.instant(), offset);
    let glasses = glasses_on(life, day, offset);
    let goal = u32::from(life.water_goal());
    let meals = meals_on(life, day, offset);
    let eaten: Vec<&str> = Meal::ALL
        .iter()
        .zip(meals)
        .filter(|(_, m)| *m == Some(true))
        .map(|(m, _)| m.word())
        .collect();
    let skipped: Vec<&str> = Meal::ALL
        .iter()
        .zip(meals)
        .filter(|(_, m)| *m == Some(false))
        .map(|(m, _)| m.word())
        .collect();
    let mut parts: Vec<String> = Vec::new();
    if glasses > 0 || goal > 0 {
        parts.push(if goal > 0 {
            format!("{glasses} of {goal} glasses of water today.")
        } else {
            format!("{glasses} {} of water today.", glasses_word(glasses))
        });
    }
    if !eaten.is_empty() {
        parts.push(format!("{} eaten.", capital(&and(&eaten))));
    }
    if !skipped.is_empty() {
        parts.push(format!("{} skipped.", capital(&and(&skipped))));
    }
    let said =
        if parts.is_empty() { "Nothing logged yet today.".to_owned() } else { parts.join(" ") };
    Today { glasses, goal, meals: Meal::ALL.iter().copied().zip(meals).collect(), said }
}

/// The week's food and water, Monday to today.
pub fn week(life: &Life, now: Now, offset: i16) -> Week {
    let today = local_day(now.instant(), offset);
    let monday = today - weekday_of(today) as i64;
    let mut glasses = [0u32; 7];
    let mut skipped = [0u32; 3];
    let mut eaten = [0u32; 3];
    for (i, day) in (monday..=today).enumerate() {
        glasses[i] = glasses_on(life, day, offset);
        for (m, state) in meals_on(life, day, offset).into_iter().enumerate() {
            match state {
                Some(true) => eaten[m] += 1,
                Some(false) => skipped[m] += 1,
                None => {}
            }
        }
    }
    let water_days = glasses.iter().filter(|g| **g > 0).count() as u32;
    let per_day = if water_days == 0 {
        0
    } else {
        (f64::from(glasses.iter().sum::<u32>()) / f64::from(water_days)).round() as u32
    };
    let mut lines = Vec::new();
    if water_days > 0 {
        let days =
            if water_days == 1 { "1 day".to_owned() } else { format!("{water_days} days") };
        let mut line =
            format!("Water on {days}, about {per_day} {} a day.", glasses_word(per_day));
        let goal = u32::from(life.water_goal());
        if goal > 0 {
            line = format!(
                "Water on {days}, about {per_day} {} a day, of the {goal} you set.",
                glasses_word(per_day)
            );
        }
        lines.push(line);
    }
    for (m, meal) in Meal::ALL.iter().enumerate() {
        match skipped[m] {
            0 => {}
            1 => lines.push(format!("{} skipped on 1 day.", capital(meal.word()))),
            n => lines.push(format!("{} skipped on {n} days.", capital(meal.word()))),
        }
    }
    let logged_meals = eaten.iter().sum::<u32>() + skipped.iter().sum::<u32>();
    if logged_meals > 0 && skipped.iter().all(|s| *s == 0) {
        lines.push("Every meal you logged was eaten.".to_owned());
    }
    let said = lines
        .first()
        .cloned()
        .unwrap_or_else(|| "No food or water logged this week.".to_owned());
    Week { glasses, water_days, per_day, skipped, eaten, said, lines }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::{Op, OpKind, PendingOp};
    use crate::projection::Projection;
    use crate::time::Timestamp;

    const DAY: i64 = 86_400_000;
    // A Wednesday (day 20404 since 1970).
    const TODAY: i64 = 20_404;

    fn at(day: i64, hour: i64) -> Timestamp {
        Timestamp::from_millis(day * DAY + hour * 3_600_000)
    }

    fn op(n: usize, when: Timestamp, kind: OpKind) -> Op {
        PendingOp::new(OpId::new(format!("op-{n}")), when, kind).commit(Seq::new(n as u64 + 1))
    }

    #[test]
    fn food_and_water_are_heard_the_ways_people_say_them() {
        assert_eq!(heard("drank 2 glasses of water"), Some(Heard::Water(2)));
        assert_eq!(heard("had water"), Some(Heard::Water(1)));
        assert_eq!(heard("a glass of water"), Some(Heard::Water(1)));
        assert_eq!(heard("finished a bottle of water"), Some(Heard::Water(2)));
        assert_eq!(heard("drank a litre of water"), Some(Heard::Water(4)));
        assert_eq!(heard("three glasses of water"), Some(Heard::Water(3)));
        assert_eq!(heard("had lunch"), Some(Heard::Meal(Meal::Lunch, true)));
        assert_eq!(heard("ate breakfast"), Some(Heard::Meal(Meal::Breakfast, true)));
        assert_eq!(heard("skipped breakfast"), Some(Heard::Meal(Meal::Breakfast, false)));
        assert_eq!(heard("no dinner today"), Some(Heard::Meal(Meal::Dinner, false)));
        assert_eq!(heard("had lunch with Riya"), Some(Heard::Meal(Meal::Lunch, true)));
    }

    #[test]
    fn questions_plans_and_plants_are_not_logs() {
        assert_eq!(heard("how much water did I drink"), None);
        assert_eq!(heard("did I have lunch?"), None);
        assert_eq!(heard("water the plants"), None);
        assert_eq!(heard("lunch"), None);
        assert_eq!(heard("water"), None);
        assert_eq!(heard("buy water bottles tomorrow"), None, "no drinking word, no count");
        assert_eq!(heard("move lunch meeting to 3"), None);
    }

    #[test]
    fn today_is_said_from_the_taps_and_a_glass_taken_back_counts() {
        let mut life = Life::default();
        assert_eq!(today(&life, Now::at(at(TODAY, 12)), 0).said, "Nothing logged yet today.");
        life.apply(&op(0, at(TODAY, 8), OpKind::WaterLogged { glasses: 2 }));
        life.apply(&op(1, at(TODAY, 9), OpKind::WaterLogged { glasses: 2 }));
        life.apply(&op(2, at(TODAY, 9), OpKind::WaterLogged { glasses: -1 }));
        life.apply(&op(
            3,
            at(TODAY, 8),
            OpKind::MealLogged { meal: Meal::Breakfast, ate: false },
        ));
        life.apply(&op(4, at(TODAY, 13), OpKind::MealLogged { meal: Meal::Lunch, ate: true }));
        let t = today(&life, Now::at(at(TODAY, 14)), 0);
        assert_eq!(t.glasses, 3);
        assert_eq!(t.said, "3 glasses of water today. Lunch eaten. Breakfast skipped.");
        // Changing a meal is a new log; the latest stands.
        life.apply(&op(
            5,
            at(TODAY, 10),
            OpKind::MealLogged { meal: Meal::Breakfast, ate: true },
        ));
        life.apply(&op(6, at(TODAY, 10), OpKind::WaterGoalSet { glasses: 8 }));
        assert_eq!(
            today(&life, Now::at(at(TODAY, 14)), 0).said,
            "3 of 8 glasses of water today. Breakfast and lunch eaten."
        );
        // Taking back more than was drunk is zero, never below.
        life.apply(&op(7, at(TODAY, 15), OpKind::WaterLogged { glasses: -9 }));
        assert_eq!(today(&life, Now::at(at(TODAY, 16)), 0).glasses, 0);
    }

    #[test]
    fn the_week_says_plain_facts_and_no_advice() {
        let monday = TODAY - 2;
        let mut life = Life::default();
        life.apply(&op(0, at(monday, 9), OpKind::WaterLogged { glasses: 6 }));
        life.apply(&op(1, at(monday + 1, 9), OpKind::WaterLogged { glasses: 4 }));
        life.apply(&op(
            2,
            at(monday, 8),
            OpKind::MealLogged { meal: Meal::Breakfast, ate: false },
        ));
        life.apply(&op(
            3,
            at(TODAY, 8),
            OpKind::MealLogged { meal: Meal::Breakfast, ate: false },
        ));
        life.apply(&op(4, at(TODAY, 13), OpKind::MealLogged { meal: Meal::Lunch, ate: true }));
        // Last week is not this week.
        life.apply(&op(5, at(monday - 1, 9), OpKind::WaterLogged { glasses: 9 }));
        let w = week(&life, Now::at(at(TODAY, 20)), 0);
        assert_eq!(w.glasses[..3], [6, 4, 0]);
        assert_eq!(w.water_days, 2);
        assert_eq!(w.per_day, 5);
        assert_eq!(
            w.lines,
            vec![
                "Water on 2 days, about 5 glasses a day.".to_owned(),
                "Breakfast skipped on 2 days.".to_owned(),
            ]
        );
        assert_eq!(
            week(&Life::default(), Now::at(at(TODAY, 20)), 0).said,
            "No food or water logged this week."
        );
    }
}

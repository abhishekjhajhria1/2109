//! What is waiting on the reader today (ADR-0068).
//!
//! The Plan answers "what should I do with the next twenty minutes" and leaves
//! out anything that does not fit. This answers the other question - the one
//! somebody has when they sit down, or when the phone has just handed the
//! browser everything it knew: *what is on me today?*
//!
//! Five kinds of thing, in the order Today already argues for: what is being
//! lost, then what was asked for, then what the reader said they would do
//! (ADR-0103), then what is due, then what has waited.
//!
//! A Query, not a projection. It needs the clock and the reader's offset to know
//! where today ends, and neither may reach `apply` (I-4).

use crate::ids::{CaptureId, ConceptId, TaskId};
use crate::op::TriageState;
use crate::projection::library::{Item, Library};
use crate::projection::tasks::Task;
use crate::time::{Now, Timestamp};

const DAY_MS: i64 = 86_400_000;

/// How long a save waits before it counts as waiting a while: a week.
///
/// "Later", said on a Monday, usually means this week. A save still in the
/// inbox the following Monday is the first point at which it has plainly been
/// left rather than scheduled - and anything shorter would call yesterday's
/// saves neglected, which is an accusation the data cannot support.
pub const WAITED_A_WHILE_DAYS: i64 = 7;

/// At most this many long-waiting saves are named.
///
/// The Plan's reasoning: twenty neglected saves in a list are a reproach, not a
/// choice. The rest are still counted, in [`ToDo::more_waiting`].
pub const WAITING_NAMED: usize = 3;

/// What a row on the list is.
///
/// Declared in the order the list is in, so the derived `Ord` is that order.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug)]
pub enum ToDoKind {
    /// Things the reader knew, measurably slipping. First, because it is the
    /// only thing on the list that gets worse by being left.
    Fading,
    /// Something the reader asked to come back to, later today or already past.
    Asked,
    /// Something the reader means to do, due or planned today or already past
    /// (ADR-0103). After what they asked to come back to, because a reminder
    /// on a saved thing is the older promise, and before the cards, because a
    /// card left waits a day and a deadline does not.
    Task,
    /// Cards due for review.
    Review,
    /// A save left in the inbox for a week or more, with no date on it.
    Waiting,
}

/// One row.
#[derive(Clone, PartialEq, Debug)]
pub struct ToDoItem {
    /// What it is.
    pub kind: ToDoKind,
    /// The row's first line: a capture's title, or a count said as a sentence.
    pub title: String,
    /// The row's second line: why it is on the list, already worded.
    pub said: String,
    /// The capture it is about, for `Asked` and `Waiting`.
    pub capture: Option<CaptureId>,
    /// The task it is, for `Task`.
    pub task: Option<TaskId>,
    /// The concept closest to gone, for `Fading`.
    pub concept: Option<ConceptId>,
    /// Roughly how long, when that is known.
    pub minutes: Option<u32>,
    /// The instant it hangs on: the reminder for `Asked`, the deadline or the
    /// planned time for `Task`, the save for `Waiting`. A surface formats it;
    /// the core holds no locale.
    pub since: Option<Timestamp>,
    /// How many things this row stands for: cards, concepts, or one capture.
    pub count: usize,
}

/// The list.
#[derive(Clone, PartialEq, Debug, Default)]
pub struct ToDo {
    /// Rows, in list order.
    pub items: Vec<ToDoItem>,
    /// Saves that have waited a while beyond the ones named.
    pub more_waiting: usize,
}

impl ToDo {
    /// Whether there is nothing on the reader today.
    pub fn is_empty(&self) -> bool {
        self.items.is_empty()
    }

    /// One sentence for the whole list, sized for a notification.
    ///
    /// `None` when the list is empty. A day with nothing on it is said by
    /// saying nothing, not by a notification announcing that fact.
    pub fn said(&self) -> Option<String> {
        let count = |kind: ToDoKind| -> usize {
            self.items.iter().filter(|item| item.kind == kind).map(|item| item.count).sum()
        };

        let mut parts = Vec::new();
        let fading = count(ToDoKind::Fading);
        if fading > 0 {
            parts.push(several(
                fading,
                "thing you knew is fading",
                "things you knew are fading",
            ));
        }
        let asked = count(ToDoKind::Asked);
        if asked > 0 {
            parts.push(several(
                asked,
                "thing you asked to come back to",
                "things you asked to come back to",
            ));
        }
        let tasks = count(ToDoKind::Task);
        if tasks > 0 {
            parts.push(several(tasks, "thing to do", "things to do"));
        }
        let due = count(ToDoKind::Review);
        if due > 0 {
            parts.push(several(due, "card due", "cards due"));
        }
        let waiting = count(ToDoKind::Waiting) + self.more_waiting;
        if waiting > 0 {
            parts.push(several(
                waiting,
                "save waiting over a week",
                "saves waiting over a week",
            ));
        }

        let (last, rest) = parts.split_last()?;
        if rest.is_empty() {
            return Some(format!("Today: {last}."));
        }
        Some(format!("Today: {} and {last}.", rest.join(", ")))
    }
}

/// What the list is built from.
///
/// Gathered by `Session::to_do`, the only place that can see all of it at once.
pub struct Owed<'a> {
    /// Everything saved.
    pub library: &'a Library,
    /// Cards due, counted exactly as Today counts them.
    pub due_cards: usize,
    /// Roughly how long those take.
    pub review_minutes: u32,
    /// Slipping concepts, closest to gone first.
    pub fading: &'a [(ConceptId, f64)],
    /// Tasks not yet done, in [`crate::projection::Tasks::open`]'s order.
    pub tasks: &'a [&'a Task],
}

/// Builds the list.
pub fn to_do(owed: &Owed<'_>, now: Now, utc_offset_minutes: i16) -> ToDo {
    let now_ms = now.instant().as_millis();
    let offset_ms = i64::from(utc_offset_minutes) * 60_000;
    let local_day = |millis: i64| (millis + offset_ms).div_euclid(DAY_MS);
    let today = local_day(now_ms);
    let tomorrow_starts = (today + 1) * DAY_MS - offset_ms;

    let mut items = Vec::new();

    if let Some((worst, _)) = owed.fading.first() {
        let n = owed.fading.len();
        items.push(ToDoItem {
            kind: ToDoKind::Fading,
            title: if n == 1 {
                "One thing you knew is starting to fade".to_owned()
            } else {
                format!("{n} things you knew are starting to fade")
            },
            said: "Reviewing is what stops it".to_owned(),
            capture: None,
            task: None,
            concept: Some(worst.clone()),
            minutes: None,
            since: None,
            count: n,
        });
    }

    let open: Vec<&Item> = owed
        .library
        .in_state(TriageState::Inbox)
        .into_iter()
        .chain(owed.library.in_state(TriageState::Later))
        .collect();

    let mut asked: Vec<(&Item, Timestamp)> = open
        .iter()
        .filter_map(|item| item.remind_at.map(|at| (*item, at)))
        .filter(|(_, at)| at.as_millis() < tomorrow_starts)
        .collect();
    asked.sort_by(|a, b| a.1.cmp(&b.1).then_with(|| a.0.capture.cmp(&b.0.capture)));

    for (item, at) in asked {
        let days_ago = today - local_day(at.as_millis());
        let said = if days_ago <= 0 && at.as_millis() > now_ms {
            "Later today, as you asked".to_owned()
        } else if days_ago <= 0 {
            "You asked to come back to this today".to_owned()
        } else if days_ago == 1 {
            "You asked to come back to this yesterday".to_owned()
        } else {
            format!("You asked to come back to this {days_ago} days ago")
        };
        items.push(about(item, ToDoKind::Asked, said, at));
    }

    // A task is on today's list when the day it is due, or the day the
    // reader meant to do it, is today or already gone. Whichever comes first
    // is the instant it hangs on: a deadline on Friday planned for tonight is
    // tonight's.
    let mut doing: Vec<(&Task, Timestamp)> = owed
        .tasks
        .iter()
        .filter_map(|task| {
            let first = match (task.due, task.planned) {
                (Some(due), Some(planned)) => Some(due.min(planned)),
                (due, planned) => due.or(planned),
            }?;
            (first.as_millis() < tomorrow_starts).then_some((*task, first))
        })
        .collect();
    doing.sort_by(|a, b| a.1.cmp(&b.1).then_with(|| a.0.task.cmp(&b.0.task)));

    for (task, at) in doing {
        let days_ago = today - local_day(at.as_millis());
        let later = days_ago <= 0 && at.as_millis() > now_ms;
        let said = match (task.planned == Some(at), days_ago) {
            (true, _) if later => "Later today, as you planned".to_owned(),
            (true, d) if d <= 0 => "You meant to do this today".to_owned(),
            (true, 1) => "You meant to do this yesterday".to_owned(),
            (true, d) => format!("You meant to do this {d} days ago"),
            (false, _) if later => "Due today".to_owned(),
            (false, d) if d <= 0 => "Was due earlier today".to_owned(),
            (false, 1) => "Was due yesterday".to_owned(),
            (false, d) => format!("Was due {d} days ago"),
        };
        // A repeating task says how it comes round (ADR-0211): *Due today,
        // every month on the 1st*.
        let said = match task.repeats() {
            Some(repeats) => format!("{said}, {}", lower_first(&repeats)),
            None => said,
        };
        items.push(ToDoItem {
            kind: ToDoKind::Task,
            title: task.title.clone(),
            said,
            capture: None,
            task: Some(task.task.clone()),
            concept: task.concept.clone(),
            minutes: task.minutes.map(u32::from),
            since: Some(at),
            count: 1,
        });
    }

    if owed.due_cards > 0 {
        let n = owed.due_cards;
        items.push(ToDoItem {
            kind: ToDoKind::Review,
            title: if n == 1 {
                "One card is due".to_owned()
            } else {
                format!("{n} cards are due")
            },
            said: if owed.review_minutes <= 1 {
                "About a minute".to_owned()
            } else {
                format!("About {} minutes", owed.review_minutes)
            },
            capture: None,
            task: None,
            concept: None,
            minutes: Some(owed.review_minutes),
            since: None,
            count: n,
        });
    }

    let mut waiting: Vec<(&Item, i64)> = owed
        .library
        .in_state(TriageState::Inbox)
        .into_iter()
        .filter(|item| item.remind_at.is_none())
        .map(|item| (item, (now_ms - item.saved_at.as_millis()).div_euclid(DAY_MS)))
        .filter(|(_, days)| *days >= WAITED_A_WHILE_DAYS)
        .collect();
    waiting.sort_by(|a, b| {
        a.0.saved_at.cmp(&b.0.saved_at).then_with(|| a.0.capture.cmp(&b.0.capture))
    });

    let more_waiting = waiting.len().saturating_sub(WAITING_NAMED);
    for (item, days) in waiting.into_iter().take(WAITING_NAMED) {
        let said = format!("Saved {days} days ago, still in your inbox");
        items.push(about(item, ToDoKind::Waiting, said, item.saved_at));
    }

    ToDo { items, more_waiting }
}

/// A row about one capture.
/// Words that open a sentence, to follow a comma: *Every month* is *every
/// month*.
fn lower_first(words: &str) -> String {
    let mut chars = words.chars();
    chars.next().map_or_else(String::new, |c| c.to_lowercase().chain(chars).collect())
}

fn about(item: &Item, kind: ToDoKind, said: String, since: Timestamp) -> ToDoItem {
    ToDoItem {
        kind,
        title: if item.title.is_empty() { item.url.clone() } else { item.title.clone() },
        said,
        capture: Some(item.capture.clone()),
        task: None,
        concept: None,
        minutes: item.minutes(),
        since: Some(since),
        count: 1,
    }
}

/// "one card due", "14 cards due". One is a word, the rest are figures.
fn several(n: usize, one: &str, many: &str) -> String {
    if n == 1 {
        format!("one {one}")
    } else {
        format!("{n} {many}")
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::{CaptureKind, OpKind, PendingOp};
    use crate::projection::Projection;

    const HOUR: i64 = 3_600_000;

    /// India. A half-hour offset is where midnight arithmetic quietly goes wrong.
    const IST: i16 = 330;

    /// An instant written the way the reader would say it: day, hour, minute,
    /// on their own clock.
    fn local(day: i64, hour: i64, minute: i64) -> i64 {
        day * DAY_MS + hour * HOUR + minute * 60_000 - i64::from(IST) * 60_000
    }

    fn cap(n: u64) -> CaptureId {
        CaptureId::new(format!("cap-{n}"))
    }

    #[derive(Default)]
    struct Shelf {
        library: Library,
        next: u64,
    }

    impl Shelf {
        fn op(mut self, at_ms: i64, kind: OpKind) -> Self {
            self.next += 1;
            let op = PendingOp::new(
                OpId::new(format!("op-{}", self.next)),
                Timestamp::from_millis(at_ms),
                kind,
            )
            .commit(Seq::new(self.next));
            self.library.apply(&op);
            self
        }

        fn saved(self, n: u64, at_ms: i64) -> Self {
            self.op(
                at_ms,
                OpKind::CaptureSaved {
                    capture: cap(n),
                    url: format!("https://example.test/{n}"),
                    title: format!("Item {n}"),
                    kind: CaptureKind::Article,
                    content_hash: format!("hash-{n}"),
                    words: 880,
                    seconds: None,
                },
            )
        }

        fn remind(self, n: u64, at_ms: i64, for_ms: i64) -> Self {
            self.op(
                at_ms,
                OpKind::ReminderSet { capture: cap(n), at: Timestamp::from_millis(for_ms) },
            )
        }

        fn triage(self, n: u64, at_ms: i64, state: TriageState) -> Self {
            self.op(at_ms, OpKind::CaptureTriaged { capture: cap(n), state })
        }
    }

    fn list(library: &Library, now_ms: i64) -> ToDo {
        let owed = Owed { library, due_cards: 0, review_minutes: 0, fading: &[], tasks: &[] };
        to_do(&owed, Now::at(Timestamp::from_millis(now_ms)), IST)
    }

    fn captures(found: &ToDo) -> Vec<CaptureId> {
        found.items.iter().filter_map(|item| item.capture.clone()).collect()
    }

    #[test]
    fn a_reader_with_nothing_owed_is_told_nothing() {
        let shelf = Shelf::default().saved(1, local(20, 9, 0));
        let found = list(&shelf.library, local(20, 10, 0));

        assert!(found.is_empty(), "a save from this morning is not owed anything");
        assert_eq!(found.said(), None, "silence, not a notification about an empty list");
    }

    #[test]
    fn tonight_is_on_todays_list_and_tomorrow_morning_is_not() {
        let shelf = Shelf::default()
            .saved(1, local(20, 9, 0))
            .remind(1, local(20, 9, 1), local(20, 20, 0))
            .saved(2, local(20, 9, 0))
            .remind(2, local(20, 9, 1), local(21, 9, 0));

        let found = list(&shelf.library, local(20, 10, 0));

        assert_eq!(captures(&found), vec![cap(1)]);
        assert_eq!(found.items[0].said, "Later today, as you asked");
        assert_eq!(found.items[0].since, Some(Timestamp::from_millis(local(20, 20, 0))));
    }

    #[test]
    fn today_ends_at_the_readers_midnight_not_at_utcs() {
        // Half past eleven at night in India is six in the evening UTC, and half
        // past midnight is seven: one UTC day, two of the reader's.
        let shelf = Shelf::default()
            .saved(1, local(20, 9, 0))
            .remind(1, local(20, 9, 1), local(20, 23, 30))
            .saved(2, local(20, 9, 0))
            .remind(2, local(20, 9, 1), local(21, 0, 30));

        let found = list(&shelf.library, local(20, 10, 0));

        assert_eq!(captures(&found), vec![cap(1)]);
    }

    #[test]
    fn an_ask_already_past_stays_on_the_list_and_says_when_it_was_for() {
        let shelf = Shelf::default()
            .saved(1, local(15, 9, 0))
            .remind(1, local(15, 9, 1), local(19, 20, 0))
            .saved(2, local(15, 9, 0))
            .remind(2, local(15, 9, 1), local(17, 8, 0))
            .saved(3, local(15, 9, 0))
            .remind(3, local(15, 9, 1), local(20, 8, 0));

        let found = list(&shelf.library, local(20, 10, 0));

        assert_eq!(captures(&found), vec![cap(2), cap(1), cap(3)], "oldest ask first");
        let said: Vec<&str> = found.items.iter().map(|item| item.said.as_str()).collect();
        assert_eq!(
            said,
            vec![
                "You asked to come back to this 3 days ago",
                "You asked to come back to this yesterday",
                "You asked to come back to this today",
            ]
        );
    }

    #[test]
    fn a_capture_dealt_with_is_off_the_list_whatever_it_asked_for() {
        let shelf = Shelf::default()
            .saved(1, local(10, 9, 0))
            .remind(1, local(10, 9, 1), local(20, 8, 0))
            .triage(1, local(20, 9, 0), TriageState::Archived);

        assert!(list(&shelf.library, local(20, 10, 0)).is_empty());
    }

    #[test]
    fn a_save_waits_a_full_week_before_it_counts_as_waiting() {
        let shelf = Shelf::default()
            // Six days and twenty-three and a half hours.
            .saved(1, local(13, 10, 30))
            // Seven days and an hour.
            .saved(2, local(13, 9, 0));

        let found = list(&shelf.library, local(20, 10, 0));

        assert_eq!(captures(&found), vec![cap(2)]);
        assert_eq!(found.items[0].kind, ToDoKind::Waiting);
        assert_eq!(found.items[0].said, "Saved 7 days ago, still in your inbox");
    }

    #[test]
    fn only_the_three_longest_waiting_are_named_and_the_rest_still_count() {
        let mut shelf = Shelf::default();
        for n in [4, 2, 5, 1, 3] {
            shelf = shelf.saved(n, local(n as i64, 9, 0));
        }

        let found = list(&shelf.library, local(30, 10, 0));

        assert_eq!(captures(&found), vec![cap(1), cap(2), cap(3)], "longest waiting first");
        assert_eq!(found.more_waiting, 2);
        assert_eq!(found.said().as_deref(), Some("Today: 5 saves waiting over a week."));
    }

    #[test]
    fn a_save_with_a_date_or_a_decision_is_not_left_waiting() {
        let shelf = Shelf::default()
            // Given a date well after today.
            .saved(1, local(1, 9, 0))
            .remind(1, local(1, 9, 1), local(25, 9, 0))
            // Deliberately put off.
            .saved(2, local(1, 9, 0))
            .triage(2, local(1, 9, 5), TriageState::Later);

        assert!(list(&shelf.library, local(20, 10, 0)).is_empty());
    }

    #[test]
    fn the_list_leads_with_what_is_being_lost_and_the_summary_counts_every_row() {
        let shelf = Shelf::default().saved(1, local(1, 9, 0)).saved(2, local(20, 8, 0)).remind(
            2,
            local(20, 8, 1),
            local(20, 9, 0),
        );
        let fading = [(ConceptId::new("ratio"), 0.6), (ConceptId::new("speed"), 0.7)];
        let owed = Owed {
            library: &shelf.library,
            due_cards: 14,
            review_minutes: 7,
            fading: &fading,
            tasks: &[],
        };

        let found = to_do(&owed, Now::at(Timestamp::from_millis(local(20, 10, 0))), IST);

        let kinds: Vec<ToDoKind> = found.items.iter().map(|item| item.kind).collect();
        assert_eq!(
            kinds,
            vec![ToDoKind::Fading, ToDoKind::Asked, ToDoKind::Review, ToDoKind::Waiting]
        );
        assert!(
            kinds.windows(2).all(|pair| pair[0] <= pair[1]),
            "the enum order is the list order"
        );

        assert_eq!(
            found.items[0].concept,
            Some(ConceptId::new("ratio")),
            "closest to gone leads"
        );
        assert_eq!(found.items[0].title, "2 things you knew are starting to fade");
        assert_eq!(found.items[2].title, "14 cards are due");
        assert_eq!(found.items[2].said, "About 7 minutes");

        assert_eq!(
            found.said().as_deref(),
            Some(
                "Today: 2 things you knew are fading, one thing you asked to come back to, \
                 14 cards due and one save waiting over a week."
            )
        );
    }

    fn task(id: &str, due: Option<i64>, planned: Option<i64>, made: i64) -> Task {
        Task {
            task: TaskId::new(id),
            title: format!("Task {id}"),
            due: due.map(Timestamp::from_millis),
            planned: planned.map(Timestamp::from_millis),
            minutes: Some(20),
            concept: None,
            source: None,
            done: false,
            done_at: None,
            repeat: None,
            times_done: 0,
            first: None,
            made: Timestamp::from_millis(made),
        }
    }

    #[test]
    fn a_task_due_or_planned_today_is_on_the_list_and_one_next_week_is_not() {
        let library = Library::default();
        let tonight = task("tonight", None, Some(local(20, 20, 0)), local(19, 9, 0));
        let overdue = task("overdue", Some(local(18, 17, 0)), None, local(10, 9, 0));
        let friday =
            task("friday", Some(local(24, 17, 0)), Some(local(20, 18, 0)), local(19, 9, 0));
        let next_week = task("next-week", Some(local(27, 17, 0)), None, local(19, 9, 0));
        let undated = task("undated", None, None, local(19, 9, 0));
        let open = [&overdue, &friday, &next_week, &tonight, &undated];
        let owed = Owed {
            library: &library,
            due_cards: 0,
            review_minutes: 0,
            fading: &[],
            tasks: &open,
        };

        let found = to_do(&owed, Now::at(Timestamp::from_millis(local(20, 10, 0))), IST);

        let tasks: Vec<&str> = found
            .items
            .iter()
            .filter_map(|item| item.task.as_ref().map(TaskId::as_str))
            .collect();
        assert_eq!(tasks, vec!["overdue", "friday", "tonight"], "soonest instant first");
        let said: Vec<&str> = found.items.iter().map(|item| item.said.as_str()).collect();
        assert_eq!(
            said,
            vec![
                "Was due 2 days ago",
                "Later today, as you planned",
                "Later today, as you planned"
            ]
        );
        assert_eq!(
            found.items[1].since,
            Some(Timestamp::from_millis(local(20, 18, 0))),
            "a deadline on Friday planned for tonight hangs on tonight"
        );
        assert!(found.items.iter().all(|item| item.kind == ToDoKind::Task));
        assert_eq!(found.said().as_deref(), Some("Today: 3 things to do."));
    }

    #[test]
    fn tasks_sit_after_what_was_asked_for_and_before_the_cards() {
        let shelf = Shelf::default().saved(1, local(20, 8, 0)).remind(
            1,
            local(20, 8, 1),
            local(20, 9, 0),
        );
        let due = task("due", Some(local(20, 17, 0)), None, local(19, 9, 0));
        let open = [&due];
        let owed = Owed {
            library: &shelf.library,
            due_cards: 3,
            review_minutes: 2,
            fading: &[],
            tasks: &open,
        };

        let found = to_do(&owed, Now::at(Timestamp::from_millis(local(20, 10, 0))), IST);

        let kinds: Vec<ToDoKind> = found.items.iter().map(|item| item.kind).collect();
        assert_eq!(kinds, vec![ToDoKind::Asked, ToDoKind::Task, ToDoKind::Review]);
        assert_eq!(found.items[1].said, "Due today");
        assert_eq!(found.items[1].minutes, Some(20));
    }
}

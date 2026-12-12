//! What the reader means to do (ADR-0103).
//!
//! A fold of `TaskSet`, `TaskDone` and `TaskDropped` into one map of tasks. It
//! reads no clock: which tasks are overdue, due today or planned for now is a
//! question about the moment, and the moment arrives as an argument to the
//! queries that ask it ([`crate::todo`], [`crate::day`]).

use crate::ids::{ConceptId, NoteId, TaskId};
use crate::op::{Op, OpKind, Repeat, TaskSource};
use crate::projection::Projection;
use crate::repeat;
use crate::time::Timestamp;
use std::collections::{BTreeMap, BTreeSet};

/// The longest title kept, in characters. A task is a line, not a document.
pub const LONGEST_TITLE: usize = 160;

/// One task, as the log last described it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Task {
    /// Its id.
    pub task: TaskId,
    /// What it is.
    pub title: String,
    /// When it must be done by.
    pub due: Option<Timestamp>,
    /// When the reader means to do it.
    pub planned: Option<Timestamp>,
    /// Their estimate, in minutes.
    pub minutes: Option<u16>,
    /// The concept it is about.
    pub concept: Option<ConceptId>,
    /// What it came from.
    pub source: Option<TaskSource>,
    /// Whether it is done. A repeating task is done only when its series has
    /// ended (ADR-0211); until then a tick moves `due` and `planned` on to its
    /// next time.
    pub done: bool,
    /// When it was last ticked done, while it is (ADR-0138: the evening names
    /// what was done today). From `TaskDone`'s own `at`. On a repeating task,
    /// when its last time was ticked, though it stays on the list.
    pub done_at: Option<Timestamp>,
    /// When it was first written.
    pub made: Timestamp,
    /// How it comes round again, when it does (ADR-0211).
    pub repeat: Option<Repeat>,
    /// How many times of a repeating task have been done.
    pub times_done: u32,
    /// When a repeating task's series started: the first time it was set
    /// with, which its words are read against (*on the 31st* stays the 31st
    /// in a month that has 30). None on a task that does not repeat.
    pub first: Option<Timestamp>,
}

impl Task {
    /// How it comes round again, in the words its row says under the title
    /// (ADR-0211): *Every month on the 1st*. None when it does not repeat.
    pub fn repeats(&self) -> Option<String> {
        Some(repeat::words(self.repeat.as_ref()?, self.first?, self.times_done))
    }
}

/// What a repeating task's dates are derived from (ADR-0211): the times it
/// was set with, and its ticks since. Kept beside the task, never shown.
#[derive(Clone, Default, Debug, PartialEq)]
struct Series {
    /// `due` as last set, before any tick moved it.
    due: Option<Timestamp>,
    /// `planned` as last set.
    planned: Option<Timestamp>,
    /// Each tick: the time it was for, and when it was done.
    ticks: Vec<(Timestamp, Timestamp)>,
    /// Ticks from before the task's times or rule were last edited, which
    /// still count towards an `Ends::After`.
    before: u32,
}

impl Series {
    /// The series' first time: its due, or its planned time when it has no
    /// due.
    fn first(&self) -> Option<Timestamp> {
        self.due.or(self.planned)
    }
}

/// Every task the reader has not dropped.
#[derive(Clone, Default, Debug, PartialEq)]
pub struct Tasks {
    tasks: BTreeMap<TaskId, Task>,
    /// What each repeating task's dates come from (ADR-0211).
    series: BTreeMap<TaskId, Series>,
    /// The note lines of tasks the reader took off the list (ADR-0116): an
    /// intention found on one of these is not offered again. From the log, so
    /// rebuilt with it.
    let_go: BTreeSet<(NoteId, String)>,
}

impl Projection for Tasks {
    fn apply(&mut self, op: &Op) {
        match &op.kind {
            OpKind::TaskSet { task, title, due, planned, minutes, concept, source, repeat } => {
                let title: String = title.trim().chars().take(LONGEST_TITLE).collect();
                // A task with no words is no task; an op that says otherwise
                // came from somewhere that did not check, and is not trusted.
                if title.is_empty() {
                    return;
                }
                let before = self.tasks.get(task);
                let done = before.is_some_and(|t| t.done);
                let done_at = before.and_then(|t| t.done_at);
                let made = before.map_or(op.at, |t| t.made);
                let had = before.and_then(|t| t.repeat.clone());
                // Absent keeps the repeat the task had: a surface older than
                // schema 43 edits a series without knowing it is one.
                let repeat = repeat.clone().or_else(|| had.clone());
                self.tasks.insert(
                    task.clone(),
                    Task {
                        task: task.clone(),
                        title,
                        due: *due,
                        planned: *planned,
                        minutes: minutes.map(|m| m.clamp(1, 24 * 60)),
                        concept: concept.clone(),
                        source: source.clone(),
                        done,
                        done_at,
                        made,
                        repeat: repeat.clone(),
                        times_done: 0,
                        first: None,
                    },
                );
                match repeat {
                    Some(rule) => {
                        let series = self.series.entry(task.clone()).or_default();
                        // An edit that keeps the times and the rule keeps the
                        // ticks. One that moves them starts the series again
                        // from the new times - a surface sends the time it
                        // showed, which is the current one - and what was done
                        // still counts towards how many times it runs.
                        let kept = series.due == *due
                            && series.planned == *planned
                            && had.as_ref() == Some(&rule);
                        if !kept {
                            series.before = series
                                .before
                                .saturating_add(u32::try_from(series.ticks.len()).unwrap_or(0));
                            series.ticks.clear();
                            series.due = *due;
                            series.planned = *planned;
                        }
                        self.settle(task);
                    }
                    None => {
                        self.series.remove(task);
                    }
                }
            }
            OpKind::TaskDone { task, done, occurrence } => {
                let Some(t) = self.tasks.get_mut(task) else { return };
                // A repeat with no time has no times to count, so it is
                // ticked as any task is.
                if t.repeat.is_none() || t.due.or(t.planned).is_none() {
                    t.done = *done;
                    t.done_at = done.then_some(op.at);
                    return;
                }
                let current = t.due.or(t.planned);
                let ended = t.done;
                let Some(series) = self.series.get_mut(task) else { return };
                if *done {
                    // A tick for a time that has moved on - the same time
                    // ticked on a second device - is that tick again, not
                    // another one; and an ended series takes no more.
                    if ended || occurrence.is_some_and(|at| Some(at) != current) {
                        return;
                    }
                    let Some(at) = current else { return };
                    series.ticks.push((at, op.at));
                } else {
                    let undoes_last = series
                        .ticks
                        .last()
                        .is_some_and(|(at, _)| occurrence.map_or(true, |o| o == *at));
                    if !undoes_last {
                        return;
                    }
                    series.ticks.pop();
                }
                self.settle(task);
            }
            OpKind::TaskDropped { task } => {
                self.series.remove(task);
                if let Some(Task { source: Some(TaskSource::Note { note, line }), .. }) =
                    self.tasks.remove(task)
                {
                    self.let_go.insert((note, line));
                }
            }
            _ => {}
        }
    }
}

impl Tasks {
    /// Puts a repeating task's dates where its series stands (ADR-0211): its
    /// current time as `due` (or `planned`, when it has no due), `planned`
    /// keeping its distance before `due`, done once the series has ended.
    fn settle(&mut self, task: &TaskId) {
        let (Some(t), Some(series)) = (self.tasks.get_mut(task), self.series.get(task)) else {
            return;
        };
        let Some(rule) = t.repeat.clone() else { return };
        let Some(first) = series.first() else {
            // A repeat with no time to start from has nothing to count from:
            // the task stands as written.
            return;
        };
        let done_times: Vec<Timestamp> = series.ticks.iter().map(|(_, at)| *at).collect();
        let Some(standing) = repeat::standing(&rule, first, &done_times, series.before) else {
            return;
        };
        let shift = standing.at.as_millis() - first.as_millis();
        let moved = |at: Option<Timestamp>| {
            at.map(|at| Timestamp::from_millis(at.as_millis().saturating_add(shift)))
        };
        t.due = moved(series.due);
        t.planned = moved(series.planned);
        t.done = standing.ended;
        t.done_at = series.ticks.last().map(|(_, at)| *at);
        t.times_done =
            series.before.saturating_add(u32::try_from(series.ticks.len()).unwrap_or(u32::MAX));
        t.first = Some(first);
    }

    /// One task.
    pub fn get(&self, task: &TaskId) -> Option<&Task> {
        self.tasks.get(task)
    }

    /// Tasks not yet done, soonest first: by due, then by planned time, then
    /// by when they were written - so a list with no dates reads in the order
    /// the reader wrote it.
    pub fn open(&self) -> Vec<&Task> {
        let mut open: Vec<&Task> = self.tasks.values().filter(|t| !t.done).collect();
        open.sort_by_key(|t| {
            (
                t.due.map_or(i64::MAX, Timestamp::as_millis),
                t.planned.map_or(i64::MAX, Timestamp::as_millis),
                t.made.as_millis(),
            )
        });
        open
    }

    /// Tasks done, most recently written first. No count of them is offered
    /// anywhere: a tally of things done is a score (ADR-0103 section 5).
    pub fn done(&self) -> Vec<&Task> {
        let mut done: Vec<&Task> = self.tasks.values().filter(|t| t.done).collect();
        done.sort_by_key(|t| std::cmp::Reverse(t.made.as_millis()));
        done
    }

    /// Whether there are none at all.
    pub fn is_empty(&self) -> bool {
        self.tasks.is_empty()
    }

    /// A task, open or done, made from this line of this note (ADR-0116).
    pub fn from_line(&self, note: &NoteId, line: &str) -> Option<&Task> {
        self.tasks.values().find(|task| {
            matches!(&task.source, Some(TaskSource::Note { note: n, line: l }) if n == note && l == line)
        })
    }

    /// Whether the reader took a task made from this line off the list - which
    /// says the line is not one to be offered again (ADR-0116).
    pub fn let_go(&self, note: &NoteId, line: &str) -> bool {
        self.let_go.contains(&(note.clone(), line.to_owned()))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::PendingOp;

    fn op(n: u64, at: i64, kind: OpKind) -> Op {
        PendingOp::new(OpId::new(format!("op-{n}")), Timestamp::from_millis(at), kind)
            .commit(Seq::new(n))
    }

    fn set(task: &str, title: &str, due: Option<i64>) -> OpKind {
        OpKind::TaskSet {
            task: TaskId::new(task),
            title: title.to_owned(),
            due: due.map(Timestamp::from_millis),
            planned: None,
            minutes: None,
            concept: None,
            source: None,
            repeat: None,
        }
    }

    #[test]
    fn a_task_is_written_edited_done_and_dropped() {
        let ops = vec![
            op(1, 10, set("t1", "Submit the assignment", Some(5_000))),
            op(2, 20, set("t1", "Submit the physics assignment", Some(5_000))),
            op(
                3,
                30,
                OpKind::TaskDone { task: TaskId::new("t1"), done: true, occurrence: None },
            ),
        ];
        let tasks = Tasks::rebuild(&ops);
        let t = tasks.get(&TaskId::new("t1")).expect("kept");
        assert_eq!(t.title, "Submit the physics assignment", "an edit supersedes");
        assert!(t.done);
        assert_eq!(t.made, Timestamp::from_millis(10), "made is when it was first written");
        assert!(tasks.open().is_empty());

        // Editing a done task does not undo it: done is its own op.
        let mut more = ops.clone();
        more.push(op(4, 40, set("t1", "Submit it, really", None)));
        assert!(Tasks::rebuild(&more).get(&TaskId::new("t1")).expect("kept").done);

        more.push(op(5, 50, OpKind::TaskDropped { task: TaskId::new("t1") }));
        assert!(Tasks::rebuild(&more).is_empty());
    }

    #[test]
    fn a_line_let_go_is_remembered_and_rebuilt_with_the_log() {
        let from = |task: &str| OpKind::TaskSet {
            task: TaskId::new(task),
            title: "Renew the card".to_owned(),
            due: None,
            planned: None,
            minutes: None,
            concept: None,
            source: Some(TaskSource::Note {
                note: NoteId::new("n"),
                line: "need to renew the card".to_owned(),
            }),
            repeat: None,
        };
        let ops = vec![
            op(1, 10, from("t1")),
            op(2, 20, OpKind::TaskDropped { task: TaskId::new("t1") }),
            op(3, 30, set("t2", "Unrelated", None)),
            op(4, 40, OpKind::TaskDropped { task: TaskId::new("t2") }),
        ];
        let tasks = Tasks::rebuild(&ops);
        let n = NoteId::new("n");
        assert!(tasks.let_go(&n, "need to renew the card"));
        assert!(tasks.from_line(&n, "need to renew the card").is_none());
        assert!(!tasks.let_go(&n, "need to renew the card today"), "new words, new line");
        assert_eq!(tasks, Tasks::rebuild(&ops), "the same log, the same projection");

        let kept = Tasks::rebuild(&ops[..1]);
        assert_eq!(
            kept.from_line(&n, "need to renew the card").map(|t| t.task.as_str()),
            Some("t1")
        );
    }

    #[test]
    fn open_tasks_come_soonest_first_and_undated_in_the_order_written() {
        let tasks = Tasks::rebuild(&[
            op(1, 10, set("later", "Read chapter 4", None)),
            op(2, 11, set("friday", "Hand in the essay", Some(9_000))),
            op(3, 12, set("sooner", "Book the lab", Some(2_000))),
            op(4, 13, set("also-later", "Tidy notes", None)),
        ]);
        let order: Vec<&str> = tasks.open().iter().map(|t| t.task.as_str()).collect();
        assert_eq!(order, vec!["sooner", "friday", "later", "also-later"]);
    }

    #[test]
    fn a_task_with_no_words_is_not_a_task() {
        let tasks = Tasks::rebuild(&[op(1, 10, set("t", "   ", None))]);
        assert!(tasks.is_empty());
    }

    #[test]
    fn rebuilding_twice_gives_the_same_answer() {
        let ops = vec![
            op(1, 10, set("b", "Read chapter 4", None)),
            op(2, 11, set("a", "Hand in the essay", Some(9_000))),
            op(
                3,
                12,
                OpKind::TaskDone { task: TaskId::new("b"), done: true, occurrence: None },
            ),
            op(4, 13, set("c", "Book the lab", Some(2_000))),
            op(5, 14, OpKind::TaskDropped { task: TaskId::new("c") }),
        ];
        assert_eq!(Tasks::rebuild(&ops), Tasks::rebuild(&ops));
    }

    #[test]
    fn done_for_a_task_never_written_changes_nothing() {
        // Possible mid-sync: the done arrived before the task did.
        let tasks = Tasks::rebuild(&[op(
            1,
            10,
            OpKind::TaskDone { task: TaskId::new("ghost"), done: true, occurrence: None },
        )]);
        assert!(tasks.is_empty());
    }

    // -- Repeating tasks (ADR-0211) ------------------------------------------

    /// Local wall time at UTC+5:30 as an instant.
    fn ist(year: i64, month: u32, day: u32, hour: i64, minute: i64) -> Timestamp {
        crate::butler::local_instant(
            crate::dates::civil_day(year, month, day).expect("a day"),
            hour * 60 + minute,
            330,
        )
    }

    fn series(
        task: &str,
        due: Option<Timestamp>,
        planned: Option<Timestamp>,
        rule: Repeat,
    ) -> OpKind {
        OpKind::TaskSet {
            task: TaskId::new(task),
            title: task.to_owned(),
            due,
            planned,
            minutes: None,
            concept: None,
            source: None,
            repeat: Some(rule),
        }
    }

    fn tick(task: &str, occurrence: Option<Timestamp>) -> OpKind {
        OpKind::TaskDone { task: TaskId::new(task), done: true, occurrence }
    }

    fn rent() -> Repeat {
        Repeat {
            every: crate::op::Every::Month { day: 1, months: 1 },
            from_done: false,
            ends: None,
            utc_offset_minutes: 330,
        }
    }

    #[test]
    fn ticking_rent_moves_it_to_the_next_1st_and_it_stays_on_the_list() {
        let first = ist(2026, 11, 1, 23, 59);
        let mut tasks = Tasks::default();
        tasks.apply(&op(1, 0, series("rent", Some(first), None, rent())));
        tasks.apply(&op(2, first.as_millis() + 86_400_000 * 3, tick("rent", None)));
        let rent = tasks.get(&TaskId::new("rent")).expect("rent");
        assert_eq!(rent.due, Some(ist(2026, 12, 1, 23, 59)), "paid late, still the 1st");
        assert!(!rent.done, "a series stays on the list");
        assert_eq!(rent.times_done, 1);
        assert_eq!(rent.repeats().as_deref(), Some("Every month on the 1st"));
        assert_eq!(tasks.open().len(), 1);
    }

    #[test]
    fn the_same_time_ticked_on_a_second_device_counts_once_and_an_undo_takes_one_back() {
        let first = ist(2026, 11, 1, 23, 59);
        let mut tasks = Tasks::default();
        tasks.apply(&op(1, 0, series("rent", Some(first), None, rent())));
        tasks.apply(&op(2, 10, tick("rent", Some(first))));
        tasks.apply(&op(3, 11, tick("rent", Some(first))));
        let due = |tasks: &Tasks| tasks.get(&TaskId::new("rent")).and_then(|t| t.due);
        assert_eq!(due(&tasks), Some(ist(2026, 12, 1, 23, 59)), "one month, not two");
        tasks.apply(&op(
            4,
            12,
            OpKind::TaskDone {
                task: TaskId::new("rent"),
                done: false,
                occurrence: Some(first),
            },
        ));
        assert_eq!(due(&tasks), Some(first), "the tick taken back");
    }

    #[test]
    fn a_course_of_three_doses_is_done_after_the_third_and_takes_no_fourth() {
        let course = Repeat {
            every: crate::op::Every::Day { at: vec![8 * 60, 14 * 60, 20 * 60] },
            from_done: false,
            ends: Some(crate::op::Ends::After { times: 3 }),
            utc_offset_minutes: 330,
        };
        let first = ist(2026, 10, 12, 14, 0);
        let mut tasks = Tasks::default();
        tasks.apply(&op(1, 0, series("dose", None, Some(first), course)));
        let planned = |tasks: &Tasks| tasks.get(&TaskId::new("dose")).and_then(|t| t.planned);
        tasks.apply(&op(2, 1, tick("dose", None)));
        assert_eq!(planned(&tasks), Some(ist(2026, 10, 12, 20, 0)));
        tasks.apply(&op(3, 2, tick("dose", None)));
        assert_eq!(planned(&tasks), Some(ist(2026, 10, 13, 8, 0)), "the morning's");
        assert_eq!(
            tasks.get(&TaskId::new("dose")).and_then(Task::repeats).as_deref(),
            Some("3 times a day: 8:00 am, 2:00 pm and 8:00 pm, once more")
        );
        tasks.apply(&op(4, 3, tick("dose", None)));
        let dose = tasks.get(&TaskId::new("dose")).expect("dose");
        assert!(dose.done, "the course is over");
        tasks.apply(&op(5, 4, tick("dose", None)));
        assert_eq!(tasks.get(&TaskId::new("dose")).map(|t| t.times_done), Some(3));
        assert!(tasks.open().is_empty());
    }

    #[test]
    fn an_edit_from_an_older_surface_keeps_the_repeat_and_what_was_done() {
        let first = ist(2026, 11, 1, 23, 59);
        let mut tasks = Tasks::default();
        tasks.apply(&op(1, 0, series("rent", Some(first), None, rent())));
        tasks.apply(&op(2, 10, tick("rent", None)));
        // A rename from a surface that knows nothing of repeats: no repeat,
        // and the time it showed, which is the current one.
        let shown = ist(2026, 12, 1, 23, 59);
        tasks.apply(&op(
            3,
            20,
            OpKind::TaskSet {
                task: TaskId::new("rent"),
                title: "Pay the rent".to_owned(),
                due: Some(shown),
                planned: None,
                minutes: None,
                concept: None,
                source: None,
                repeat: None,
            },
        ));
        let task = tasks.get(&TaskId::new("rent")).expect("rent");
        assert_eq!(task.repeat, Some(rent()), "still a repeat");
        assert_eq!(task.due, Some(shown), "still the time it showed");
        assert_eq!(task.times_done, 1, "what was done still counts");
        tasks.apply(&op(4, 30, tick("rent", None)));
        assert_eq!(
            tasks.get(&TaskId::new("rent")).and_then(|t| t.due),
            Some(ist(2027, 1, 1, 23, 59))
        );
    }

    #[test]
    fn a_series_rebuilds_the_same_every_time() {
        let first = ist(2026, 11, 1, 23, 59);
        let ops = vec![
            op(1, 0, series("rent", Some(first), None, rent())),
            op(2, 10, tick("rent", None)),
            op(3, 20, tick("rent", Some(first))),
            op(4, 30, tick("rent", None)),
        ];
        let fold = || {
            let mut tasks = Tasks::default();
            for op in &ops {
                tasks.apply(op);
            }
            tasks
        };
        assert_eq!(format!("{:?}", fold().open()), format!("{:?}", fold().open()));
        assert_eq!(fold().get(&TaskId::new("rent")).map(|t| t.times_done), Some(2));
    }
}

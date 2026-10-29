//! What the reader means to do (ADR-0103).
//!
//! A fold of `TaskSet`, `TaskDone` and `TaskDropped` into one map of tasks. It
//! reads no clock: which tasks are overdue, due today or planned for now is a
//! question about the moment, and the moment arrives as an argument to the
//! queries that ask it ([`crate::todo`], [`crate::day`]).

use crate::ids::{ConceptId, NoteId, TaskId};
use crate::op::{Op, OpKind, TaskSource};
use crate::projection::Projection;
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
    /// Whether it is done.
    pub done: bool,
    /// When it was last ticked done, while it is (ADR-0138: the evening names
    /// what was done today). From `TaskDone`'s own `at`.
    pub done_at: Option<Timestamp>,
    /// When it was first written.
    pub made: Timestamp,
}

/// Every task the reader has not dropped.
#[derive(Clone, Default, Debug, PartialEq)]
pub struct Tasks {
    tasks: BTreeMap<TaskId, Task>,
    /// The note lines of tasks the reader took off the list (ADR-0116): an
    /// intention found on one of these is not offered again. From the log, so
    /// rebuilt with it.
    let_go: BTreeSet<(NoteId, String)>,
}

impl Projection for Tasks {
    fn apply(&mut self, op: &Op) {
        match &op.kind {
            OpKind::TaskSet { task, title, due, planned, minutes, concept, source } => {
                let title: String = title.trim().chars().take(LONGEST_TITLE).collect();
                // A task with no words is no task; an op that says otherwise
                // came from somewhere that did not check, and is not trusted.
                if title.is_empty() {
                    return;
                }
                let done = self.tasks.get(task).is_some_and(|t| t.done);
                let done_at = self.tasks.get(task).and_then(|t| t.done_at);
                let made = self.tasks.get(task).map_or(op.at, |t| t.made);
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
                    },
                );
            }
            OpKind::TaskDone { task, done } => {
                if let Some(t) = self.tasks.get_mut(task) {
                    t.done = *done;
                    t.done_at = done.then_some(op.at);
                }
            }
            OpKind::TaskDropped { task } => {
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
        }
    }

    #[test]
    fn a_task_is_written_edited_done_and_dropped() {
        let ops = vec![
            op(1, 10, set("t1", "Submit the assignment", Some(5_000))),
            op(2, 20, set("t1", "Submit the physics assignment", Some(5_000))),
            op(3, 30, OpKind::TaskDone { task: TaskId::new("t1"), done: true }),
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
            op(3, 12, OpKind::TaskDone { task: TaskId::new("b"), done: true }),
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
            OpKind::TaskDone { task: TaskId::new("ghost"), done: true },
        )]);
        assert!(tasks.is_empty());
    }
}

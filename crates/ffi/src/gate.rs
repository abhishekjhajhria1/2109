//! The gate (ADR-0199): one call into a handle at a time, from any thread.
//!
//! Until 8 Dec 2026 every call came from one thread, the phone's platform
//! thread, and this library did no locking. The app now reads its refresh on
//! a second Dart isolate - which is a second OS thread - so the screen keeps
//! drawing while the core answers, and a tap made meanwhile still writes from
//! the platform thread. Two threads reaching one `*mut Brain` at once would
//! be two `&mut` to the same session: undefined behaviour, not merely a race.
//!
//! So every entry point that touches a handle enters this gate **before** it
//! makes any reference from the pointer, and leaves it when the call returns.
//! The gate is held for one call, never across calls: a refresh of fifty-odd
//! answers is fifty-odd entries, so a tap waits at most for the one answer in
//! flight, not for the whole refresh.
//!
//! # Why one gate for the process, not one per handle
//!
//! A lock inside `Brain` would itself be reached through the pointer, while
//! another thread may hold a `&mut Brain` covering it - the aliasing the gate
//! exists to prevent. A process-wide gate sits outside every handle. The app
//! holds one handle; tests that open several only wait for each other's calls,
//! one call long.
//!
//! # Why it is reentrant
//!
//! `brain_review` hands straight to `brain_review_observed`, and an entry
//! point that called another under a plain mutex would wait for itself for
//! ever. The thread that holds the gate may enter it again; it is free when
//! that thread's outermost entry leaves.
//!
//! # Why it takes turns
//!
//! A refresh enters and leaves the gate fifty-odd times in a row. A plain
//! lock lets whoever asks first after a release take it, and the thread that
//! just left asks again within nanoseconds while a waiting thread needs
//! microseconds to wake: the tap would wait for the whole refresh, not one
//! answer. So the gate hands out tickets and serves them in order. A thread
//! that starts waiting is next in, after the one call in flight.
//!
//! # Why it never panics
//!
//! A panic inside a call is caught by `answering` and poisons the handle, and
//! the guard still leaves the gate on the way out. A `std::sync::Mutex` that a
//! panic poisoned still holds a usable `bool`, so a poisoned lock is read
//! through rather than unwrapped: nothing here may panic on the boundary.

use std::cell::Cell;
use std::sync::{Condvar, Mutex, PoisonError};

/// The queue at the gate: the next ticket to hand out, and the one being
/// served. The gate is free when they are equal.
struct Turns {
    next: u64,
    serving: u64,
}

static TURNS: Mutex<Turns> = Mutex::new(Turns { next: 0, serving: 0 });

/// Wakes the threads waiting for the gate when a turn ends.
static FREED: Condvar = Condvar::new();

thread_local! {
    /// How deep this thread is inside the gate: 0 outside it, 1 in a call,
    /// more when a call entered another.
    static DEPTH: Cell<u32> = const { Cell::new(0) };
}

/// Proof of being inside the gate. Leaving the scope leaves the gate.
#[must_use = "the gate is left the moment this is dropped"]
pub struct Inside {
    _private: (),
}

/// Enters the gate, waiting while another thread is inside it.
pub fn enter() -> Inside {
    let depth = DEPTH.with(Cell::get);
    if depth == 0 {
        let mut turns = TURNS.lock().unwrap_or_else(PoisonError::into_inner);
        let mine = turns.next;
        turns.next = turns.next.wrapping_add(1);
        while turns.serving != mine {
            turns = FREED.wait(turns).unwrap_or_else(PoisonError::into_inner);
        }
    }
    DEPTH.with(|d| d.set(depth + 1));
    Inside { _private: () }
}

impl Drop for Inside {
    fn drop(&mut self) {
        let depth = DEPTH.with(Cell::get).saturating_sub(1);
        DEPTH.with(|d| d.set(depth));
        if depth == 0 {
            let mut turns = TURNS.lock().unwrap_or_else(PoisonError::into_inner);
            turns.serving = turns.serving.wrapping_add(1);
            drop(turns);
            // Every waiter, since only the one holding the next ticket may go
            // and a single wake could land on another.
            FREED.notify_all();
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::{AtomicU32, Ordering};
    use std::sync::Arc;
    use std::thread;

    #[test]
    fn a_thread_inside_may_enter_again_without_waiting_for_itself() {
        let outer = enter();
        let inner = enter();
        assert_eq!(DEPTH.with(Cell::get), 2);
        drop(inner);
        assert_eq!(DEPTH.with(Cell::get), 1);
        drop(outer);
        assert_eq!(DEPTH.with(Cell::get), 0);
    }

    #[test]
    fn two_threads_are_never_inside_at_once() {
        let inside = Arc::new(AtomicU32::new(0));
        let most = Arc::new(AtomicU32::new(0));
        let workers: Vec<_> = (0..4)
            .map(|_| {
                let inside = Arc::clone(&inside);
                let most = Arc::clone(&most);
                thread::spawn(move || {
                    for _ in 0..500 {
                        let _gate = enter();
                        let now = inside.fetch_add(1, Ordering::SeqCst) + 1;
                        most.fetch_max(now, Ordering::SeqCst);
                        inside.fetch_sub(1, Ordering::SeqCst);
                    }
                })
            })
            .collect();
        for worker in workers {
            worker.join().expect("a worker finishes");
        }
        assert_eq!(most.load(Ordering::SeqCst), 1, "two threads were inside together");
    }

    #[test]
    fn a_thread_that_waits_goes_before_the_one_that_left_and_came_straight_back() {
        let order = Arc::new(Mutex::new(Vec::new()));
        let waiting = Arc::new(AtomicU32::new(0));
        let first = enter();
        let tap = {
            let order = Arc::clone(&order);
            let waiting = Arc::clone(&waiting);
            thread::spawn(move || {
                waiting.store(1, Ordering::SeqCst);
                let _gate = enter();
                order.lock().expect("order").push("tap");
            })
        };
        while waiting.load(Ordering::SeqCst) == 0 {
            thread::yield_now();
        }
        // Long enough for the tap to have taken its ticket and gone to sleep.
        thread::sleep(std::time::Duration::from_millis(50));
        drop(first);
        let again = enter();
        order.lock().expect("order").push("refresh");
        drop(again);
        tap.join().expect("the tap finishes");
        assert_eq!(*order.lock().expect("order"), vec!["tap", "refresh"]);
    }
}

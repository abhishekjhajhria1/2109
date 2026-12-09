# ADR-0199: The core is read on its own isolate

- **Status:** Accepted - 8 Dec 2026. Phase 1, step 1 of
  `docs/plans/2026-12-08-frugal-first-ask-as-a-chat.md`; **built, not run
  on a phone**. Takes up the option
  [ADR-0162](0162-a-refresh-that-reads-only-what-changed-stop-in-the-shade-and-battery-saver.md)
  set aside ("Run the refresh on a second isolate"). Keeps
  [ADR-0084](0084-a-crash-is-contained-once-and-never-repeated.md) (a poisoned
  handle is replaced, not read),
  [ADR-0160](0160-the-core-measured-on-the-phone-and-read-once.md) (the
  meter) and ADR-0162 (an unchanged answer is not parsed again).
- **Date:** 2026-12-08
- **Deciders:** the owner, who chose *"Speed first, then the chat
  (Recommended)"* on 8 Dec 2026 (`dec-frugal-first`) and approved the plan;
  the builder, for splitting reads from writes and for the gate.

## Context

After every write, and after the phone senses something, the app refreshes:
about fifty-five calls into the core, one after another, then one setState.
Since Flutter 3.29 the UI isolate runs on Android's main thread, so for the
whole refresh nothing is drawn and no touch is heard. On a year of a busy
student's log (`cost_test.dart`), a refresh after a write takes **35 ms on
the build machine**. A cheap phone is taken as about five times slower:
roughly 175 ms of a frozen screen after each tap, against the 5 Dec targets
of a tap answered inside 100 ms and no dropped frames.

ADR-0162 weighed a second isolate and said not yet, for four reasons. Each
is answered here:

1. **"Every write assumes the screen's answers are current the moment `act`
   returns."** That was checked on 8 Dec. None of the 81 write sites
   outside `view.dart` reads the host's answers after writing; the four that
   read them (`main.dart` twice, `look_back.dart`, `chat.dart`) read before.
   Inside `view.dart`, the two reads that follow a refresh read fields the
   write did not change (`waiting`) or read before the write (`_heard`).
2. **"Screens that are briefly wrong are worse than a pause."** The screen
   was just as wrong during the pause: it showed the old answers, frozen,
   until the refresh ended. Now it shows the same old answers, still drawing
   and still touchable, for about the same time, and the new ones arrive
   when they did before. What changes is that a press animates and a scroll
   moves meanwhile.
3. **"The 513 tests pin the synchronous write."** They still do: under
   `flutter test` the refresh is read inline, exactly as before, so every
   widget test sees what it always saw. The isolate itself is tested on its
   own (`worker_test.dart`).
4. **"It needs a lock around the core's handle in the FFI."** It has one
   (§1).

ADR-0162's revisit signal was a phone showing a worst refresh above about
100 ms. Nobody has measured that on a phone. The owner asking for speed
first is why this was built without that measurement, and why it is built
so that turning it off is one line (§7).

## Options considered

| Option | Pro | Con |
|---|---|---|
| **One isolate owns the handle; every call, writes included, goes through it** (the plan's first wording) | The UI isolate never touches FFI | `act` becomes asynchronous. That changes 81 write sites and the readings-as-you-type, which return their answer synchronously (`jobWith`, `ask`), and every test that writes then looks. A write is one append (1.6 ms on the year's log); the refresh is the cost |
| **Reads on a second isolate, writes where they are, a gate in the library** | Takes the refresh, about 86% of what a tap costs, off the screen's thread. No write site changes | Two threads reach one handle, so the library must make that safe (§1) |
| A lock inside `Brain` | Per handle | The lock would be reached through the very pointer another thread may hold as `&mut Brain`: the aliasing it exists to prevent |
| A second handle on the same file, for reads | No sharing | Two sessions that diverge: the reading one never sees the other's appends without replaying the log |
| `Isolate.run` for each refresh | No long-lived isolate | A spawn on every refresh, against Flutter's own advice to keep a long-lived isolate for repeated work (docs.flutter.dev/perf/isolates) |
| Wait for a phone's numbers (ADR-0162's signal) | Spends nothing on a guess | The owner chose speed first, and the 5 Dec targets are already missed on the host for a year of use |

## Decision

1. **A gate in the library** (`crates/ffi/src/gate.rs`). Every entry point
   that touches a handle enters it **before** the pointer becomes a
   reference, and leaves when the call returns.
   - It is held for one call, never across calls.
   - It is process-wide, because a lock inside the handle would be reached
     through the pointer.
   - It is reentrant, because `brain_review` calls `brain_review_observed`.
   - It takes turns: tickets served in order. A plain lock lets the refresh
     re-take it nanoseconds after leaving, while a waiting tap needs
     microseconds to wake, so the tap would wait for the whole refresh.
   - It never panics: a poisoned lock is read through.
2. **The last error is kept per thread**, so a success on one isolate never
   clears the explanation another is about to read.
3. **One long-lived isolate reads the refresh** (`app/lib/core/worker.dart`).
   It borrows the handle by its address (`Brain.borrow`, which never frees)
   and runs `readAll`. That is the same function the inline path runs, so
   the two cannot read different things. Only the raw JSON comes back. The
   UI isolate parses it, reusing every answer whose words have not changed
   (ADR-0162), and calls setState once.
4. **Writes stay on the UI isolate, synchronous**, through `act`, as do the
   readings-as-you-type and every one-off call.
5. **One read in flight at a time.**
   - A refresh asked for meanwhile is remembered, not queued: the next read
     answers all of them.
   - A read is **whole** only if the log's op count is the same before and
     after. One that a write landed in the middle of is never shown; it is
     read again.
   - A read that fails on the isolate is read again inline, so a poisoned
     handle meets ADR-0084's path exactly as before.
6. **No handle is freed while a read is in flight.** The gate keeps out one
   call at a time, and a read is fifty-odd calls. `_reopen` and `dispose`
   hand the handle to `_retire`, which frees it when the read comes back.
7. **The first refresh at launch is read inline**, so the first screen has
   its answers; the isolate starts after it. **Under `flutter test` there is
   no isolate** (`offThreadAllowed`). A process where the isolate cannot
   start reads inline, as before.
8. **The meter shows both numbers.** *Speed on this phone* keeps *After your
   last tap* (from asking to shown) and adds *Of that, the screen waited*
   (`lastApplyUs`): the part that can still hold a frame back.

## Consequences

Measured on the build machine, on the year's log (`cost_test.dart`, 8 Dec):

| | Before | After |
|---|---|---|
| A refresh after a write, start to shown | 35 ms, all on the screen's thread | about the same, **4.9 ms** of it on the screen's thread (parsing what changed) |
| A write that lands mid-refresh | waits for the whole refresh | waits **1.5 to 3 ms** (median), 9 ms at worst: one answer, `week_ahead` the longest |

- On a phone five times slower, the screen's pause after a tap goes from
  about 175 ms to about 25 ms. That is an estimate; nothing here ran on a
  phone.
- **What it makes hard:** code may no longer assume the screen's answers
  are current the moment `act` returns. On a phone they arrive a refresh
  later. In tests they arrive at once, so a test cannot catch code that
  relies on it. This is written in `docs/known-traps.md`.
- **It forecloses** freeing a handle anywhere except through `_retire`, and
  adding an FFI entry point that takes a handle without entering the gate.
  The second is I-91, held by a test that fails if a handle is read on one
  thread while written on another without the gate.
- The two isolates share one process and one handle. A crash in the core
  still ends the call that panicked, and the handle is replaced as before.

## Not done, said plainly

- **Not run on a phone.** The numbers are the build machine's.
- **Parsing still happens on the screen's thread**: 4.9 ms on the host after
  a write, so perhaps 25 ms on a cheap phone, which is three frames at
  120 Hz. Sending parsed objects back means copying every changed object
  between isolates; that is not obviously cheaper, so it waits for a phone's
  number.
- **No optimistic drawing.** After a tap, the screen shows the old answers
  until the refresh arrives, as it did during the old pause. A tick that
  shows at once needs each screen to draw its own pending state. The plan
  lists that; it is not built.
- Refits, `sense()` and the readings-as-you-type still run on the screen's
  thread. Refits move in step 5 of the plan.

## Revisit when

- *Of that, the screen waited* is above 8 ms on a phone after an ordinary
  tap: parsing must move too, or what is re-read must shrink (plan step 2,
  re-reading only what a write touched).
- A screen is found reading the host's answers right after `act` and
  showing the write's effect late in a way a reader notices: that screen
  needs optimistic drawing, not a synchronous refresh back.
- Any crash that names the gate, or a phone where the isolate fails to
  start: `offThreadAllowed` returning false puts every refresh back inline.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

# AGENTS.md — read this first

You are a developer or an AI agent about to work on this repository.
**Read this file completely before touching anything.** It takes four minutes
and it will save you a day.

## Start with the memory, not the whole doc set

```bash
node tools/memory.cjs brief
```

About eighty lines: where the work stands, what the owner decided and is not
built yet, the questions waiting on them, and which plan steps are done. Then
`node tools/memory.cjs find <words>` / `show <id>` for the one thing your task
touches. **When you build, decide, ask or are told something, change
`docs/memory/graph.json` in the same commit** - see `docs/memory/README.md`.
It points at the documents below; it does not replace them.

## What this project is

**Saekhi, a personal assistant on the phone** (`WHAT-WE-ARE-BUILDING.md`
Part 0). It takes care of the day - catches what comes from every app, plans
the day, reminds at the right moment, keeps up when things change - and helps
the person do their best and keep improving. The two halves are equal.
Students first, then young professionals, then anyone with a full day.

It started as a second brain and learning roadmap for GMAT / GRE / CAT, and
that engine is the improving half: it **models the learner, not just the
library** - every concept carries state (seen / encoded / recalled /
decaying / blocked).

What it has and lacks: `docs/feature-ledger.md` §2 and §3. The order of
work: `docs/plans/2026-10-19-the-plan.md`. **The owner explains with
examples** (Alfred and Jarvis, a butler, a royal family's education, the
unorganized life): an example shows what Saekhi should feel like or do, and is
never the product or a new direction - see the `founder-advisor` skill.

## Read these three files, in this order, then stop

1. **`docs/glossary.md`** — mandatory. This project has a dozen words that sound
   interchangeable and are not (`note`, `block`, `concept`, `card`, `capture`,
   `op`, `node`). Using the wrong one produces code that looks right and is wrong.
2. **`docs/architecture.md`** — the module map and where the boundaries are.
3. **`DECISIONS.md`** — what is settled and what is still open. Do not relitigate
   settled items; do not assume open items.

Then find the module you're changing and read its `README.md`. Every module has
one. It states what the module owns, what it exposes, its invariants, and its traps.

**The app was deleted on 2 Sep 2026 and rebuilt from nothing on 2-3 Sep 2026.**
`app/` now holds six screens (arrival, today, path, atlas, you, review), the
design system, the shell, and the Dart side of the FFI boundary. It **runs**:
built and driven on an Android emulator on 3 Sep 2026, choosing an exam and
grading a card through the real core, with the ops landing in
`files/ops.jsonl`.

Two things did **not** come back, and their absence is load-bearing:

- **`docs/phone.md` is gone.** There is no single file holding every phone
  decision any more; the design book (`docs/prototypes/design-book.html`) and
  the screens themselves are the record.
- **Seven ADRs are gone** - 0009, 0010, 0024, 0025, 0028, 0032, 0033. **Since
  29 Sep 2026 they resolve through the index**: `docs/adr/README.md` points
  each dead number at a section of ADR-0100, which records the decision as the
  code has it today. The code cited the old numbers in about forty comments
  until 9 Nov 2026 (ADR-0158), when every one was pointed at ADR-0100's
  section. Cite ADR-0100's section, never the old number; if you settle one
  again, write it a new ADR rather than reinstating a number.

Everything deleted is in `../constellation-surfaces-removed-2026-09-02.zip`, and
`WHAT-WE-ARE-BUILDING.md` describes all of it in one file - read that before
rebuilding any surface, so a rebuild does not start by re-deriving decisions
that were already made.

**Verifying app work:** the whole sweep is in the `ship-check` skill and it is
longer than these three - read it rather than this paragraph. In short:
`flutter analyze`, then `flutter test` (assertions), then
`flutter test test/shots/shots.dart` (the camera - 216 golden screenshots at two
device widths, both themes, three type sizes). The camera is deliberately not
collected by `flutter test`; a camera has no business failing the suite.

**None of the three catches a dead tap**, and none of them catches a screen
drawn on top of another - see the `ShellScope` and `pushSheet` entries in
`docs/known-traps.md`. A golden shoots a screen *standing on its own*, where
there is nothing behind it to show through. **Run it on a device before calling
a surface done.**

**And none of them looks at the compiled core the device actually runs.**
`node tools/core-freshness.cjs` does, and it is not optional: the two
`libbrain.so` files are committed, are copied by hand, and were seven days
stale for a week in September 2026 while every check here was green.

## Before you change anything

- **Check `docs/known-traps.md`.** It lists things that look like bugs and are
  deliberate. Agents "fix" these constantly. Don't.
- **Check `docs/invariants.md`.** These must never break. Each one names the test
  that proves it. If your change breaks one, you are doing something wrong or you
  need an ADR.
- **Look for a runbook.** `docs/runbooks/` has recipes for common tasks (add a
  capture source, add a syllabus, debug sync, cut a release). If one exists for
  your task, follow it rather than improvising.

## The skills, and which one you want

`.claude/skills/` holds twenty-eight. They are the accumulated *how*, and they name the
traps this repo has actually fallen into. Load the relevant one before you start,
not after something breaks.

Four were **rewritten from scratch on 2 Sep 2026** against current sources —
Apple's *Designing Fluid Interfaces*, the Liquid Glass rules from iOS 26, and
the Impeller performance guidance — rather than restored from the zip:
`apple-feel`, `motion`, `glass-and-depth`, `flutter-craft`. Where the wider
world's advice conflicts with this project's rules, each skill says so and says
which wins. `run-on-android` and `build-for-ios` never came back as skills and
do not need to: they are runbooks now, `docs/runbooks/run-on-android.md` and
`run-on-ios.md`, and both are current. An `x86_64` emulator image is installed
and the `constellation` AVD already exists, and
`app/android/app/src/main/jniLibs/` holds `libbrain.so` for **two** ABIs -
`arm64-v8a` and `x86_64`, 64-bit only since ADR-0075.

| You are about to | Load |
|---|---|
| Judge whether a design is good, or make something "cooler" / "cleaner" | `taste` |
| Design a screen or flow — navigation, empty states, choosing paths, anything curated | `mobile-ux` |
| Touch networking, content delivery, startup, release, or the Android/iOS projects | `mobile-engineering` |
| Make it feel native — gestures, springs, interruptibility | `apple-feel` |
| Animate, transition, drag, stagger | `motion` |
| Add a blur, a shadow, a sheet, a floating panel | `glass-and-depth` |
| Write any Dart | `flutter-craft` |
| Write core Rust | `rust-core` |
| Touch scheduling, calibration, or anything "smarter" | `learner-model` |
| Record something new in the log | `new-op` |
| Say a change is done | `ship-check` |
| Discuss a problem, a plan or a decision with the owner | `founder-advisor` |
| Describe Saekhi to anyone outside the team (site, store, onboarding, email) | `positioning` |
| Write anything an investor reads, or plan the raise | `investor-pitch` |
| Choose a look, a palette or type for any surface, or check it does not read as generated | `frontend-design` |
| Audit a screen (out of 20), or polish, typeset, colour or re-lay-out one; read its `craft-floor.md` before any UI edit | `impeccable` |
| Review a component's press states, timing and small details | `emil-design-eng` |
| Build or fix a drag, swipe, sheet or hold | `gestures` (then `apple-feel` for the Flutter side) |
| Look up Apple's spring values, momentum projection, materials or type tracking | `apple-design` |
| Turn the owner's design corrections into written rules | `learn-taste` (only when asked) |
| Change anything on saekhi.com - the 3D cloud, its scroll story, a page, a section, the words - or make it more animated, detailed or convincing | `scroll-3d-story` |
| Choreograph scroll-driven motion (pinning, scrubbing, reveals) | `cinematic-scroll-storytelling`, `gsap-scrolltrigger-storytelling` |
| Write three.js: scene, animation, lights, materials, post-processing | `threejs-fundamentals`, `threejs-animation`, `threejs-lighting`, `threejs-materials`, `threejs-postprocessing` |

`taste` and `ship-check` are the two most often skipped and the two most often
needed: one decides whether the work should exist, the other whether it is
actually finished.

On **1 Dec 2026** the two website skills (`landing-page`, `web-3d-world`) were replaced by `scroll-3d-story`, and seven MIT skills were added from their authors with their licences beside them: `cinematic-scroll-storytelling` and `gsap-scrolltrigger-storytelling` (Meng To) and five `threejs-*` skills (CloudAI-X).

The last three were **written on 28 Oct 2026** from research the owner asked
for, after the investor note read like a list of red flags: how the owner wants
to be advised ("act like my advisor", not a sage), what Saekhi is and is not,
and what a pre-seed investor reads for. They are about words, not code, and
they are kept as current as the code is.

The six design skills were **added on 28 Nov 2026** when the owner asked for
the most-praised design skills before a redesign. They are copied from their
authors, with their licences beside them: `frontend-design` (Anthropic,
Apache-2.0), `impeccable` (Paul Bakaus, Apache-2.0 - trimmed to eight native
references, no launcher binary or hooks), and `emil-design-eng`,
`apple-design`, `gestures`, `learn-taste` (Emil Kowalski, MIT). Four of them
are written for the web (CSS, Motion, Vaul): read them for the principle and
build it the Flutter way. **Where one disagrees with a project skill, the
project skill wins** - `motion` owns the curves and durations, `glass-and-depth`
owns blur and shadow, `taste` owns whether the thing should exist - and the
owner's own rules win over all of them: no purple, research before a look,
draw it for approval before building it.

## Rules that are not negotiable

1. **The op log is append-only.** Never mutate or delete an op. Corrections are
   new ops. Everything — sync, undo, analytics, the learning model — depends on this.
2. **Derived state is never authoritative.** Mastery, the graph, the roadmap and
   search indexes are all *computed from ops*. If you find yourself writing derived
   state that cannot be rebuilt from the log, stop.
3. **The Rust core owns all logic. UI layers own no logic.** If you're writing a
   scheduling rule or a graph algorithm in Dart or TypeScript, it belongs in the
   core instead — three surfaces consume that core and they must agree.
4. **Nothing is captured without an explicit user action.** See `DECISIONS.md`.
   This is a trust commitment, not a preference. Consent to use any signal is
   itself an op — `WatchingAllowed`, `ObservingAllowed`, `CatchingAllowed`,
   `ConnectorAllowed`, `DriftingAllowed`, `SignalAllowed`, `FocusAllowed`,
   `AskingAllowed`, and since ADR-0182 `ActingAllowed` for what Saekhi does
   on the reader's behalf — so
   that it defaults to off, can be withdrawn, and is auditable a year later. A
   manifest permission means the API *can* be called; only the op means the user
   agreed it *should* be. Never read a signal without checking the core's
   answer: `Companion::may_watch`, `Shape::may_catch`, `Shape::may_connect`,
   `Shape::may_notice_drift`.
   See ADR-0015.

   **The one place this is nearly broken, and is not**: since ADR-0080 the app
   may *notice* a screenshot taken anywhere on the phone, and offer it. Rule 4
   survives because it says **recorded**, and nothing is read, hashed, OCR'd or
   written until the reader taps Keep — an ignored screenshot leaves no trace
   anywhere. If you are about to make something read a caught item before that
   tap, for any reason, **that breaks this rule** and needs its own ADR saying
   so out loud. Read ADR-0080 §1 before touching `Noticing.kt` or
   `core/catching.dart`.

   **Since ADR-0083 (23 Sep 2026) the screenshot watcher is gone from
   Android**: a screenshot arrives only by share, as a message does, and
   `Noticing.kt` no longer exists. What the paragraph above says about reading
   before a tap still governs the clipboard, the one source still caught.

   **Since ADR-0112 (18 Oct 2026) the screen can also be kept from the *Keep
   the screen* tile**, after Android's own prompt, every time. That is asked
   for, not caught - the tile and *Start* are two explicit taps, as a share
   is - so it takes the share's path: read to show the review, written only on
   *Keep*, the image deleted once read. It is not a way back to watching.
   **Since ADR-0114 the same holds for a long press of the power button**,
   once the reader has made Saekhi the phone's assistant: the press is the
   asking, the screen's text goes to the same review, and nothing is read
   without a press.

   **Since ADR-0126 the reader can link one folder** - their Screenshots
   folder - through Android's own folder picker, after `CatchingAllowed {
   folder }`. The app lists which pictures are new only while it is open and
   in front, and only with the core's yes; nothing in a picture is read
   until the reader reviews it, and nothing is written until *Keep*. It is
   not a way back to watching: no service, no observer, no media permission.
   **Since ADR-0182 (15 Nov 2026) one source is read before a tap, said
   out loud here as this rule demands: message notifications.** With
   `SignalAllowed { messages }` and Android's notification access,
   `MessageWatch.kt` reads who wrote and what the notification shows -
   **only during a busy stretch the core names** (a class, the gym, a busy
   calendar hour, the sleep hours, Study mode, a running practice clock) and
   only from the messaging apps it lists - kept on the phone for a day to
   tell the reader afterwards, never an op, never sent. With `ActingAllowed {
   busy_replies }` it sends the reader's own sentence to people they picked,
   once per stretch. **A message's words never drive an action**: the only
   thing sent without a tap is the reader's own sentence. If you are about to
   make it read outside a busy stretch, keep what it reads past a day, act on
   what a message says, or hand message text to any model, that is a new ADR.

5. **A schema change requires an ADR.** No exceptions. See below.

## When you make a decision

If you chose between real alternatives, write an **ADR** — `docs/adr/`, numbered,
using `docs/adr/0000-template.md`. ADRs are **immutable**: you supersede one, you
never edit it. The *why* is the thing that cannot be recovered from reading code
later, and it is the single most valuable thing you can leave behind.

Small choices with an obvious default don't need one. "We picked X over Y and it
was close" always does.

## When you are stuck or the docs are wrong

Say so explicitly rather than guessing. A wrong assumption written confidently
into this codebase costs more than a question. If a doc is stale, fix the doc in
the same change — a stale doc is worse than no doc because it is trusted.

## What NOT to do

- Don't add a dependency without checking `docs/architecture.md` for one already doing the job.
- Don't introduce a second way to do something that already has a way.
- Don't optimize before there's a measurement. Nothing here is performance-critical yet.
- Don't expand scope. If you notice something else broken, note it, don't fix it in the same change.

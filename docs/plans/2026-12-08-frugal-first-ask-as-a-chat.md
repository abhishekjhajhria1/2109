# 8 Dec 2026: frugal first, + Ask as a chat, the smaller gaps, then the rest

## Context

On 8 Dec 2026 the owner asked for four things:
- fill the smaller gaps;
- finish everything planned and still missing;
- research how to make the broken things work;
- turn **+ Ask** into a chat window with history and animations that match the look.

All of it has to be "super cool", and the app must drain power only when it is needed. This plan is the strategy and the order; each phase gets its own detailed plan and ADRs when it starts.

It rests on three research passes made on 8 Dec:
1. a code map of Ask, background power use and the gaps;
2. web research on the broken items;
3. web research on Flutter/Android power and chat UX.

The order stays consistent with the owner's own decisions:
- make what's built real before AI and servers (dec-make-real-first);
- Simple first (dec-simple-first);
- draw it for approval before building it.

The 5 Dec targets still stand: cold start ≤ 0.7 s, a tap shows its change in ≤ 100 ms, 0 dropped frames in a fling.

## What the research found (the facts this plan rests on)

**Power today.**
- The background is already lean. There is no WorkManager, no wakelock, no location updates and no sensors. Alarms are set only for reminders. The browser link listens only while the app is in front. MovingLight is off by default.
- The cost is in the foreground:
  - Each refresh makes **about 55 core calls synchronously on the UI isolate**: 44.75 ms median on the build host, more on a phone (`app/lib/core/view.dart:1391-1615`). It runs after every write, after `sense()`, link calls and syncs. Since Flutter 3.29 the UI isolate runs on Android's main thread, so this blocks drawing and the platform thread together.
  - `sense()` runs **twice on every resume** (`view.dart:800, 809`, `_lendAgain`). Each pass reads Health Connect, usage, up to 300 calendar rows and the clipboard.
  - Refits replay the whole log on the UI isolate on every pause (`view.dart:843-907`).
  - Today's `Timer.periodic(1 min)` rebuilds the whole `YourDay` and is never paused (`screens/your_day.dart:170-176`).
  - The Sleep API is re-subscribed on every resume (`SleepSensing.kt`, `view.dart:1634`).
  - A focused text field blinks its cursor about twice a second (Flutter source).
  - The old-look tickers (Sky 30 fps, Scene 25 fps) go away in M5/M7.
- The FFI hands Dart a raw `*mut Brain` with no lock (`crates/ffi/src/lib.rs:104, 282`). Moving work off the UI thread therefore means **one core isolate that owns the handle and serialises every call**, not shared access.

**+ Ask today.**
- It is a grown sheet (`shell/grow.dart`, `sheets/plus.dart`).
- It has a thread (`AskingThread`, `screens/chat.dart:64-73`) that is kept nowhere. ADR-0150 §3 says keeping it "would need its own op and its own consent".
- `SaidCard` is still in the old look.
- Every answer comes from the core with no model (rules, deeds, day questions, what was kept, search, jobs). Only "Word this with your AI" uses the reader's key.
- Precedents for files kept on the phone outside the log: `settings.json`; `busy-messages.jsonl` in `noBackupFilesDir`.
- No company documents its chat animations. Material's container transform is 300 ms open / 250 ms close. Apple uses springs with bounce 0 on a tap and velocity hand-off on a drag. `OpenContainer` and `Hero` need a Navigator, so the panel is built by hand in the shell's Stack.

**The broken things.**
- **Play Protect (India).** Google's official list has exactly four triggers: `RECEIVE_SMS`, `READ_SMS`, a notification listener and an accessibility service (developers.google.com/android/play-protect/warning-dev-guidance; India post, 3 Oct 2024). `SEND_SMS` is **not** on it, yet three open-source apps removed it to clear the same block. Today's APK has none of the four and no `SEND_SMS` (checked with aapt2). The 7 Dec refusal was the India block (the owner's screenshot), so `SEND_SMS` remains the likeliest cause; it is not proven.
  - Play internal testing installs through the Play Store, so this block doesn't apply: up to 100 testers, no review, US$25 personal account.
  - Developer verification reaches all countries from 2027; it is done inside Play Console at no extra cost.
- **Hindi/Hinglish voice.** Recommended: sherpa-onnx (Apache-2.0, has a Flutter package and a C API) with AI4Bharat's Hindi IndicConformer.
  - About 120 MB int8, MIT, offline.
  - Its 600M multilingual sibling scores 13.2% WER on the Vaani benchmark, the best published figure in the IndicConformer family; no figure is published for the Hindi model itself.
  - Fallback: whisper-small-hindi through whisper.cpp.
  - No phone-sized model publishes a Hinglish score, so it is tested on a phone with real clips first.
- **Model file home.** Cloudflare R2 behind `models.saekhi.com`: free at 290 MB, free egress. Check its SHA-256, ship the Gemma NOTICE and terms. Move to a Play on-device AI pack once on Play.
- **`saekhi` Cloudflare check.** Most likely Worker Previews, live since 22 Sep 2026: branch builds run `wrangler preview`, which needs a `previews` block. None of the repo's five `wrangler.jsonc` files has one. Confirm in the build log.
- **Servers.** The deploy workflow exists. It waits on the owner's `CLOUDFLARE_API_TOKEN` and a Brevo key.

**Gaps, located.**
- (a) **Work hours on a day off:** all-day events are skipped (`Appointments.kt:94-96`), and `life::work_stretches` never checks a day off (`crates/core/src/life.rs:361-394`).
- (b) **New cards refill:** `Session::fresh` tops up to `NEW_CARDS_AT_ONCE` = 10 after every answer (`crates/core/src/session.rs:74, 83, 1236`).
- (c) **Undrawn since M1:** the core still answers `cant_miss`, `fixes`, `size` and `stop` (`life.rs:272-276`), but no Dart reads them.
- (d) **The widget's next is picked in Dart** (`app/lib/core/glance.dart:76-86`), a rule-3 breach.
- (e) **Content:** 139 concepts lack an example and hook (study 86, tech-roles 53), not the 460 the ledger says; 1,670 lack a diagram.
- (f) **Reminders:** nothing checks that an Android alarm actually fires.
- (g) **Verbal:** no GMAT/GRE/CAT verbal content of any kind.
- (h) **A stale test:** `app/test/cost_test.dart:79` still taps an "Ask" tab.

## The strategy, in order

### The owner's answers (8 Dec 2026), recorded in the first commit
- **Chat history:** "Follow me to my paired devices".
- **Play account:** "Not yet, keep sending APKs". `q-play-account` stays open.
- **Order:** "Speed first, then the chat (Recommended)".

### Phase 0 - getting builds onto the owner's phone without Play
1. **The owner tries today's APK** (built from `0d02470`; no `SEND_SMS`, no listener, none of Google's four triggers).
   - The 7 Dec refusal was already the India block: the owner's screenshot read "App blocked to protect your device - This app can request access to sensitive data" (memory `feat-sideload-apk`).
   - `SEND_SMS` is not on Google's list, but three open-source apps removed it to clear this block (GitHub PRs, Sep-Nov 2026). It stays the likeliest cause; today's APK tests it.
   - Until one installs: turn off Play Store > Play Protect > *Scan apps with Play Protect* for the one install, then turn it back on.
2. **If it is still blocked**, the next suspects in order:
   - the container's debug signing key (no upload key yet, `q-upload-key`);
   - the voice-interaction service (the power-button assistant), which is not on Google's list.

   Add `tools/build-apk.cjs --no-assistant` (a sideload manifest that removes the service), so each suspect can be tested alone.
3. **Fallback with no block:** `adb install` from the owner's laptop over USB. Write a short runbook section in `docs/runbooks/run-on-android.md`.
4. **Say once, in the status doc:** developer verification reaches all countries from 2027, so sideloading gets a one-day wait then; Play internal testing is the lasting route. Busy replies and message reading stay out of sideload builds until then.
5. **The owner** unticks *Enable Preview Builds* on the `saekhi` Worker, or reads its build log. I add a `previews` block only if the log says so.

### Phase 1 - frugal by construction (about 1 week)

**The power budget, written as tests and an invariant:**
- Nothing wakes the phone except a reminder the reader set or a switch they turned on.
- A screen at rest draws 0 frames.

**The work:**
1. **A core isolate.** One long-lived isolate owns the `Brain` handle; the UI isolate never calls FFI.
   - Writes draw optimistically (the tick is immediate). The op and the refresh run in the isolate, and the new view comes back as one message.
   - Readings-as-you-type go through the same isolate, behind the existing 150 ms pause.
   - Touches `app/lib/core/brain.dart` and `view.dart`, plus the `app/lib/core/` callers.
2. **Re-read only what changed.** After an append the core returns which answers the op touched (a dependency table in the FFI or wire layer), and only those are re-read. Finishes ADR-0162's "Not done".
3. **Resume does its work once.**
   - Drop the second `sense()` pass.
   - Skip `sense()` if less than 5 minutes have passed and nothing changed.
   - Re-subscribe the Sleep API only when its switch changes.
4. **Timers stop when unseen.**
   - Today's minute timer aligns to the minute boundary, rebuilds only the time text, and pauses when Today is hidden or the app is paused.
   - Every `Timer.periodic` is audited the same way.
5. **Refits move into the core isolate**, keeping their current gates.
6. **The composer** unfocuses when its panel closes; `cursorOpacityAnimates` is never set.
7. **Tests:**
   - an idle test per screen (no scheduled frame and no running ticker after settle);
   - a manifest/Kotlin check (no WakeLock, no WorkManager without an ADR);
   - `cost_test` fixed and given a UI-frame budget of ≤ 8 ms during a write.
8. **ADR:** "The core runs on its own isolate".

**Where it stands, 8 Dec 2026** (built, **not run on a phone**):

- Steps 1, 3, 4, 5, 6 and 7 are built: ADR-0199, ADR-0200, I-91, I-92.
  On the year's log, after a write the screen waits 5.4 ms (target 8),
  and the rest of the refresh, about 42 ms, runs on the core's isolate.
  A write made mid-refresh waits 1-6 ms.
- **Step 2 is deferred, on the numbers.** It was written while the refresh
  held the screen; ADR-0199 moved it off, so what step 2 would save now
  is background work, not frames. Its two forms:
  - **a table of which answers each op can change** is the one kind of
    change here that can leave a screen showing something stale, and most
    writes touch the day, which most answers read;
  - **sharing today's plan within a refresh** (built three or four times
    over, by `day_with`, `week_ahead`, `ward_with` and `moved_with`) saves
    about 4 ms of 42, and needs a revision counter that every one of
    `Session`'s fifteen mutating methods bumps.

  **Revisit when** *Speed on this phone* on the owner's phone shows
  *After your last tap* above 100 ms: then the plan memo first, under
  ADR-0160's rules (keyed by its whole input, answers identical warm or
  cold), and a dependency table only for an answer the memo cannot help.

### Phase 2 - + Ask becomes a chat (about 1 week, drawn first)

1. **Draw it for a yes:** a tap-through prototype artifact, in the October look made better, light and dark, Calm and Pastel. The same drawing proposes where the four undrawn things go (gap c).
2. **Behaviour as proposed:**
   - The key stays on the bar (dec-ask-key). A tap grows a full-height panel out of the key: a hand-built container transform in the shell's Stack, `PaperSprings.open` with bounce 0. Drag down to dismiss, handing the finger's velocity to `PaperSprings.thrown`. Reduce Motion gets a 140 ms fade (`PaperMs.fade`).
   - Inside: today's conversation, newest at the bottom (a lazy reversed list). The composer follows the keyboard frame by frame. *Or bring something in* shows when empty. The live reading stays, and nothing changes until the ink button.
   - At the top: **Chats** (history grouped Today / Yesterday / Earlier, with search, long-press delete, and *Clear all* in Settings > Privacy) and **New**.
   - A sent line rises 8 dp with opacity over about 220 ms on the one curve. Saekhi answers with the core's own cards: an offer, a day answer, found notes, a job. There is no fake typing. An AI answer, when the reader has a key, is batched once per frame.
   - An old chat shows what was asked and answered then, with its time. Tapping an old question asks it again now, because answers are about the moment.
   - Accessibility: a live region on the completed answer only; 48 dp targets; 200% text.
3. **History follows the reader's paired devices** (the owner's answer), so it lives in the op log.
   - **Schema 42 to 43 (40 and 41 went to the goldmine plan's steps 3 and 4, 42 to gap (a2)), via the `new-op` skill and an ADR superseding ADR-0150 §3.**
   - **New ops:**
     - a said line (chat id, the reader's words);
     - Saekhi's answer as a reference (kind plus the id of the task, note or concept it touched), not a copy of derived text, so rule 2 holds;
     - a chat forgotten.
   - **A meeting's name never enters a chat op (I-87).** An answer that showed one is stored by kind only.
   - **The ops travel over the hinge like any other** (not `stays_on_device`).
   - **Consent, per rule 4 and ADR-0150 §3:** the first chat asks once, "Keep your chats on your devices?". The answer is an op, withdrawable in Settings > Privacy. With it off, the chat lives while the panel is open, as today.
   - **Deleting:** a chat forgotten op hides the chat on every device. The log is append-only, so the words stay underneath, and the chat says so.
   - **The ADR weighs real erasure by crypto-shredding:** each chat's words are encrypted under their own key, and forgetting deletes the key everywhere. That costs keys travelling over the hinge, and history lost on a restore from backup. It is built only if the ADR shows it holds.
   - **The chat list is a projection over these ops**, built in the core and lazy, newest first.
   - **Actions taken from a chat are still their own ops, as today.**
4. Retire `SaidCard`'s old look and give `JobCard` and `DeedOffer` the paper kit.
5. **Tests:**
   - the conversation survives close and restart;
   - it reaches a paired device (two host cores over localhost, like `link_core_test.dart`);
   - a forgotten chat vanishes on both;
   - no meeting name in any chat op;
   - with the keep switch off, nothing is written;
   - Enter still writes nothing;
   - idle with the keyboard down = 0 frames;
   - goldens at 2 widths × 2 themes × 3 sizes;
   - an old log replays unchanged at the chat's schema step (43 went to
     repeating tasks on 12 Dec, ADR-0211, so the chat takes the next free one).

**Where it stands, 8 Dec 2026:** step 1 is drawn, at
`docs/prototypes/ask-chat.html` (https://claude.ai/artifact/WL7252aY8FDTzvjFm1cmU1).
Nothing else is built until the owner answers `q-ask-chat-look`.

### Phase 3 - the smaller gaps (about 1 week; verbal content runs alongside Phase 5)
- **(a) Days off.** A day off (the DayOff rule, *"I'm off today"* in Ask, and a Days off list in Work hours) clears work stretches as well as study. An all-day busy event on a work day is offered once in Needs you as *Day off?*, without reading its title. Core change in `life::work_stretches`; ADR, and a schema step if a new op is needed.
- **(b) New cards a day.** A daily ceiling, so the count goes down and the day can end: 10 new cards, then *Done for today*, with *10 more* for those who want it. Follows the learner-model skill and its evidence gate.
- **(c) The four undrawn things**, placed as drawn in Phase 2:
  - the day's size and *Time to stop* become Today's sentence when they apply;
  - *Can't miss this week* becomes an Edit Today section, on in the Student setup;
  - the fixes become rows in Needs you.
- **(d) The widget's next** comes from the core, pulled forward from M8 because it breaks rule 3.
- **(e) Content.** Write the 139 missing examples and hooks. Add diagrams only where a real structure exists. Correct the ledger's 460.
- **(f) Reminders proven.** *Ring a test reminder* in Speed on this phone schedules one a minute out and reports whether it rang (`NudgeHeard`). Plus the owner's test on their phone.
- **(g) Verbal content:** GMAT Focus Verbal, GRE Verbal and CAT VARC bundles, written like quant. A content track over weeks, not one step.
- **(h)** Fix `cost_test`.

**Where it stands, 8 Dec 2026** (built while the drawing waits, **not run on a phone**):

- **(d) is built.** `day::next_from` in the core names the widget's next block
  from each instant it changes. It is sent as `next_from`, beside
  `said_from`. `glance.dart` reads it through `DayView.nextAt`, and
  `DayBlock.acts` is gone from Dart.
- **(f) is built.** It is not proven by `NudgeHeard`, as written above: a
  test reminder is kept out of what the core learns from heard nudges
  (ADR-0138). `Nudges.kt` keeps when it was posted instead. The row is in
  Settings > Data, beside *Speed on this phone*.
- **(h) was done in Phase 1, step 7.**
- **(a) is narrowed.** `Rule::DayOff` means *kept free of study*: the core
  says it back as *"Sundays kept free of study."* So it must not clear work
  hours, and a weekly day off from work is already a day with no work
  slot. What is left is a one-date day off (a holiday, leave) and the
  all-day event offered as *Day off?*. That is a schema step with its own
  ADR, after Phase 2's schema 43. **Built 8 Dec 2026 at schema 42 instead** (ADR-0203, `feat-day-off-once`), while Phase 2 waits on the owner's drawing. 43 then went to repeating tasks (ADR-0211, 12 Dec) and 44 to easy days (ADR-0214, 12 Dec); the chat takes the next free step.
- **(e) is done.** All 139 concepts now carry an example and a hook
  (tech-roles 53, study 86), so every one of the 2,045 does. Each batch was
  checked by `tools/check-content.cjs` and read for accuracy. Writing them
  found one wrong explanation (`tech/dsa/amortised`), now corrected.
  Diagrams stay where a real structure exists.
- **(b) waits on the owner** (`q-new-card-ceiling`); **(c) waits on the
  drawing's** question 3; **(g)** is a content track.

### Phase 4 - Simple first M4-M9 (about 3 weeks; already approved)
- **M4:** the rest of the sheets.
- **M5:** Path and You.
- **M6:** Settings in five rooms, and Review.
- **M7:** a 30-second day one (drawn first), and the Atlas.
- **M8 and M9:** the eight widgets.

Each milestone goes to the owner as a test APK, the way Phase 0 settles. Play internal testing replaces this once the owner opens the account.

### Phase 5 - the agreed queue (about 8-10 weeks)
- Smart files.
- Group splits.
- One group, three uses (class, team).
- The rest of the working day: holidays done in Phase 3; ~~*"I work 9 to 6"* in Ask~~ (built 8 Dec 2026, `feat-ask-work-hours`); open a meeting; action items.
- The laptop app.

### Phase 6 - after the Play closed test (decided, needs money, servers or models)
- Hindi/Hinglish voice: sherpa-onnx with IndicConformer, tested on a phone first.
- The model file on R2.
- Deploy the servers (owner's token), then Horizon on.
- Optional Google sign-in, sync and connectors.
- Reminders by place.
- Learning beyond exams, the right app to learn in, and a daily idea.
- A re-plan notification.
- Practice phase 2, a yearly letter, a water reminder.
- The five themes and the eaglet.
- iPhone catch-up.
- Closed test, then production.

## What I need from the owner
- Whether today's APK installs: yes, or the same block.
- The Cloudflare preview-build switch or log.
- A yes on the Phase 2 drawing (the chat, and where the four undrawn things go).

## The first commit (when building starts)
- Memory nodes in `docs/memory/graph.json`, with the owner's words verbatim:
  - a decision for chat history in the log, following paired devices;
  - a decision for speed first;
  - `q-play-account` updated with "Not yet, keep sending APKs";
  - a feature node for the core isolate;
  - a feature node for Ask as a chat.
- The corrected content count in `docs/feature-ledger.md`.
- Then Phase 1, step 1.

## Critical files
- Core isolate:
  - `app/lib/core/brain.dart`, `app/lib/core/view.dart` (refresh, `sense`, refits);
  - `crates/ffi/src/lib.rs` (the dependency table after append);
  - `crates/wire/`.
- Timers and resume: `app/lib/screens/your_day.dart`, `app/lib/shell/shell.dart`, `SleepSensing.kt`.
- Chat:
  - `app/lib/shell/bar.dart`, `app/lib/shell/grow.dart`, `app/lib/sheets/plus.dart`, `app/lib/screens/chat.dart`;
  - `app/lib/design/paper/tokens.dart` (springs and ms; reuse, add nothing);
  - a new core module for the history format.
- Gaps:
  - `crates/core/src/life.rs`, `crates/core/src/session.rs`, `crates/core/src/rules.rs`;
  - `app/lib/core/glance.dart`, `Nudges.kt`;
  - `content/study.json`, `content/tech-roles.json`.

## Verification (every phase)
- `cargo test`, `clippy`, `fmt`.
- `flutter analyze`, `flutter test`, and the camera (`flutter test test/shots/shots.dart`).
- Rebuild `libbrain.so` for both ABIs, then `node tools/core-freshness.cjs`.
- The new idle tests and `cost_test` with `SAEKHI_YEAR`.
- On the owner's phone, through the test APK:
  - *Speed on this phone* (late frames, last tap);
  - the test reminder;
  - a 30-minute script compared build to build.

  This container has no device or KVM, so battery numbers come only from the phone.
- A read-only review before each phase is called done, every finding checked.
- Record in `docs/memory/graph.json` in the same commit (the owner's words verbatim). Update the "Where Saekhi stands" doc and the feature ledger.

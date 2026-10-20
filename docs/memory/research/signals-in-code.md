# Nogging: what the app reads about the reader today, what the core already decides, and what an "Alfred/Jarvis" would still need

Research only. Nothing in the repo was edited. Line numbers are against the working tree as of 20 Oct 2026, with `SCHEMA_VERSION = 17` (`crates/core/src/lib.rs:149`).

---

## 0. What the two screenshots show

**"App was denied access" on *App usage data*.** This is Android's **restricted-settings** block, not a refusal by Nogging. Android applies it to some special accesses when an app was installed from a file (the owner's release APK) rather than from an app store. The screen-time feature as built cannot be switched on in that build until the owner does this: **Settings > Apps > Nogging > ⋮ > Allow restricted settings**. That menu item appears only after one blocked attempt. Then they open Usage access again. A Play install should not hit this; check on the owner's Android version.

The app's own copy doesn't cover this case. `_ScreenTime` only says *"Your phone is not allowing this yet. Turn on Usage access for Nogging in Android settings"* (`app/lib/sheets/settings.dart:1650-1657`). That is a copy fix and needs no ADR. The plan already lists restricted settings for sideloaded builds, but only under the notification catch (`docs/plans/2026-10-19-the-plan.md:1675`).

**The You header.** It is the short sky (`app/lib/screens/you.dart:171`, `_ShortSky`), with the gear placed over it (`you.dart:219`), then the census ruler and *0 of 237 held*. The gear opens Settings as a **sheet** (`showSettings` → `showSheet`, `settings.dart:64-66`), not a screen. Every signal switch the owner is asking about lives in **Settings > Your rhythm** (`settings.dart:120-129`: `_Routine`, `_Kept`, `_Sleep`, `_ScreenTime`) and in **How it learns** (`settings.dart:185`, `_Learning`). A redo of the top of You and Settings is therefore also a redo of where consent is given and shown.

---

## 1. Every signal about the reader that the app reads or could read

### 1A. Signals from outside the app (phone)

| Signal | What is read, where | System gate | Log consent (op) | What the core does with it | Deliberately not read, and why |
|---|---|---|---|---|---|
| **Screen time today, as one total** | `ScreenTime.kt:90-122` sums `SCREEN_INTERACTIVE`→`SCREEN_NON_INTERACTIVE` since local midnight. Dart: `core/screen.dart:58`. Asked on every resume by `CoreHostState.sense()` (`core/view.dart:1212-1221`, on resume at `:643`, at launch at `:897`). Also asked by the Settings row (`settings.dart:1602`). | `PACKAGE_USAGE_STATS` (`AndroidManifest.xml:83-85`). The reader grants Usage access in system settings; checked at `ScreenTime.kt:67-82`. | `WatchingAllowed { granted }` (`op.rs:460`), via `Companion::may_watch` (`projection/companion.rs:1132`). Checked on the Dart side (`view.dart:1216`) and again in the core (`session.rs:1786`, `screen_minutes.filter(\|_\| companion.may_watch())`). Written by `_ScreenTime._set` (`settings.dart:1615-1621`). | `day::plan`: over `LONG_SCREEN_DAY` = 240 min (`day.rs:63`), a 10-min *Away from the screen* block goes before the first block (`day.rs:329-352`), worded by `rest_why` (`day.rs:597`), and the day's sentence changes (`day.rs:658`). Nothing else. | **Which apps were used.** `ScreenTime.kt:113`: *"Every other event names an app. Not read."* ADR-0103 §4: *"Only the total minutes today are read, per call, and handed to the core; which apps were used is never read into the app, and nothing about it is kept."* I-79 pins it. **Never stored.** |
| **Sleep (Health Connect)** | `Rest.kt:116-153`: every `SleepSessionRecord` in the last 60 days (`DAYS`, `:50`) as `{woke_ms, minutes}`, measured end to end with no stages. Dart: `core/rest.dart:164` (`Rest.read`). Read for the **day plan on every resume and launch** (`view.dart:1215`). Read for the **finding** in Settings only once the log has 40 ops or more (`rest.dart:112`, `settings.dart:1421-1540`). | `health.READ_SLEEP` (`AndroidManifest.xml:74`), checked at `Rest.kt:101-107`. Asked when the reader taps the row (`settings.dart:1516`). | **None.** See §4, discrepancy 1. | (1) `Session::rested` (`session.rs:1958`) → `rest::rested` (`rest.rs:129`): recall after short nights (under 6 h, `rest.rs:53`) against full ones. Needs 20 reviews per side and 5 short nights (`:60-64`), and a gap of 10 points or more before it says anything. (2) `day::last_night` (`day.rs:189`) → capacity cut to 60% (`AFTER_SHORT_NIGHT`, `day.rs:38`) and quiet hours from 22:30 (`day.rs:72`). | Steps, heart rate, stages, any writing (`Rest.kt:36-41`). ADR-0073 §3: *"It may not touch the schedule"* (FSRS, I-24). ADR-0073 §1: never an op, *"the most sensitive thing in the product and the least necessary."* |
| **Clipboard** | `Catching.kt:77-87`. Read only when the app comes to the front (`main.dart:548-560`); Android 10+ allows nothing else. | None exists. | `CatchingAllowed { source: Clipboard }` (`op.rs:594`), `Shape::may_catch` (`projection/shape.rs:188`). | Offered as a capture. Nothing is written until *Keep* (ADR-0080 §1). | Screenshots are no longer noticed (ADR-0083). `Catching.kt:47` answers `screenshot: false`. |
| **The screen, when asked for** | A share into the app (`MainActivity.kt` `imageFrom`/`recognise`, ML Kit OCR). The *Keep the screen* tile (`ScreenKeeper.kt`, ADR-0112). A long press of power once Nogging is the assistant (`Assisting.kt:85-170`, `AssistStructure`, ADR-0114). | MediaProjection prompt each time; assistant role; share sheet. | None: the press is the asking (AGENTS rule 4, the ADR-0112/0114 paragraphs). | `Session::arrival` (`session.rs:2226`): which concepts the screenshot touches. Written only on *Keep*. | Anything without a press. The 19 Oct plan refuses *"Ambient screen reading for proactive tips (the Magic Cue kind)"* and *"An accessibility service in any Play build"* (`plan.md:1815,1845`). |
| **Microphone** | `Speech.kt` (dictation) and `Ears.kt`/`Listening.kt` (recording a room). Started only by a tap. | `RECORD_AUDIO` (`AndroidManifest.xml:27`), asked at first use. | None: an explicit tap. | `voice.rs`: concepts named, cleaned text, the ops. `intentions.rs`: *"remind me…"* becomes a task (ADR-0116). | Audio is never kept (`voice.rs` header). No background listening. |
| **Shared links and text** | `reading.dart` fetches the page once, after *Keep* (ADR-0102/0115). | Share sheet. | None: an explicit action. | `page.rs` extracts the words, then search and `related`. | |
| **Calendar** | **Written only, never read.** `Appointments.kt` uses `ACTION_INSERT`. | None. | None. | `dates.rs` finds dates in notes (ADR-0111). | ADR-0108 proposes reading busy/free times behind `CalendarAllowed`. **Not built**: there is no op in `op.rs`. The plan defers it: *"Reading the calendar or app categories (ADR-0108's grants). They are not in this round."* (`plan.md:1834`). |
| **Clock and UTC offset** | Every query. | | | An argument, never an op (I-4). | |

### 1B. Signals inside the app (the log)

- **Always recorded, because each is an explicit action:**
  - reviews with grade and `took_ms`
  - captures and notes
  - `TaskSet`/`TaskDone`/`TaskDropped` (`op.rs:629`)
  - `RoutineSet` (days, hour, minutes; `op.rs:438`)
  - `ToneChosen`, `GoalSet` (the exam date)
  - `SuggestionFollowed` (`op.rs:500`), the only feedback signal (ADR-0016 §3)
  - `NoticeShown` (`op.rs:508`)
  - the ladder ops, `TodayComposed`, `KeywordsSet`
- **Recorded only with `ObservingAllowed`** (`op.rs:474`). It is asked at first start (`main.dart:731-735`) and can be switched in Settings (`settings.dart:495-505`). Covered: `revealed_ms`, `via` (voice or tap), `ReviewLeft`, `PlaceVisited` (`main.dart:679`). The boundary refuses these without the grant (`crates/wire/src/lib.rs:3092,3466,3480,3497`, I-47). The fold is `projection/usage.rs:141`, and it forgets everything on withdrawal (ADR-0057 §4). The reader sees the receipt in `Session::noticed` (`session.rs:1449`).

### 1C. Browser-only signals (the extension)

- `chrome.idle`, gated by `WatchingAllowed` (`extension/src/background.js:546-557`). The popup asks for it as *"Idle to active, nothing else."* (`extension/src/popup.js:1312`).
- Drift timing on host names the reader chose, gated by `DriftingAllowed` (`op.rs:679`, `shape.rs:227`, `background.js:575-610`, `drift.rs`). ADR-0099, under Consequences: *"The phone has no equivalent."*

---

## 2. What the core already decides on the reader's behalf

| Behaviour | Where | Notes |
|---|---|---|
| **The day plan.** Blocks, a sentence for the day, and nudges. | `day::plan` (`day.rs:204`), composed by `Session::day` (`session.rs:1758`). Drawn as `Band::Day`. Alarms set by `Nudges.kt` (`setWindow` ±10 min `:167`, at most 8 `:66`, re-set after reboot `:229`). | Capacity: routine minutes, or 30 (`day.rs:35`); ×60% after a short night; ×130% within 14 days of the exam. Order: owed tasks, review (max 25 min), chosen-time tasks, next concept (15 min), tomorrow's tasks. A break after 50 min. Quiet hours 23:00–07:00. **Nobody is nudged who never said when** (`day.rs:438-457`, I-78). |
| **Companion check-in**: one notice and a plan of up to 4. | `Session::check_in` (`session.rs:960`), `Companion::notice` (`companion.rs:1356`) over `REPERTOIRE` (`:278`), `Companion::plan` (`:1511`, `PLAN_LIMIT` 4). Shown once on Today, then `NoticeShown` is written (`screens/today.dart:1452-1470`). | 11 `NoticeKind`s (`op.rs:1305`): KnownButSlow, SavedAndNeverOpened, ReadingWithoutReviewing, SlippingWhileSaving, NothingDue, BackAfterAbsence, ExamPace, PrincipleTravelled, plus the rapport-gated BestHour, KnownRhythm, NeverTakesThese. Rapport and archetype come from active days (ADR-0016). `absence_after` (`:1245`) learns what "away" means for this reader. |
| **Study-habit mirror.** The only existing habit tracker. | `Companion::kept` (`companion.rs:1045`), shown as `_Kept` under the routine. | ADR-0035: a 28-day distribution by weekday, *"nothing is consecutive and nothing resets"*. It offers to **remove** a never-kept day from the routine. |
| **What to study next** | `agenda` (`session.rs:680`, `next_to_learn`); `lead` (`:765`: slipping, then gateway, then queue); `worth_doing` (`:2151`, exam value); `mix` (`:1293`, which path leads); `pacing` (`:1396`); `sitting` (`:1418`); `forgetting` (`:1711`); `outlook` (`:2046`, `at_risk`); `to_do` (`:1728`, `todo.rs`); `refit` (`:871`, the personal FSRS curve). | All are folds over the log (ADR-0017/0029/0056). Silent until there is evidence (I-29). |
| **Diagnosis** | `diagnose` (`session.rs:1492`), `diagnose_card` (`:1530`). | ADR-0038. |
| **Resurfacing** | `related` (`session.rs:2464`, from the index, ADR-0115); `sources_of`/`source_counts` (*"2 of yours on it"*, ADR-0090). | The resurface query (plan M26, ADR-0130) is **not built**. |
| **Intentions, dates, keywords** | `intentions.rs` (ADR-0116), `dates.rs` (ADR-0111), `keyword_hits` (`session.rs:1793`). | Found, never stored, until the reader taps. |
| **Rest finding** | `rested` (`session.rs:1958`). | One sentence, rarely. |
| **Drift notice** | `drift_notice` (`session.rs:1671`). | **Browser only.** |
| **Feature ladder** | `projection/readiness.rs`. | Volunteers one feature at a time and never gates any (I-14, ADR-0071). |
| **Home-screen widget** | `core/glance.dart`. | Headline, cards due and minutes only. No streak, countdown or score. |
| **AI wording** | `sheets/ask.dart`, `core/ai.dart` (the reader's own key, ADR-0070). | It can explain a concept or a capture. ADR-0015 §1: *"The core decides; a model may only rephrase."* |

**Accepted but not built**, which is where an assistant would plug in:

- **ADR-0107 §5:** `suggest(now, signals)` and `interests(now)`. There is no `fn suggest` or `fn interests` anywhere in `crates/`.
- **ADR-0108:** `CalendarAllowed`, `FocusAllowed` (Study mode), `KindsAllowed` (screen time by category), and actions on nudges. None of these are in `op.rs`, and `Nudges.kt` posts no actions.
- **ADR-0109:** notification reading, named places, new-photo noticing. All unbuilt. Its accessibility reader was replaced for Play by ADR-0114.
- **On the phone, the companion never speaks first.** ADR-0015 §8's one unprompted notice a day exists only in the browser. The phone's only proactive output is the day plan's nudges, and only for a reader who set a routine or chose a time.

---

## 3. Gaps between today and the owner's assistant

### G1. "Use data from Digital Wellbeing"

- **What it means technically.** Google's Digital Wellbeing exposes no API to other apps. Its numbers come from the platform's usage statistics, which Nogging already reaches through the `PACKAGE_USAGE_STATS` it declares. So the request means reading more of `UsageStatsManager` than ADR-0103 §4 allows.
- **What is reachable** (all to be verified on a device):
  - per-app foreground time
  - unlocks (`KEYGUARD_HIDDEN` events)
  - screen on and off (already read)
  - the app's Android category (`ApplicationInfo.category`; package visibility may limit this)
- **What is not reachable publicly** (to the best of my knowledge): Digital Wellbeing's notification counts, its Bedtime or Focus mode state, and its app timers.
- **Retention.** Raw events and daily aggregates last only days to about a week. This matters for "habits" (see G3).
- **What would have to be superseded:**
  - **ADR-0103 §4** ("only the total") and the wording of **I-79** (*"which apps were used never leaves `ScreenTime.kt`"*).
  - **ADR-0015** "What was rejected": *"Ambient app/usage monitoring … Revisit only alongside a decision to ship a native agent, which is an ADR of its own."*
  - **ADR-0099**: the drift notice is browser-only. Its revisit condition, *"A phone platform offers a per-app time signal behind an ordinary permission"*, is not met, because usage access is not ordinary.
  - The **19 Oct plan's deferral** of app categories (`plan.md:1834`).
- **Options for the owner:**
  1. **Build ADR-0108's `KindsAllowed` as written.** Only category minutes reach the core (video, social, game), and app names stay in Kotlin. This needs only a new grant and a schema step, and supersedes nothing in ADR-0103 beyond adding the grant.
  2. **Phone drift on apps the reader names.** Extend ADR-0099's `DriftingAllowed` idea to package names the reader picks ("Instagram, after 20 min"), with an I-75-style invariant. This is a new ADR superseding ADR-0099's browser-only scope and ADR-0103 §4, but only for the named apps.
  3. **A Digital-Wellbeing-style per-app dashboard.** This collides with the taste refusals: ADR-0099 §6 refuses *"a weekly total, a comparison"*, ADR-0103 §5 refuses *"a productivity score"*, and the plan refuses *"week-over-week comparisons"* (`plan.md:1842`). It would also need Play's usage-access scrutiny. Not recommended, but it is the owner's call.
- **A cheap fix that needs no ADR.** Subtract Nogging's own minutes inside Kotlin. Today the 4-hour threshold counts screen-on time including studying in Nogging. ADR-0103 §4 actually says *"total foreground time"*, which the code does not measure.
- **Any wider reading needs its own grant.** `WatchingAllowed` must not be widened again (see §4, discrepancy 2). ADR-0057: *"a grant must never widen under somebody who is not looking."*

### G2. "Health and all other stuff"

- **What Health Connect could offer:** steps, exercise sessions, heart rate, resting heart rate, heart-rate variability, sleep stages, and mindfulness sessions. Each has its own permission and its own Play justification.
- **What would have to be superseded:**
  - **ADR-0073** §2 and its revisit line: *"A second signal earns its place. Steps and heart rate do not have one today."*
  - **ADR-0108**'s Exercise row: *"Not now. ADR-0073 reads sleep only because sleep is how memory consolidates; training has no such link."*
- **A Play risk already noted.** It is unclear whether a study-planning app fits Health Connect's approved uses (`plan.md:1740,1773`). *"Keep or drop Health Connect sleep in the first build"* is still open (`plan.md:96`).
- **What must hold whatever is added:**
  - ADR-0073 §3 / I-24: no health signal may touch FSRS.
  - Anything said needs an evidence gate in the style of `rest.rs`, under I-29.
- **Fix the missing sleep consent op first** (§4, discrepancy 1), before adding a second health type.

### G3. "Better tracking of the user's habits" means history, and the repo forbids keeping signal history

- **The conflict.** Habits need weeks of signal. ADR-0073 §1, ADR-0099 §3, ADR-0103 and I-79 make every outside signal an argument held *"in memory for the length of one query"* (ADR-0073, Consequences). None of it may be written.
- **Option 1: ask the platform again each time.** All ADRs stay intact. The window is limited:
  - Health Connect reads only about 30 days from before the first grant unless the history permission is held. `Rest.kt` asks for 60. Verify.
  - Usage stats keep detail for only days.
- **Option 2: a device-local, non-synced, deletable signal cache outside the op log.** It would be shaped like `ai-cache.json`, excluded from backup in `backup_rules.xml` (ADR-0113), and fed to core queries as an argument window.
  - This is a new class of state and needs a new ADR.
  - It does not break rule 2 if the core treats it as a droppable cache.
  - It does supersede ADR-0073's "one query" consequence and ADR-0099 §3's *"never totalled across sittings"*.
- **Option 3: signals as ops.** ADR-0073 rejects this explicitly (*"could never be corrected and never withdrawn"*), and so does ADR-0099. It would need a superseding ADR saying so out loud. Not recommended.
- **Self-reported check-ins** (energy, mood, "slept badly"). These are explicit actions, so rule 4 is fine. They are not refetchable, so they would be ops, which is permanent and synced: a sensitive new op kind that needs its own ADR.
- **What already exists without any new permission.** The core already tracks study habits richly from the log: best hour, rhythm, absence, kept-routine distribution, where reviews are put down, hesitation, and voice share. The honest pitch is to extend these rather than start a parallel tracker.

### G4. "The Rust brain decides how to help"

- **The hook is already accepted.** ADR-0107 §5's `suggest(now, signals)` extends `day::plan`, with *"At most three a day, never a streak, never a count."*
- **Where new signals would enter.** Extend `day::Signals` (`day.rs:175`) with category minutes, calendar busy times, and any health fields. Each must be filtered inside the core by its `may_*` answer, as `session.rs:1786` already does for screen time. That keeps rule 3: all decisions stay in `crates/core`, and Kotlin only measures.

### G5. "Suggest topics based on this tracking"

- **What the ADRs allow.** `interests(now)` (ADR-0107 §5) is limited to *"their own doing inside Nogging only … never from another app's content"*. ADR-0108 says *"never from what they do anywhere else"*.
- **Options:**
  1. **In-app only**: captures, shares, notes, reviews. Fits the existing ADRs.
  2. **App categories as a weak timing hint**: *"video-heavy day → a 6-minute review fits"* (ADR-0108's own example). This needs `KindsAllowed`.
  3. **Reading other apps' content** to pick topics. This conflicts with ADR-0107 §5, ADR-0108, the plan's refusal of ambient screen reading, and Play's accessibility policy (ADR-0114 Context). It would need a superseding ADR, and it cannot ship on Play.

### G6. "Like Alfred or Jarvis": proactive and conversational

- **Proactivity.** A reader with no routine gets no nudges by design (I-78). Any "speaks first without being asked" behaviour is a deliberate supersede of ADR-0103 §3 and ADR-0015 §8 (*"No routine set means it never speaks first, and that is the default"*), and it has to fit the taste skill's *"one budgeted interruption, usually unspent."*
- **Conversation.** ADR-0015 rejected *"Chatbot over the data"* and *"Forecloses. A generative layer that can state facts."* The plan's route is **M25 Ask** (retrieval with citations first, then optionally the reader's own key) and **M34** (on-device Gemini Nano, read aloud with text-to-speech).
- **What is missing:**
  - spoken answers (text-to-speech)
  - voice commands beyond *"remind me…"*
  - one assistant surface
- **The long press.** Nogging can already hold the assistant role (ADR-0114), but the long press only keeps the screen. Opening an Ask or "what now" panel from it would be a new ADR extending ADR-0114.

### G7. The other accepted ADR-0108 powers, none built

- `CalendarAllowed`: deferred.
- `FocusAllowed` / Study mode: plan M24.
- Notification actions: plan M20.
- Next-action widget: plan M21.
- Notification catch, which would also give interruption counts: plan M30.

### G8. Schema numbering

The plan reserves steps 18–22 (`plan.md:745,1755`). Any new grant (`KindsAllowed`, an apps grant, a sleep or health grant, `CalendarAllowed`) takes step 23 or later, or the plan is renumbered by a new ADR. The `new-op` skill applies to each one.

---

## 4. Discrepancies found (noted, not fixed)

1. **Sleep is read and used with no consent op.**
   - ADR-0073 §1 says *"Consent to read at all is still an op, because consent must be auditable and withdrawable"*, and `rest.rs:17-18` says the same.
   - No such op exists in `op.rs`.
   - `sense()` reads nights on every resume with no op check (`view.dart:1215`), and `Session::day` uses them unfiltered (`session.rs:1785`).
   - This is in tension with AGENTS rule 4 (*"only the op means the user agreed it should be"*) and I-20. I-79 gates only screen time.
2. **`WatchingAllowed` means two different things.**
   - In the browser it is asked as *"Idle to active, nothing else."* (`popup.js:1312`).
   - On the phone ADR-0103 §4 reused it for the screen-time total, and the op syncs across devices.
   - ADR-0099 calls exactly this kind of widening forbidden by ADR-0057. The double gate (Usage access) softens it but does not remove it.
3. **Screen time measures screen-on time, not foreground time.** `ScreenTime.kt` counts screen-on time, including time spent in Nogging. ADR-0103 §4 says *"total foreground time"*.
4. **The restricted-settings case on sideloaded builds** is not handled in the Settings copy (`settings.dart:1650-1657`). See §0.
5. **A stale manifest comment.** `AndroidManifest.xml:60-61` says *"This app posts nothing else, ever - there are no reminders"*, while `Nudges.kt` posts nudges. The plan's M01 already lists this.
6. **The sleep window may be shorter than asked.** `Rest.kt` asks for 60 days. By default, Health Connect probably serves only about 30 days from before the first grant. Verify on a device.

---

## 5. Where the owner's wish meets a repo rule

| Owner wish | Rule or ADR in the way | Options |
|---|---|---|
| Digital Wellbeing per-app data | ADR-0103 §4, I-79, ADR-0015 (rejected), ADR-0099, the plan's deferral | `KindsAllowed` categories only; or named-app drift; or a full per-app view, which breaks the taste refusals. Each needs a new grant op. |
| Health beyond sleep | ADR-0073 §2 and its revisit line, ADR-0108's Exercise row, Play's Health Connect policy | One new type at a time, each with its own ADR, its own `may_*` and an evidence gate. Never into FSRS. |
| Habit tracking over time | ADR-0073 §1 and Consequences, ADR-0099 §3, rule 2 (if stored as derived state) | Re-ask the platform; or a device-local cache with a new ADR; ops are rejected. |
| Topics from tracking | ADR-0107 §5, ADR-0108 ("never from what they do anywhere else") | In-app only; or categories as a timing hint; reading other apps cannot ship on Play. |
| A proactive Jarvis | ADR-0015 §8, ADR-0103 §3, I-78, taste ("one budgeted interruption") | Keep "nobody nudged who never said when", or supersede it explicitly. |
| A conversational Jarvis | ADR-0015 (chatbot rejected; generative facts foreclosed), I-31, I-33 | The plan's M25 (cited retrieval) and M34 (on-device model). The core still decides; the model only words. |
| Any "health score", "habit score" or streak | Taste skill, ADR-0035, ADR-0103 §5, ADR-0099 §6, `glance.dart` | Findings said as sentences, as `rested` and `kept` do, never as scores. |

---

## 6. Questions to put to the owner

1. **Digital Wellbeing:** categories only (ADR-0108 `KindsAllowed`), apps you name for a drift notice, or a full per-app view (which breaks the no-totals and no-comparison rules)?
2. **Health:** which signals beyond sleep, and what should each change? The day's size, break placement, or a one-line finding? Accept that Play may refuse them.
3. **History:** may Nogging keep a private, on-phone, non-synced, deletable store of these signals, or must it only ask the phone again each time?
4. **Proactivity:** may it speak without a routine, and how many times a day at most?
5. **Topics:** only from what you keep and study in Nogging, or also hinted by what kind of apps you use?
6. **The missing sleep consent:** fix it now with a consent op (a schema step), before anything new is added?
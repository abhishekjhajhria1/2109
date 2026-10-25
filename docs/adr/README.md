# Architecture Decision Records

Numbered, immutable records of decisions where real alternatives existed.

**Why these exist:** code tells you *what*. Git tells you *when*. Neither tells
you *why*, or what was rejected and for what reason. That is the context a new
developer or agent cannot reconstruct, and it is the context that stops them
from re-making a mistake you already made.

## Rules

1. **Immutable.** Never edit the body of an accepted ADR. Supersede it with a new one.
2. **Numbered sequentially**, zero-padded to four digits.
3. **A schema change requires an ADR.** Enforced in CI.
4. **Record the rejected options and why.** An ADR listing only the winner is half useless.
5. **Every ADR names a revisit condition.**

## Seven ADRs are not in this directory

The app and design ADRs — 0009, 0010, 0024, 0025, 0028, 0032, 0033 — were
removed on 2 Sep 2026 with the Flutter app they described. **This breaks rule 1
above and it was a deliberate exception, not an oversight.** They are in
`../../constellation-surfaces-removed-2026-09-02.zip` under `docs/adr/`, and
their substance is summarised in
[`../../WHAT-WE-ARE-BUILDING.md`](../../WHAT-WE-ARE-BUILDING.md) — Parts 9, 10
and 11.

Surviving ADRs and about forty code comments still cite them. **Since 29 Sep
2026 a citation resolves through this index**: each row below points at the
section of [ADR-0100](0100-seven-deleted-decisions-recorded-again.md) that
records the decision as it stands in the code today, including what later ADRs
changed. The numbers are **not** to be reused. Numbering continues from the last row of the index below.

## Index

| # | Title | Status |
|---|---|---|
| [0001](0001-append-only-op-log.md) | Append-only op log as single source of truth | Accepted |
| [0002](0002-rust-core-three-surfaces.md) | Rust core compiled to three surfaces | Accepted |
| [0003](0003-shared-concept-dag-exam-overlays.md) | Shared concept DAG with per-exam overlays | Accepted |
| [0004](0004-api-inference-not-self-hosted.md) | Use hosted LLM API, not self-hosted models | Accepted |
| [0005](0005-op-schema.md) | The op schema | Accepted |
| [0006](0006-capture-carries-its-length.md) | CaptureSaved carries the content's length | Accepted |
| [0007](0007-extension-seams.md) | Four seams that make this extensible | Accepted |
| [0008](0008-fsrs-6.md) | FSRS-6 as the memory model | Accepted |
| 0009 | Design both surfaces before building either | **REMOVED 2 Sep 2026** — as it stands now: [ADR-0100 §1](0100-seven-deleted-decisions-recorded-again.md) |
| 0010 | Grade buttons show intervals, not temperatures | **REMOVED 2 Sep 2026** — as it stands now: [ADR-0100 §2](0100-seven-deleted-decisions-recorded-again.md) |
| [0011](0011-the-server-and-what-we-keep.md) | The server, and what we keep | Accepted |
| [0012](0012-peer-to-peer-and-file-sharing.md) | Devices on the same network, and sending things to people | Accepted, not built |
| [0013](0013-how-things-work.md) | How Things Work | Accepted, built |
| [0014](0014-widening-the-schema.md) | Widening the schema without rewriting it | Accepted |
| [0015](0015-the-companion.md) | The companion | Accepted |
| [0016](0016-character-and-self-learning.md) | Character, and what self-learning is allowed to mean | Accepted |
| [0017](0017-the-fitted-model-and-where-it-runs.md) | The fitted model, and where it runs | Accepted |
| [0018](0018-the-archive.md) | The archive, and what a backup has to survive | Accepted |
| [0019](0019-one-wire-format-two-boundaries.md) | One wire format, two boundaries | Accepted |
| [0020](0020-a-file-not-a-database.md) | A file, not a database | Accepted |
| [0021](0021-content-is-loaded-not-logged.md) | Content is loaded, not logged | Accepted |
| [0022](0022-accounts-content-and-entitlement.md) | Accounts, served content, and entitlement | Accepted |
| [0023](0023-choosing-an-exam.md) | Choosing an exam, and taking one back | Accepted |
| 0024 | One scroll feel on every platform, and it is Apple's | **REMOVED 2 Sep 2026** — as it stands now: [ADR-0100 §3](0100-seven-deleted-decisions-recorded-again.md) |
| 0025 | Mastered is teal, and the sequence stops citing astronomy | **REMOVED 2 Sep 2026** — as it stands now: [ADR-0100 §4](0100-seven-deleted-decisions-recorded-again.md) |
| [0026](0026-names-and-matching-live-in-the-core.md) | Names, and matching prose against them, live in the core | Accepted |
| [0027](0027-perception-at-the-edge-meaning-in-the-core.md) | Perception at the edge, meaning in the core | Accepted |
| 0028 | A receipt of what arrived, instead of a catalogue of what has not | **REMOVED 2 Sep 2026** — as it stands now: [ADR-0100 §5](0100-seven-deleted-decisions-recorded-again.md) |
| [0029](0029-the-four-calibrations-and-the-exam-floor.md) | The four calibrations, and an exam floor rather than a forecast | Accepted |
| [0030](0030-the-rails-a-brief-out-and-a-proposal-back.md) | The rails — a brief out, a proposal back, and nothing else | Accepted, transport not built |
| [0031](0031-near-misses-are-suggestions-not-matches.md) | A near miss is a suggestion for the bundle, never a match | Accepted, no consumer yet |
| 0032 | The window decides the layout, and a column has a maximum | **REMOVED 2 Sep 2026** — as it stands now: [ADR-0100 §6](0100-seven-deleted-decisions-recorded-again.md) |
| 0033 | The party, and what a friend may see | **REMOVED 2 Sep 2026** — as it stands now: [ADR-0100 §7](0100-seven-deleted-decisions-recorded-again.md); its old section numbers are not kept |
| [0034](0034-prose-in-the-content-bundle.md) | An explanation is a field on the concept, and does not bump the format | Accepted |
| [0035](0035-the-promise-and-the-refusal-of-the-streak.md) | A promise is measured as a distribution, never as a chain | Accepted |
| [0036](0036-the-atlas-is-a-map-not-a-scatter.md) | The Atlas is a map, drawn as terrain — not a scatter of stars | Accepted |
| [0037](0037-the-second-lens-is-a-constellation-you-walk-through.md) | The second lens is a constellation, and the panel is a way in | Accepted |
| [0038](0038-the-diagnosis-reaches-a-screen.md) | The diagnosis reaches a screen, and the map stops parsing content | Accepted |
| [0039](0039-the-path-has-a-horizon.md) | The Path is one straight line with a horizon on it | Accepted |
| [0040](0040-you-is-a-portrait-and-the-sky-owns-its-ground.md) | You opens with the reader's own sky, and the sky owns its ground | Accepted |
| [0041](0041-the-picker-says-what-a-roadmap-is.md) | The picker says what a roadmap is, not how big its file is | Accepted |
| [0042](0042-the-review-card-is-centred-and-the-maths-is-set.md) | The review card is centred, and the maths is set as maths | Accepted |
| [0043](0043-next-means-not-yet-learned-and-is-said-once.md) | "Next" means not-yet-learned, and each thing is said once | Accepted |
| [0044](0044-every-control-says-what-it-sets.md) | Every control on You says what it sets | Accepted |
| [0045](0045-a-roadmap-concept-carries-prose.md) | Eight more roadmaps, and a concept that explains itself | Accepted |
| [0046](0046-the-map-arrives-with-the-roadmap.md) | The map arrives with the roadmap, and the roadmap list is a sheet | Accepted |
| [0047](0047-the-empty-space-becomes-a-card-you-can-send.md) | The empty space becomes a card you can send | Accepted |
| [0048](0048-the-second-brain-had-no-door.md) | The second brain had no door | Accepted |
| [0049](0049-bring-your-own-key-and-what-may-be-kept.md) | Bring your own key, and what may be kept from it | Proposed — not implemented |
| [0050](0050-a-note-is-stored-as-what-was-typed.md) | A note is stored as what was typed, and the editor is the thing that found out it was not | Accepted |
| [0051](0051-speech-is-the-platforms-and-everything-after-the-words-is-ours.md) | Speech is the platform's, and everything after the words is ours | Accepted — Android built, iOS owed |
| [0052](0052-the-syllabus-leaves-software.md) | The syllabus leaves software: ten electrical engineering roadmaps and three for what is never assigned | Accepted |
| [0053](0053-one-voice-per-screen-and-colour-that-only-means-heat.md) | One voice per screen, and colour that only ever means heat: the display face goes to the finding, tiles lose their fill, unlit becomes a ring | Accepted |
| [0054](0054-the-instrument-pass.md) | The instrument pass: graphite neutrals, the reader's own sky on Today, every number drawn, one filled object per screen | Accepted; §6's *writing left Today* superseded by ADR-0110 |
| [0055](0055-following-several-paths-and-paths-from-the-server.md) | Following several paths, and paths from the server: one plan, a track per path, the database as the catalogue | Accepted — built; the per-path fetch is tested locally, not yet against the real database |
| [0056](0056-curated-from-the-log.md) | Curated from the log: which path leads, how much is new, how long a sitting is — and one switch for all three | Accepted — built |
| [0057](0057-observing-behind-a-first-start-ask.md) | Observing, behind a first-start ask — and forgetting when told to stop. Schema 7 → 8 | Accepted — built |
| [0058](0058-the-sky-is-the-path.md) | The sky is the path, the headline is the finding, and choices are words — the design review's findings, built | Accepted |
| [0059](0059-a-sheet-is-a-route-said-by-hand.md) | A sheet is a route, said by hand: what a shell with no Navigator has to declare for itself | Accepted |
| [0060](0060-the-camera-had-never-seen-day-one.md) | The camera had never seen day one: a generator for the fixture, the picker off the bundles, and a headline that says which concept it names | Accepted |
| [0061](0061-a-duplicate-is-refused-before-it-is-written.md) | A duplicate is refused before it is written, because an append-only log has nowhere to put a regret | Accepted |
| [0062](0062-nothing-reachable-from-a-boundary-may-panic.md) | Nothing reachable from a boundary may panic on data, kept by a lint rather than by a memory | Accepted |
| [0063](0063-the-tree-was-half-the-replay-and-the-index-is-the-rest.md) | The tree was half the replay, and the search index is most of the rest | Accepted |
| [0064](0064-a-note-save-paid-for-the-whole-library.md) | A note save paid for the whole library: the search index gets a forward map | Accepted |
| [0065](0065-a-removal-op-carries-only-half-the-address.md) | A removal op carries only half the address, so the index remembers the other half | Accepted |
| [0066](0066-a-video-carries-its-length-and-a-capture-can-ask-for-you-later.md) | A video carries its own length, and a capture can ask for you later | Accepted |
| [0067](0067-projections-fold-in-the-order-things-happened.md) | Projections fold in the order things happened, not the order they arrived | Accepted |
| [0068](0068-what-is-waiting-on-you-is-one-list-both-devices-compute.md) | What is waiting on you is one list, and both devices compute it | Accepted |
| [0069](0069-the-phone-is-the-hub-and-the-browser-calls-it-by-code.md) | The phone is the hub, and the browser calls it by code | Accepted |
| [0070](0070-your-own-key-and-the-core-never-holds-it.md) | Your own key, and the core never holds it | Accepted — built on both surfaces: the phone (keystore) and the browser extension (its own storage, unencrypted and said to be) |
| [0071](0071-nothing-is-hidden-the-ladder-only-volunteers.md) | Nothing is hidden; the ladder volunteers and never gates | Accepted — built |
| [0072](0072-the-recogniser-is-replaceable-and-the-syllabus-biases-it.md) | The recogniser is replaceable, and the syllabus biases it | Accepted — built and compiling: the bias, the recorder, the model fetch, and Whisper on the device. **Never run with a real microphone** |
| [0073](0073-health-data-is-an-argument-and-never-an-op.md) | Health data is an argument, and never an op | Accepted — built through to the phone: the core, the wire, both boundaries and Health Connect. **Never run against a real health store** |
| [0074](0074-capture-has-a-place-and-a-claim.md) | Capture has a place, a claim on the microphone, and a floor under the health store | Accepted — built: the foot, the sheet, the regrouping, the foreground service and the pre-gate. The service has **never run on a real phone** |
| [0075](0075-built-for-phones-launched-from-2023.md) | Built for phones launched from 2023 — 64-bit only, Android 13, and a notice that can actually be seen | Accepted — built and measured on Android; the iOS half is not built |
| [0076](0076-capture-from-outside-the-app.md) | Capture from outside the app — three launcher shortcuts and a Quick Settings tile | Accepted — built and packaged; **never pressed on a real phone** |
| [0077](0077-what-a-guardian-sees-and-how-they-get-there.md) | What a guardian sees — the payload, and the three answers that settled the rest | Accepted — the payload is built through both boundaries; **no surface and no transport** |
| [0078](0078-the-ios-half-and-the-surface-nobody-opens.md) | The iOS half, and the one surface nobody chooses to open | Accepted — seven iOS channels written and in the target, Android widget packaged, iOS widget sources written. **Nothing iOS compiled; no widget ever placed** |
| [0079](0079-a-button-on-the-page.md) | A button on the page, on by default, that never shows a count | Accepted — built with both escapes and the switch that undoes them. **Never seen in a browser** |
| [0080](0080-catching-what-is-made-elsewhere-on-the-phone.md) | Catching what is made elsewhere on the phone | Accepted — built. **The screenshot half is superseded by ADR-0083** and was removed from Android on 23 Sep 2026; the clipboard half stands. First run on a real phone was 21 Sep 2026 and it crashed on launch (`MediaProvider` rejects `LIMIT` in a sort order); fixed, and it has never caught a screenshot |
| [0081](0081-today-composed-by-the-reader.md) | Today, composed by the reader | Accepted |
| [0082](0082-the-syllabus-arrives-from-a-page-host.md) | The syllabus arrives from a page host, and the APK carries a seed | Accepted — generator, client, workflow and both invariants built and green. **The published site has never been fetched by a phone** |
| [0083](0083-a-screenshot-arrives-by-share-like-a-message.md) | A screenshot arrives by share, the way a message does | Accepted — **Android built 23 Sep 2026** (watcher, permission and service removed; *Keep in 11x* in the share sheet's first row; APK builds). **iOS**: the Keep extension's sources and the app's inbox pickup are written, the target is not (`runbooks/run-on-ios.md` §6). Neither has been pressed on a real phone. Supersedes ADR-0080's screenshot half |
| [0084](0084-a-crash-is-contained-once-and-never-repeated.md) | A crash is contained once, and never repeated | Accepted — **built 23 Sep 2026**: the `mobile` profile, poisoned handles, safe start, `guarded` channels, the export-the-log screen; both `libbrain.so` rebuilt and stamped. The Swift check is in CI and the sweep. Safe start has never been met on a device |
| [0085](0085-the-first-session-walks-the-graph.md) | The first session walks the graph, and a recalled concept vouches for what it stands on | Proposed |
| [0086](0086-a-language-is-an-argument-and-the-words-live-in-the-core.md) | A language is an argument, the words live in one catalogue in the core, and each script brings its own type | Proposed — syllabus translation deferred |
| [0087](0087-ink-paper-and-the-seal.md) | Ink, paper and the seal: every effect shows what just happened | Proposed — until the owner has felt the prototype, `docs/prototypes/ink-paper-seal.html` (built 23 Sep 2026) |
| [0088](0088-one-sheet-however-deep.md) | One sheet however deep, with the road back across its top | Accepted — **built 24 Sep 2026**: `ConceptTrail`, eight tests through the real shell, the `trail` camera shot. No swipe-back inside the sheet yet (iOS) |
| [0089](0089-connectors-lend-what-you-studied-to-your-own-ai.md) | Connectors lend what you studied to an AI app you chose, and your notes only by a second grant | Accepted — **built 24-25 Sep 2026**: grants, both answers, sealing, the host (`connect/`), the rows on You, Grok. **Host not deployed**: `node connect/stand-up.cjs` needs the owner's Cloudflare login |
| [0090](0090-what-the-reader-adds-can-be-studied.md) | What the reader adds can be studied - topics of their own, cards they write, and saves filed against the syllabus | Accepted — **built 26 Sep 2026** (schema 12, `ConceptDeclared`), checked on the emulator: a topic declared, a card kept, and the review asking it first. The phone writes no saves yet, so only the extension files them |
| [0091](0091-the-atlas-is-laid-out-by-what-stands-on-what.md) | The Atlas is laid out by what stands on what - a tree inside each district, and districts beside the ones they link to | Accepted — **built 26 Sep 2026**, measured (crossings 1,419 → 420) and in the camera. **The owner has not seen it on a phone** |
| [0092](0092-a-moon-that-is-what-you-could-recall-and-the-season-in-the-date.md) | A moon that is what you could recall, and the season in the date | Accepted — **built 26 Sep 2026**, seen on the emulator waxing from new to 11% after one answer. Builds ADR-0087's N3. The extension's popup does not draw the moon yet |
| [0093](0093-new-questions-come-from-the-paths-you-follow.md) | New questions come from the paths you follow | Accepted — **built 26 Sep 2026**, found on the emulator: a Frontend reader was being introduced to GMAT arithmetic first |
| [0094](0094-today-is-a-landscape-the-core-composes.md) | Today is a landscape the core composes from what you do | Accepted — **built 26 Sep 2026**: `brain_scene` on both boundaries, the element library in `design/scene.dart`, four camera frames, run on the emulator. The widget draws it since ADR-0095, the extension's popup since 29 Sep 2026 |
| [0095](0095-the-landscape-is-painted-in-the-hours-light.md) | The landscape is painted in the hour's light, and its clouds are what is due | Accepted — **built 26 Sep 2026**: the light (the reader's clock at 30°N, never their place) and a cloud per five cards due in the core and on both boundaries, the painter rewritten as an anime background, motion only on a phone, the widget drawing the landscape, and five camera frames of one day. Supersedes ADR-0094 §4 and narrows ADR-0053 to the stage of this one picture |
| [0096](0096-studying-with-someone-codes-sealed-boxes-and-a-free-host.md) | Studying with someone - codes, sealed boxes, and a host on Cloudflare's free tier | Accepted — **built 26 Sep 2026** and run on the emulator against the host in Cloudflare's local runtime: a mailed sign-in code, a code entered, a partner pinned, a sealed box opened and drawn as their landscape. **Not deployed**: `node party/stand-up.cjs` needs the owner's Cloudflare login and a free Brevo key |
| [0114](0114-nogging-as-the-phones-assistant.md) | Nogging as the phone's assistant | **Accepted - 18 Oct 2026**: the default-assistant role instead of ADR-0109's accessibility reader; a long press reads the screen once (`AssistStructure` as OCR-shaped lines, the screenshot as fallback) into the screenshot's own review; nothing written until *Keep*; the lines never in an intent; a pass-through recognizer; offered from You with what it replaces said. Compiled, never run on a device |
| [0115](0115-a-kept-page-keeps-its-words.md) | A kept page keeps its words | **Accepted - 18 Oct 2026**: `CaptureRead { capture, text }` (schema 17) - the readable words of a saved page, read by the core (`page.rs`: the article, else the main, else the body; no navigation, scripts or footers; 60,000 characters at most, cut at a paragraph) and kept in the log rather than a blob store beside it; the phone fetches a link once when it is kept, never a video; search reaches the words, a shared link gains a reading time, and every note and page can say what else is about the same thing (`Session::related`) and why. Compiled, never run on a device |
| [0116](0116-what-you-said-you-would-do-becomes-a-task.md) | What you said you would do becomes a task | **Accepted - 18 Oct 2026**: an *intention* - typed on the task list, said to *Say it instead*, or a note's line opening with *remind me*, *remember to*, *need to* and the like, or an open box with a date - is read by the core (`intentions.rs`, beside the date reader, with three rules only for it: a time alone is the next one, a bare weekday is a date, *at 6* is six in the evening) into a task's title, due and planned time, so the phone's existing alarms ring for it; nothing found is stored, no new op; a line whose task was dropped is not offered again. Compiled, never run on a device |
| [0141](0141-signals-one-by-one-apps-and-steps.md) | Signals one by one - which apps, and steps - each its own consent | **Accepted - 25 Oct 2026**: `SignalAllowed { signal, allowed }` (schema 18 → 19), `Shape::may_read`; supersedes ADR-0103 §4's never-which-apps for readers who turn it on; the top five apps and today's steps passed to the core as arguments, never kept; a long screen day names the app with a third or more of it; under 2,000 steps by 15:00 opens the day with a walk. Built; not on a device |
| [0140](0140-the-atlas-opens-on-a-list.md) | The Atlas opens on a list, with a search the core answers | **Accepted - 25 Oct 2026**: amends ADR-0036; the list first (search, your paths or everything, districts in words opening to their concepts foundations first), the map one tap away; `Lexicon::find` and `brain_find_concepts` on both boundaries. Built; not yet on a device |
| [0124](0124-a-reminder-you-can-answer.md) | A reminder you can answer - Done and Later on the notification | **Accepted - 25 Oct 2026** (plan M20): only reminders the reader timed carry actions; Later is the core's (`day::later_than`, an hour on, never in quiet hours); the tap goes to the inbox and Later rings again from Android. Built; not on a device |
| [0123](0123-taps-outside-the-app.md) | Taps outside the app wait in an inbox until the core can record them | **Accepted - 25 Oct 2026** (plan M19): `Inbox.kt` in `noBackupFilesDir`, drained by `core/inbox.dart` on open with the tap's own time, cleared after the ops land. Built; not on a device |
| [0122](0122-when-a-reminder-has-a-time.md) | When a reminder has a time, it rings at that time | **Accepted - 25 Oct 2026** (plan M18): `Nudge::exact` from the core for times the reader gave a task; `SCHEDULE_EXACT_ALARM` asked in the tasks sheet; the window otherwise and on refusal. Built; not on a device |
| [0121](0121-keep-from-the-selection-menu.md) | Keep from the selection menu of any app | **Accepted - 25 Oct 2026** (part of plan M17): `KeepSelection` alias for `PROCESS_TEXT`, labelled *Keep in Nogging*, into the text review; nothing returned to the other app. Several images at once and Direct Share ranking not built yet. Not on a device |
| [0131](0131-the-week-once.md) | The week, once - a quiet look back at the week, off until taken | **Accepted - 25 Oct 2026** (plan M27): `Feature::WeeklyReview` (on/off by the latest `FeatureEnabled` / `FeatureDismissed`) and `NudgeKind::Week` (schema 19 → 20); the day after the routine's last day, else Sunday; Ward's evening minute, else the routine hour, else 18:00; it stands in for that day's evening and helpful nudges; kept, done, still open and practised, by name, no number anywhere. Not on a device |
| [0130](0130-your-own-things-back-when-they-matter.md) | Your own things, back when they matter | **Accepted - 25 Oct 2026** (plan M26): `Session::resurface` - one save or note about the next concept or a fading one, with the reason; *Back to this* on the Desk and in Ward's band; nothing kept. Not on a device |
| [0139](0139-settings-is-a-room-and-you-is-greeted.md) | Settings is a room with a search, and You opens on a greeting | **Accepted - 25 Oct 2026**: supersedes ADR-0117 §2's short sky and ruler and §3's sheet; You is a greeting, the date and one core line; a room is the fourth kind of place (back arrow, system back, edge swipe); Settings is an index, a search over switch names, and ten group rooms; a door opens only its group. Built; not yet on a device |
| [0138](0138-ward-the-butler.md) | Ward, the butler - a morning brief, an evening look-back, a one-tap mood, and nudges whose limit learns | **Accepted - 25 Oct 2026**: `ButlerSet`, `MoodNoted`, `NudgeHeard` (schema 17 → 18); Ward never speaks first until set up; the brief and the look-back worded by the core and handed to Android as nudges; the look-back names, never tallies; a low evening keeps the next day to 80%; helpful nudges 1 a day, 2 or 3 once opened, a kind unopened five times in a row pauses. Built; not yet on a device |
| [0118](0118-the-calm-look.md) | The calm look - warm grounds, readable greys, plain-word labels, and one colour for what can be acted on | **Accepted - 21 Oct 2026**: warm paper / warm charcoal / warm dusk palettes; every word at 4.5:1 or more (the faint grey was 2.85), not-started marks at 3:1, temperatures ordered by lightness; one calm blue (`accent`) means only "you can act on this" (the capsule, a chosen option, a link), superseding ADR-0053's colour-only-heat in part; section labels are Plex Sans sentence case, not mono capitals (ADR-0054 §5); 13pt floor; floors enforced in `theme_test.dart`. Shapes per temperature, plain core sentences, cards and the extension's palette follow in their own steps |
| [0117](0117-you-holds-the-desk.md) | You holds the Desk, and the switches move to Settings behind a gear | **Accepted - 20 Oct 2026**: the bar stays at four; You is a short sky, the census and one caption, then the Desk (one search, *Coming up*, Notes, Saved, what was reached for) with the capture key in the foot; every switch moves to a full-height *Settings* sheet behind a gear at the top right, in nine groups, roadmaps included; Today's *N to read* and *All notes* open You; the notes and library sheets and the Atlas's *Saved* word are gone; the Notes band leaves Today's default and stays composable. No schema change. The core's framing of the short sky, today's ticks, glass, a collapsing header and doors that open a named group are planned, not built |
| [0113](0113-the-log-travels-to-a-new-phone-and-its-secrets-do-not.md) | The log travels to a new phone, and its secrets do not | **Accepted - 18 Oct 2026**: `dataExtractionRules`; the log and settings travel, in cloud backup only when end-to-end encrypted; the Keystore keyring, pairing key, launch record, alarms, widget copy and content cache stay |
| [0112](0112-keep-the-screen-from-a-quick-settings-tile.md) | Keep the screen from a Quick Settings tile | **Accepted - 18 Oct 2026**: a second tile, *Keep the screen*; a tap starts nothing but Android's MediaProjection prompt; one frame, taken by a `mediaProjection` foreground service and handed to the screenshot's own pipeline (ADR-0083), read before *Keep* because it was asked for twice; the image deleted once read; no op. Android only. Part 3 of three; compiled, never run on a device |
| [0111](0111-dates-found-in-what-you-keep-offered-to-your-calendar.md) | Dates found in what you keep, offered to your calendar | **Accepted - 17 Oct 2026**: the core reads dates, times and places out of a note's words (`dates.rs`, English, day first), relative words against when the line was written; never stored; `DateHidden` (schema 15 → 16) the one op; *Add to calendar* by Android's insert intent with no permission; a reminder is a task; *Coming up* in the notes sheet and *Dates in this note*. Part 2 of three; iOS's calendar editor not built |
| [0110](0110-notes-kept-like-keep-on-today-pinned-archived-labelled-ticked.md) | Notes kept like Keep - on Today, pinned, archived, labelled and ticked | **Accepted - 17 Oct 2026**: `NotePinned` and `NoteArchived` (schema 14 → 15), `Band::Notes` after *Waiting*, the grid with labels from `#tags`, a box ticked by rewriting its own line, a note's reminder as a task; no colour. Part 1 of three (Mind Space and the screen tile follow) |
| [0109](0109-the-refused-powers-are-built-each-behind-its-own-yes.md) | The refused powers are built, each behind its own yes | **Accepted — 5 Oct 2026**, supersedes ADR-0108's refusals: an accessibility service, notification reading, named places, background listening and new-photo noticing, each behind its own consent op and nothing written without a tap; contacts by the permission-free picker; a store build strips what its store refuses |
| [0108](0108-the-second-brain-may-act-on-the-phone-each-power-asked-for.md) | The second brain may act on the phone, each power asked for | **Accepted — 5 Oct 2026**, its refusals overruled by ADR-0109: the calendar (`CalendarAllowed`), a Study mode (`FocusAllowed`), screen time by kind (`KindsAllowed`), a calendar block the reader saves; actions on nudges, a focus tile; AppFunctions prepared; accessibility, notifications, location and the photo library refused. Each its own yes |
| [0107](0107-the-content-says-when-who-and-what-led-to-what.md) | The content says when, who, and what led to what | **Accepted — 5 Oct 2026**: `districts`, `when`, `sources`, `facet` and `lineage` as keys today's loader ignores (no format bump); `lineage`, `timeline`, `bridge`, `common_ground`, `doors`/`deeper`, `curious_areas`, `interests` and `suggest` as queries |
| [0106](0106-the-polymath-shelf-and-how-things-work-on-one-ground.md) | The Polymath shelf, and How things work on the same ground | **Accepted — 5 Oct 2026**: twelve roadmaps and a Polymath overlay over their spine, published wave by wave; How things work grown to 175 pages in 18 areas, each a door into a deep concept |
| [0105](0105-the-product-is-called-nogging-and-its-mark-is-a-kabuto.md) | The product is called Nogging, and its mark is a kabuto | Accepted — **built 5 Oct 2026**: every name a reader sees, and the icons on four surfaces from `tools/make-logo.cjs`; identifiers kept, the sealing labels above all. `nogg.ing` free, **not yet bought** |
| [0104](0104-words-to-listen-for.md) | Words to listen for, and a line to come back to | Accepted — **built 4 Oct 2026**: `KeywordsSet`, whole-word hits found by the core on both boundaries, the lines on a kept note and under a transcript, a line becoming a task at a chosen time. Run on the emulator through a typed note; not yet through a recorded room |
| [0103](0103-tasks-and-a-day-the-core-plans.md) | Tasks, and a day the core plans | Accepted — **built 4 Oct 2026**: three task ops (schema 13 → 14), `day::plan` from the routine, tasks, queue, exam, sleep and screen time (arguments only), `Band::Day`, the tasks sheet, screen time behind `WatchingAllowed`, nudges as Android alarms. Run on the emulator; alarms seen set, not yet seen firing |
| [0102](0102-a-link-shared-to-the-phone-is-kept.md) | A link or words shared to the phone are kept | Accepted — **built 29 Sep 2026**: the core reads a share (`inbound::read`, `keep_shared` on both boundaries); Android lists 11x for text; a link is kept on the share, filed and receipted; words go to the note offer. Not yet on a device |
| [0101](0101-two-panes-a-detail-beside-its-list.md) | Two panes - a detail beside its list | Accepted — **built 29 Sep 2026**: a sheet is the pane at 840 or on a fold, beside the list, replacing rather than stacking; a mode still covers everything; nothing across the seam. `panes_test.dart` and four camera frames; not on a tablet or a fold |
| [0100](0100-seven-deleted-decisions-recorded-again.md) | Seven deleted decisions, recorded again as they stand | Accepted — 29 Sep 2026: 0009, 0010, 0024, 0025, 0028, 0032 and 0033 as the code has them now, each with what later ADRs changed; their index rows point here |
| [0099](0099-noticing-a-drift-on-the-places-the-reader-names.md) | Noticing a drift, only on the places the reader names | Accepted — **built 29 Sep 2026**: `DriftingAllowed` (schema 12 → 13), `Shape::may_notice_drift`, the notice composed by the core in the reader's tone, the browser's sitting clock, *Tell you when you drift?* in the popup. Browser only; not yet tried by a person in a real Chrome |
| [0098](0098-dusk-the-theme-between.md) | Dusk, the theme between light and dark | Accepted — **built 29 Sep 2026**: `Palette.dusk`, *Dusk* in the picker, a picker that stacks when its words do not fit, a contrast test over all three themes, four camera frames. Phone only |
| [0097](0097-every-concept-can-teach-an-example-a-hook-a-diagram-and-a-question.md) | Every concept can teach - a daily-life example, a hook, a diagram, and questions on the page | Accepted — **built 27 Sep 2026**: the fields checked at load, diagrams laid out by the core (flow, cycle, tree, compare), the concept sheet as a lesson, questions answered on the page counted as reviews, `tools/check-content.cjs` and the content worker prompt |

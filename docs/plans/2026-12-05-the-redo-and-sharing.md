<!-- Approved by the owner on 5 Dec 2026. Copied from the planning session so it survives; the memory graph (docs/memory/graph.json) records each answer in the owner's words. Step 0 was done another way: GitHub refuses releases from a cloud session, so the model file was sent to the owner and hard-linked outside /tmp (q-model-home). -->

# Saekhi, 5 Dec 2026: where we are, and the next ten weeks

## Context
Abhishek asked where the app stands (built, pending, every feature), then set the order:
**"first build other features, then the AI and smart things"**. Four things are now in scope:
1. **A complete redo for easy use.** "It looks AI made and sluggish ... a minimal app with cool animations." On the look: "Something new; the architecture can be redone and definitely needs a redo for easy use."
2. **Smart file sharing** with friends and your own devices on the same Wi-Fi.
3. **Group splits for students** over a friend's hotspot: who pays whom and how much, settled smartly from the record.
4. **A Saekhi laptop app.**

AI packs, the model and Horizon wait. You parked the size question: "Leave it for now we will do this later".
Three read-only research runs (22 agents) checked everything here against the code and primary sources.
Nothing has been changed yet.

**Your answers today, each recorded in the memory graph in your words when work starts:**
- Make what's built real before adding AI. The reminder bug and the feel fixes are in week 1; the servers and the model wait with AI.
- Model files on R2, when AI resumes.
- One **new** look at launch; the five themes and the eaglet come after the Play test.
- Structure redone for easy use.
- Smart files, and **keep the originals too**.
- Group splits: "earliest money back first", plus each person's own private record. **Punctuality priority is designed later**, "depending on connecting or users behaviour".
- A Saekhi laptop app.

---

## Part 1: Where we stand

**Overall:** 33 of 58 plan steps built, 8 partly. Schema 36, 81 op kinds, 1,411 Rust tests (grep count),
about 583 Flutter test cases, 233 golden shots, and 83 roadmaps holding 2,045 concepts and 4,665 cards.
The app was last changed on 22 Nov; everything since was saekhi.com. **Nothing since ADR-0110 (17 Oct) has run
on a real phone by us.** The release APK is about 64 MB (not measured today).

**What Saekhi does today** (built, not yet proven on a phone):
- **Catch:** share from any app; *Keep* in every app's text menu; Quick Settings tiles; long-press power as the assistant; photo picker; scanner; Screenshots folder; clipboard after a yes; bookmark imports; Say it; Record the room; the browser extension.
- **Read:** OCR; dates and places; "remind me to call Mum at 6"; to-dos in notes; facts in screenshots and PDFs.
- **Plan the day:** classes, gym, tasks, review, the exam, sleep, screen time, steps, calendar busy times; three months from a timetable photo, an iCal file or a WhatsApp export; your own rules; what can wait; what-if; Study mode; busy replies.
- **Speak up:** reminders with Done or Later; morning brief; evening look-back; Sunday week; 4 widgets.
- **Ask:** answers about your day; acts on "gym done", "spent 120 on lunch"; drafts, events, alarms, timers, calls; answers from what you kept.
- **Improve:** spaced review; *why am I stuck*; roadmaps; the Atlas; skills; goals; a monthly letter; attendance; spending; food and water; sleep and workouts.
- **Built but off:** the Hinglish model (no file URL). Horizon, connectors and Studying with you (servers not deployed).

**Pending:**
- **Not built (17 steps):** device walk, Play closed test, the core running with the app closed, Gemini Nano, reminders by place, learning beyond exams (no language content), Google sign-in and sync, iPhone, Horizon tools.
- **Decided but not built:** five themes and the eaglet, work hours and meetings, people to get back to, Settings in five rooms, quiet vs ringing reminders, file sharing.

**Bugs a first user would hit:**
- A reminder for a later day doesn't ring unless the app is opened that day (`crates/core/src/day.rs:510`, `:878`).
- Notification permission is never asked.
- Purple appears in 14 places.
- "Change this later in Grow" points to a tab that doesn't exist.
- Review never ends.
- Hindi isn't read.
- "Paid 600 for pizza, split with Riya" is logged as a personal ₹600 spend (`money.rs:35`).
- The trained model file exists only in a temp folder.

---

## Part 2: Why it feels sluggish, looks AI-made, and is hard to use

**Sluggish:**
- Every tap that writes re-reads the whole core on the drawing thread (`view.dart:1164-1516`): 18-50 ms on a laptop, more on a phone.
- Back and close are cuts, and predictive back follows nothing (`shell.dart:320-370`).
- Hidden tabs rebuild, and Today re-runs every 30 s as one giant column.
- The designed motion was never built.
- Cold start shows a white flash, then two full re-reads.

**AI-made:**
- The banned indigo palette is still shipped.
- A SaaS card kit: 33 frosted cards, 20 coloured tiles, an arrow on every row.
- Glass with nothing behind it.
- A serif + sans + mono template.
- 122 " · " dot strings.
- Generic icons and a sparkle.
- Stars, landscape, frost and paper, all at once.

**Hard to use:**
- The same thing opens from up to five doors with different names. The to-do list is "Reminder", "Things to do", "Something to do" and "Your list".
- Three different things are called "week".
- Today can show about 18 kinds of block.
- Logging money or water means scrolling past every note on You (5 taps).
- Exam day, your rules, sleep times and the widget are 4+ taps deep in Settings (10 groups, 3,243 lines).
- The 15 most common things take 35 taps, 6 need typing, and 3 need a scroll.

**The pattern I want you to see:** about 10 looks went in over 9 days in November. You judged each from screenshots, and none ran on a phone. You asked for motion twice; each time the paint changed instead. Each look went on top of the last, and nothing was removed.

**So this redo goes in this order:**
1. Structure first, felt on your phone.
2. Then the look, drawn on the winning structure.
3. Then built screen by screen, each run on a device.
4. The old systems get deleted.

---

## Part 3: The redo

**R0. Feel fixes, week 1, only the ones that survive any restructure:**
- every sheet and room animates out and follows the back swipe;
- the core re-reads only what an op changed, so a tick never freezes;
- hidden tabs stop rebuilding;
- Today's clock updates only the times;
- lazy lists;
- the reminder and Ask fields focus themselves;
- no white flash at start;
- **plus the bug fix so a reminder for a later day rings** (the core plans timed tasks 6 days ahead, with an ADR).

An APK goes to your phone. I need your phone's model and the *Speed on this phone* number.

**R1. Structure prototype, weeks 1-2:** a plain grey clickable page (a private Artifact) that you open on your phone, with a tap counter over the 15 common tasks. It is structure only, no look.

The recommended structure: **one home per feature.**
- **Today** is only the day: Now, the timeline, Day/Week, and Needs you.
- **Logging lives at the top of You:** money, water, food. Below them are your things and search.
- **Path** holds learning: review, skills, goals, courses, roadmaps, the Atlas behind one row. The learning bands move here from Today.
- **Settings** goes to five rooms: Your days, Assistant, Privacy, Connections, Look and data.
- **One name per thing.** One door per feature, plus Ask.
- **Splits** live under You › Money. **Devices** (laptop, tablet, sending) live under You › Devices.

Two variants to feel: **Ask as a labelled tab** (your 10 Nov bar) vs **Ask as a labelled key**. Path keeps its name.
If you can, five classmates try it while I watch the tap counts. That was planned on 12 Nov and never happened.

**R2. The new look, drawn on the winning structure:**
- One new look at launch, in light and dark. The five themes and the eaglet wait until after the Play test (your answer today; a new ADR supersedes dec-five-themes' "at launch").
- Researched first.
- No purple, glass, orbs, dot strings, card grids or sparkles.
- Real motion: sheets grow from what you tapped, a pen-stroke tick, the timeline drawing to now on the first open of the day, Day↔Week as a zoom, springs on the tab lens.
- Then a thin Flutter slice (Today, the + tray, one item sheet) as an APK you live with for 2-3 days. **No conversion starts before your yes on the phone.**

**R3. Convert screen by screen** (weeks 3-6): Today → Ask → sheets merged into about 8 templates → Path → You → Settings → Review → day one → Atlas → widgets.
- Each screen: goldens re-shot at 2 widths × 2 themes × 3 type sizes, and an APK every two screens.
- The old goes in the same series: Frost, GlassPaint, HueTile, orbs, scene and sky, the old fonts.

**Targets**, measured in profile mode on a mid-range phone:
- cold start ≤ 0.7 s;
- a tap shows its change in ≤ 100 ms;
- 0 dropped frames in a fling;
- APK ≤ 40 MB after the old fonts go.

**Rules written into tests:**
- a hue fence: any colour at OKLCH 262°-335° with chroma ≥ 0.04 fails (no purple);
- colour never the only signal;
- Reduce Motion respected;
- every door and every consent reachable;
- the words come from the core.

---

## Part 4: The hinge, Saekhi talks to Saekhi (weeks 2-3, core only, alongside R1-R2)

Splits, phone-to-phone files and the laptop all need the same missing piece.
- **What's missing today:** the sealed link (ADR-0069) only lets a phone *listen*. The C boundary has only the listener half (`crates/ffi/include/brain.h:785-868`).
- **What gets built:**
  - the caller half at the C boundary;
  - a Dart caller;
  - both sides pinning each other;
  - an address picker that prefers the hotspot interface (`core/link.dart:184-199` takes the first private IPv4, which is wrong on a hotspot host with mobile data on);
  - one ADR: "any Saekhi may call any Saekhi".
- **Proven** by two phones on one hotspot pairing by code and six digits.

## Part 5: Smart files (weeks 5-6)
- **What arrives gets read and filed.** Something a friend or your laptop sends (or Quick Share, WhatsApp, Drive) goes to the review: a timetable becomes your week, an assignment becomes a deadline, a PDF of notes becomes a note.
- **"Send"** works on a note, and on any original Saekhi kept.
- **Originals are kept too**, at your word. A file you Accept and Keep is stored in Saekhi's own storage, named by its SHA-256 hash (ADR-0012 §2). The log records only its name, kind, size and hash, never the bytes. It appears in You › Your things, opens in your phone's apps, can be deleted, and your own devices can fetch it by hash over the hinge later.
- **This changes a promise**: the privacy policy (made exact on 4 Dec) says an image is deleted once read. It is rewritten in the same change that ships this, both on saekhi.com and in `docs/store/privacy-policy.md`.
- **Open questions for the ADR:** do kept files count in Android's backup (size)? Is there a storage limit and a "free up space" view? Does "keep the original" also become an option for photos you share in (today they're deleted once read)?
- **Friends exchange files, never your record.** You tap Accept every time; file names are cleaned; Saekhi is visible only while the sheet is open.
- **Campus Wi-Fi often blocks phones from seeing each other**, so a hotspot is the answer.

## Part 6: Group splits (weeks 7-10)
**What the research changed:**
- **NPCI no longer allows an app to open a UPI app with a friend's amount filled in.** The UPI Consolidated Circular of 18 Sep 2026, clause 7.9, bans P2P intent payments, and P2P collect requests ended on 1 Oct 2025.
- **So settling works like this:** the person owed shows a live **UPI QR with the amount** on their screen, and the payer scans it with any UPI app. For someone not in the room: copy the UPI ID and amount. Cash is marked by the person who got it.
- **Only the person paid confirms "Got it".** Saekhi never reads payment SMS or UPI notifications.

**The moments:**
- At the canteen, one friend turns on their hotspot and shows a code; the others join.
- "Paid 600 for pizza, split with Riya, Aman and me", tapped or said in Ask. Equal or unequal splits; recurring ones (rent, mess, Wi-Fi); trips.
- Balances, and "who owes me?" in Ask.
- The plan uses the fewest transfers: exact for hostel-sized groups, in paise, with a fixed rounding rule.
- A friend without Saekhi is a placeholder who pays by scanning the QR, with no install needed.
- Your share counts in your spending log automatically.

**How it's built:**
- Each group has its own ledger of signed entries, append-only, kept outside your personal log.
- Copies merge whenever members meet, and any member can carry entries to one who missed a meeting.
- Your personal log records only joining, leaving and the consent (schema 37, ADRs).
- Balances and the plan are computed by the core and proven the same in any order before any screen is built.

**"Priority for someone who pays on time"**, from your answer:
- **v1, earliest money back first.** When several plans need the same fewest transfers, the core picks the one where whoever put money in first is paid back first. It's deterministic and decided only from the ledger. One private reminder goes out for an overdue debt.
- **v1, your own record.** Each person privately sees their own history: what they paid, when, and how long they took. Never anyone else's.
- **Later, punctuality-based priority.** You want it planned better, "depending on connecting or users behaviour". I'll record it as an open question and come back with a design once real groups have used v1. My concern stands: it must not become a hidden score of friends (`projection/party.rs:23-26` forbids orders that move because of what someone did, and research shows scores sour favours). Any version you choose gets its own ADR that says so out loud.
- **"When users are on the same network":** each phone computes balances and the plan from its own copy of the group's ledger at any time. Whenever members meet on the hotspot their copies merge, and every phone shows the same plan.

**Honest about competition:**
- Paytm launched free, unlimited Split Bills on 29 Jul 2026. Google Pay and PhonePe have splits too.
- Splitwise caps free users at 4 expenses a day.
- **Saekhi's edge:**
  - works offline at the table;
  - fewest transfers;
  - any UPI app;
  - friends without the app;
  - it lives in your day: spending, reminders, Ask, the Sunday week.

## Part 6b: One group, three uses: the flat, the class, the team (weeks 11-14, added 6 Dec)
The owner, 6 Dec: "add this one but ask users first what they do for other people like managers corporate employees...let these other guys share docs and meeting things for better management". Recorded as `dec-groups-three-uses`.

- **Built once.** The group from Part 6 (its own signed, append-only ledger outside the personal log, joined by code on one hotspot, copies merged whenever members meet) carries more kinds of entry than money. Each kind is a schema step and an ADR.
- **Ask first what it is for.** Saekhi already knows what fills the person's days (ADR-0185: studying, working, both, something else). Making a group starts from that and asks once: *a class, a team, a flat or friends?* What the group shows follows the answer.
- **The class** (students): one person, usually the class rep, brings in the semester - the timetable photo, exam dates, the Moodle link - and classmates get the same week. A change ("Lab moved to 2") reaches each classmate when they next catch up, which a class does every weekday. Papers and notes they already have are filed by subject and shared. Nothing from anyone's own record enters the class.
- **The team** (managers, corporate employees, anyone at work): shared documents, and meetings - when, the agenda, the notes - where each action item ("Riya: send the deck by Friday") lands as a task on that person's own Today, and only after they accept it.
- **The flat or friends**: the splits of Part 6.
- **Honest limits:** office Wi-Fi often stops phones seeing each other, and a team is rarely in one room, so a team will mostly need the party host switched on (sealed end to end, ADR-0096; `q-hosts-live`); a hotspot works in a meeting room. Saekhi does not read work email (Gmail's restricted scopes, `dec-connectors`). A company may forbid work documents in a personal app; that is the person's call, and the share sheet says what leaves the phone.
- **Small things that come with the class:** marks per subject and the end-sem mark needed for a target, worked out on the phone; a doubt saved under a subject comes back five minutes before that class.

## Part 6c: What a working day catches (alongside R3, added 6 Dec)
Asked what Saekhi should catch first in a work day - meetings, people owed a reply, or deadlines - the owner said: "Everything...that an ai Buttler must do anyhow" (`q-work-day-catch`). All three, in this order, because each builds on the one before:
1. **Meetings and work hours**: the work hours of the person's own week, and meetings from the phone's calendar as blocks on Today (busy times since ADR-0146; a meeting's title only behind its own switch, off until turned on - `q-meeting-titles`).
2. **Deadlines**: already found in what is shared in (ADR-0151) and said in Ask; a meeting's action items join them (Part 6b).
3. **People owed a reply**: a new op and an ADR. From *While you were busy* (ADR-0182), from a message shared in with *Reply later*, and from Ask ("remind me to reply to Aman"). Reading every message notification outside the busy stretches is not part of this: that would break rule 4 as ADR-0182 drew it and would need its own ADR said out loud.

## Part 7: The Saekhi laptop app (week 15 on)
- **The same Flutter app, built for desktop**, with its own full core that syncs your record with the phone over the hinge.
- **Windows first** (your machine), Linux built in CI, Mac later (needs a Mac and Apple's $99 a year).
- **v1:** pairs with your phone; notes, your things and Today in a wide window; send and receive files.
- **No secrets on the laptop in v1.** Phone-only switches are hidden, so a consent can't be recorded on the laptop by mistake.
- **Distribution:** an unsigned Windows zip from saekhi.com first, which shows a SmartScreen warning until we buy a certificate.
- Before the first release, rename the leftover `com.constellation` app id in the Windows build file (`Runner.rc`). Otherwise the data folder moves and the log looks lost.

---

## Part 8: Order of work
| Week | Work | First deliverable | Your part |
|---|---|---|---|
| 1 | R0 feel fixes and the reminder fix; **two one-hour phone tests**: a personal UPI QR with an amount scanned by GPay, PhonePe and Paytm, and two devices talking over a phone hotspot | An APK on your phone | Install it; send your phone model and *Speed* number; run the two tests with a friend |
| 1-2 | R1 structure prototype | A link you open on your phone | Tap through it; five classmates if you can |
| 2-3 | The hinge (core) alongside R2, the look on the winning structure | Two phones pair on a hotspot; the look drawn | A yes on the drawing, then on the slice APK |
| 3-6 | R3 convert screen by screen | An APK every two screens | Use them |
| 5-6 | Smart files | A classmate's timetable PDF becomes your week | A test with a friend's phone |
| 7-10 | Group splits (core first, then screens) | Balances and the plan pass the order and fewest-transfer tests; then a real split at the canteen | A test with your group |
| alongside R3 | What a working day catches: work hours and meetings, then people owed a reply | A meeting on Today; "Reply to Aman" from Ask | Use it on a work day |
| 11-14 | One group, three uses: the class, then the team | A semester brought in once and on a classmate's phone; a meeting's action item on a teammate's Today | A test with your class, and with two people at work |
| 15+ | Laptop app on Windows | An unsigned zip that shows the same notes as your phone | Install on your laptop |

**Step 0, ten minutes, no AI work:** keep a private backup of the trained model file on a GitHub release of this repo, so it isn't lost while AI waits.

**Main risk:** the 11th look rejected after it's built. That's why structure goes first, every yes is given on your phone, and nothing is converted early.
**What would change the order:** a date for the 12 Play testers. Then I'd ship the feel fixes and the new Today, Path and You, and move splits and the laptop after the test.

## How it's checked
- `cargo test` / `clippy` / `fmt`.
- `flutter analyze`, `flutter test`, and the camera (Flutter 3.44.6).
- After a core change, rebuild `libbrain.so` for both ABIs, then run `node tools/core-freshness.cjs`.
- Profile-mode timings on a phone.
- Splits: property tests showing balances are the same in any order and the plan uses the fewest transfers, plus a real two-phone run on a hotspot.
- Files: regression tests for path traversal, a spoofed device and an HTML file name.
- Laptop: a Linux build here, a Windows build in CI.
- Files kept: a test that the bytes never enter `ops.jsonl`, and that delete removes them.
- Every decision goes into `docs/memory/graph.json` with your words. That includes today's seven answers, q-model-home answered (R2), and new nodes for splits, punctuality priority (open), kept originals, the laptop app, and the new look superseding the five themes at launch.
- The ADRs: the reminder horizon, the look, the hinge, group ledgers, kept originals (and the privacy policy change), the laptop.
- Stale docs fixed as each part lands: AGENTS.md, the memory brief, the feature ledger, the mobile-ux skill.

## Process
- Work happens on `claude/clever-lamport-4ehusp`. PR #20 merged on 4 Dec, so the branch restarts from the latest master and keeps any unmerged commit.
- Each part is its own commits and ADR, pushed with a draft PR that I watch.
- A read-only review workflow runs before each part is called done, and every finding is checked before acting on it.

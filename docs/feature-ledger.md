# Feature ledger: everything the owner asked for, and where it stands

Compiled on 26 Sep 2026 from **every message the owner has written in every
session**, 28 Aug to 26 Sep 2026, and kept since (205 messages to 26 Sep, automated review prompts
excluded; rows last moved 30 Oct 2026, and what was built after that is in
`docs/memory/` and the owner's status doc, "Where Saekhi stands"), checked against the code, the ADRs and `WHAT-WE-ARE-BUILDING.md`
Part 14. Update the status column in the same change that moves a row.

**§2 and §3 are the whole inventory** - what Saekhi has and what it does not
have yet - rewritten on 30 Oct 2026 from the code, the ADRs, the memory graph
and the plan. Where Saekhi is headed is `WHAT-WE-ARE-BUILDING.md` Part 0; the
order of work is the plan (`docs/plans/2026-10-19-the-plan.md`, Parts 3 and
5). The owner's asks since 19 Oct are in the plan and in `docs/memory/`,
not as rows in §1.

**Status words:**
**Built** (running in the app or extension, checked on the emulator or in a
real browser) · **Built, unproven** (in the code and tested, never used on a
real phone or not deployed) · **Partly** · **Not built** · **Declined** (a
decision on record, with what was built instead).

## 1. What was asked for

### The product

| Asked for | First asked | Status | Where / what is missing |
|---|---|---|---|
| A second brain that is more than an Obsidian clone | 28 Aug | **Built** | Notes, captures, library, search, highlights; the Atlas |
| **More like a second brain: Google Keep's notes and OnePlus Plus Mind's features** | 17 Oct | **Built, unproven** - all 3 parts written; none run on a device | The owner's four answers, 17 Oct: all three parts in order, notes on Today, labels not colours, a Quick Settings tile for the screen. **Part 1, Keep's basics (ADR-0110):** a Notes band on Today (pinned first, four at most, one door to the rest), the grid with *Pinned*, labels from `#tags` and an archive, boxes ticked in the note, pin / remind me / archive with undo. Core, wire and both boundaries tested; Flutter tests pass; **not yet on a device** (no emulator in the session that built it), and the camera's Today frames not re-shot. **Part 2, dates found (ADR-0111):** the core reads dates, times and places out of a note's words and offers each as *Add to calendar* (Android's insert intent, no permission), a reminder (a task) or *Hide*; *Coming up* at the top of the notes sheet, *Dates in this note* in a note - which is also what a kept screenshot opens on. Core, wire and both boundaries tested; Flutter tests pass; **not on a device**, and the calendar hand-off never tried against a real calendar app. **Part 3, keep the screen (ADR-0112):** a second Quick Settings tile; Android's own prompt, one frame, the screenshot's own review, nothing written until *Keep*, the image deleted once read; offered from You beside *Capture*. Compiles and lints clean; **never run** - no emulator in the session |
| **A butler: more second-brain features that do tasks, every existing feature improved and none dropped, passing Play and Android security** | 18 Oct | **Partly** - store readiness done, the rest planned | The owner chose all four groups (remember properly; keep turns into done; Android does tasks; ask and bring it back), Android backup of the log (ADR-0113), and the four Play-refused powers delivered *"like OnePlus Plus Mind"*: Saekhi as the phone's assistant on a long press instead of an accessibility reader, and so on (`DECISIONS.md`, 18 Oct). **Done:** backup rules, release signing from `key.properties`, the Play forms answered from the code, privacy policy and deletion drafts (`docs/store/`); **Saekhi as the phone's assistant** (ADR-0114) - a long press over any app reads its screen into the review, offered from You - compiled, never run on a device; **remember properly** (ADR-0115) - a shared link's page is fetched once and its words kept, so it is searched by what it says and gains a reading time; one search at the top of the notes sheet over notes, kept pages and marked passages; *About the same thing* in a note and in a kept page, each row with the core's reason; a kept page that opens in the browser - core, wire and both boundaries tested, Flutter tests pass, never run on a device; **keep turns into done** (ADR-0116) - *remind me to call Mum tomorrow at 6* typed on the task list or said to *Say it instead* becomes *Call Mum*, reminding at six tomorrow through the phone's existing alarms; a note's lines that say what to do (*remember to*, *need to*, an open box with a date) are offered as tasks in the note and under the task list, and one taken off the list is not offered again - core, wire and both boundaries tested, Flutter tests pass, never run on a device. **Open for the owner:** the application id, the contact address |
| A learning roadmap that keeps you on track, plus a mind map | 28 Aug | **Built** | Path (the road), Atlas, roadmaps from the content host |
| Exam prep: GMAT, GRE, CAT; UPSC later | 28 Aug | **Built, unproven** | GMAT/GRE/CAT quant; since 28 Sep **UPSC** (history, geography, polity, economy, ethics, and *Domain Expansion* over all five), **MBBS pre-clinical** (anatomy, physiology, biochemistry), **engineering** (maths, mechanical, civil, chemical) and **eight career roles** - 72 roadmaps (ADR-0097). Checked by the core and the content checker; not yet seen on a phone. GMAT/GRE/CAT verbal and MBBS para-clinical and clinical are not written |
| Features revealed as the reader grows into them | 28 Aug | **Built**, then changed | The ladder volunteers features; since 17 Sep nothing is hidden, only not promoted (ADR-0071); *Turn everything on* in Settings (ADR-0117) |
| Rust core, over-engineered and easy to extend | 28 Aug | **Built** | `crates/`; 1,197 `#[test]` functions counted on 30 Oct 2026 (measure, never copy a count) |
| Light and dark themes, minimal | 28 Aug | **Built** | Automatic, Light, Dark in Settings |
| A third theme "in between" light and dark | 1 Sep | **Built, unproven** | *Dusk* in Settings, the design book's in-between in graphite (ADR-0098); in the camera, not yet on a device. Phone only - the extension follows the OS |
| Floating glass bottom navbar | 28 Aug | **Built** | Today · Path · Atlas · You |
| Docs and guides so any developer or AI agent can pick it up | 28 Aug | **Built** | `AGENTS.md`, ADRs, runbooks, 11 skills, this ledger |
| A short alphanumeric name and a logo | 30 Aug | **Built, then replaced** | *11x*, the seal - until 5 Oct (next row) |
| **A new name and logo** - Japanese, Sanskrit, Bagri or Marwari roots, numbers allowed, unclaimed, with a short free domain | 4 Oct | **Built, then replaced** (next row) | **Nogging**, at `nogg.ing` (the owner's root and pick, 5 Oct; free at the registry, **not yet bought**), and a black-and-white kabuto whose crest plates are the 11 and whose chin cords are the x (ADR-0105). Chosen from candidates drawn by the real icon generator; Zoro's own look refused as Toei's and Shueisha's |
| **A name for the whole-life assistant, and a minimal, elegant logo that matches where the app is going** | 28 Oct | **Built, not run on a device** | **Saekhi**, the owner's nickname, said "SAY-khee" (ADR-0144); `saekhi.com` registered by the owner on 28 Oct 2026, its DNS on Cloudflare since 30 Oct. The mark is a calligraphic S in ink on warm paper, chosen from four minimal marks after an S with a friend and four faces in graduation caps were turned down. The butler is called Saekhi too |
| A launch / introduction website, minimal | 6 Sep | **Built, then replaced** (next row) | `site/index.html`, still the content host's index |
| **An introduction website that looks super cool and minimal and makes people believe what we claim, with contact details, more pages and a guide** | 28 Oct | **Built, on a preview address** | `website/` (README there): home, guide, investors, privacy, contact, 404, built from the app's real screens, fonts and mark; every feature tagged Live or Coming and every number sourced. Live at `saekhi.jhajhria2112.workers.dev`; `saekhi.com`, `investors.saekhi.com` and `hello@saekhi.com` wait on the owner adding the custom domains and Email Routing. **Next (owner, 30 Oct):** redone to look cool and show how Saekhi helps students do better and improve, once the inventory below was written |

### Platforms

| Asked for | First asked | Status | Where / what is missing |
|---|---|---|---|
| Browser extension first | 28 Aug | **Built** | Save page / selection / video / bookmark, highlights, review, reminders; driven in a real Chrome (16 checks) |
| Android app | 29 Aug | **Built** | Runs on the emulator; APKs handed over 24 Sep |
| iOS app | 29 Aug | **Built, unproven** | Written; compiled once for the simulator (13 Sep); never on an iPhone |
| Tablets, iPad, foldables | 28 Aug | **Built, unproven** | The layout follows window width (the zone ruler); since 29 Sep a detail opens **beside** its list at 840 and on an open fold, split on the seam (ADR-0101). Photographed at a tablet and a fold; never on either. The book's settings island and three-pane desk are not built |
| Desktop and web apps | 17 Sep | **Not built** | |
| Designed for phones from 2023 on | 17 Sep | **Built** | 64-bit only, Android 13+ (ADR-0075) |

### Capture: getting things into the second brain

| Asked for | First asked | Status | Where / what is missing |
|---|---|---|---|
| Save screenshots and read them (OCR) | 31 Aug | **Built** | Share a screenshot to Saekhi; read on the phone; kept as a note (ADR-0083) |
| Share a link or words to Saekhi from any app on the phone | 29 Sep | **Built, unproven** | A link is kept on the share (a video for YouTube and Vimeo), filed against the concepts it names, with a receipt and *Remind me later*; words go to the note offer (ADR-0102). Until then the phone accepted only images |
| A pop-up the moment a screenshot is taken, phone-wide | 3 Sep | **Declined** | Built, then removed for store policy; screenshots arrive by share instead, like a messaging app (ADR-0083, your call on 23 Sep) |
| On share: type a note, pick seriousness and when to be reminded | 3 Sep | **Built** | *Ask me later* on a capture (ADR-0066) |
| Clipboard, with permission | 20 Sep | **Built** | Caught only after a recorded grant (ADR-0080) |
| Selected text, watch-later videos, reminders from the web | 15 Sep | **Built** | The extension |
| A floating pill on web pages for quick capture | 20 Sep | **Built, unproven** | ADR-0079; never seen in a browser by a person |
| Widgets, launcher shortcuts, a Quick Settings tile | 19 Sep | **Built, unproven** | Android widgets, shortcuts and tile packaged (ADR-0076, 0078); iOS widget sources only |
| A Wispr-Flow-like voice tool, in-house | 29 Aug | **Partly** | *Say it* and *Record the room* exist, but **poor quality, no Hinglish/Hindi**; deferred by you on 26 Sep |
| Automatic note-taking / call recording | 17 Sep | **Partly** | *Record the room* covers lectures; **call recording not built** (Android restricts it) |
| Words to listen for in a transcript; pick a line, then when to be reminded of it | 29 Sep | **Built** | *Words to listen for* on You; the lines on a kept note and under a transcript; a line becomes *Come back to: "…"* at a time you pick (ADR-0104). Driven on the emulator through a typed note, 4 Oct; **not yet through a recorded room** |

### Studying

| Asked for | First asked | Status | Where / what is missing |
|---|---|---|---|
| Flashcards on a topic, to dive deeper | 28 Aug | **Built** | Review with spaced repetition (FSRS-6), 920 cards |
| "Why am I stuck": what a concept stands on | 29 Aug | **Built** | The diagnosis in review and on Today |
| Content rewritten in an easy tone (Reddit, web) | 28 Aug | **Built** | Every explanation written for this app |
| *How Things Work* style learning for the curious | 28 Aug | **Built** | *Curious* in the Atlas (33 concepts) |
| Roadmaps for tech roles: system design, LLD, HLD, GTM, theory of DSA | 3 Sep | **Built** | 51 roadmaps across 8 bundles |
| Roadmaps from the GitHub repos you listed (EE, developer roadmap, interview handbooks) | 8 Sep | **Built** | Hardware, skills and study bundles, rewritten |
| Content served from a server, per path, not in the APK | 4 Sep / 21 Sep | **Built** | The content host on Cloudflare (ADR-0082), fetched by the emulator |
| Diving deeper without the screen getting clumsy | 24 Sep | **Built** | One sheet with a trail (ADR-0088) |
| Diagrams and flowcharts, daily-life examples, simple words, practice on the page | 27 Sep | **Built, unproven** | A concept page is a lesson: explanation, *In daily life*, a diagram laid out by the core (flow, cycle, tree, table), *Remember it*, *Test yourself* counted as reviews (ADR-0097). On 8 Dec 2026 (`node tools/check-content.cjs`): all 2,045 concepts carry an example and hook, and 375 a diagram. The last 139 (86 in `study.json`, 53 in `tech-roles.json`) were written that day. In the camera; **not yet on a device** |
| Studying what the reader adds: own topics and cards | 26 Sep | **Built** | ADR-0090 |
| Keep readers disciplined on what they intend | 4 Sep | **Built** | Promises and what they came to, by weekday (ADR-0035); a *Roast* tone, opt-in |
| To-dos and time management, decided by the core from screen time, sleep and everything else | 29 Sep | **Built** | Tasks (three ops), *Your day* on Today planned by the core around the routine, tasks, the queue, the exam, last night's sleep and today's screen time (with consent), nudges as alarms at the reader's own minutes, never 23:00-07:00 (ADR-0103). Driven on the emulator 4 Oct, a reboot included; **an alarm not yet seen firing**, not on a physical phone. The browser shows the day on its to-do page |
| Habitica-style game elements | 30 Aug | **Declined** | Streaks, badges and rewards are refused on record; the honest forms are the promise ledger, the moon and the lanterns |

### Screens

| Asked for | First asked | Status | Where / what is missing |
|---|---|---|---|
| **A complete redo: a minimal app with cool animations, not AI-made or sluggish** | 5 Dec | **Partly, unproven on a phone** | The look chosen 5 Dec (the October look made better: Bricolage for one sentence, Plex for the rest, black buttons, Calm or Pastel rows) is built on Today, the + Ask sheet and a row's sheet (ADR-0191), as the slice the owner lives with for 2-3 days. Path and You keep the old look until the owner's yes on the phone; then screen by screen |
| The map on Today | 30 Aug | **Built** | Since 26 Sep a landscape: every concept on your path a tree (ADR-0094) |
| Choose how the map looks (stellar stream, …) | 30 Aug | **Built** | *The sky* in Settings: Constellation or Stellar stream, drawn in You's short sky. This row said there was no picker; there was one. Today is a landscape now (ADR-0094) and has no style of its own |
| Atlas like a sci-fi scientist exploring: tap a node, a pop-up, dive deeper | 1 Sep | **Built** | Terrain and Stars lenses, the callout with steps and *Back* |
| Atlas that means something, not random | 20 Sep | **Built** | Laid out by what stands on what (ADR-0091) |
| The Atlas pop-up without the gap | 26 Sep | **Built** | Sits on the navbar; *Close*; swipe down |
| Path as a winding road of topic nodes | 3 Sep | **Built** | The Path screen |
| You: settings, theme, strictness, share files, **add friend** | 3 Sep | **Partly** | Theme, tone, routine, exam day, backup, compose Today, your devices (the browser, and since ADR-0190 your own phones and tablets), AI keys, connectors: built. Add friend: *Studying with you* (ADR-0096), built, unproven. **Share files: not built** |
| You: share what you learned as a card | 6 Sep | **Built** | *Share your map*, drawn on the phone |
| Today: study and second-brain tasks that clear when done | 3 Sep | **Built** | What is waiting (ADR-0068), in the reader's own order (ADR-0081) |
| The reader chooses what Today shows | 20 Sep | **Built** | *What Today shows* in Settings |
| Something an anime artist would add to Today | 26 Sep | **Built** | The moon and the season (ADR-0092) |
| Today as scenery the core composes from what you do | 26 Sep | **Built** | Mountains, a forest of your concepts, mist, lanterns, the season (ADR-0094); the home-screen widget draws it too since ADR-0095, and the extension's popup since 29 Sep (a port of the phone's painter, photographed in a real Chrome) |
| A rich landscape, in the manner of anime backgrounds | 26 Sep | **Built** | Painted in the hour's light on your own clock (dawn, golden hour, day, dusk, night), a cloud per five cards due that clears as you review, a lake holding the mountains, drifting clouds and falling petals on the phone (ADR-0095) |
| A look for Japanese and Korean readers | 19 Sep | **Partly** | The seal and the season built; ink/paper effects proposed (ADR-0087); languages proposed (ADR-0086) |
| Animation and experience that "flabbergast": everything polished, things visibly linked | 4 Oct | **Partly** | First pass, *polish everywhere* (the owner's pick), 4 Oct: rows answer on touch-down, sheets pulled from their body and thrown by velocity with a rubber band, the page receding behind a sheet, undo toasts, haptics on commits. Next by the owner's list: things that link visibly, a review that feels alive, arrival and the first day |

### People, devices and accounts

| Asked for | First asked | Status | Where / what is missing |
|---|---|---|---|
| **Add friends; a guardian who can see your progress; groups** | 3 Sep, 17 Sep | **Built, unproven** | *Studying with you* on You: sign in with an emailed code, meet by a QR or an eight-character code - for one person, a guardian, or a group (multi-way) - choose what they see, see their landscape and the day they were last here, stop whenever (ADR-0096). Sealed end to end; run on the emulator against the host locally. **Not deployed**: `node party/stand-up.cjs` with a free Brevo key |
| Phone and browser working together on one network | 28 Aug / 15 Sep | **Built, unproven** | Pairing and sync (ADR-0069), on link v2 since 5 Dec 2026 (ADR-0190): every page carries its schema, an answer opens only for its call, switches that read or act stay on their device. The browser still reaches the phone on its own every fifteen minutes. v1 was paired in a real Chrome on one machine on 20 Sep (`pairing.cjs`), and v2 on 5 Dec, both times with a stand-in phone (a Node server over the WASM core), never the app; never between two real machines |
| Tasks sent to the browser from the phone | 15 Sep | **Built** | Both compute *what is waiting* from the same log (ADR-0068) |
| **Share files between devices on one network** | 28 Aug | **Not built** | The link carries ops, not files. Since ADR-0190 two of the reader's apps can call each other, which file sharing will ride on (smart files, the 5 Dec plan Part 5) |
| **Every device of one reader - phone, tablet, laptop - sharing files LocalSend-style on one Wi-Fi, and photo/video backup to a device and folder the reader picks** | 4 Oct | **Partly** - two apps pair and catch up by tap (built, unproven); files and backup not built | **Built 5 Dec 2026 (ADR-0190), never run between two real phones:** two of the reader's phones, or a phone and a tablet, pair on one Wi-Fi or a hotspot - *Show my code* on one, *Join a device* on the other, six digits and *"Both records become one. This can't be undone."* on both - and catch up only on a tap, by the rule below; switches that let a device read or act stay where they were turned on (`dec-consents-stay-on-device`); the code's address is picked by the core, hotspot first. Covered by tests in the core, at both boundaries and in the app (two host cores over a localhost socket, `link_core_test.dart`); the app's listener and caller have run on no phone or emulator. **Not built:** files, photo backup, a laptop app. Decided 4 Oct: when two devices meet on one network, **notify, then tap to sync** - nothing moves without the tap; send to **your own devices and the friends you allow**. Open, to decide when it is built: what runs on a laptop (a desktop Saekhi, LocalSend's open protocol, or both) and how backup reads photos on Android (Play allows the whole library only to photo apps - a companion backup app, the system picker, or asking Play) |
| Move heavy work to a bigger machine on the network | 29 Aug | **Not built** | |
| Accounts, and sync when devices are apart | 29 Aug | **Built, unproven** | The server has accounts and an op relay; **not deployed**. The Supabase project was deleted |
| Rate limits: explore 300% more in week one; a pro tier | 4 Sep | **Built, unproven** | Written in `db/` (3 roadmaps, 9 in week one); **not live; no billing** |
| A notice when you are doom-surfing | 15 Sep | **Built, unproven** | *Tell you when you drift?* in the extension: the reader names the sites and the minutes; one notice a sitting, leading with what is slipping, in their tone; nothing kept (ADR-0099). Driven through the real worker and core; not yet used by a person. Browser only - the phone has no such signal |

### AI

| Asked for | First asked | Status | Where / what is missing |
|---|---|---|---|
| A companion engine: watches patterns (with permission), suggests from the second brain, roasts or motivates, personalities | 29 Aug | **Built** | The companion: notices, tones, routine, rapport, archetype (ADR-0015, 0016) |
| Our own AI model | 28 Aug | **Not built** | Future; the bridge is your own key |
| Use your own AI key until then (Claude first, then Grok, Gemini…) | 17 Sep, 24 Sep | **Built** | Explain a concept, draft cards; Anthropic, OpenAI, Gemini, OpenRouter, Grok, any OpenAI-shaped address (ADR-0070) |
| Connect Saekhi to AI apps; studies and notes as separate permissions | 24 Sep | **Built, unproven** | ADR-0089; **the host is not deployed** (`node connect/stand-up.cjs`) |
| Speech to text that hears Hinglish, Hindi and English | 26 Sep | **Not built** | Research delivered; deferred by you |

## 2. What Saekhi has today

Rewritten 30 Oct 2026. **Built** here means in the code, passing its tests
and in the release APK the owner installs. **Everything from ADR-0110
(17 Oct) on has not yet been walked through on a phone by us** - plan step
M07 does that - and three hosts are written but not deployed (marked). The
website's count (`website/src/content/home.ts`, `EVERYTHING`; 52 on 30 Oct, 73 in nine groups on
19 Nov 2026, Horizon, the connectors and the small model left out as not switched on) is the
same list as the first eight groups, in a reader's words.

**It catches anything** - from any app, in one tap
- Share from any app: words, links (the page's words are kept), images,
  many images at once (ADR-0102, 0121, 0142)
- *Keep* in the text-selection menu of any app (ADR-0121)
- Keep the whole screen from a Quick Settings tile (ADR-0112)
- Hold the power button: Saekhi as the phone's assistant reads the screen
  into a review (ADR-0114)
- The photo picker, and a page scanned with the camera (ML Kit's scanner)
  (ADR-0126, 0143)
- PDFs, read on the phone (ADR-0127)
- The Screenshots folder, linked through Android's folder picker: new ones
  wait for a look, nothing read before *Keep* (ADR-0126)
- Say it: speech to text on the phone - **poor quality, no Hindi or
  Hinglish yet**; *Record the room* for a lecture (ADR-0051, 0072)
- The clipboard, after its own yes (ADR-0080)
- Bookmark exports from Pocket, Raindrop, Instapaper and the browser
  (ADR-0127)
- The browser extension: save a page, a selection, a video, highlights,
  reminders, a page button, pairing with the phone (ADR-0069, 0079)

**It reads it for you** - on the phone, no cloud
- Words read out of a screenshot or a photo (OCR)
- Dates, times and places found in what is kept, offered to the calendar
  or as a reminder (ADR-0111)
- *"Remind me to call Mum at 6"* becomes a task at six (ADR-0116)
- The to-dos hiding in a note, offered as tasks (ADR-0116)
- A kept link's words, so it reads offline and is searched by what it says
  (ADR-0115)
- *About the same thing*: what else you kept on it (ADR-0115)
- **Found in this** (5 Nov 2026, ADR-0151, not yet on a device): a shared
  screenshot, photo or PDF gives its deadlines, links (a form, a meeting
  link, a document), phone numbers, emails, fees, roll and application
  numbers, PNRs and addresses, each with Remind me, Add to calendar, open,
  call, email, map or Copy; one-time codes and card numbers are left out

**It plans the day** - around what's due and how you are
- *Your day* on Today, planned by the core around the routine, tasks, what
  is due to review and the exam date (ADR-0103)
- One thing next, and the reason why (ADR-0043)
- **Iteration 2, 2 Nov 2026, not yet on a device** (ADR-0146): the day built
  around classes and weekly things from your timetable, today's gym session
  and - after its own yes - the busy times in your phone's calendar (start
  and end only); *what moved* said once per part of the day; a reminder
  before the session (Done, Skip today) and after each class (I was there,
  Missed it); a **Your days** calendar widget; and **your next three months
  brought in** from a timetable photo, typed text, an iCal file or link, or
  a WhatsApp group export - each weekly thing a class (attendance kept) or
  not (planned around)
- **A line before a class** (11 Dec 2026, ADR-0210, the first idea taken
  from Claude Duet): ten minutes before a class, only when there is a
  reason - attendance under the line ("attend the next 4 to get back
  over"), one miss from dropping under it, one to spare, the exam inside
  the revision window, or today's revision for it after the class. A class
  with nothing to say stays silent. No buttons on it. Not on a device
- A morning brief at the reader's time (ADR-0138)
- A short night (Health Connect sleep), a long screen day, a still day
  (steps) and a low evening each reshape the day - every signal off until
  turned on (ADR-0073, 0103, 0141; sleep its own switch since ADR-0174)
- **Your own rules** (15 Nov 2026, ADR-0183): "never study after 11",
  "no study before 9", "keep Sundays free" said once in Ask, kept on a tap,
  and every plan after places study inside them; "bring anything about the
  Infosys drive to Today" shows the best matches in what was kept on Today;
  read back and taken away in *Your rhythm*; when a rule is why study is
  thinner, Today says so ("Study stops at 11:00 pm, as you asked."). Not on
  a device
- **Messages while you're busy** (15 Nov 2026, ADR-0182): during a class,
  the gym, a busy calendar hour, Study mode, practice or sleep, the people
  the reader picked get the reader's own "busy till 11:00" through the app
  they wrote from, once each; *While you were busy* on Today says who wrote,
  about what, what Saekhi did, and offers replies to tap; Ask's "tell Riya
  I'll be late" goes to Riya - as a text Saekhi sends (with undo) when it is
  the phone's assistant, else her chat opened, written. Not on a device
- **Sleep with no watch** (15 Nov 2026, ADR-0181, M55): the phone senses
  when you slept through Google's Sleep API, behind its own switch under
  Sleep; the times kept on the phone for fourteen days and deleted when it
  is turned off; a watch's night wins its morning. Not on a device
- **Workouts from your watch** (12 Nov 2026, ADR-0174): a workout any
  watch or fitness app shares with Health Connect - Samsung, Garmin, Google
  Health and others - counts as that day's gym-plan session when it is the
  plan's kind and long enough; a walk to class never does. Its own switch,
  read on the phone, never kept. Noise and boAt watches unconfirmed
- **Your day in your own AI app** (12 Nov 2026, ADR-0175): a third
  connector beside *What you studied* and *Your notes* - Claude, ChatGPT or
  any MCP app can read what is left of today, the week and what is due,
  never a calendar event's name or the exam's date. Built, not deployed
- Study mode: a quiet phone for a block the reader planned (ADR-0128)

**It speaks up** - a few notifications, each one useful
- Reminders that ring at the minute said (ADR-0122)
- Done or Later from the notification, recorded even with the app closed
  (ADR-0123, 0124)
- Nudges for a study block and for what is about to be forgotten
- An evening look-back with a one-tap mood (ADR-0138)
- A Sunday look back at the week, offered once (ADR-0131, 0143)
- Nudges that learn: they start rare, and a kind that is ignored stops
  (ADR-0138)
- A home-screen widget with today's line from the core and how much is
  waiting (ADR-0076, 0095), and since 15 Nov 2026 **what is next by name,
  with Done for a task** - the tap waits in the inbox for the core
  (ADR-0125, M21); put on the home screen from Settings > Ways in. Not on a
  device

**It keeps up** - when the day goes sideways
- What didn't get done moves to tomorrow in the evening look-back
- *Later* in one tap
- What you kept comes back when you study its topic (ADR-0130)
- After a quiet week nothing is lost and there is no catching up

**It remembers** - a second brain you can ask
- Notes with links, `#tags` and checklists; pin, archive and tick, like
  Keep (ADR-0050, 0110)
- One search over notes, kept pages and highlights; the Desk on You
  (ADR-0117)
- Ask what you kept, and see where each answer came from; the reader's
  own AI key may word the answer after its own yes (ADR-0129, 0143)

**It helps you do your best and improve**
- Spaced recall: what you learn comes back just before you would forget it
  (FSRS-6, the per-reader fit, ADR-0029)
- *Why am I stuck*: the diagnosis names what a topic stands on (ADR-0038)
- Cards made from your notes, linked back to them (ADR-0090, M14)
- Roadmaps for exams (GMAT, GRE and CAT quant, UPSC, MBBS pre-clinical,
  engineering), careers and interview roles, fetched per path from the
  content host (ADR-0082, 0097); follow several, and what they share is
  learned once (ADR-0055)
- The Path, the Atlas (a map of what you know, opening on a list) and
  *Curious*, the Library and the Polymath shelf (ADR-0036, 0106, 0140)
- Concept pages as lessons: an example from daily life, a diagram,
  *Remember it*, *Test yourself* - an example on 1,906 of 2,045
  concepts, a diagram on 375 (8 Dec 2026, ADR-0097)
- Promises and what they came to, by weekday; a tone the reader picks,
  *Roast* included (ADR-0035)
- Your own AI key explains a concept and drafts cards (ADR-0070)
- **Practice towards a skill** (5 Nov 2026, ADR-0153, not yet on a device):
  guitar, code, drawing - a goal in hours (10,000 unless you pick 100 or
  1,000), a one-tap clock or time logged after, what you worked on and what
  is next time; a level per skill from Beginner to Goated; a heat (cold to
  glowing) in place of a streak, so nothing breaks; achievements; the last
  26 weeks as a calendar of squares like GitHub's; "Your skills" on Path

**It stays yours**
- Works offline with no account; nothing kept without a tap; every
  consent recorded and withdrawable (rule 4)
- A backup file, Android's own backup of the log, and a restore on a new
  phone (ADR-0113)
- The assistant is called Saekhi, or a name the reader brings (ADR-0144)
- **Your devices** (5 Dec 2026, ADR-0190, never run between two real phones):
  two of your own phones, or a phone and a tablet, pair by a code and six
  digits on one Wi-Fi or a hotspot and catch up when you tap; the browser
  pairs the same way. Switches that let a device read or act stay on it. No
  server, and no files yet

**Around it**
- **The redo slice** (6 Dec 2026, ADR-0191, walked with the real core,
  not yet on a phone): Today in the new look - the date, the core's one
  sentence rewritten word by word as the day moves, Day | Week by the words
  or a pinch, what was done earlier folding at four, the now row with
  Start, Needs you, free stretches of 75 minutes or more, rows ticked by
  the op the core names; the bar is Today, Path, You and a **+ Ask** key
  whose sheet grows out of it (nothing changes until the ink button);
  tapping a row grows its sheet with buttons by kind; Row colour Calm or
  Pastel; *Speed on this phone* counts late frames and the last tap. The
  colours come from the core and stay out of the purple band by test.
- **A working day** (6 Dec 2026, ADR-0192, walked with the real core and
  shot by the camera, not yet on a phone): **work hours** - set in
  Settings > Your rhythm or from a first step for a reader who works (days,
  start and end, a second shift, a night shift that ends the next day, *No
  fixed hours*) - and the planner puts study, practice and the gym after
  work, lets a task due today go inside it, and keeps a time the reader
  chose; Today says *At work until 6:00* where work begins and the week
  says *Work 9 to 6*. **Meetings**: each event in the phone's calendar is
  its own row; its **name** shows only after a second yes, *Show meeting
  names* (off), and never reaches the log, a connected AI app, the
  home-screen widget, another device or a busy reply (I-87) - with names
  off nothing changes. The week counts meetings without naming one.
  Hidden calendars no longer count as busy
  Path and You are in the old look until the owner says yes on the phone
- **Deadlines** (7 Dec 2026, ADR-0193, plan Part 6c item 2, tested and
  shot by the camera, not yet on a phone): Today ends with **Due soon** -
  the week ahead of deadlines, late first, each with its day and time
  (*Mon 10:00*, *By the end of the day*), the exam among them with no
  tick; a deadline placed today says *Due 5:00 pm* on its row and the week
  says *Lab report due 5:00 pm*. Tapping one shows when it is due, where it
  came from and when the phone will ring, with Done and Later. **Every
  deadline with no reminder of its own rings twice**: at 8 the evening
  before, moved past the gym, a class or work to the first free minute,
  and at 9 (or waking) on the day - never in sleep hours or after it is
  due; a time the reader set is the one ring. A deadline found in a shared
  page with no time is due at the end of its day, not at midnight
- **People to get back to** (7 Dec 2026, ADR-0194, plan Part 6c item 3,
  tested and shot by the camera, not yet on a phone): *Reply later* on a
  message caught while busy, *Reply later* on a message shared in (the
  reader types who it is from), or *"reply to Aman tonight"* in + Ask makes
  a person to get back to - who, which app and when they wrote, never the
  message's words. Today shows them in their own **Get back to** group
  above Due soon, longest waiting first, each with when and where they
  wrote; tapping one shows when the phone will ring, with **Open WhatsApp**
  (only for a picked person with a number), **Replied** and **Later**. It
  rings once: when the class, the gym or the busy calendar hour ends, else
  an hour after it was added, never in sleep hours (the next morning
  instead), and people on the same minute share one ring that opens Today.
  A time the reader picks is the one ring. Never placed as homework, and
  never in Due soon or the home-screen widget's week
- **Edit Today, with tiles** (7 Dec 2026, ADR-0195, M1 of the
  simple-first plan, tested and shot by the camera, not yet on a phone):
  **four setups** - Student, Work, Learner, Just the day - each a list of
  sections under the timeline: Get back to, Due soon, Timetable, Review,
  Goals, Money, Food and water, Practice, Come back to, Notes, Next. Until
  the reader picks, the setup follows what fills their days; Just the day
  is the Today of 7 Dec, unchanged. Edit Today opens from Today's foot or a
  held section, turns sections on and off, drags them into order and says
  *Student, changed* with *Back to the setup*. **Tiles**: a section that is
  one number or one thing to do shows like a widget - its name, one figure
  (*12 cards*, *₹240*, *82%*), a line, *Start* or a plus - two side by side
  when they fit, each alone at 200%; a list to tick stays rows; **Tile** or
  **Row** beside each section turns any one either way. The water tile's
  plus records a glass at once. Every word on a section and a tile is the
  core's (I-89). *Row spacing* (Roomy or Compact) is a phone setting. The
  old Today, its composer and the Settings row that did nothing went
- **One name per thing, thirteen doors, six haptics** (7 Dec 2026,
  ADR-0197, M2 of the simple-first plan, tested, not yet on a phone): the
  list is **To do** everywhere (*Added to To do.*), the sheet that was
  *Classes and gym* is **Timetable**, the week looked back on is **Look
  back**, and *Week* is left to Today's Day | Week; the old words still find
  each place. + Ask's **Go to** offers thirteen doors, then Settings' own
  rows with the room they are in (*rules* finds *Your rules, in Your
  rhythm*). Touch is felt six ways, each Android's own: a tick or a keep, a
  refusal, a switch, a step (Day/Week, a setup, a picker, a drag), a grade,
  the end of a review; **Vibration** in Look and voice turns all six off,
  and the phone's own touch setting still wins
- **The first half of the sheets in the new look** (7 Dec 2026, ADR-0198,
  M3 of the simple-first plan, tested and shot by the camera, not yet on a
  phone): 23 sheets grow out of what was tapped, in ink on warm paper, on
  three templates - **pickers** (come back to, exam day, what's in the
  way, count as practice, remind), **forms** with *Save* above the
  keyboard (Your own AI, a card, a goal, food and water, a spend, the
  budget, a skill, words to listen for, work hours) and **lists** (*Needs
  you*, keep something, a date in a note, money, a kept page, roadmaps, To
  do and a task, your topics). A sheet opened from a sheet's row stacks on
  it and the page darkens once; two panes wide a grown sheet is the pane;
  with nothing tapped it rises from the foot. The capture reviews, the
  report, consent and pairing keep the old sheet until M4. Found on the
  way: since the old Today went (M1), nothing draws the stop sign, *Can't
  miss this week* or the fixes, though the core still answers them
- Today, Grow and You since ADR-0156 (Path renamed Grow; Ask a box on
  Today). Before that Today, Path, **Ask** and You (5 Nov 2026, ADR-0150): Ask answers from the
  core on the phone - something to do offered for the list, a question
  answered from what was kept, a concept opened, anything else searched -
  and the Atlas opens as a room from a button on Path; Settings as a room
  with a search; light, dark and Dusk; two panes on tablets and open folds
  (ADR-0098, 0101, 0139)
- **Day one for everyone** (9 Nov 2026, ADR-0156, not yet on a device):
  four questions - what you study, what you would like to learn (one is
  required), the gym, sleep - each skippable but the goal, a skipped
  schedule learned from the phone; quiet hours from your own bedtime; the
  bar is Today, Grow, You with the Ask box on Today; any place found by
  typing it in Ask; paper and ink, glass only on the bar
- **Ready for your go-ahead** (9 Nov 2026, ADR-0157, not yet on a device):
  one list on Today of everything prepared and waiting on a tap - a line
  in a written or recorded note that says you mean to do something, a
  class to mark, a task in the way, a skill behind its week, the hours your
  nights suggest - each signed by the Planner, Keeper, Coach or Writer,
  with *Not now* that never asks again; every block of the day says where
  it came from; **jobs** typed in Ask (*email my professor...*, *schedule
  coffee with Max at 4*, *plan my week*) come back as a draft, an event or
  a plan with what Saekhi did, handed to your own mail, share sheet or
  calendar; **replies** and a line for the list for a message shared in;
  **stop the scroll**, a word once a stretch in apps you name, never in
  quiet hours
- **Say it** (22 Nov 2026, ADR-0186, tested in the core, at the wire and
  in the app, not yet on a device): *wake me at 6:30*, *a 25 minute timer*, *take me to the
  library*, *call Mum* or *dial 98765 43210*, typed or said, come back as a
  card with one button that hands it to the phone's clock, maps or dialler -
  a call by name only to the people you picked; a held mic in Ask asks what
  it heard at once, and the Say it sheet offers what it heard above *Keep
  it*; *"at 4, actually 3"* is taken as 3. The sound never leaves the phone
- **What fills your days** (18 Nov 2026, ADR-0185, walked with the real
  core, not yet on a device): day one opens on studying, working, both or
  something else - one tap, the only required answer - so a working person
  with nothing to study gets in; *What are you studying?* only for those who
  study; first steps and Path in a working person's words; changeable in
  Settings > Your rhythm. Work hours and meetings came on 6 Dec 2026
  (ADR-0192, *A working day* below)
- **Needs you** (18 Nov 2026, ADR-0184, not yet on a device): Today shows
  the day; everything that waits on a tap - while you were busy, what you
  watch, the go-ahead list, a class at risk, what's in the way, Saekhi's
  offers, what can wait - is in one sheet behind one row that counts them
  and is absent when nothing waits; the week's cards are on the Week side
- **Today, minimal and true** (9 Nov 2026, ADR-0158, walked with the real
  core, not yet on a device): the hour's own light at the top with the date
  and Saekhi's one sentence, a Now card with what is on or next and its one
  action, the go-ahead list, the day as a timeline; learning moved to Grow
  (the still landscape, the moon, *1 of 41 held*) and reading to You; a
  student with courses and no exam is told nothing that is not theirs, and
  sees their courses on Grow; the camera passes whole for the first time
  since early November
- **Frost over moving light, four tabs** (10 Nov 2026, ADR-0159, walked
  with the real core, not yet on a device): soft orbs of colour drifting
  under one frost, every screen on panes above it, *Moving light* in
  Settings (**the frost, the orbs and the setting are gone since M5,
  8 Dec 2026**: every screen stands on plain paper, ADR-0205); the bar is Ask, Today, Path, You; Today has a Day / Week switch,
  the day's arc from waking to bed, the Now card and the day as a dotted
  timeline; **the week ahead** in a sentence and seven strips; **Your
  things** first on You, with the dates found in what was kept; Path as a
  plain horizon, review, skills, courses, Goals marked Coming
- **From Goated** (ADR-0159): practice **placed in the day** ("25 minutes
  fit at 7:30"), a kept lesson **counted as practice**, a **running clock**
  in the shade while a session is timed, with a **Stop** button that keeps
  the time without opening the app (ADR-0162), and each
  session's words as the skill's **journal**
- **Ask answers about your day** (10 Nov 2026, ADR-0163): "What's next?",
  "Am I free at 5?", "When is my next class?", "Can I miss Physics?",
  "What's due?" are answered in a sentence from the plan, the timetable and
  the list - on the phone, with no AI model. English phrasings only; it
  answers and does not yet act on what is said. Since 8 Dec 2026 it also
  answers **marks**: "How are my marks?", "What do I need in the end sem
  for Physics?" (what is earned and what the rest needs for the target)
  and "What's my SGPA?"; **the exam**: "How many days to my exam?" (the
  days left, and what goes cold by then without review - a floor, never a
  forecast); **who is waiting on a reply**: "Who do I need to get back
  to?" (the longest waiting first); and "I work 9 to 6" is offered as work
  hours. **What came of a call**: "Just had a call with Priya: deck by
  Friday" or "I agreed to send the numbers by Thursday" is offered as a task
  with its date (and who, in brackets); **focus time**: "Focus on the deck
  for 2 hours" is offered as the deck held in the longest free stretch of
  today's work hours, around meetings, classes and the gym
- **Revision for semester exams** (8 Dec 2026, ADR-0201): "Physics exam on
  12 Jan" said to + Ask sets the course's exam date, and Today carries a
  revision session for it every day from two weeks out (three for a heavy
  course or a far-off target), sized by credits, with practice questions
  rather than rereading in the last week. "How many days to my exam?"
  names each course's exam. Not yet: a date row on the course sheet (drawn
  first), ticking a session done, a date sheet read from a photo
- **A day off on one date** (8 Dec 2026, ADR-0203): "I'm off tomorrow",
  "holiday on Friday", "college is closed on Monday" or "kal chhutti hai"
  said to + Ask clears that day's work hours, classes and study on Today,
  in the week ahead and in Ask's answers, and stops "were you in class?"
  for it - for one tap. "Saturdays off" stays the weekly rule. Not yet: a
  Days off list in Work hours to see and take them back (drawn first),
  half days, ranges
- **Waiting on** (8 Dec 2026, ADR-0202): "Arjun owes me the deck by
  Thursday", "waiting on Priya for the numbers by Friday" or "Kabir will
  share the mocks on Monday" said to + Ask is kept as *Did Arjun send the
  deck?* - never placed in the day as the reader's work, asked about once
  on its day (at the time said, else that morning), and ticked when it
  comes. "What am I waiting on?" and "Who owes me?" answer soonest first.
  Not yet: a *Waiting on* group on Today (drawn first); until then it shows
  as a dated task in Due soon
- **A small model on the phone understands what the rules miss** (15 Nov
  2026, ADR-0180): "finally wrapped up that chem lab thing", "aaj physics
  nahi gaya" - FunctionGemma 270M, trained on Saekhi's own actions, names
  the action; the core finds the task, course or skill and offers what the
  rules would, for one tap. English and Hinglish, offline, an optional
  ~290 MB Wi-Fi download. **Not offered in any build yet**: the file needs
  a home (`BRAIN_MODEL_URL`)
- **Goals with a weekly check-in** (11 Nov 2026, ADR-0167): on Path, a goal
  counted by a skill's practice, the gym, study days or the reader's own
  taps; this week in a sentence and a bar; next week's size suggested from
  the last four real weeks, taken in one tap; changed or stopped from its
  own sheet; the goal furthest behind in the morning brief, and every goal
  with its check-in in the Sunday week
- **What if** (12 Nov 2026, ADR-0173): "what if I take the internship,
  weekdays 10 to 6, from 1 Dec?" in Ask - the week planned twice, and what
  changes said plainly: the study a week, the free time left (tight under
  an hour), the gym, the classes it clashes with against what attendance
  can absorb, and the study left before the exam. Nothing is written
- **Practice placed in the day** (12 Nov 2026, ADR-0172): a skill with
  sessions a week gets a block on the days its week needs one, at the time
  the reader usually practises; Start on Today starts its clock
- **Food and water** (12 Nov 2026, ADR-0171): glasses of water and each
  meal eaten or skipped, by one tap on You or said in Ask ("had 2 glasses
  of water"); today and the week in plain facts; an optional goal the
  reader sets; in the Sunday week and the monthly letter
- **A letter from Saekhi** (12 Nov 2026, ADR-0170): last month, or this
  month so far, written from the record in the reader's tone - practice,
  exercise, study days, water, what was kept, tasks finished, spending,
  classes; on You and in
  Ask ("how was last month")
- **What can wait** (12 Nov 2026, ADR-0169): when the day's tasks will
  not fit the free time before bed, Today says what can wait and why -
  never anything due today - with Bring back to a free time; Ask answers
  "what can wait?"
- **A spending log** (12 Nov 2026, ADR-0168): "spent 120 on lunch" in Ask
  is offered for one tap; Money on You logs a spend, takes one back, sets
  an optional weekly budget, and says the week, where it went and what a
  day can hold; the Sunday week says what was spent. Nothing read from
  messages or statements
- **Ask acts on what you say** (11 Nov 2026, ADR-0165): "gym done", "I
  attended Physics", "bunked Chemistry", "done with the fee", "45min of
  guitar" are offered back as one question with one button; nothing is
  written until the tap. Since ADR-0166 a task moves too: "move the lab
  report to tomorrow at 6 pm". A class or the gym cannot be moved by saying so
- **Speed on this phone** (10 Nov 2026, ADR-0160): Settings shows what
  Saekhi's own work costs on the phone in hand; the work itself is six times
  lighter on a year of use (347 ms to 57 ms for a refresh, on a development
  machine - not yet measured on a phone); since ADR-0162 an answer that did
  not change is not read again, a further third off
- **Battery saver** (10 Nov 2026, ADR-0162): the moving light held still
  while the phone was saving battery - **nothing reads it since M5 (8 Dec
  2026)**, because nothing on screen moves on its own any more
- **Saekhi Horizon** (ADR-0147, 0149): AI answers paid for by Saekhi through
  a relay that holds the key and keeps nothing asked; any model by
  configuration, Mistral Small on Cloudflare by default; *Report this
  answer* under every AI answer (M06) - **not deployed**
- *Studying with you*: a friend, a guardian or a group, sealed end to end
  (ADR-0096) - **host not deployed**
- Connect Saekhi to AI apps such as Claude (ADR-0089) - **host not
  deployed**
- Horizon, the connector host and the party host are deployed by one GitHub
  workflow once the owner adds a Cloudflare token (ADR-0148,
  `docs/runbooks/switch-on-the-servers.md`)
- Accounts and sync on the server - **not deployed**
- Doom-surfing notices in the extension (ADR-0099)
- Store readiness: release signing, the Play forms answered, privacy policy
  and deletion drafts (`docs/store/`)
- The website and the investor note (`website/`)

## 3. Not built yet, in one list

Rewritten 30 Oct 2026 from every decision the owner made that is not built
(`node tools/memory.cjs brief`) and every plan step not done. The step
number says where it sits in the plan.

**The day - the heart of what Saekhi promises**
1. Re-planning the day when one thing moves (M35) - *what moved* is said
   on Today (iteration 2); not yet: a notification, and holding suggestions
   still between parts of the day
2. ~~Saying what can wait when there is too much (M36)~~ - built 12 Nov
   2026 (ADR-0169); not yet: a must-do mark of the reader's own
3. The timetable and dates from Google Classroom (M38; needs sign-in, M43) -
   a photo, typed text, a calendar file or link and a WhatsApp export are
   built (iteration 2)
4. Reminders by place - the campus market and what you said you'd get
   there (M39)
5. ~~The widget with what is next by name, ticked from the home screen
   (M21)~~ - built 15 Nov 2026 (ADR-0125); not yet: the re-plan
   notification, which needs the core to run with the app closed (M29)
6. More read out of a screenshot (M33): facts in a shared one are built
   (ADR-0151); not yet on a screenshot already kept, notes and labels on a
   screenshot, the link it came from, Ask over kept facts
7. The phone's own AI where it has one (Gemini Nano): titles, summaries,
   answers (M34). A small model of our own that understands loose
   sentences is built (ADR-0180) and waits on a home for its file
8. The opt-in notification catch (M30) - for messages during busy
   stretches, built 15 Nov 2026 (ADR-0182); not for anything else
9. ~~A spending log by voice or tap (M42)~~ - built 12 Nov 2026
   (ADR-0168) by tap and typed in Ask; spoken waits for speech to text
10. A PDF link downloaded on a tap (the rest of M23)
11. Speech to text that hears Hindi and Hinglish; call recording - parked
    by the owner on 5 Nov 2026 (`dec-speech-later`)
11a. Jobs done inside Gmail, Slack or Drive rather than handed to the
    reader's apps (ADR-0157 §7) - waits on the Gmail decision and a model;
    building small apps on the phone - left out by the owner
11b. The rest of a working day (plan Part 6c): days off and holidays (work
    hours still apply on a day off, since all-day events are skipped),
    opening a meeting in the calendar, and action items from meetings
    (deadlines on Today were built 7 Dec 2026, ADR-0193, people owed a
    reply the same day, ADR-0194, and *"I work 9 to 6"* told to + Ask,
    offered as work hours and set on the tap, 8 Dec 2026; what came of a
    call, said to + Ask, and focus time held in the work day, the same day -
    the notification when a meeting ends waits on the owner)

**Doing your best and improving**
12. ~~Goals: pick one, get a plan the right size, a weekly check-in (M37)~~ -
    built 11 Nov 2026 (ADR-0167); not yet: goals in the monthly letter
13. The areas beyond exams and roles - knowledge, skills and languages -
    and a daily idea to learn (M41)
14. Sending the reader to the right app to learn each thing, at the right
    time, and adding to what they did there (M40); a mock-interview tutor
15. ~~A letter from Saekhi, monthly~~ - built 12 Nov 2026 (ADR-0170) in the
    reader's existing tone; not yet: a yearly letter, a notification on the
    first of the month (M44)
16. ~~Habits and health in a hostel: food and water~~ - built 12 Nov 2026
    (ADR-0171); a habit the reader picks is a goal of their own
    (ADR-0167); not yet: stress beyond the mood tap, a water reminder (M45)
17. ~~Examples and hooks on the last 139 concepts~~ - written 8 Dec 2026, every concept has both; GMAT, GRE and CAT verbal;
    MBBS para-clinical and clinical
18. Our own AI model; a hosted AI tier the reader can choose
19. Practice, phase 2 (ADR-0153): ~~sessions placed in the day like
    exercise~~ (built 12 Nov 2026, ADR-0172), a reminder and a live notification for the running clock, a journal
    with photos and videos, a Reel or video shared into a skill, screen time
    beside practice, a saved learning video counted as practice, skills on
    the Atlas

**Accounts, connectors, devices**
20. Sign in with Google (optional), sync, and the name from Google (M43)
21. Connectors: Google Calendar, Tasks, Gmail and Drive, YouTube, Spotify,
    Notion, Todoist, Obsidian, Strava (M43). Fitbit, Samsung and Garmin
    reach Saekhi through Health Connect: sleep, steps and workouts are built
    (ADR-0174); heart rate is not read
22. Deploying the hosts: the workflow is built (ADR-0148) and waits on the
    owner's Cloudflare token and Brevo; accounts and sync are not in it
23. Files shared between your devices on one Wi-Fi, and photo backup
24. Desktop and web apps; moving heavy work to a bigger machine
25. iPhone (M28); a native read path for answers without opening the app
    (M29); Gemini asking Saekhi (M32)

**Getting onto Play, and the look**
26. A session on a real phone that proves everything since ADR-0110 (M07)
27. ~~The application id (M05) and the store floor (M04)~~ - built 13 Nov
    2026: `com.saekhi.app` (ADR-0119), the store bundle command, the 16 KB
    check, the policy and Play forms from the code
    (`docs/store/play-checklist.md`). Still the owner's: the Play account,
    the upload key, the policy's blanks, the store listing. Reporting an AI
    answer (M06) is built (ADR-0147)
28. Closed testing (M08), then production (M31)
29. The design language and glass through the app (M03, M09, M15, M16) -
    the bar and the sheets are glass since ADR-0154, quieter since ADR-0155; still to
    come: the bar shrinking on scroll, pure black. Today's Now and Next
    is built (ADR-0177); Dusk retinted and the themes chosen from
    pictures, easing from one to the next (ADR-0179)
30. The truth pass's last pieces (M01)
31. Plain words and the first day (`q-plain-words`): ~~three first steps on
    Today, "learned" for "held", "other topics build on it"~~ - built 12 Nov
    2026 (ADR-0176); ~~Today's Next card and four labelled Add buttons~~ -
    built 13 Nov 2026 (ADR-0177). Not yet: the arc as a thin line, and
    Atlas, go-ahead and the season label, which wait on the owner

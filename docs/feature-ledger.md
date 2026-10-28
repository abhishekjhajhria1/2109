# Feature ledger: everything the owner asked for, and where it stands

Compiled on 26 Sep 2026 from **every message the owner has written in every
session**, 28 Aug to 26 Sep 2026, and kept since (last: 18 Oct 2026) (205 messages, automated review prompts
excluded), checked against the code, the ADRs and `WHAT-WE-ARE-BUILDING.md`
Part 14. Update the status column in the same change that moves a row.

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
| Rust core, over-engineered and easy to extend | 28 Aug | **Built** | `crates/`, 1010 tests |
| Light and dark themes, minimal | 28 Aug | **Built** | Automatic, Light, Dark in Settings |
| A third theme "in between" light and dark | 1 Sep | **Built, unproven** | *Dusk* in Settings, the design book's in-between in graphite (ADR-0098); in the camera, not yet on a device. Phone only - the extension follows the OS |
| Floating glass bottom navbar | 28 Aug | **Built** | Today · Path · Atlas · You |
| Docs and guides so any developer or AI agent can pick it up | 28 Aug | **Built** | `AGENTS.md`, ADRs, runbooks, 11 skills, this ledger |
| A short alphanumeric name and a logo | 30 Aug | **Built, then replaced** | *11x*, the seal - until 5 Oct (next row) |
| **A new name and logo** - Japanese, Sanskrit, Bagri or Marwari roots, numbers allowed, unclaimed, with a short free domain | 4 Oct | **Built, then replaced** (next row) | **Nogging**, at `nogg.ing` (the owner's root and pick, 5 Oct; free at the registry, **not yet bought**), and a black-and-white kabuto whose crest plates are the 11 and whose chin cords are the x (ADR-0105). Chosen from candidates drawn by the real icon generator; Zoro's own look refused as Toei's and Shueisha's |
| **A name for the whole-life assistant, and a minimal, elegant logo that matches where the app is going** | 28 Oct | **Built, not run on a device** | **Saekhi**, the owner's nickname, said "SAY-khee" (ADR-0144); `saekhi.com` and `saekhi.in` free, not yet bought. The mark is a calligraphic S in ink on warm paper, chosen from four minimal marks after an S with a friend and four faces in graduation caps were turned down. The butler is called Saekhi too |
| A launch / introduction website, minimal | 6 Sep | **Built, then replaced** (next row) | `site/index.html`, still the content host's index |
| **An introduction website that looks super cool and minimal and makes people believe what we claim, with contact details, more pages and a guide** | 28 Oct | **Built, not deployed** | `website/` (README there): home, guide, investors, privacy, contact, 404, built from the app's real screens, fonts and mark; every feature tagged Live or Coming and every number sourced. `hello@saekhi.com` works once the domain is bought and Email Routing is on |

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
| Diagrams and flowcharts, daily-life examples, simple words, practice on the page | 27 Sep | **Built, unproven** | A concept page is a lesson: explanation, *In daily life*, a diagram laid out by the core (flow, cycle, tree, table), *Remember it*, *Test yourself* counted as reviews (ADR-0097). 545 of 1,005 concepts carry an example and hook, 230 a diagram; **the 460 older concepts have none yet**. In the camera; **not yet on a device** |
| Studying what the reader adds: own topics and cards | 26 Sep | **Built** | ADR-0090 |
| Keep readers disciplined on what they intend | 4 Sep | **Built** | Promises and what they came to, by weekday (ADR-0035); a *Roast* tone, opt-in |
| To-dos and time management, decided by the core from screen time, sleep and everything else | 29 Sep | **Built** | Tasks (three ops), *Your day* on Today planned by the core around the routine, tasks, the queue, the exam, last night's sleep and today's screen time (with consent), nudges as alarms at the reader's own minutes, never 23:00-07:00 (ADR-0103). Driven on the emulator 4 Oct, a reboot included; **an alarm not yet seen firing**, not on a physical phone. The browser shows the day on its to-do page |
| Habitica-style game elements | 30 Aug | **Declined** | Streaks, badges and rewards are refused on record; the honest forms are the promise ledger, the moon and the lanterns |

### Screens

| Asked for | First asked | Status | Where / what is missing |
|---|---|---|---|
| The map on Today | 30 Aug | **Built** | Since 26 Sep a landscape: every concept on your path a tree (ADR-0094) |
| Choose how the map looks (stellar stream, …) | 30 Aug | **Built** | *The sky* in Settings: Constellation or Stellar stream, drawn in You's short sky. This row said there was no picker; there was one. Today is a landscape now (ADR-0094) and has no style of its own |
| Atlas like a sci-fi scientist exploring: tap a node, a pop-up, dive deeper | 1 Sep | **Built** | Terrain and Stars lenses, the callout with steps and *Back* |
| Atlas that means something, not random | 20 Sep | **Built** | Laid out by what stands on what (ADR-0091) |
| The Atlas pop-up without the gap | 26 Sep | **Built** | Sits on the navbar; *Close*; swipe down |
| Path as a winding road of topic nodes | 3 Sep | **Built** | The Path screen |
| You: settings, theme, strictness, share files, **add friend** | 3 Sep | **Partly** | Theme, tone, routine, exam day, backup, compose Today, paired browser, AI keys, connectors: built. Add friend: *Studying with you* (ADR-0096), built, unproven. **Share files: not built** |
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
| Phone and browser working together on one network | 28 Aug / 15 Sep | **Built, unproven** | Pairing and sync (ADR-0069); never between two real machines |
| Tasks sent to the browser from the phone | 15 Sep | **Built** | Both compute *what is waiting* from the same log (ADR-0068) |
| **Share files between devices on one network** | 28 Aug | **Not built** | The link carries ops, not files |
| **Every device of one reader - phone, tablet, laptop - sharing files LocalSend-style on one Wi-Fi, and photo/video backup to a device and folder the reader picks** | 4 Oct | **Not built - to build later, the owner's call** | Decided 4 Oct: when two devices meet on one network, **notify, then tap to sync** - nothing moves without the tap; send to **your own devices and the friends you allow**. Open, to decide when it is built: what runs on a laptop (a desktop Saekhi, LocalSend's open protocol, or both) and how backup reads photos on Android (Play allows the whole library only to photo apps - a companion backup app, the system picker, or asking Play) |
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

**Today** - the landscape (your paths as mountains, your concepts as a forest,
mist for what is slipping, lanterns for today's work) under the moon, the
season in the date, the census, one sentence from
the core, the forgetting floor to the exam, what is next, what is waiting, the
review button and the capture key; composed in your order.
**Path** - the road through what you follow, stage by stage.
**Atlas** - the map of everything (Terrain and Stars), trace what stands on
what, step through a pop-up, *Curious*, your own topics.
**You** - your sky, share your map, notes, your own topics, voice, capture from
anywhere, exam day, promises and what they came to, tone, theme, what Today
shows, backup, paired browser, AI connectors, your own AI, nights and recall,
the feature ladder, your paths.
**Review** - spaced repetition, the diagnosis, cards you wrote asked first.
**Capture** - share sheet, screenshots read on the phone, clipboard (with
permission), *ask me later*, Quick Settings tile, shortcuts, widgets.
**The extension** - save and highlight on any page, review, the sky, reminders,
the page button, pairing with the phone.
**Behind them** - one Rust core for every surface, an append-only log, content
from the host per path, crash containment, 1010 + 330 tests and 204 photographs.

## 3. Not built, in one list

1. ~~Friends, guardian and groups~~ - built 26 Sep 2026 (ADR-0096); waiting on
   the owner to deploy the host.
2. Share files between devices on one network - widened on 4 Oct 2026 to
   every device of a reader (phone, tablet, laptop), LocalSend-style, with
   photo/video backup to a chosen device and folder. To build later; see the
   row in *People, devices and accounts*.
3. ~~The third, in-between theme~~ - Dusk, 29 Sep 2026 (ADR-0098).
4. ~~Choosing the map's style in the app~~ - it was there all along (*The sky*, in Settings).
5. ~~Two-pane layouts for tablets and foldables~~ - ADR-0101, 29 Sep 2026.
6. Desktop and web apps.
7. Moving heavy work to a bigger machine.
8. ~~Doom-surfing notices in the extension~~ - ADR-0099, 29 Sep 2026.
9. Hinglish/Hindi speech to text, and call recording.
10. ~~A UPSC syllabus~~ - written 28 Sep 2026 (ADR-0097), with MBBS
    pre-clinical, engineering and careers; waiting on the host to publish it.
11. Our own AI model.
12. Accounts, sync and limits live on a server; billing.

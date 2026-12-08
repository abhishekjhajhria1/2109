# How the rest can be built (researched 8 Dec 2026)

The owner, 8 Dec 2026: *"Do research how other things can be done regarding
this project"*. Read as: for each thing Saekhi still lacks, find out how it can
actually be built within the project's rules - consent as an op, nothing wakes
the phone but what the reader asked for (I-92), the core owns logic, Kotlin
only where Android leaves no other way, no server live yet.

Four web passes ran the same afternoon, primary sources opened (Android and
AOSP source, Microsoft Learn, Google's help pages, the exam bodies' own pages,
papers). A fifth, on a helpline row, was stopped: the owner had already said
no on 2 Nov (`q-wellbeing-floor`) and said it again the same day: *"Hey don't
add tele manas  we assist user  becoming better and highly efficient we don't
do other things"*.

Nothing here is decided. What is new to draw goes to the owner first; what
needs a schema step gets its own ADR.

## 0. What I'd do, in one table

| Thing | Can it be built? | How | Needs |
|---|---|---|---|
| A note when a meeting ends | Yes | One quiet alarm at the next qualifying meeting's end; the reader types the answer into the notification | A switch (consent op), a drawing, an ADR |
| 1:1 notes | Yes | The reader names the person and slot once; Saekhi brings the points up before it | A schema step, a drawing |
| Leave by | Yes | A travel time told once; no location, no server | A schema step, a drawing |
| The day's end | Yes | One quiet alarm at the end of work hours; Saekhi's own work reminders after it wait for morning | A drawing |
| Work calendars | Partly | Outlook's *Sync calendars* puts Microsoft 365 meetings in the phone's calendar Saekhi already reads; a work profile and Microsoft Graph don't work for a new app | A one-line hint in Saekhi |
| Eight widgets | Yes | Classic RemoteViews in Kotlin, taps written to a small file the app turns into ops; no Glance, no `home_widget` callbacks | Built in M8/M9 as planned |
| Reminders by place | Not now | Tap on arrival (a widget chip or a Quick Settings tile) and calendar-location reminders now; geofencing only after the Play account, if readers ask | Owner's call later |
| Verbal content | Yes | Original items only, written to published item-writing rules, tagged by type, calibrated by Elo from answers; no dataset can be shipped | Weeks of writing; the two trademark notices |
| New cards a day | Yes | A daily ceiling of 10, none while reviews are overdue, *10 more* on a tap | The owner's answer to `q-new-card-ceiling` |

**Found on the way and fixed the same day:** the calendar widget declared
`updatePeriodMillis="1800000"`, which Android arms with a waking alarm, so a
placed calendar widget woke the phone about 48 times a day (ADR-0204).

## 1. Office and manager features

### 1.1 "What was agreed?" when a meeting ends

- **No title is needed.** `CalendarContract.Instances` gives each occurrence's
  begin, end and event id, plus availability, all-day, status, the reader's own
  response and whether it has attendees; recurring events are expanded for the
  range asked.
- **The reader can type the answer into the notification.** Direct reply
  (`RemoteInput`, API 24+) goes to an explicit `BroadcastReceiver`, which works
  with the app's process dead; on a locked phone the reader unlocks first. The
  app re-posts the notification to confirm.
- **No exact alarm is needed, and no waking one either.** Exact alarms
  (`SCHEDULE_EXACT_ALARM`) are denied by default on Android 14 for new
  installs, and `USE_EXACT_ALARM` is for calendar and alarm-clock apps. A
  non-waking `RTC` alarm at the meeting's end is the better fit: if the phone
  is asleep, the question appears the next time the reader picks it up, which
  is when they can answer.
- **Calendar edits can't be heard while the app is away** without a job that
  runs on every calendar change (against I-92). So: one alarm for the next
  qualifying meeting; when it fires, re-read that event (moved: schedule again;
  cancelled: stay silent), then arm the next. Rescan on app open, after a
  reboot and on a time or zone change. Known gap: a meeting added after the
  last scan that ends before the armed one is missed.
- **Rules so it never nags:** busy, not all-day, at least 15 minutes, the
  reader accepted, other people on it (an attendee *count*, not names), inside
  work hours; back-to-back meetings get one question at the end of the run; at
  most 3 a day; quiet after 3 ignored in a row.
- **How many meetings:** about 3.5 a day (Rogelberg with Otter.ai, 2022,
  17.7 a week); most people 1-2 a day, 46% 3 or more (Calendly 2024, 1,244
  people, US and UK). 57% of meetings are calls with no invite (Microsoft Work
  Trend Index, June 2025) - those the calendar never sees, which is why *"Just
  had a call with Priya"* in Ask (built 8 Dec) matters as much.
- **Nobody does exactly this.** Teams' recap writes AI notes (Premium or
  Copilot); Fellow carries talking points into the next 1:1; none asks for a
  typed answer at the end.
- **The answer becomes a task** through the same reading Ask already does
  (*"I agreed to send the numbers by Thursday"*), offered for a tap.

### 1.2 1:1 notes per person

- Attendees are readable with the calendar permission already asked, but
  names and emails are other people's data. A 1:1 can be spotted by **count
  only**: two non-room people, weekly or fortnightly, an hour or less.
- **Recommended:** the reader names the person and slot once (*"my 1:1 with
  Riya is Tuesdays at 11"*), optionally matched to a slot Saekhi found by count
  and shown as time, length and number of people. Points to raise come up
  before the next one. Reading attendee names, if ever, sits behind its own
  switch, off by default, like meeting titles (I-87).
- A work profile's calendar exposes no attendee columns at all.

### 1.3 Leave by

| Way | Verdict |
|---|---|
| **Told once** (*"office is 50 minutes away"*), with a buffer per weekday | **Recommended now.** Offline, no location, no server |
| Google Routes API | Since 1 Mar 2025 free usage per SKU replaced the $200 credit; India pricing: Essentials 70,000 free a month then $1.50 per 1,000, traffic-aware (Pro) 35,000 free then $3 per 1,000. Google advises a server proxy for mobile keys, so it waits for the servers |
| OSRM / openrouteservice / GraphHopper | Non-commercial or server-side-only keys, no live traffic |
| Android's own commute times | No public API found |

- **In person or online** can't be told without reading the event's location
  (content, so its own switch). Recommended: the reader says which days are at
  the office, or marks an event in person.
- Bengaluru: about 36 minutes per 10 km at rush hour, the worst day 101% worse
  than usual (TomTom Traffic Index 2025, via Oneindia, 22 Jan 2026) - hence a
  buffer the reader sets.

### 1.4 The day's end

- Evidence: meetings after 8 pm up 16% in a year, 58 chats a person outside
  9-5, up 15%, 29% back in their inbox by 10 pm (Microsoft WTI, 17 Jun 2025).
  Detachment goes with less exhaustion (r = -0.36), better sleep (0.30) and
  well-being (0.32) (Wendsche & Lohmann-Haislah meta-analysis, 2017, 91
  samples, 38,124 people).
- Build: a quiet alarm at the end of work hours posts the one row; the core
  moves Saekhi's own work reminders that fall after hours to the next work
  start, and Kotlin rings at the times the core gives. Never bypass Do Not
  Disturb. Holding back Outlook or Teams would mean reading other apps'
  notifications - out, without a new ADR.

## 2. Work calendars: can a corporate employee's meetings reach Saekhi?

Saekhi reads the phone's own calendar (ADR-0146). Whether work meetings are in
it depends on the setup:

| Setup | Verdict |
|---|---|
| Personal phone + Outlook app (Microsoft 365) | **Works if** the reader turns on Outlook › Settings › their account › *Sync calendars* (off by default) and their company has not blocked it (Intune's *Sync policy managed app data with native apps* defaults to Allow) |
| Company phone, fully managed | **Works if** IT lets Saekhi be installed and allows Outlook's calendar sync |
| Personal phone with a work profile | **Does not work** for a new app: another profile's calendar needs the work profile's admin to allow the app *and* Google's approval of cross-profile access, given only to apps with 200,000+ Play downloads |
| Google Workspace on a personal phone | **Works** on basic management (the default) unless the admin turned off work-data sync; **does not work** on advanced management, which makes a work profile |
| Microsoft Graph `Calendars.Read` from Saekhi | **Does not work** in a default or locked-down company: the Microsoft-managed consent policy stops users consenting, and a 2 Oct 2025 notice (MC1163922) requires admin consent for Exchange content |

**What I'd do:** a one-line hint where Saekhi asks for the calendar - *Use
Outlook for work? Turn on Sync calendars in Outlook's settings, and your
meetings show here.* It costs nothing and opens Saekhi to most Microsoft 365
users on their own phones.

**Gmail's restricted scopes** need a yearly security assessment when the data
passes through a server; Google now calls the levels AL1 and AL2. One lab
(Leviathan) publishes AL1 at $3,000-$6,000 depending on how soon it starts
(page undated). Not needed while Saekhi reads nothing from Gmail.

## 3. The eight widgets

- **`home_widget` 0.10.0** (17 Sep 2026) pulls in Jetpack Glance and
  WorkManager whether used or not; a tap that reaches Dart queues a WorkManager
  job that starts a whole Flutter engine and keeps it; its scheduled updates
  are waking alarms. **Jetpack Glance 1.2.0** runs each composition as a
  WorkManager worker for about 45 seconds. Both break I-92.
- **Recommended:** all eight as classic `RemoteViews` in Kotlin, as today's
  four are. A tap goes to a Kotlin receiver, which updates the widget at once
  and **writes a small record to a pending file** (which widget, what, when);
  the app turns those into real ops, with their own times, when it next opens.
  The log keeps one writer. Calling the core through JNI from the receiver is
  possible but needs new exports and two writers in one process; only if a
  widget ever needs the core's answer at the moment of the tap. A new kind of
  op from a widget (a counter tap) is its own ADR.
- **Time moving:** `updatePeriodMillis` 0 on every widget; redraw when the app
  writes, and a non-waking `RTC` alarm at the next boundary, re-armed in
  `onUpdate` (Android sends every placed widget an update on the first unlock
  after a reboot). AOSP's `AppWidgetServiceImpl` arms a non-zero period with
  `ELAPSED_REALTIME_WAKEUP` - which is how the calendar widget's half hour was
  found (ADR-0204).
- **Ticking from the widget:** `CheckBox` / `Switch` in `RemoteViews` since
  Android 12 (`setOnCheckedChangeResponse`); the state is always set by the app,
  with a plain layout for older phones.
- **Review on the home screen:** the snapshot holds the front and the answer;
  a tap swaps them (RemoteViews cannot animate), grade buttons go to the
  pending file.
- **Lock screen:** Google said lock-screen widgets come to phones "starting
  with the release after Android 16 (QPR1)". Review, Today, Due, Get back to
  and This week opt out with `widgetCategory` `not_keyguard` in a
  `res/xml-v36` copy.
- Also: Android 12 sizing (`targetCellWidth`, `system_app_widget_background_radius`),
  Android 15 generated previews (`setWidgetPreview`, about 2 calls an hour),
  Android 17 caps a widget's images at 6 × width × height bytes.
- **iPhone later:** a widget gets 40-70 refreshes a day; buttons run App
  Intents (iOS 17), inactive until unlocked; the same pending-file plan works
  through an App Group folder.

## 4. Reminders by place (`dec-place-reminders`)

- **Geofencing** needs precise and *background* location (the reader must pick
  "Allow all the time" in Settings on Android 11+), 100 places at most, a
  100-150 m radius, alerts usually within 2 minutes but up to 6 when the phone
  has lain still, and may not fire at all without a reliable data connection.
  It must be registered again after a reboot or cleared data.
- **Play's background-location review** wants a declaration of one feature, a
  30-second video and an in-app disclosure, and counts "convenience" as a
  *minimal* benefit - a shopping reminder sits closest to that, so refusal is a
  real risk. From **27 Jan 2027** a separate precise-location declaration is
  mandatory, and its own example is geofencing ("a reminder when they arrive at
  the grocery store").
- Others: Google Keep dropped location reminders (they move to Google Tasks);
  Todoist keeps them on paid plans; Apple Reminders has them.
- **Without background location:** a **tap on arrival** (a place chip on a
  widget, or a Quick Settings tile the app can offer to add in one step on
  Android 13+) needs no location permission; **calendar-event reminders** at an
  event's start need none either. Wi-Fi names need precise location anyway, and
  activity recognition can't tell where someone is - both rejected.
- **Recommended:** tap on arrival and calendar-event reminders now; geofencing
  only after the Play account, if readers ask, with its own ADR (Play services
  would read location before any tap, which rule 4 says must be said out loud).

## 5. Verbal content for GMAT, GRE and CAT

### 5.1 The formats now

| Exam | Verbal today | Types |
|---|---|---|
| GMAT Focus | 23 questions, 45 minutes, five choices | Critical Reasoning and Reading Comprehension only, mixed and weighted equally; **no Sentence Correction** |
| GRE (since 22 Sep 2023) | Two sections: 12 in 18 minutes, 15 in 23 | Reading Comprehension (about half, 1-6 questions a passage), Text Completion, Sentence Equivalence |
| CAT | 24 questions in 40 minutes | 4 passages × 4 = 16 RC, and 8 verbal ability. The official 2026 mock (6 Nov) had 2 summary, 2 sentence placement, 2 odd sentence out, 2 para-jumbles (the last two typed answers); coaching sites say the real 29 Nov paper swapped odd-one-out for a vocabulary fill-in. No IIM page confirms counts |

GMAC groups CR as "attack" questions (strengthen, weaken, assumption,
evaluate, paradox), method of reasoning (boldface) and inference (GMAC, 6 Jul
2026). **Recommended:** tag every item exam → section → type → subtype, and
keep CAT's verbal-ability types as data in the bundle, since they changed
between the mock and the paper this year.

### 5.2 What is a card and what is a question

- Vocabulary taught directly helps with texts that use those words, with
  "very limited evidence" that it lifts reading comprehension in general
  (Wright & Cervetti, 36 studies, 2017). So a GRE word deck pays for Text
  Completion and Sentence Equivalence, where the words are the choices, and
  barely moves RC.
- Reading-strategy teaching helps a little (d = 0.19 on standardised tests,
  52 classroom studies, Okkinga et al. 2018), and "ten sessions yield the same
  benefit as fifty" (Willingham & Lovette 2014): explicit and brief. Background
  knowledge has no such ceiling.
- **Cards:** GRE words, always in a sentence; the parts of an argument; the CR
  question families and what each stem asks; named flaws, each with an
  example; RC question types; CAT verbal-ability methods. Passage mapping is
  one short concept, not a drill. **Most verbal time goes to timed questions.**

### 5.3 What is legal

- **GMAC:** "You must get prior written permission to reproduce GMAT™
  questions", and "simply modifying GMAT questions is copyright infringement".
  Writing original questions in the same style is allowed. Notice on the
  welcome screen: "GMAT™ is a registered trademark of the Graduate Management
  Admission Council™", plus a not-endorsed line (check the exact words on
  GMAC's trademark page before release). Plain letters, no logo.
- **ETS:** single test questions are not licensed for test prep at all.
  Notice: "GRE® is a registered trademark of ETS. This product is not
  endorsed or approved by ETS", on the opening screen; ® at the first
  prominent use; the mark as an adjective ("GRE® General Test").
- **CAT:** no licence found for the IIMs' papers; treat them as all rights
  reserved.
- **Passages:** the team's own writing; US public domain (Project Gutenberg's
  texts may be used commercially once every reference to Project Gutenberg is
  removed); US government works; CC BY 4.0 with credit and a link (and no
  locking the text away from the reader). CC BY-SA, Wikipedia included, makes
  an edited passage BY-SA too.
- **Datasets: none can be shipped.** RACE and ReClor are non-commercial;
  LogiQA has no licence and comes from a civil-service exam; AR-LSAT is LSAT
  content; SQuAD is CC BY-SA but fact look-up, not exam reasoning.
- A lawyer reads the two notices before release.

### 5.4 Writing items well

- Haladyna, Downing & Rodriguez's guidelines (2002): every distractor
  plausible, built from typical errors, the choices alike in length and
  grammar, no "all of the above". ETS's fairness guidelines (2022): no
  specialised knowledge, brand names, humour or religion the skill doesn't
  need, and an excerpt must hold everything needed to answer.
- **Drafting with a model, then people:** Duolingo kept 58% of generated
  passages after 3 content and 2 fairness reviews each (Attali et al. 2022);
  GPT-4 reading items were acceptable but showed wrong keys, ambiguous options
  and missing evidence (Säuberli & Clematide 2024); model-written medical
  questions were easier and fewer discriminated well, but took a quarter of
  the review time (Law et al. 2025).
- **Recommended:** every distractor names its trap (out of scope, wrong
  direction, true but irrelevant, too extreme, right words from the wrong
  part); per item, two people solve it without the key, a "can it be answered
  without the passage?" check, a fairness check, and a `drafted_by` field.
  Expect to throw away about 40% of model drafts. No model writes or grades on
  the phone.

### 5.5 Difficulty without a pilot

- Elo with an uncertainty that shrinks with answers gives nearly the same item
  difficulties as a joint maximum-likelihood Rasch fit; plain percent-correct
  is poor when items are chosen adaptively (Pelánek 2016). A Rasch difficulty
  settles within ±1 logit after about 30 answers and ±0.5 after about 100
  (Linacre 1994).
- **Recommended:** authors give each item a tier 1-5 as its starting value; a
  deterministic Elo replayed from answer ops in the core; *provisional* under
  30 answers, *stable* at 100.
- **For the owner, later:** one phone sees one reader, so item difficulty that
  learns from everyone needs answers pooled across readers - a consent and
  server question, not one to settle now.

### 5.6 How much to write

- The GMAT Official Guide 2026-2027 has "more than 975" questions across
  sections and the Verbal Review 275+ more; ETS's verbal practice book has 150.
- **First bundles:** GMAT about 120 items (60 CR, 12 passages × 5 RC); GRE
  about 100 (50 TC/SE, 10 passages × 5 RC) and about 300 words; CAT about 90
  (12 passages × 4 RC, 40 verbal ability). Long-term: GMAT 400-600, GRE
  300-400, CAT about 300.

## 6. A daily ceiling on new cards (`q-new-card-ceiling`)

- Anki shows at most 20 new cards a day by default "because those cards will
  need to be reviewed in the coming days"; 20 new a day settles to about 200
  reviews a day (about 10:1), and it advises stopping new cards while reviews
  are overdue (Anki manual).
- FSRS's docs give no new-cards-a-day figure; they warn that workload
  "increases drastically" as the retention target nears 100%.
- No study of a daily ceiling for exam students was found.
- Saekhi tops the queue back up to 10 after every answer (ADR-0158), so there
  is no daily limit: a keen student who does 40 new cards one day has, by the
  10:1 rule of thumb, about 400 reviews a day coming - an inference, not a
  measurement.
- **What I'd answer to the open question:** 10 new cards a local day across
  all decks, adjustable 5-20; none while reviews are overdue; counted from the
  log; a *10 more* tap for anyone who wants them. It stays the owner's
  question (a learner-model change), asked after the chat drawing's three.

## 7. Could not confirm

- Memory, time or battery figures for starting a Flutter engine from a widget
  tap; current Flutter docs give none.
- That lock-screen widgets shipped on phones in Android 16 QPR2 (press only).
- Whether a geofence transition wakes the CPU, power numbers for geofencing,
  and how long Play's background-location review takes.
- What Outlook and Google put in an online meeting's location, and whether
  events synced from Outlook fill the attendee table.
- What share of Indian companies block Outlook's calendar sync or user consent;
  meetings per day in India.
- AL2 assessment prices, and whether an app keeping Gmail data only on the
  phone is exempt.
- CAT's official question counts and types for 2025-2026, and the reported
  vocabulary change; GMAC's current CR sub-type names; the exact second
  sentence of GMAC's trademark notice and ETS's GRE-specific wording.
- Any study of a daily new-card ceiling, or an official FSRS figure for
  reviews per new card.

## Sources (all opened 8 Dec 2026)

**Android and AOSP**
- AOSP `AppWidgetServiceImpl.java`, main branch: https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/services/appwidget/java/com/android/server/appwidget/AppWidgetServiceImpl.java
- developer.android.com: app widgets (`/develop/ui/views/appwidgets`, `/advanced`), Glance (`/develop/ui/compose/glance/...`), `AlarmManager`, exact alarms on Android 14 (`/about/versions/14/changes/schedule-exact-alarms`), alarms (`/develop/background-work/services/alarms/schedule`), notifications and direct reply (`/develop/ui/views/notifications/build-notification`), broadcast exceptions, `CalendarContract` (`Instances`, `Events`, `Attendees`), `DevicePolicyManager`, geofencing (`/develop/sensors-and-location/location/geofencing`), background location, Quick Settings tiles, `WifiInfo`
- Android Developers Blog, "Widgets on lock screen: FAQ" (6 Mar 2025); "Redefining Location Privacy… Android 17" (26 Mar 2026)
- Google, connected apps across profiles: https://developers.google.com/android/work/connected-apps/connected-apps

**Packages**
- pub.dev `home_widget` 0.10.0 and its source (17 Sep 2026); Google Maven, Glance 1.2.0 source

**Google Play and Google**
- Play Console Help: background location (answer/9799150), minimum scope and the location button (answer/17033915), review times (answer/9859751), Data safety (answer/10787469)
- Google Workspace Admin Help, Android device management (updated 3 Dec 2026)
- Restricted-scope verification: https://developers.google.com/identity/protocols/oauth2/production-readiness/restricted-scope-verification
- Google Maps Platform pricing, India pricing and the March 2025 change: https://developers.google.com/maps/billing-and-pricing/pricing
- Google Tasks Help, Keep reminders in Tasks (answer/16540694)

**Microsoft**
- Microsoft Learn: Intune Android app protection settings (16 Apr 2026), Outlook for iOS and Android configuration (6 Oct 2026), app consent policies (7 Dec 2026), Graph permissions reference, Teams intelligent recap (2 Dec 2026)
- support.microsoft.com, "Sync Outlook calendar to default calendar app"; MC1163922 (2 Oct 2025, via mc.merill.net)
- Microsoft WorkLab, "Breaking down the infinite workday" (17 Jun 2025)

**Exams and content**
- ETS, GRE test structure and Verbal Reasoning (no page dates, ©2026); ETS licensing policy (Sept 2017) and trademark guidelines (7 May 2021); ETS Guidelines for Developing Fair Tests and Communications (2022)
- GMAC, GMAT Verbal (31 Oct 2024); Critical Reasoning (6 Jul 2026); copyrights and trademarks pages (no dates, ©2002-2026)
- Careers360, CAT 2026 official mock analysis (18 Nov 2026); Cracku, CAT pattern changes 2026 (undated) - secondary
- Project Gutenberg licence and permission pages; 17 U.S.C. §105; Creative Commons BY 4.0 legal code; Wikimedia Terms of Use (7 Jun 2023)
- RACE (CMU), ReClor, LogiQA, AGIEval, SQuAD, CommonsenseQA licence pages
- Haladyna, Downing & Rodriguez, Applied Measurement in Education 15(3) (2002); Attali et al., Frontiers in AI (22 Jul 2022); Säuberli & Clematide, READI at LREC-COLING (2024); Law et al., BMC Medical Education (2025)
- Pelánek, Computers & Education (2016); Linacre, Rasch Measurement Transactions 7:4 (1994); McCarthy et al., EMNLP (2021)
- Wright & Cervetti, Reading Research Quarterly (2017); Okkinga et al., Educational Psychology Review (2018); Willingham & Lovette, Teachers College Record (2014); Cepeda et al., Psychological Science (2008); Nakata, SSLA (2015)
- Wiley, GMAT Official Guide 2026-2027 and Verbal Review 2026-2027; ETS prep books page
- Anki manual (deck options; FAQ on new cards); FSRS wiki (12 Dec 2024)

**Research and others**
- Wendsche & Lohmann-Haislah, Frontiers in Psychology, doi 10.3389/fpsyg.2016.02072 (13 Jan 2017); Sonnentag & Fritz, J. Organ. Behav. 36:S72-S103 (2015)
- Calendly, 2024 State of Meetings; Rogelberg with Otter.ai (2022)
- TomTom Traffic Index 2025 via Oneindia (22 Jan 2026)
- openrouteservice FAQ; OSRM demo-server wiki; GraphHopper pricing
- Leviathan Security, CASA page (undated); Fellow; Reclaim help
- Todoist Help, location reminders; Apple iPhone User Guide, Reminders

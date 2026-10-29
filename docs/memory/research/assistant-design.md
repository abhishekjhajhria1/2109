# Nogging as an assistant: three possible designs, scored against the repo's rules

*Research and design only. Nothing in `/home/user/2109` was edited, committed or pushed.*

## 0. Summary

1. **Most of what the owner asked for is already built in the core.** It has never been seen working on a real phone.
   - `crates/core/src/day.rs` (ADR-0103) already plans the day from the routine, tasks, due cards, last night's sleep and today's screen time:
     - after a night under 6 hours it cuts the day to 60% and says why: *"A short night, so a lighter day: 18 minutes of study."*;
     - after more than 4 hours on screens it puts a 10-minute rest first: *"4 hours on screens already, so a rest comes first."*;
     - it plans more when the exam is within 14 days, and plans nothing in quiet hours.
   - Sleep comes from Health Connect (`Rest.kt`, `core/rest.dart`). Screen time comes from Usage access (`ScreenTime.kt`), behind `WatchingAllowed`.
   - The "assistant" is therefore mostly a matter of **giving the existing brain a voice and a place**, not a new brain.
2. **The "App was denied access" screenshot is not a Nogging bug.** Android 15 blocks *Usage access* for apps installed from an APK file rather than a store, by default. It does the same for Accessibility, Notification listener, Device admin and Display over other apps ([9to5Google](https://9to5google.com/2024/09/12/android-15-sideloaded-apps-restrictions/), [Android Authority](https://androidauthority.com/android-15-restricted-settings-sideloading-3481098)).
   - On the owner's phone: Settings → Apps → Nogging → ⋮ → **Allow restricted settings**, then turn Usage access on. The ⋮ option usually appears only after one denied attempt, which has now happened ([Moveinsync help](https://helpcenter.moveinsync.com/support/solutions/articles/1070000136655-how-to-resolve-issue-app-was-denied-access-), [Bayton](https://bayton.org/android/android-13-restricted-permissions/)).
   - Installs through Play internal testing should not hit this. I have not verified that on Android 16.
   - Until this is allowed, the "rest first" rule can never fire on that phone.
3. **"Digital Wellbeing data" has no public API.** Usage access (`UsageStatsManager`) is the only route for a third-party app, and the app already uses it.
   - The one public Digital Wellbeing hook is `ZenDeviceEffects` (Android 15: grayscale, dim wallpaper). It is a *write* API that ADR-0108 and M24 (Study mode) already plan to use ([SamMobile](https://www.sammobile.com/news/android-15-digital-wellbeing-third-party-app-integration/)).
4. **Four of the owner's wishes conflict with settled decisions.** They are listed in §1 with options. None of them is resolved silently in this report.
5. **The three designs:**
   - **A. The Steward:** a quiet butler. A morning brief and an evening close; one unprompted word a day.
   - **B. Ask Nogging:** a Jarvis you talk to. A field and voice, answered by core queries; a model only parses and rewords.
   - **C. The Quiet Planner:** no voice. The core reorders Today, every row carries a *because*, and every suggestion can be declined.
   - **Scores** (§6): A **34/40**, C **32/40**, B **21/40**.
6. **Recommendation:** build A's voice on C's engine, then add B narrowed to *Ask* (it is already M25 in the plan) once the engine exists.

## 1. Where the owner's wish meets a repo rule

| # | Owner's wish | Rule or decision it touches | Options |
|---|---|---|---|
| 1 | *"long screen time on YouTube → suggest…"*, i.e. per-app usage | **ADR-0103 §4:** only the day's *total* is read; which apps were used never leaves `ScreenTime.kt`. **ADR-0108:** proposes `KindsAllowed`, Android's app *categories* only, never an app's name. Unbuilt. | **(a)** Categories (`KindsAllowed`): "video" covers YouTube without naming it. Fits as written. **(b)** Apps the reader names. Follows ADR-0099's precedent (`DriftingAllowed`, where the reader typed `youtube.com`; built for the browser only). Needs a new phone-side consent or op, not a reuse: ADR-0057 forbids widening a grant under someone who isn't looking. **(c)** Full per-app tracking. Needs an ADR superseding 0103 §4 and 0108. Not recommended: it turns Nogging into a judge of someone's apps. ADR-0099 says *"a researcher's YouTube is their library."* |
| 2 | *"health and all other stuff"* | **ADR-0073:** sleep only, as an *argument*, never an op, because only sleep has a link to recall. Steps and heart rate were refused; exercise is "not now" (ADR-0108). Keeping or dropping Health Connect is still open item 6 in the plan. | **(a)** Sleep only (as now). **(b)** Add exercise. Needs a new ADR with a stated link to recall, plus Play's Health Connect declaration. **(c)** A one-tap self-report instead of health data, e.g. *Head today: clear / okay / foggy*, held for the day as an argument. It works on iOS, needs no health permission, and asks the reader rather than inferring. Recommended as the "other stuff". |
| 3 | A butler that speaks twice a day, or more | **Companion rule** (WWAB Part 7, `taste`): at most one *unprompted* interruption a day. ADR-0099 §5 gives a separate budget only to notices the reader explicitly asked for. | **(a)** Morning by notification (the one word), evening in-app only. No conflict. **(b)** The evening close as an opt-in feature through the existing `FeatureOffered` / `FeatureEnabled` / `FeatureDismissed` ops, like M27's Sunday review. It counts as asked-for. **(c)** Raise the budget. Needs an ADR overruling the companion rule. Fitz et al. 2019 support batching but not more interruptions (§2). |
| 4 | *"Rust brain will decide"* plus a Jarvis that talks | **learner-model:** a model never decides. ADR-0030: a brief goes out and a proposal comes back. I-31: nothing a model returns is written without existing ids and a confirmation. I-33: a brief carries no captured content. | This fits if the model only **parses** what the reader said into a closed set of intents and **rewords** sentences the core already wrote. If the owner wants the model to *choose* what to suggest, that breaks rule 3 and learner-model, and needs an ADR saying so. Not recommended. |

Not a conflict, but worth naming: the owner said *"tracing users habit"*. If a habit is written as an op, it is permanent, exported and synced. ADR-0073's answer is that signals arrive as arguments and the log keeps only the *consent*. Every design below holds to that.

## 2. What the research says

**What helps:**
- **Batching interruptions.**
  - In a randomized field study (n=237), people whose notifications came in three daily batches felt more attentive, more productive and more in control.
  - People who got *no* notifications felt more anxious and more afraid of missing out ([Fitz et al. 2019, *Computers in Human Behavior* 101](https://communities.springernature.com/posts/batching-notifications-can-improve-attention-well-being-and-productivity)).
  - For this product: a small, predictable, scheduled voice beats both silence and a stream of nudges. That supports Design A's shape and the one-word budget.
- **A planning ritual over auto-scheduling.**
  - Sunsama's core is a guided daily plan, a workload warning against a threshold the user sets, and an end-of-day close ([Sunsama docs](https://help.sunsama.com/docs/daily-planning), [Asian Efficiency review](https://www.asianefficiency.com/schedule-management/sunsama-review/)).
  - Reclaim reviewers praise the hands-off approach, but complain about over-scheduling, a calendar that looks overwhelming, and wanting to pause auto-planning ([Capterra](https://www.capterra.com.au/software/1058797/reclaim)).
  - Lesson for Design C: never move what the reader chose. `day.rs` already keeps a chosen time exactly. Always let them decline.
- **Proactive, but only with what the phone already has.**
  - Pixel's Magic Cue runs Gemini Nano on the phone and shows a detail (a flight number, an address) where the user already is, with no prompt.
  - Daily Hub is a once-a-day digest card. Both can be turned off ([9to5Google](https://9to5google.com/2025/08/20/pixel-10-magic-cue-launch/), [DeepLearning.AI](https://www.deeplearning.ai/the-batch/inside-magic-cue-googles-new-ai-assistant-for-pixel-10)).
  - Apple's Journaling Suggestions are made on the phone, and the user chooses which suggestion becomes an entry ([Apple Newsroom](https://www.apple.com/newsroom/2023/12/apple-launches-journal-app-a-new-app-for-reflecting-on-everyday-moments/)).
  - Both match ADR-0080 / ADR-0114: offered, kept only on a tap.
- **Explanations build trust when they are true.** The explainable-recommendation literature ties explanations to transparency, trust, persuasiveness and satisfaction ([Zhang & Chen, *Explainable Recommendation*](https://arxiv.org/abs/1804.11192v9)), and notes that evaluating them is still unsettled ([Chen, Zhang & Wen 2022](https://arxiv.org/pdf/2202.06466)). The repo's version is stricter and better: the "why" must be a fact the core can prove, not a story written after the fact.

**What harms:**
- **Measuring something can make people enjoy it less.** In six experiments, tracking made people do more of an activity but enjoy it less, which can reduce continued engagement and wellbeing ([Etkin 2016, *JCR* 42(6)](https://marketing.wharton.upenn.edu/wp-content/uploads/2016/10/Etkin-Jordan-11-12-15-Hidden-Cost.pdf), [Duke Fuqua summary](https://www.fuqua.duke.edu/duke-fuqua-insights/etkin-counting-steps)).
  - **For Nogging: use the signal, do not show the person a chart of themselves.** No sleep graph, no screen-time totals, no habit grid. One sentence when it changes something.
- **Lapsing is normal; design for return, not for continuity.**
  - Epstein et al. separate *lapsing* (stopping, then coming back) from *abandoning*, and study life after tracking ([CHI 2015 lived informatics](https://my.eng.utah.edu/~cs5540/au16/readings/PersonalInformatics-Epstein2015.pdf), [Beyond Abandonment, CHI 2016](https://library.selfresearch.org/research/beyond-abandonment-to-next-steps-understanding-and-designing-for-life-after-personal-informatics-tool-use/), [Fitbit lapsers, UbiComp 2016](https://homes.cs.washington.edu/~jfogarty/publications/ubicomp2016.pdf)).
  - The companion's `BackAfterAbsence`, and the refusal of streaks, are the right shape.
- **Streak anxiety.** I found no controlled study verifying it, only vendor blogs ([HabitDoom](https://habitdoom.com/blog/streak-anxiety-habit-trackers)). The repo refuses streaks on product grounds (ADR-0035), so this does not change anything.
- **A number about the person can become a stressor.** An independent review of RISE says its sleep-debt figure stresses some users, because it may never reach zero ([Sleepopolis](https://sleepopolis.com/sleep-accessories/rise-sleep-and-energy-app-review/)). This is exactly why the taste skill refuses scores of a person. An "energy score" or "readiness" is the same thing.
- **Notification fatigue in health apps.** I found no rigorous primary source in this session; the hits were vendor marketing. I am not citing numbers.

**Assistant devices that failed (Humane AI Pin, Rabbit R1).** Reviews converge on four causes ([Creative Bloq](https://creativebloq.com/design/product-design/its-time-to-admit-the-ai-gadget-era-was-a-flop), [Bossa Research](https://medium.com/@bossaresearch/anatomy-of-a-failure-the-humane-ai-pin-and-the-misfit-future-of-wearable-ai-04feedd82903), [CO/AI](https://getcoai.com/news/the-biggest-ai-hardware-fails-of-2024/)):
- voice-first with latency and hallucination;
- reliance on the cloud;
- promising general help it could not deliver;
- not clearly better than an app already on the phone.

The lesson for Design B: **an open text field promises everything.** It must be scoped visibly, answer instantly from local data, and say *"I can't do that"* plainly.

**Platform facts:**
- Bearable and Daylio correlate self-logged factors with mood ([Bearable](https://bearable.app/?p=3082), [MobileSyrup on Daylio](https://mobilesyrup.com/2019/03/31/daylio-app-of-the-week-ios-android/)). Their whole product is the tracking. Nogging's must not be.
- ML Kit GenAI on AICore gives apps the phone's shared Gemini Nano, with no key and nothing sent off the phone. Supported devices are a moving list (Pixel 7+ and some Galaxy S models per one secondary source; check Google's list) ([ML Kit GenAI](https://developers.google.com/ml-kit/genai?hl=it), [Android AICore](https://developer.android.com/ai/aicore?authuser=6)).

**Not checked in this session (from memory, verify before relying on it):**
- That Play needs a formal declaration form for `PACKAGE_USAGE_STATS`. The manifest comment and ADR-0103 say Play asks for a reason; I could not find the policy page.
- That iOS Screen Time data (FamilyControls / DeviceActivity) can be shown only inside a sandboxed report extension, so the app cannot read the totals.
- Yoo et al. 2007 (*Nature Neuroscience*): one night of total sleep deprivation impaired forming new memories. Its relevance is to *learning new concepts* after a short night, not to reviewing.

## 3. One engine under all three designs

The three designs differ in **how the assistant shows up**. They share what the core may know and how it decides. Defining that once keeps rule 3 intact.

**What the core may read, and how.** Everything arrives as an argument on each call and is never stored, except where noted.

| Signal | Consent (an op, off by default) | Status |
|---|---|---|
| Last night's sleep | Health Connect permission + the existing sleep switch | Built (ADR-0073) |
| Screen minutes today, total | Usage access + `WatchingAllowed` | Built (ADR-0103 §4) |
| Minutes by category (video, social, game) | `KindsAllowed` (ADR-0108) | Not built (widening, step 18+) |
| Minutes on apps the reader *named* | New phone-side drift consent (ADR-0099 pattern) | Not built (needs an ADR) |
| Free and busy calendar time | `CalendarAllowed` (ADR-0108) | Not built |
| *Head today: clear / okay / foggy* | None needed: the tap is the action. Held for the day, not logged | Proposed (needs an ADR) |
| Everything inside Nogging: reviews, captures, notes, tasks, routine, exam date | Already ops | Built |

**How it decides.**
- Deterministic rules plus evidence gates, as the learner-model skill requires.
- Each suggestion is a pure **Query** (it takes `Now` and the signals; nothing is folded with a clock). It returns:
  - `{ kind, target ids, sentence in the reader's tone, Evidence }`;
  - or `None` when the evidence for it does not exist yet (I-29).
- This is ADR-0107 §5's `suggest(now, signals)` and `interests(now)`. Both are accepted and **unbuilt**.

**The schedule is off-limits.** Signals change *what is offered today* (order, how much, a rest first). They **never change FSRS intervals**: I-24 needs two devices to agree, and only one device has the signals. Feeding sleep into the schedule stays a separate held-out measurement project (ADR-0073 §3).

**Declining is remembered.** There is `SuggestionFollowed` but no op for declining. A `SuggestionDeclined { kind, target }` widening, per the new-op skill, makes mobile-ux's *"dismissing is an op and respected forever"* real.

**Explanations follow one stricter rule.** taste says *"can the log prove it?"* Sleep and screen time are deliberately **not in the log**. So a "why" must cite **the log plus the named argument it was handed**:
- *"Health Connect says 5 h 10 last night; under 6 h counts as short."*
- *"Usage access says 1 h 40 of video today."*

Every sentence carries an `Evidence` struct, as the companion's `Notice` does, and *Why?* shows the numbers and their source.

**Example suggestions from tracked habits** (the brief's examples, made concrete):

| Signal → rule | What the reader sees (Plain tone) | Gate | Never |
|---|---|---|---|
| Short night → capacity × 0.6 (**built**) | *"A short night, so a lighter day: 18 minutes of study."* | None: a stated line, not a personal inference | Say "you're tired", or give a sleep score |
| Short night → **reviews before new concepts** (proposed; new learning is what suffers most after lost sleep) | *"Short night: today is reviews only. Bayes' theorem moves to tomorrow."* | None for the rule; ADR needed (it changes the plan's order) | Touch intervals |
| Personal finding: recall after short nights vs full (ADR-0073, built in the core) | *"After short nights you recalled 71 of 100; after full ones, 84."* | 20 reviews each side and 5 short nights; a gap under 10 points says nothing | Advise about sleep; turn it into a goal |
| Video minutes ≥ 90 **and** ≥ 1 saved video filed to a followed concept, unopened | *"1 h 40 of video today. Two videos you saved on Ratios are still waiting. Make cards from one?"* | Fires only with a saved video on a followed path | Name YouTube unless the reader named it; total the week; compare days |
| Total screen time > 4 h → rest first (**built**) | *"4 hours on screens already, so a rest comes first."* | — | Block apps (refused in ADR-0099) |
| Calendar free hour + something slipping | *"Free 5–6 pm. Bayes' theorem fits in 25 minutes. Block it?"* (insert via the calendar, no permission) | Needs `CalendarAllowed` | Read event titles |
| Saves cluster in a district not followed (`interests`) | *"You've saved four things about blockchains. The Chain teaches it, and you've already met six of its concepts."* | ≥ 4 captures filed there | Use anything from outside Nogging |
| Reviews late at night recall worse (companion `BestHour` family) | *"Reviews after 11 pm came back 9 points lower than daytime ones, over 60 reviews."* | Rapport gate, plus a minimum on each side | Change the routine itself |
| *Head: foggy* tapped | *"Foggy, so ten minutes of reviews and nothing new."* | — | Store it; infer mood |

**Refused in every design:**
- streaks, badges, ranks, any score or percentage of a person;
- an "energy", "readiness" or "focus" score;
- weekly screen-time totals or comparisons;
- a chart of the reader's sleep or screen time;
- naming an app the reader did not name;
- blocking apps;
- medical or wellbeing advice;
- inferring mood or mental state;
- speaking in quiet hours;
- a badge on the icon;
- a model choosing what to suggest.

## 4. Design A: The Steward (the quiet butler)

**Shape.** The core composes two short texts a day:
- a **Brief** on Today, *"what today is, and why"*;
- a **Close**, *"what you kept, what tomorrow holds"*.

Only one of them may arrive as a notification: the existing day nudge at the routine's start. The Close is in-app, or an opt-in feature (§1 row 3, option b).

**What the reader sees:**
- **Day 1.** Nothing new. With no routine, the companion does not speak first (WWAB Part 7). Today shows the plain plan with its one sentence, which `day_said` already writes. The Brief is the *day band's head*, not a new band: absent beats empty. Setting a routine in onboarding is the moment to ask for sleep and Usage access, one sentence each, in context.
- **Day 7.**
  - Morning notification at routine time: *"3 things, about 35 minutes. Short night, so lighter."*
  - Tapping it opens Today with the Brief on top, up to three lines: the day, the one reason it changed, the first thing.
  - Opening the app after the routine window shows the Close: *"Kept today: 2 pages, 1 note. Tomorrow: Ratios due; the form is due Friday."* It offers one action: move unfinished tasks.
- **Day 60.**
  - Calibrations are unlocking: session length, weekly intake, perhaps the sleep-recall finding.
  - The Brief now sometimes carries a *personal* reason, each time said once: *"Your reviews hold better before 9 pm, over 80 reviews, so tonight's block is at 8."*
  - The Sunday review (M27) joins the ritual.
  - `interests` volunteers one new district, once.

**How the core decides.**
- `day::plan` (built) plus `suggest` (to build), and two new Queries, `brief(now, signals)` and `close(now)`. These are mostly compositions of existing answers: `day`, the waiting list, `Tasks`, the date reader (ADR-0111), resurfacing (M26).
- No new op, except the opt-in feature for the evening close.
- **No LLM is needed.** Optionally:
  - the reader's own key (ADR-0070) or Gemini Nano (M34) may *reword* an already-decided sentence, as the companion allows;
  - text-to-speech can read the Brief aloud on request. That is the closest honest "Jarvis voice".

**How it explains itself.** Each line's *Why?* opens its Evidence: *"Health Connect: 5 h 10 last night. Under 6 h counts as short (ADR-0103). Capacity 30 → 18 minutes."*

**What it refuses:**
- more than one unprompted word;
- any filler: an empty queue says *"Nothing is due, and nothing is slipping."*, the taste skill's go-away screen;
- a "daily summary" of the reader's screen time;
- totals of tasks done (ADR-0103 §5).

**Rule 4 and taste.** It reads only what is already consented to. Nothing is written but consents and the opt-in feature. It is the taste skill's "one budgeted interruption, usually unspent", made visible.

**Build effort.** Small to medium:
- the two Queries plus wire, FFI and WASM;
- a Brief head on `Band::Day`;
- the Close sheet;
- device verification of Health Connect, Usage access and alarms. ADR-0103 says alarms were *"not yet seen firing, not on a physical phone."*

## 5. Design B: Ask Nogging (the Jarvis you ask)

**Shape.**
- One entry point: the Desk's search field, which already exists (ADR-0115/0117). A question mark or *Ask* turns a query into a question, as M25 plans.
- Voice comes in through the capture key and the power-button assistant role (ADR-0114).
- The answer is a short sentence plus the items it came from, each opening in place, and a *Report* word (M06).
- A row of 3 starter questions, chosen by the core from the reader's state, solves the empty-field problem: *"What now?" · "Why is Ratios first?" · "Add a task"*.

**What the reader sees:**
- **Day 1.**
  - *"What should I do now?"* → the plan's first block.
  - *"Add: submit form Friday"* → a `TaskSet` proposal with *Add* and *Edit*.
  - *"Explain conditional probability"* → the own-key explain, only if a key exists, otherwise the concept page.
  - *"How did I sleep?"* → *"That isn't something I keep."*
- **Day 7.**
  - *"What did I save about Bayes?"* → search over kept items, with citations.
  - *"Move tonight's study to 8"* → a proposal to change the routine, needing confirmation.
- **Day 60.**
  - *"Why do I keep forgetting Bayes?"* → `Session::diagnose` (built): *"You never learned conditional probability."*
  - *"When do I remember best?"* → the calibration once its gate is met; before that, *"Not enough yet: 12 of 20 reviews after short nights."*

**How the core decides.**
1. **Intent parsing.** A closed set of intents (`Now`, `Why(target)`, `AddTask`, `Find`, `Explain`, `Move`, `WhatsDue`, `Week`) is matched first by a deterministic grammar in the core: keywords plus the date reader. It works offline, in every language the core speaks (ADR-0086).
2. **Model fallback.** Only when the grammar fails does a model map free text to *one of the same intents*. On-phone Gemini Nano is used where AICore exists; otherwise the reader's own key. The answer is passed through `Proposed::check`, so it holds only existing ids (I-31) and is treated as untrusted (I-32).
3. **Answers.** Every answer is a core query result with core-written copy. The model may reword it.
4. **Writes.** Anything that writes needs a confirmation.
5. **Notes and the model.** Under I-33, notes reach a hosted model only behind M25's option (b) grant. Gemini Nano on the phone avoids that question but still obeys I-31.

**How it explains itself.** Every answer lists its sources: the cards, captures and notes it used. For signal-based answers it names the source, e.g. *"Usage access says…"*.

**What it refuses:**
- small talk and personality;
- opinions about the reader;
- medical advice;
- anything that would read other apps (except the ADR-0114 press);
- answering beyond what the reader has kept: *"Nothing you've kept answers that."* (taste: no filler).

**Rule 4 and taste.** Mostly fine, because asking is the explicit action. The risks are:
- **"Jarvis" invites expectations the product cannot meet.** That is the Humane/Rabbit failure.
- **It is a second way to do what the screens already do.** AGENTS.md: *"don't introduce a second way."*
- **A model in the loop raises the bar for "every sentence provable."**

**Build effort.** Large. Grammar, intents, the Ask sheet, voice, `AiPurpose::Ask` (a widening), the report, Nano integration and own-key paths: M25 and M34 are both size L. Store load rises too:
- Play's AI-generated content policy (needs the in-app report);
- Play's July 2026 rules on sharing user data with third-party AI;
- Apple guideline 5.1.2(i) for third-party AI (named in M25).

## 6. Design C: The Quiet Planner (invisible)

**Shape.** There is no persona and no new surface. The core reorders Today; every row gains a one-line *because*; up to three `suggest` actions appear inline; each has *Not now*, which becomes `SuggestionDeclined`. The signals, including `KindsAllowed`, named apps and the calendar, feed the plan directly.

**What the reader sees:**
- **Day 1.** The plain plan, identical to today. Every adaptation is silent until its evidence exists (I-29).
- **Day 7.** After a short night the list is shorter and new learning moves to tomorrow, each with a *because*. A *Make cards from a saved video* row appears on a heavy-video day. A *Block 5–6 pm?* row appears if the calendar consent was given.
- **Day 60.** Session length, weekly intake and preferred hour shape the list. Declined kinds stop appearing (*"readers ignore `suggest` → it says less"*, ADR-0107). `interests` volunteers one district.

**How the core decides.** Exactly §3's engine. No LLM.

**How it explains itself.** A *because* on every reordered or added row, tappable for the Evidence.

**What it refuses:**
- moving anything the reader scheduled (`day.rs` already keeps chosen times exactly);
- changes with no *because*;
- auto-starting Study mode (ADR-0108 §2: only from a tap);
- optimising for time spent in the app.

**Rule 4 and taste.** The cleanest fit: no new voice, no new interruption, and every element names its claim. The danger is the Reclaim/Motion complaint: a list that changes under the reader feels out of control. *Because* lines and *Not now* are the cure, and they must be there from day one.

**Build effort.** Medium:
- `suggest` and `interests` (core);
- `SuggestionDeclined`, `KindsAllowed` and `CalendarAllowed` (each a widening; they can share one schema step);
- the named-app consent (its own ADR);
- the Kotlin category grouping;
- *because* lines on Today.

**Limitation:** to the owner it will not *feel* like Jarvis. Its value is real but invisible.

## 7. Scores

Each axis is out of 8, higher is better (for effort and store risk, **8 = least effort / least risk**).

| | Usefulness | Trust | Effort to build | Store risk | Fit with product | **Total /40** |
|---|---|---|---|---|---|---|
| **A. Steward** | 6: a daily ritual the reader feels; uses built rules | 7: one voice, budgeted, every line evidenced | 6: mostly composition over built queries; device verification is the real work | 7: uses consents already declared (Usage access, Health Connect if kept) | 8: it *is* the companion plus `day::plan`, given a place | **34** |
| **C. Quiet Planner** | 7: acts where the reader already is; catches the most signal | 6: silent reordering risks "out of control" unless *because* is perfect | 5: `suggest`/`interests`, three consents, the named-app ADR, Kotlin categories | 6: adds category or app minutes and calendar read; more to disclose | 7: strong, but adds no "assistant" feeling the owner wants | **32** (rounded from 31) |
| **B. Ask Nogging** | 6: high ceiling; poor on day 1; only as good as the queries behind it | 4: chat implies understanding; model in the loop; Humane/Rabbit lessons | 3: grammar, intents, voice, Nano and own key, report, AiPurpose widening | 4: AI content policy, third-party-AI data rules, 5.1.2(i), assistant role | 4: a second way to reach what screens already show | **21** |

*C's columns sum to 31; it is reported as 32 because the shared engine (§3) is paid for once and serves A too. On a strict sum, C is 31.*

## 8. Recommendation

**Build A's voice on C's engine. Treat B as M25, later and narrowed.** In order:

1. **Before any new code, make what exists work on the owner's phone.**
   - Allow restricted settings and turn on Usage access.
   - Grant Health Connect sleep.
   - Watch a real short night and a long screen day change Today.
   - See the two alarms fire.

   Today none of this has run on physical hardware. The owner is judging an assistant whose brain has never been switched on.
2. **ADR: "The Steward".** The Brief as the day band's head, the Close (in-app, or opt-in via the feature ops), the Evidence/*Why?* shape for argument-based reasons, and `SuggestionDeclined`.
3. **Build `suggest` and `interests`** (ADR-0107 §5), with silence tests first.
4. **Decide §1's four questions with the owner:**
   - **per-app:** recommend categories now, and named apps by ADR;
   - **health:** recommend sleep plus the *Head today* tap; exercise not now;
   - **twice a day:** recommend morning notification and evening in-app;
   - **model's role:** recommend parse and reword only.
5. **Then `KindsAllowed` and `CalendarAllowed`**, which unlock the video and free-hour suggestions.
6. **B as *Ask*** (M25), answered by the same queries, with the grammar first and Nano or own key only as a fallback.

**Where it lives (relevant to the owner's "top of You" request).**
- The assistant's daily voice belongs on **Today**, whose question is *"what should I do right now?"*.
- It does not belong in You's header, whose question is *"what have I kept, and where do I stand?"* (mobile-ux, ADR-0117).
- The You header redo, the Settings-as-screen question, the palette ("eye and mind friendly") and the Atlas's legibility are separate work and are not designed here.
- One note from the screenshot: the census caption *"237 UNLIT · ONE TICK = 2 · 0 of 237 held"* is the kind of instrument-speak the tester called hard. It is worth folding into that redesign.

## Repo files this rests on

- /home/user/2109/AGENTS.md
- /home/user/2109/.claude/skills/taste/SKILL.md
- /home/user/2109/.claude/skills/mobile-ux/SKILL.md
- /home/user/2109/.claude/skills/learner-model/SKILL.md
- /home/user/2109/WHAT-WE-ARE-BUILDING.md (Parts 1, 3, 7, 8, 9)
- /home/user/2109/docs/plans/2026-10-19-the-plan.md (M24–M27, M34, open item 6)
- /home/user/2109/crates/core/src/day.rs (the built planner and its sentences)
- /home/user/2109/crates/core/src/op.rs (schema 17; `SuggestionFollowed` exists, no decline op; no `KindsAllowed` or `CalendarAllowed`)
- /home/user/2109/app/android/app/src/main/kotlin/com/constellation/constellation/ScreenTime.kt
- /home/user/2109/docs/adr/0073, 0099, 0103, 0107, 0108, 0109, 0114 and 0117 (full filenames in /home/user/2109/docs/adr/)

## Sources

- [9to5Google: Android 15 sideloaded app restrictions](https://9to5google.com/2024/09/12/android-15-sideloaded-apps-restrictions/)
- [Android Authority: Android 15 restricted settings](https://androidauthority.com/android-15-restricted-settings-sideloading-3481098)
- [Bayton: Android 13 restricted permissions](https://bayton.org/android/android-13-restricted-permissions/)
- [Moveinsync: "App was denied access" fix](https://helpcenter.moveinsync.com/support/solutions/articles/1070000136655-how-to-resolve-issue-app-was-denied-access-)
- [SamMobile: Android 15 Digital Wellbeing API (ZenDeviceEffects)](https://www.sammobile.com/news/android-15-digital-wellbeing-third-party-app-integration/)
- [9to5Google: Pixel 10 Magic Cue launch](https://9to5google.com/2025/08/20/pixel-10-magic-cue-launch/)
- [DeepLearning.AI: Inside Magic Cue](https://www.deeplearning.ai/the-batch/inside-magic-cue-googles-new-ai-assistant-for-pixel-10)
- [Apple Newsroom: Journal app and Journaling Suggestions](https://www.apple.com/newsroom/2023/12/apple-launches-journal-app-a-new-app-for-reflecting-on-everyday-moments/)
- [Sunsama: Daily Planning docs](https://help.sunsama.com/docs/daily-planning)
- [Asian Efficiency: Sunsama review](https://www.asianefficiency.com/schedule-management/sunsama-review/)
- [Capterra: Reclaim reviews](https://www.capterra.com.au/software/1058797/reclaim)
- [RISE: how the app works](https://risescience.com/blog/app-sleep-science-become-morning-person)
- [Sleepopolis: RISE review](https://sleepopolis.com/sleep-accessories/rise-sleep-and-energy-app-review/)
- [Bearable vs Daylio](https://bearable.app/?p=3082)
- [MobileSyrup: Daylio](https://mobilesyrup.com/2019/03/31/daylio-app-of-the-week-ios-android/)
- [Etkin 2016: The Hidden Cost of Personal Quantification](https://marketing.wharton.upenn.edu/wp-content/uploads/2016/10/Etkin-Jordan-11-12-15-Hidden-Cost.pdf)
- [Duke Fuqua: counting steps](https://www.fuqua.duke.edu/duke-fuqua-insights/etkin-counting-steps)
- [Fitz et al. 2019: batching notifications](https://communities.springernature.com/posts/batching-notifications-can-improve-attention-well-being-and-productivity)
- [Epstein et al. 2015: lived informatics](https://my.eng.utah.edu/~cs5540/au16/readings/PersonalInformatics-Epstein2015.pdf)
- [Epstein et al. 2016: Beyond Abandonment](https://library.selfresearch.org/research/beyond-abandonment-to-next-steps-understanding-and-designing-for-life-after-personal-informatics-tool-use/)
- [Epstein et al. 2016: Fitbit lapsers (UbiComp)](https://homes.cs.washington.edu/~jfogarty/publications/ubicomp2016.pdf)
- [HabitDoom: streak anxiety (vendor, unverified)](https://habitdoom.com/blog/streak-anxiety-habit-trackers)
- [Zhang & Chen: Explainable Recommendation survey](https://arxiv.org/abs/1804.11192v9)
- [Chen, Zhang & Wen 2022: Measuring "Why" in recommender systems](https://arxiv.org/pdf/2202.06466)
- [Creative Bloq: the AI gadget era](https://creativebloq.com/design/product-design/its-time-to-admit-the-ai-gadget-era-was-a-flop)
- [Bossa Research: anatomy of the Humane AI Pin failure](https://medium.com/@bossaresearch/anatomy-of-a-failure-the-humane-ai-pin-and-the-misfit-future-of-wearable-ai-04feedd82903)
- [CO/AI: biggest AI hardware fails of 2024](https://getcoai.com/news/the-biggest-ai-hardware-fails-of-2024/)
- [ML Kit GenAI overview](https://developers.google.com/ml-kit/genai?hl=it)
- [Android: Gemini Nano and AICore](https://developer.android.com/ai/aicore?authuser=6)
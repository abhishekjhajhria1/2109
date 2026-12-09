# What managers, office workers and college students lose, and what Saekhi should build next (researched 8 Dec 2026)

The owner said this on 8 Dec 2026 (memory node `dec-goldmine`): *"make this
app an goldmine for managers, corporate employees,and college students....
We'd like to make college students super excellent and highly performative
and let them do everything"*. This note collects evidence (not opinion) on
what each group loses, day to day, in time, marks, money or sleep. It maps
each need against what Saekhi already has, and ranks eight **new** features
by evidence of value per unit of effort.

How to read it:
- Every figure comes from a page that was opened on 8 Dec 2026. The page's
  own date is given each time.
- **[A]** marks a large primary survey, telemetry or an official count.
  **[B]** marks peer-reviewed work that is small or from one site. **[C]**
  marks a reliable outlet reporting a primary source that would not open
  from here; it is named, and it carries less weight.
- *(inference)* marks reasoning, not a source.
- Figures that could not be traced to a page that opened were dropped.
  §8 lists them.
- Nothing here is built or decided. Features that need a schema change need
  their own ADR (AGENTS.md rule 5).

## 0. Summary: the eight new features, ranked

> **Correction, 8 Dec 2026:** item 6 had already been answered. On 2 Nov
> 2026 the owner said *"The Tele-MANAS helpline row. we dont need this leave
> it"* (`q-wellbeing-floor`). It stays here as research, not as a plan item.

| # | Who | What | Main evidence | Size |
|---|---|---|---|---|
| 1 | Office workers, managers | **Focus time at work**: the biggest gap inside work hours held for one named piece of work, with Study mode's quiet phone | 68% lack uninterrupted focus time; one interruption every 2 minutes | Small |
| 2 | Office workers, managers | **The day's end**: when work hours end, one close (what's left moves to tomorrow on a tap), then Saekhi's work nudges wait for morning; a late call moves the evening | Chats outside 9-to-5 up 15%; meetings after 8 pm up 16%; detachment goes with less exhaustion (r = -0.36) | Small |
| 3 | Office workers, managers | **"What did you agree to do?"** when a meeting ends, and from Ask after an unplanned call; each answer becomes a task with its date | 55% say next steps are unclear at the end of a meeting; 57% of meetings have no invite | Small to medium |
| 4 | Students | **A revision plan for the semester's exams**: from the date sheet and the course list, revision for each paper spread back from its date, with practice questions | Distributed practice and practice tests have "high utility"; rereading has low utility | Medium (ADR) |
| 5 | Managers | **1:1 notes per person**: things to raise with each report, kept by typing, brought up before that person's weekly 1:1 | 80% of people who got meaningful feedback last week are engaged; only 16% found their last talk with their manager extremely meaningful | Medium (ADR) |
| 6 | Students, everyone | **Someone to talk to**: Tele-MANAS (14416) always one tap away, and offered gently after several low evenings the reader logged themselves | 14,488 student suicides in 2024; the Supreme Court requires helplines on display | Small |
| 7 | Office workers, day-scholar students | **Leave by**: a travel time told once ("office is 50 minutes away") puts "Leave by 8:40" before the first in-person thing | Bengaluru commuters lose 168 hours a year at rush hour | Small (ADR) |
| 8 | Managers | **Waiting on**: what someone else owes you, with a date to check; the mirror of *People to get back to* | 55% unclear next steps; managers explain at least 70% of the variance in team engagement | Small (ADR) |

All eight keep the product's rules:
- Nothing is read without an act.
- No score, rank, badge or streak.
- No work email is read.
- No message's words drive an action.

§6 checks each one against the rules.

## 1. Office workers, including young professionals

### C1. Uninterrupted time to do the actual work
- **Evidence.**
  - [A] *"68% say they don't have enough uninterrupted focus time during the
    workday"*. People spend 57% of their time communicating and 43%
    creating. Inefficient meetings are the top disruptor. (Microsoft Work
    Trend Index 2023, 9 May 2023; 31,000 workers in 31 markets, India
    among them.)
  - [A] Workers are *"interrupted every 2 minutes by a meeting, email, or
    notification"*. That is 275 a day across 24 hours. 50% of all
    meetings fall between 9 and 11 am and between 1 and 3 pm. (Microsoft
    WTI, *Breaking down the infinite workday*, 17 Jun 2025; Microsoft 365
    telemetry to 15 Feb 2025.)
  - [B] In an experiment, people who were interrupted finished faster, with
    the same quality, *"but this comes at a price: experiencing more stress,
    higher frustration, time pressure and effort"*. (Mark, Gudith and
    Klocke, CHI 2008.)
  - [B, self-rated] Across 76 companies, one meeting-free day a week went
    with productivity ratings up 35% and stress ratings down 26%. (MIT
    Sloan Management Review, 18 Jan 2022.)
- **What a phone assistant can do.** Find the largest gap in today's work
  hours and hold it for one named task. Quiet the phone for that block.
  Say plainly when the day has no gap longer than 30 minutes.

### C2. A workday that ends
- **Evidence.**
  - [A] Chats sent outside 9-to-5 are up 15% year on year, at 58 per
    user. Meetings starting after 8 pm are up 16%. *"By 10 pm, 29% of
    active workers are back in their inboxes."* 40% of people online at 6 am
    are reviewing email. *"Nearly a third of meetings span multiple time
    zones."* (Microsoft WTI, 17 Jun 2025.)
  - [B, meta-analysis] Detachment from work after hours goes with less
    exhaustion (r = -0.36), better sleep (r = 0.30) and more well-being
    (r = 0.32). Doing work in off-time goes with less detachment
    (r = -0.31). (Wendsche and Lohmann-Haislah, *Frontiers in Psychology*,
    13 Jan 2017; 91 samples, N = 38,124. Correlational.)
  - **The India angle.** India has over 1,700 global capability centres,
    with over 1.9 million professionals in FY2024 (Zinnov-NASSCOM, 11 Sep
    2024). Many of them work with US and European teams, which is why the
    late call is ordinary here *(inference)*.
  - A private member's *Right to Disconnect Bill, 2025* was introduced in
    the Lok Sabha around 5 Dec 2025. It would let employees refuse work
    calls and emails after hours. (Business Today, 6 Dec 2025; private
    bills rarely pass.)
- **What a phone assistant can do.** Mark the end of work hours with one
  short close: what is unfinished moves to tomorrow on a tap. After that,
  its own work nudges wait until morning. When a call falls late, it moves
  the evening (gym, sleep reminder) and offers a later start next day.

### C3. Meetings that end with clear next steps
- **Evidence.**
  - [A] *"55% say next steps at the end of a meeting are unclear."* 56%
    say it's hard to summarise what happened, and 57% find catching up
    hard after joining late. 80% would be comfortable with AI summarising
    meetings and action items. (Microsoft WTI 2023.)
  - [A] 57% of meetings are ad hoc calls without a calendar invite (the
    methodology says 60%). One in ten scheduled meetings is booked at the
    last minute. (Microsoft WTI, 17 Jun 2025.)
  - [A] 3.6 hours a week are lost to unnecessary meetings. (Asana Anatomy
    of Work 2023, 9,615 knowledge workers; the figure is shown on the page
    with no India breakdown.)
  - [C] Executives spend *"nearly 23 hours a week"* in meetings, against
    under 10 in the 1960s. (Perlow, Hadley and Eun, *HBR*, Jul-Aug 2017,
    citing earlier research.)
- **What a phone assistant can do.** When a meeting ends, ask the person
  what they agreed to do, and turn each answer into a task with its date.
  Because most calls have no invite, the same thing must work from Ask:
  "just spoke to Priya, deck by Friday" *(inference from the 57%)*.

### C4. Finding things again
- **Evidence.**
  - [A] *"62% say they spend too much time searching for information in
    their workday."* (Microsoft WTI 2023.)
  - [A] Leaders and teams *"waste 25% of their time searching for
    answers"*. (Atlassian State of Teams 2025, about 12,000 knowledge
    workers and 200 executives.)
- **What a phone assistant can do.** Keep anything in one tap, and find it
  by what it says. Saekhi already does both. Smart files are planned.

### C5. The volume of messages
- **Evidence.**
  - [A] The average worker receives 117 emails a day, *"most skimmed in
    under 60 seconds"*, and 153 Teams messages a weekday. (Microsoft WTI,
    17 Jun 2025.)
  - [A] 48% of employees and 52% of leaders say their work feels chaotic
    and fragmented. (Microsoft WTI, 17 Jun 2025.)
- **What a phone assistant can do.** Keep the few replies that matter, on
  a tap, and remind at a free moment. Saekhi has this as *People to get
  back to*. Reading work email is out by rule.

### C6. Energy: pace, burnout, sleep
- **Evidence.**
  - [A] *"80% of the global workforce ... say they lack enough time or
    energy to do their work."* (Microsoft WTI 2025 annual, 23 Apr 2025.)
  - [A] 68% struggle with the pace and volume of work, and 46% feel burned
    out. (Microsoft WTI 2024, 8 May 2024.)
  - [A] 1 in 3 say the pace of the last five years makes it impossible to
    keep up. (Microsoft WTI, 17 Jun 2025.)
- **What a phone assistant can do.** Track sleep and movement, and shape
  the day around a short night. Saekhi has these.

### C7. The commute
- **Evidence.** [C] In TomTom's Traffic Index 2025:
  - Bengaluru was the second most congested city in the world (74.4%), and
    drivers lost **168 hours a year** at rush hour.
  - Pune drivers lost 152 hours and Mumbai drivers 126.
  - A peak-hour trip in Bengaluru covered 4.2 km in 15 minutes (16.6 km/h).
  - Reported by Down To Earth on 27 Jan 2026. TomTom's own city page did
    not render here.
- **More context.** [A] Urban people who did paid work spent 490 minutes a
  day on employment and related activities. (MoSPI Time Use Survey 2024,
  press note of 25 Feb 2025; 1,39,487 households.)
- **What a phone assistant can do.** Without reading location, it can
  learn the travel time once ("office is 50 minutes away") and say when to
  leave for the first in-person thing.

### C8. Growing in the job
- **Evidence.**
  - [A] *"Only 15% of employees say their manager helped them build a
    career plan in the past six months"*, down 5 points from 2024.
    (LinkedIn Workplace Learning Report 2025.)
  - [A] 84% of employees agree that learning adds purpose to their work.
    (Same report.)
- **What a phone assistant can do.** A roadmap for the role, and practice
  placed in the day. Saekhi has career roadmaps and practice placed in the
  day.

## 2. Managers

### M1. The 1:1 that actually helps
- **Evidence.**
  - [A] *"80% of employees who said they received meaningful feedback in
    the past week are fully engaged."* Among nearly 15,000 employees, *"only
    16% said their last conversation with their manager was extremely
    meaningful."*
  - [A] Conversations of 15 to 30 minutes are enough, but only if they are
    frequent. The topics that matter most, in order: recognition,
    collaboration and relationships, current goals and priorities.
  - Both from Gallup, *A Great Manager's Most Important Habit*, 29 May
    2023, updated 16 Feb 2026.
- **What a phone assistant can do.** Keep a running list per report of what
  to raise: a win to thank them for, a blocker, a goal. Bring it up before
  that person's 1:1.

### M2. Recognition that is specific and on time
- **Evidence.**
  - [A] Only 10% of employees are asked how they like to be recognised,
    and 23% strongly agree they get the right amount. Those who do are four
    times as likely to be engaged. (Gallup, same page.)
  - [A] With feedback **and** recognition at least weekly, 61% are engaged.
    With weekly feedback but less frequent recognition, 38% are. (Gallup,
    Andy Kemp, 23 Oct 2024.)
- **What a phone assistant can do.** Note a win the moment it happens, by
  typing. The note waits for the next 1:1, so it isn't forgotten by Friday.

### M3. The manager's own engagement and stress, India above all
- **Evidence.**
  - [A] Worldwide, manager engagement fell to **22% in 2025**, from 31% in
    2022. The 2024-25 drop alone was 5 points. (Gallup, *State of the
    Global Workplace: 2026 Report*, released about Apr 2026.)
  - [A] South Asia, mainly India, saw the largest fall in manager
    engagement of any region (-8 points). The share of managers there also
    fell, which the report reads as flattening: fewer managers with bigger
    teams. Leaders are 7 points more likely than individual contributors
    to report a lot of stress the previous day (46%). (Same report.)
  - [A] In India, manager engagement fell **from 39% to 30%** between 2024
    and 2025. *"Managers explain at least 70% of the variance in team
    engagement."* India's engagement overall is 23%. (Gallup, Puneet Singh
    and Arihant Jain, 11 May 2026.)
  - [A] 74% of managers *"don't have the influence or resources they need
    to make changes on behalf of their team"*. (Microsoft WTI 2022, 16 Mar
    2022.)
- **What a phone assistant can do.** Take the remembering off them: who to
  thank, what they promised, what others promised them. Protect their own
  focus time and the end of their day, as in C1 and C2.

### M4. Following through on what was handed off
- **Evidence.**
  - [A] 55% say next steps are unclear at the end of a meeting (Microsoft
    WTI 2023), so a manager who hands something off often has nothing
    written to check against *(inference)*.
  - No primary figure on time spent chasing status opened from here. Asana
    defines "work about work" to include it, but its 58% figure would not
    open (§8).
- **What a phone assistant can do.** Keep "Arjun owes me the deck by
  Thursday" and bring it back on Thursday, quietly.

### M5. Developing people
- **Evidence.**
  - [A] Only 15% of employees say their manager helped them build a career
    plan in the past six months. (LinkedIn WLR 2025.)
  - [A] In 17 studies (14,774 participants), strengths-based manager
    development went with 8-18% higher team engagement and 21-28% lower
    turnover. (Gallup, 29 May 2023, updated 16 Feb 2026.)
- **What a phone assistant can do.** Hold "talk about Riya's next step"
  in that person's 1:1 notes (M1). A manager's own skills path is a content
  job, not ranked here (§7).

### M6. Meeting load
- **Evidence.** The same as C3, at its heaviest. Gartner's 2023-2026
  findings on managers' widening duties would not open (§8).
- **What a phone assistant can do.** The same focus block as C1.

## 3. College students in India

**Scale.** [C] AISHE 2021-22 counted 43.3 million students, at a gross
enrolment ratio of 28.4%.
- Nearly 79% are undergraduates.
- At UG level: arts 34%, science 15%, commerce 13%, engineering and
  technology 12%.
- There are over 58,000 institutions.
- Source: the British Council's summary of 7 Mar 2024. The PIB release and
  the AISHE book both returned 403 from here.

### S1. Staying above the attendance line
- **Evidence.**
  - Colleges set their own minimum. Saekhi's `CourseSet` already says 75%
    is common and colleges differ.
  - [C] Courts have stepped in. On 23 Jan 2026 the Delhi High Court set
    aside Delhi University's detention of law students *"only because of
    attendance deficiency"*. It repeated its ruling, made after the 2016
    suicide of law student Sushant Rohilla, that shortage alone should not
    bar a law student from exams. (Tribune, 23 Jan 2026.) Outside law
    colleges the minimum still bars students *(inference from the ruling's
    narrow scope)*.
- **What a phone assistant can do.** Keep attendance per subject and say how
  many classes can still be missed. Saekhi has this.

### S2. Catching every notice and date that arrives in groups
- **Evidence.**
  - [B] Studying a year of chats in four Indian college WhatsApp groups,
    with interviews, researchers found the groups carry *"important
    information related to class, exam, holidays"*. Students called them a
    burden that takes a lot of time, but unavoidable. (Baishya and
    Maheshwari, *Contemporary Educational Technology*, 2020.)
  - [B] Among 100 UG students and 50 teachers in Assam, both mostly
    preferred WhatsApp, and students were neutral on Telegram. (Saikia,
    Asif and Sultana, *Indian Journal of Educational Technology*, 1 Jul
    2024.)
  - **No national figure** on how many students use WhatsApp or Telegram
    for notes and papers was found. Treat the size of this need as
    unmeasured.
- **What a phone assistant can do.** Pull the dates out of what is shared
  in, and bring the semester in once for the whole class. Saekhi has the
  first (*Found in this*, the WhatsApp export). The class group is planned.

### S3. Studying steadily for semester exams instead of cramming
- **Evidence.**
  - [A, review] *"Taking practice tests"* and *"distributed practice"*
    were *"found to be of high utility"*. *"Underlining," "rereading
    material,"* and mnemonics were of *"surprisingly low utility"*.
    (Dunlosky, Rawson, Marsh, Nathan and Willingham, *Psychological Science
    in the Public Interest*, 2013, via the APS summary.)
  - [A] Exams carry real weight here. NCRB's *Accidental Deaths & Suicides
    in India 2024* (May 2026) records 1,071 suicides under age 18 in 2024
    with *"failure in examination"* as the main cause. (Careers360, 11 May
    2026.)
  - [C] On 25 Jul 2025 the Supreme Court's guidelines called for *"regulation
    of academic pressure through structured academic planning"* (guideline
    XV, aimed at coaching hubs) and periodic review of exam patterns
    (guideline XI). (LiveLaw report of *Sukdeb Saha v. State of Andhra
    Pradesh*.)
- **What a phone assistant can do.** From the date sheet and the course
  list, spread each subject's revision back from its paper, with practice
  questions rather than rereading. Saekhi does this for one competitive
  exam (GMAT, GRE, CAT) and its concept library. **Courses have no exam
  dates and no revision plan** (`CourseSet` in `crates/core/src/op.rs`
  carries name, credits, minimum attendance, target and grade points only).

### S4. Sleep
- **Evidence.** [B] Of 214 Indian undergraduates, 62.6% were poor sleepers
  (PSQI > 5): 72.9% of medical students and 51.9% of others. (*Cureus*, 21
  Oct 2015; an online sample.)
- **What a phone assistant can do.** Read sleep and shape the next day
  around it. Saekhi has this (Health Connect, the Sleep API).

### S5. The pull of the phone
- **Evidence.** [B, meta-analysis] Across 50 studies of Indian college
  students, the pooled prevalence of internet addiction was 19.9% at the
  Y-IAT ≥ 50 cut-off and 40.7% at ≥ 40. (*General Psychiatry*, 20 Aug
  2021.)
- **What a phone assistant can do.** Quiet the phone for a planned block.
  Saekhi has Study mode.

### S6. Getting ready for placements and internships
- **Evidence.**
  - [C] About 55% of graduates were judged employable, up from 51.2%.
    Management scored 78% and engineering 71.5%. **93% of students are
    interested in internships.** (India Skills Report 2025, Wheebox with CII
    and AICTE, 650,000 test-takers; IBEF summary, 11 Dec 2024.)
  - **No evidence was found** on what students lose day to day in the
    placement process (missed drive registrations, rounds). Treat it as
    unmeasured.
- **What a phone assistant can do.** A role roadmap, practice placed in the
  day, and the drive's dates from the notice. Saekhi has roadmaps for tech
  roles and *Found in this*. A mock-interview tutor is in the ledger, not
  built.

### S7. Stress, and someone to talk to
- **Evidence.**
  - [A] NCRB recorded **14,488 student suicides in 2024**. That is 8.5% of
    all suicides, up from 6.1% a decade earlier, and 79.6% more than the
    8,068 of 2014. (Careers360 report of ADSI 2024, 11 May 2026.)
  - [C] The Supreme Court's guideline V (25 Jul 2025): *"Suicide helpline
    numbers, including Tele-MANAS and other national services, shall be
    prominently displayed"*.
  - [C] Guideline IV asks coaching institutes to refrain from *"batch
    segregation based on academic performance, public shaming"*. That
    matches Saekhi's no-ranks rule.
  - Tele-MANAS is 14416 or 1800-891-4416, toll-free and 24x7, run by the
    Ministry of Health. (IIT Kanpur counselling page.)
- **What a phone assistant can do.** Keep the helpline one tap away. When
  the reader's own mood taps have been low several evenings running, offer
  it once, kindly, with no diagnosis and no score.

### S8. Money and group work
- **Evidence.** No credible Indian survey was found on what students lose
  to shared costs or group projects.
- **What Saekhi has.** Money and budget. Group splits and the class group
  are planned.

## 4. Map against what Saekhi already has

| Need | Saekhi has (not to be proposed again) | Planned | The gap the evidence points at |
|---|---|---|---|
| C1 Focus at work | Study mode; work hours on Today (ADR-0192); the planner keeps study out of work hours | - | Nothing **holds a focus block inside work hours** |
| C2 A day that ends | Work hours; nudges that learn; sleep | Days off and holidays (Part 6c) | No **close of the work day**; nudges and plans don't treat a late call specially |
| C3 Next steps from meetings | Meetings on Today (names behind a switch); Ask makes tasks; deadlines with two reminders | Team group: agenda, notes, action items onto each Today | No **personal prompt when a meeting ends**; Ask has no "after a call" path |
| C4 Finding things | Capture from anywhere, search by meaning, *Found in this* | Smart files | - |
| C5 Message volume | *People to get back to*; *While you were busy* | - | - (email is not read, by rule) |
| C6 Energy | Sleep, workouts, a still day, mood, *What can wait* | Stress beyond the mood tap (M45) | - |
| C7 Commute | Reminders, place reminders planned (M39) | M39 | No **travel time** before the first in-person thing |
| C8 Growing | Career roadmaps, practice placed in the day, goals with check-ins | Mock-interview tutor | - |
| M1-M2 1:1s and recognition | People exist only as owed replies | Team group | No **per-person notes surfaced before a 1:1** |
| M4 Follow-through | *People to get back to* (who waits on you) | Team group action items | No **"waiting on"** (what others owe you) |
| M3/M6 Load | As C1, C2 | - | As C1, C2 |
| S1 Attendance | Per subject, safe misses, recovery, target, SGPA (ADR-0145) | - | - |
| S2 Notices in groups | *Found in this*, WhatsApp export, iCal, timetable photo | Class group | - |
| S3 Semester exams | Spaced review, exam roadmaps for GMAT/GRE/CAT, cards from a note | - | No **exam dates per course and no revision plan** across subjects |
| S4 Sleep | Health Connect, the Sleep API | - | - |
| S5 Phone | Study mode, Scroll check | - | - |
| S6 Placements | Tech-role roadmaps, *Found in this* | Mock-interview tutor | Day-to-day loss unmeasured (§7) |
| S7 Stress | Evening mood tap | M45 | No **helpline on hand** |
| S8 Money, groups | Money and budget | Splits, class group | - |

## 5. A design consequence that is not a feature

**Most work calls never touch the calendar.** 57-60% of meetings are ad hoc,
with no invite (Microsoft WTI, Jun 2025). So anything built on calendar
events (C3, M1) misses most calls unless the same thing is one sentence away
in Ask *(inference)*. For a phone that reads no work email, Ask is the main
door for office work, not a side door.

## 6. The eight, in detail

Each item gives its effort, what it builds on, and a check against the
rules. Effort is a judgement from the code read on 8 Dec 2026. "ADR"
marks a schema change, which needs its own ADR.

1. **Focus time at work** (office workers, managers). Small.
   - **What.** The reader names one task as today's focus. The core places
     it in the longest free gap inside work hours, using busy times only.
     Starting it runs Study mode's quiet phone. When no gap is longer than
     30 minutes, Today says so.
   - **Why.** 68% lack uninterrupted focus time (WTI 2023). One
     interruption every 2 minutes (WTI 2025). Interrupted work costs stress
     and effort (Mark 2008).
   - **Builds on.** The ADR-0192 planner, ADR-0128 Study mode, and busy
     times read under the calendar switch.
   - **Rules.**
     - A block the reader starts is the same busy stretch ADR-0182 already
       names, so no new reading.
     - A weekly focus target would be a widening and need an ADR.
     - No minutes-focused score.
2. **The day's end** (office workers, managers). Small.
   - **What.** At the end of work hours, one quiet row: "Work's done. 2
     things left: tomorrow?" on a tap. After that, Saekhi's own work nudges
     (deadline mornings, replies owed) wait until the next start.
   - **Late calls.** A meeting after work hours moves that evening's gym
     and sleep reminder, and offers a later start.
   - **Why.** After-hours chats up 15%, meetings after 8 pm up 16%, 29%
     back in the inbox by 10 pm (WTI, Jun 2025). Detachment goes with less
     exhaustion and better sleep (meta-analysis, 2017). The Right to
     Disconnect Bill (Dec 2025) shows the theme is live in India.
   - **Builds on.** Work hours, nudge timing, task dates.
   - **Rules.** Reads nothing new.
3. **"What did you agree to do?"** (office workers, managers). Small to
   medium.
   - **When the meeting is in the calendar.** When it ends, a notification
     asks what you agreed to do. The answer is typed or tapped and becomes
     a task with a date. The reminder is set from start and end times only;
     the meeting's name shows only behind its own switch.
   - **When it isn't.** Ask accepts "just had a call with Priya: deck by
     Friday".
   - **Why.** 55% say next steps are unclear, and 56% find meetings hard to
     summarise (WTI 2023). 57-60% of meetings have no invite (WTI 2025).
   - **Rules.** Saekhi never hears or reads the meeting itself, and a
     title is never parsed (ADR-0192 decision 4).
   - **Later.** The team group can build on it.
4. **A revision plan for the semester's exams** (students). Medium, ADR.
   - **What.** Each course carries its exam date, from the date sheet: a
     photo, iCal or typed text, the same paths that already exist.
   - **The planner.** It places revision for each paper back from its
     date, more where credits are higher or the target is further off. It
     moves practice-question sessions into the last week instead of
     rereading.
   - **Why.** Distributed practice and practice tests have high utility;
     rereading has low utility (Dunlosky 2013). Exam failure is a named
     cause of student deaths (NCRB 2024). The Supreme Court asks for
     "structured academic planning" (2025).
   - **Builds on.** `CourseSet` (a widening: `exam_at`), the day planner,
     cards from a note (`brain_card_from_note_op`).
   - **Rules.** No readiness score. The plan says what is next and why.
5. **1:1 notes per person** (managers). Medium, ADR.
   - **What.** The manager says "for Riya's 1:1: thank her for the demo",
     in Ask or on her row, and it is kept against Riya. The manager tells
     Saekhi once when that 1:1 is ("Riya, Thursdays 4:00"). Ten minutes
     before it, the notes come up, wins first.
   - **Why.** 80% of people who got meaningful feedback in the past week
     are engaged, and only 16% found their last talk extremely meaningful.
     Frequent 15-30 minute talks work best, with recognition first (Gallup
     2023/2026). Weekly feedback plus recognition means 61% engaged against
     38% (Gallup 2024). Indian manager engagement fell from 39% to 30%
     (Gallup 2026).
   - **Rules.**
     - Matching a calendar title to a person would be parsing a title,
       which ADR-0192 forbids, so the slot is told, not inferred.
     - The notes are the manager's own words about a colleague. They stay
       on the device and are never sent to a model without a separate yes.
6. **Someone to talk to** (students, everyone). Small.
   - **What.** One row in You: *Someone to talk to: Tele-MANAS, free, any
     hour (14416)*. When the reader's own evening mood tap has been low on,
     say, four of the last five evenings, Today offers it once, in plain and
     kind words. Nothing is sent, scored or labelled.
   - **Why.** 14,488 student suicides in 2024 (NCRB). The Supreme Court
     requires Tele-MANAS on display wherever students are (2025).
   - **Rules.** The wording needs careful review before it ships. It must
     never read as a diagnosis or a streak.
7. **Leave by** (office workers, day-scholar students). Small, ADR.
   - **What.** "Office is 50 minutes away", "college is 30", said once,
     makes "Leave by 8:40" come before the first class or the first
     in-office meeting. No location is read.
   - **Why.** 168 hours a year lost at rush hour in Bengaluru, 152 in
     Pune, 126 in Mumbai (TomTom 2025 via Down To Earth).
   - **Builds on.** Weekly things, work hours, the reminder engine.
   - **Rules.** A widening that stores the travel minutes, so it needs an
     ADR, or it may fit *Your own rules* (ADR-0183).
8. **Waiting on** (managers). Small, ADR.
   - **What.** "Arjun owes me the deck by Thursday" is kept as a task with
     an "owed to me" source, the mirror of ADR-0194's reply source. On
     Thursday it asks "Did Arjun send the deck?" with Got it and Nudge. A
     nudge opens his chat with words written for the manager to send.
   - **Why.** 55% unclear next steps (WTI 2023). Managers carry at least
     70% of team engagement (Gallup 2026) and say they lack the resources
     to act for their team (74%, WTI 2022).
   - **Evidence weakness.** No figure on time spent chasing opened from
     here, so this is the least evidenced of the eight.
   - **Rules.** No message is read to fill it.

## 7. Considered and not ranked

- **Placement drive tracker** (company, eligibility, rounds and dates from a
  notice). Students want internships (93%), but no evidence of day-to-day
  loss was found. Most of it is already *Found in this* plus deadlines.
  Worth asking real students in the closed test first.
- **Monthly dues** (rent, EMI, card due date, recharge). This looks like a
  real gap: no monthly repeat was found in the reminder ADRs. ADR-0066 lists
  "a recurring one" under *Revisit when*, and ADR-0189 has none. The RBI
  pages on credit-card delinquency would not open, so the evidence is
  missing. A good candidate once it can be shown.
- **Doubts before class** (`student-reach.md`). No evidence found.
- **A meeting-load line** ("14 hours of meetings this week; Thursday is
  free"). It folds into item 1, and the MIT SMR figures are self-rated.
- **A manager's skills path** (1:1s, feedback, delegation) in the roadmap
  library. Gallup's development results support it, but it is a content
  project, not a feature.
- **Cards after class.** The core already makes cards from a note
  (`brain_card_from_note_op`, `brain_ai_draft_cards`). An "after class" door
  into it is a small tweak, not a new feature.

## 8. What was dropped, and what the evidence does not say

**Dropped because the source would not open.** Each was seen only in search
snippets or secondary coverage:
- Gartner's manager-overload press releases of 2023, 2024 and 2026, which
  returned 403.
- McKinsey Health Institute's "59% of Indian workers report burnout
  symptoms", which returned 503 on three pages.
- Indeed's "88% of Indian employees contacted after hours". SHRM India
  cites it; Indeed's page returned 403.
- The ILO's "51% of Indians work 49+ hours". Only press coverage was
  reachable; NCAER returned 403.
- Asana's "58% of the day on work about work". BusinessWire returned 403,
  and Asana's page doesn't show it.
- The AISHE figures straight from PIB or the AISHE book, which returned
  403. The British Council summary is used instead.

**Not answered by any source found:**
- Meeting and interruption figures for India alone. India is one of the
  Work Trend Index's 31 markets, but no breakout is published.
- A national figure on Indian students using WhatsApp or Telegram for
  notes and papers.
- What students lose day to day in placements.
- Students' money.

These are worth measuring in Saekhi's own closed test, with consent, by
asking rather than watching.

## Sources (all opened 8 Dec 2026)

Office work and managers
- Microsoft WorkLab, *Breaking down the infinite workday*, 17 Jun 2025: https://www.microsoft.com/en-us/worklab/work-trend-index/breaking-down-infinite-workday
- Microsoft WorkLab, *Will AI Fix Work?* (WTI 2023), 9 May 2023: https://www.microsoft.com/en-us/worklab/work-trend-index/will-ai-fix-work
- Microsoft WorkLab, *2025: The Year the Frontier Firm Is Born*, 23 Apr 2025: https://www.microsoft.com/en-us/worklab/work-trend-index/2025-the-year-the-frontier-firm-is-born
- Microsoft WorkLab, *AI at Work Is Here* (WTI 2024), 8 May 2024: https://www.microsoft.com/en-us/worklab/work-trend-index/ai-at-work-is-here-now-comes-the-hard-part
- Microsoft WorkLab, *Great Expectations* (WTI 2022), 16 Mar 2022: https://www.microsoft.com/en-us/worklab/work-trend-index/great-expectations-making-hybrid-work-work
- Microsoft Source Asia, WTI 2026 India, 3 Sep 2026 (read; no time or workload figures): https://news.microsoft.com/source/asia/2026/09/03/indias-ai-advantage-is-human-microsoft-work-trend-index-2026-finds-india-among-the-worlds-leading-frontier-workforces/
- Gallup, *State of the Global Workplace: 2026 Report* (about Apr 2026): https://www.gallup.com/workplace/349484/state-of-the-global-workplace.aspx
- Gallup, *Quiet quitting on the rise in India*, 11 May 2026: https://www.gallup.com/workplace/709277/quiet-quitting-rise-india.aspx
- Gallup, *A Great Manager's Most Important Habit*, 29 May 2023, updated 16 Feb 2026: https://www.gallup.com/workplace/505370/great-manager-important-habit.aspx
- Gallup, Andy Kemp, feedback and recognition, 23 Oct 2024: https://www.gallup.com/workplace/651812/performance-review-bias-and-burnout.aspx
- Perlow, Hadley, Eun, *Stop the Meeting Madness*, HBR, Jul-Aug 2017: https://hbr.org/2017/07/stop-the-meeting-madness
- Laker, Pereira, Budhwar, Malik, *The Surprising Impact of Meeting-Free Days*, MIT SMR, 18 Jan 2022: https://sloanreview.mit.edu/article/the-surprising-impact-of-meeting-free-days/
- Asana, *Anatomy of Work Global Index 2023* (page undated): https://asana.com/resources/anatomy-of-work
- Atlassian, *State of Teams 2025* (page undated, about Mar 2025): https://www.atlassian.com/blog/state-of-teams-2025
- Mark, Gudith, Klocke, *The Cost of Interrupted Work: More Speed and Stress*, CHI 2008: https://ics.uci.edu/~gmark/chi08-mark.pdf
- Wendsche, Lohmann-Haislah, *A Meta-Analysis on Antecedents and Outcomes of Detachment from Work*, Frontiers in Psychology, 13 Jan 2017: https://www.frontiersin.org/articles/10.3389/fpsyg.2016.02072/full
- LinkedIn, *2025 Workplace Learning Report*: https://business.linkedin.com/learn/resources/workplace-learning-report
- Zinnov-NASSCOM, *India GCC Landscape Report*, 11 Sep 2024: https://zinnov.com/centers-of-excellence/zinnov-nasscom-india-gcc-landscape-report-the-5-year-journey-report/
- Business Today, *Right to Disconnect Bill 2025 introduced in Lok Sabha*, 6 Dec 2025: https://www.businesstoday.in/india/story/right-to-disconnect-bill-2025-introduced-in-lok-sabha-what-it-means-for-employees-505419-2025-12-06
- Down To Earth, TomTom Traffic Index 2025 for Indian cities, 27 Jan 2026: https://www.downtoearth.org.in/urbanisation/bengaluru-kolkata-among-worlds-slowest-cities-as-india-ranks-high-on-congestion-index
- MoSPI, *Time Use Survey 2024* press note, 25 Feb 2025: https://mospi.gov.in/sites/default/files/press_release/PR_TUS_25022025.pdf
- SHRM India, *Do Indians really switch off*, 28 Dec 2024 (read; its Indeed figure dropped, §8): https://www.shrm.org/in/topics-tools/news/blogs/do-indians-really-switch-off-from-work-during-their-time-off-

College students
- British Council, *India releases updated higher education statistics* (AISHE 2021-22), 7 Mar 2024: https://opportunities-insight.britishcouncil.org/news/news/india-releases-updated-higher-education-statistics
- Tribune India, *Attendance shortage can't bar students from exams*, updated 23 Jan 2026: https://www.tribuneindia.com/news/delhi/attendance-shortage-cant-bar-students-from-exams/
- Careers360, NCRB *ADSI 2024* student suicides, 11 May 2026: https://news.careers360.com/student-suicide-ncrb-report-2026-rise-80-pc-10-years-1000-under-18-jobs-unemployment-exam-mental-health-school-higher-education/amp
- LiveLaw, Supreme Court guidelines, *Sukdeb Saha v. State of Andhra Pradesh*, 25 Jul 2025: https://www.livelaw.in/amp/supreme-court/in-neet-aspirants-death-case-supreme-court-issues-guidelines-to-protect-mental-health-of-students-in-colleges-coaching-centres-298795
- IIT Kanpur Counselling Service, Tele-MANAS numbers (page undated): https://iitk.ac.in/counsel/TeleManas.php
- *Burnout and Sleep Quality ... Medical and Non-Medical Students in India*, Cureus, 21 Oct 2015: https://pmc.ncbi.nlm.nih.gov/articles/PMC4659578/
- Internet addiction among Indian college students, meta-analysis, General Psychiatry, 20 Aug 2021: https://pmc.ncbi.nlm.nih.gov/articles/PMC8381302/
- Baishya, Maheshwari, *WhatsApp Groups in Academic Context*, Contemporary Educational Technology, 2020: https://www.cedtech.net/article/whatsapp-groups-in-academic-context-exploring-the-academic-uses-of-whatsapp-groups-among-the-6271
- Saikia, Asif, Sultana, WhatsApp and Telegram in UG education, Indian Journal of Educational Technology, 1 Jul 2024: https://journals.ncert.gov.in/IJET/article/view/284
- IBEF, *India Skills Report 2025* summary, 11 Dec 2024: https://www.ibef.org/news/55-indian-grads-to-be-globally-employable-in-2025-says-cii-report
- APS, Dunlosky et al., *Improving Students' Learning With Effective Learning Techniques*, 2013: https://www.psychologicalscience.org/publications/journals/pspi/learning-techniques.html

Repo files this rests on: `docs/feature-ledger.md` §2-§3; `docs/adr/0192-a-working-day-work-hours-and-meeting-names-behind-their-own-switch.md`; `docs/adr/0128-*`, `0182-*`, `0183-*`, `0194-*`; `crates/core/src/op.rs` (`CourseSet`); `crates/ffi/src/lib.rs` (`brain_card_from_note_op`); `docs/memory/research/student-reach.md`; memory nodes `dec-goldmine`, `dec-beyond-students`, `q-work-day-catch`, `m51`.

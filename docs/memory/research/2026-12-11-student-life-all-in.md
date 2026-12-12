# What else Saekhi could do for a student, across the whole of their life (11 Dec 2026)

The owner asked: "What else can be added make an list so we assist students
all in".

**This is a list to choose from, not a plan.** What the owner picks goes into
`docs/plans/2026-12-11-reading-more-of-the-phone.md` as plan only, the same
as the fifteen features chosen earlier that day.

**The owner chose ten the same day** (plan section 8, `dec-student-ten`):

- placement notices;
- tomorrow's alarm;
- cards from your notes;
- the medicine course;
- the exam-day kit;
- where I kept it;
- the mess menu;
- the applications tracker;
- split with friends;
- a hard week noticed.

The other ten stay here to choose from.

## How the list was made

- **Checked against the code and the memory graph first**, so nothing below
  is something Saekhi already has or that was chosen earlier on 11 Dec.
- **Two ideas were dropped while checking:**
  - *Revision counted back from the date sheet* is already built (ADR-0201,
    `CourseExamSet`).
  - *"Money lasts till the 24th"* is mostly built: the weekly budget and what
    is left (ADR-0168, `SpendBudgetSet`).
- **Sizes:** S is days, M is a week or two, L is longer.
- **"After the catch"** means the idea falls out of plan step 1, the
  notification catch, once that is built.

## 1. College and exams

**Saekhi has:**
- the timetable, four ways in;
- attendance per subject and SGPA;
- revision counted back from each paper;
- a line before a class;
- deadlines reminded;
- crunch weeks and *what if*.

**Chosen on 11 Dec:** a clash caught, the mistakes log, picture cards.

| New | What it is | How | Size |
|---|---|---|---|
| **Exam-day kit** | The evening before a paper: admit card, ID, pens, calculator, as a list to tick. *Leave by* for the centre, and a wake alarm | Reads the paper's date from `CourseExamSet`. The list is a kept note with boxes. *Leave by* comes with Places | S |
| **Documents ready** | Aadhaar, marksheets, photo and income certificate are scanned once. A form's task names the ones it needs, and they are shared in one tap on the day | Uses the document scanner (M22). A form is a task with a list of documents. **Drawn first** | M |
| **Board photos filed by class** | A photo taken during Physics goes under Physics, by the timetable | Links the camera folder the way the Screenshots folder is linked (ADR-0126). Comes after *New screenshots read* | S-M |
| **Group project** | Who does what, and by when. Each person's part is a task, sent to the group as text or over the hinge | Tasks with a person on them. Same Wi-Fi only (ADR-0190); no server. **Drawn first** | M |

## 2. Studying

**Saekhi has:**
- cards with FSRS;
- *why am I stuck*;
- 72 roadmaps;
- the reader's own cards;
- Study mode;
- practice;
- goals.

**Chosen on 11 Dec:** the mistakes log, snap a problem, hints, picture
cards, study together, easy days.

| New | What it is | How | Size |
|---|---|---|---|
| **Cards from your notes** | Lines written *"term - meaning"* or *"question? answer"* become cards on a tap | A core rule over a note's lines. No model | S |
| **Cards from a PDF or slides** | A lecture PDF gives a short set of cards, for the reader to keep or drop | **Needs Horizon** to pick the facts (`q-hosts-live`). The core files the cards against concepts | M |

## 3. The day

**Saekhi has:**
- the planner and re-planning;
- *what can wait*;
- widgets;
- Now and Next.

**Chosen on 11 Dec:**
- repeating tasks;
- breathing room;
- send free times;
- the countdown;
- change the day itself;
- the pause before an app.

| New | What it is | How | Size |
|---|---|---|---|
| **Tomorrow's alarm from the first class** | *"Physics at 9, 20 minutes' walk"*, so a wake alarm at 7:50 is offered in the phone's Clock. One tap sets it | Android's set-alarm intent, a normal permission. The core picks the time from the timetable, the walk and the sleep goal | S |
| **Going home** | A trip home for Diwali: when the train booking opens, what the trip costs in attendance, a packing list, and the plan paused while away | Uses *what if* (ADR-0173), `DayOffSet` and repeating tasks. The booking window is checked against IRCTC's rules before building. **Drawn first** | M |
| **Where I kept it** | *"Kept my passport in the blue bag"*, then later *"where's my passport?"*, gets the answer | A note kind Ask can search, in the core | S |

## 4. Money

**Saekhi has:** the spending log, the weekly budget and what is left.

**Chosen on 11 Dec:** repeating tasks, for rent and a recharge.

| New | What it is | How | Size |
|---|---|---|---|
| **Spends caught from payments** | *"₹120 paid to Canteen"* from GPay, PhonePe or a bank app is offered as a spend, one tap to keep | After the catch. SMS stays off limits: Play bars `READ_SMS` | S |
| **Split with friends** | A dinner split four ways: who owes what | **Already decided on 5 Dec** as group splits (`feat-splits`), settled by the receiver's live UPI QR (NPCI bans person-to-person intent payments). *(Corrected 12 Dec: this row first proposed it as new, with a `upi://pay` link.)* | M |

## 5. Health

**Saekhi has:**
- sleep, from Health Connect or sensed by the phone;
- food;
- water;
- movement;
- the mood tap;
- exercise placed in the day.

| New | What it is | How | Size |
|---|---|---|---|
| **Medicine course** | *"Antibiotic three times a day for five days"* sets reminders that stop on their own | A repeating task with an end. Needs repeating tasks first | S |
| **A hard week noticed** | Short sleep for three nights in a crunch week: the plan lightens on its own and says why, once | A core rule on top of the wellbeing floor already built (M53). It never names a condition and never tells anyone. *(Corrected 12 Dec: this row first added a Tele-MANAS row, which the owner refused on 2 Nov and 8 Dec - `q-wellbeing-floor`.)* | S-M |
| **Cycle-aware light days** | Only if the reader turns it on: a light day is offered when their cycle says so. It is never shown anywhere else | Health Connect's cycle records, behind their own yes. **Ask a few women students before building** | S-M |

## 6. Placements and career

**Saekhi has:**
- the placement roadmap and 8 role roadmaps;
- people to get back to;
- what came of a call.

| New | What it is | How | Size |
|---|---|---|---|
| **Applications tracker** | Every internship and job: the stage (applied, test, interview, offer), the next date, and what to prepare | Test dates come from the catch. **Drawn first** | M |
| **Placement notices, with eligibility** | A placement-cell notice gives the last date to register, and *"you're eligible: 7.4 against a 7.0 cutoff"* | After the catch. The CGPA comes from the grades Saekhi already keeps (ADR-0145) | S |
| **Before the interview** | The morning of an interview: weak topics from the role's roadmap, notes on the company, and *Leave by* | The same shape as the line before a class (ADR-0210) | S |
| **Resume lines from what's done** | A finished goal, a certificate or a project is offered as a resume line, and comes out as plain text | A core query over goals, skills and tasks. **Drawn first** | M |

## 7. Hostel

**Saekhi has:** *Studying with you*. Calls home and birthdays come with
repeating tasks.

| New | What it is | How | Size |
|---|---|---|---|
| **Mess menu** | The week's menu is photographed once. Today's meals show on Today, and a skipped meal goes to the food log | Read on the phone (ML Kit, already a dependency). Uses `MealLogged` | S-M |

## 8. Every student in India

| New | What it is | How | Size |
|---|---|---|---|
| **Saekhi in Hindi** | The app's words in Hindi, and Hinglish understood wherever the reader types | ADR-0086 is planned but has never been built: the words move into one catalogue in the core, then Hindi is added. The biggest gain in reach outside the big cities | L |

## What I'd pick, and the worry

**My pick:**
- **First, the five small ones that need no drawing:**
  - spends caught;
  - placement notices;
  - tomorrow's alarm;
  - cards from your notes;
  - the medicine course.

  Three of them ride on the catch, which is already first in the plan.
- **Next, the applications tracker.** It carries a student into the first
  job, which is the next group Saekhi serves.
- **Hindi after Play's closed test**, so it is built for students who
  actually asked for it.

**The worry:** about thirty-five features are now planned, and the test APK
has not been on a real phone yet. A list costs nothing; the phone test is
what shows which of these students actually want. My view would change if
the closed test is months away: then the small ones are worth building
first, while waiting.

## Not on the list, and why

- **Birthdays read from contacts.** That needs `READ_CONTACTS`. A typed
  birthday kept as a repeating task does the job. The calendar read sees
  only busy and free, never titles (M47), so it cannot supply them either.
- **Bank SMS.** Play bars `READ_SMS`. Payment apps' notifications carry the
  same line.
- **Anything ranked against friends.** Refused under the taste rules.
- **A predicted score.** Refused in the plan.

## 12 Dec: what would make the app "do everything"

The owner asked: "Anything else that can be built and improved so this apps
does everything".

**The answer: breadth is nearly done; what's left is depth and proof.**

- The plan now covers every part of a student's day this note names.
- 90 decisions are waiting to be built (`node tools/memory.cjs brief`), and
  several hold ten or more features each.
- Nothing since 17 Oct has run on a real phone by us.

What would make the app do everything is the list below, in this order.

**Only the owner can unblock these, and they unblock the most:**

1. **A Play developer account and the upload key** (`q-play-account`,
   `q-upload-key`).
   - Play Protect in India refuses the sideloaded APK.
   - Play's internal testing installs the whole app.
2. **The Cloudflare token** (`q-hosts-live`). It makes these live:
   - Horizon;
   - the connector host;
   - the party host, so *Studying with you* works;
   - the small model's home on R2 (`q-model-home`).
3. **A yes on the two drawings waiting:**
   - the + Ask chat (`q-ask-chat-look`);
   - the three Duet screens (`q-duet-three-look`).

**Built in the core but not on the screen, or half done:**

4. The stop sign, *Can't miss this week*, the fixes and the day's size line.
   The core answers them, but nothing on the phone has drawn them since M1
   (`feat-iteration-1`).
5. The re-plan notification when the day moves (M35). It needs the core to
   answer with the app closed (M29).
6. A daily ceiling on new cards: a student's queue refills as they answer
   (`q-new-card-ceiling`).
7. Partly built:
   - a PDF link downloaded on a tap (M23);
   - facts from screenshots kept earlier (M33);
   - Google Classroom (M38, after sign-in, M43).
8. Speech that hears Hindi and Hinglish (parked 5 Nov).
9. Content not yet written:
   - GMAT, GRE and CAT verbal;
   - MBBS beyond the pre-clinical years.

**Decided and queued, not started:**

10. In order:
    - smart files;
    - group splits (the owner's *Split with friends* pick);
    - the class and team groups;
    - the eight widgets;
    - the laptop app.

**New:** only the ten left on the list above. Claude's advice: add nothing
more before the phone test.

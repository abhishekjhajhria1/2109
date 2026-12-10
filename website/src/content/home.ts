// Every word on the home page that is not a headline, in one place, so it can
// be checked against the `positioning` skill's allowed claims in one read.
// Works now = in the beta today. Building now = being built right now (the
// cloud AI, Saekhi Horizon). Next = planned, not started. Never a date for either.

export type Feat = { text: string; coming?: boolean };

export const SOURCES = [
  {
    id: "s1",
    text: "Placements, part 2. Insight, the student newspaper of IIT Bombay, 7 April 2026.",
    href: "https://insightiitb.org/placements-part-2/",
    site: "insightiitb.org",
  },
  {
    id: "s2",
    text: "Cowan, N. (2001). The magical number 4 in short-term memory. Behavioral and Brain Sciences 24(1), 87-114.",
    href: "https://doi.org/10.1017/S0140525X01003922",
    site: "doi.org",
  },
  {
    id: "s3",
    text: "Deloitte Global 2025 Gen Z and Millennial Survey, more than 23,000 people in 44 countries.",
    href: "https://www.deloitte.com/ge/en/issues/work/world-mental-health-day.html",
    site: "deloitte.com",
  },
  {
    id: "s4",
    text: "Niedźwieńska, A. et al. (2020). Everyday memory failures across adulthood. PLOS ONE 15(9): e0239581. A week-long diary study: 64% of everyday memory failures were forgetting to do something.",
    href: "https://doi.org/10.1371/journal.pone.0239581",
    site: "doi.org",
  },
  {
    id: "s5",
    text: "Steel, P. (2007). The nature of procrastination: a meta-analytic and theoretical review. Psychological Bulletin 133(1), 65-94, citing estimates that 80-95% of college students procrastinate.",
    href: "https://doi.org/10.1037/0033-2909.133.1.65",
    site: "doi.org",
  },
  {
    id: "s6",
    text: "Cherian, A. V. et al. (2024). Mental health, suicidality, health, and social indicators among college students across nine states in India. Indian Journal of Psychological Medicine. 8,542 students at 30 universities.",
    href: "https://doi.org/10.1177/02537176241244775",
    site: "doi.org",
  },
  {
    id: "s7",
    text: "Murty, R. N., Dadlani, S. & Das, R. B. (2022). How much time and energy do we waste toggling between applications? Harvard Business Review.",
    href: "https://hbr.org/2022/08/how-much-time-and-energy-do-we-waste-toggling-between-applications",
    site: "hbr.org",
  },
  {
    id: "s8",
    text: "Gollwitzer, P. M. & Sheeran, P. (2006). Implementation intentions and goal achievement: a meta-analysis of effects and processes. Advances in Experimental Social Psychology 38, 69-119. 94 tests, more than 8,000 people.",
    href: "https://doi.org/10.1016/S0065-2601(06)38002-1",
    site: "doi.org",
  },
  {
    id: "s9",
    text: "Aeon, B., Faber, A. & Panaccio, A. (2021). Does time management work? A meta-analysis. PLOS ONE 16(1): e0245066. 158 studies, more than 53,000 people.",
    href: "https://doi.org/10.1371/journal.pone.0245066",
    site: "doi.org",
  },
  {
    id: "s10",
    text: "Cepeda, N. J., Pashler, H., Vul, E., Wixted, J. T. & Rohrer, D. (2006). Distributed practice in verbal recall tasks: a review and quantitative synthesis. Psychological Bulletin 132(3), 354-380. 839 assessments from 317 experiments.",
    href: "https://doi.org/10.1037/0033-2909.132.3.354",
    site: "doi.org",
  },
];

/** Why students need this: what the research says they are up against. */
export const LOAD: { value: number | string; suffix?: string; prefix?: string; label: string; ref: number }[] = [
  { value: 64, suffix: "%", label: "of everyday memory slips are forgetting to do something, and young adults forget the most.", ref: 4 },
  { value: "80\u201395%", label: "of college students procrastinate, by the estimates a major review cites.", ref: 5 },
  { value: "1 in 4", label: "college students in India had moderate to severe anxiety, in a survey of 8,542 students at 30 universities.", ref: 6 },
  { value: 1200, prefix: "", suffix: "", label: "app switches a day at work: about four hours a week lost getting back on track. The first job adds to the pile.", ref: 7 },
];

/** Why it helps a student do better: what research ties to doing well, each
 *  one a thing Saekhi builds into the day. Never a promised grade. */
export const WHY: { n: number; unit: string; title: string; body: string; ref: number; saekhi: string }[] = [
  {
    n: 94,
    unit: "studies",
    title: "Decide when and where.",
    body: "People who decided exactly when and where they would do something were far more likely to get it done.",
    ref: 8,
    saekhi: "Saekhi gives everything you keep a time.",
  },
  {
    n: 317,
    unit: "experiments",
    title: "Spread it out.",
    body: "Studying something a few times, spread apart, beats cramming it all at once.",
    ref: 10,
    saekhi: "Saekhi brings it back just before you'd forget.",
  },
  {
    n: 158,
    unit: "studies",
    title: "Keep your time in hand.",
    body: "Managing time went with better grades and, even more, with feeling good about life. A link, not a guarantee.",
    ref: 9,
    saekhi: "Saekhi does the managing on the weeks you can't.",
  },
];

/** A goal, the road to it, today, and the one thing now - three real roadmaps
 *  from the beta (content/gmat-quant.json, roles.json, skills.json). */
export const GOALS: {
  id: string;
  tab: string;
  goal: string;
  blurb: string;
  road: string[];
  today: { time: string; what: string }[];
  now: { time: string; title: string; body: string };
}[] = [
  {
    id: "exam",
    tab: "An exam",
    goal: "CAT Quant",
    blurb: "Arithmetic-heavy, no data sufficiency.",
    road: ["Factors and multiples", "GCD and LCM", "Remainders"],
    today: [
      { time: "09:00", what: "GCD and LCM, about 25 minutes" },
      { time: "16:10", what: "Factors, before they slip: 2 minutes" },
    ],
    now: { time: "09:00", title: "Time for GCD and LCM", body: "About 25 minutes, then six cards." },
  },
  {
    id: "job",
    tab: "A job",
    goal: "Data analyst",
    blurb: "Turns a business question into an honest number.",
    road: ["SQL", "The grain of a table", "SQL window functions"],
    today: [
      { time: "18:00", what: "The grain of a table, about 30 minutes" },
      { time: "21:30", what: "SQL, before it slips: 2 minutes" },
    ],
    now: { time: "21:30", title: "SQL is fading", body: "Two minutes now keeps it." },
  },
  {
    id: "skill",
    tab: "A skill",
    goal: "Speaking to a room",
    blurb: "Being understood by people who cannot re-read you.",
    road: ["One idea per talk", "The first thirty seconds", "Pace and the pause"],
    today: [
      { time: "07:45", what: "The first thirty seconds, about 15 minutes" },
      { time: "20:00", what: "One idea per talk, before it slips: 2 minutes" },
    ],
    now: { time: "07:45", title: "Time for the first thirty seconds", body: "About 15 minutes, before class." },
  },
];

/** One Thursday, played as the reader scrolls (DayStory.tsx): each moment is a
 *  thing Saekhi does, shown on the phone. Live unless marked coming. */
export type Screen = "brief" | "catch" | "shot" | "today" | "ring" | "moved" | "quiet" | "recall" | "lookback";
export const BEATS: { time: string; label: string; title: string; body: string; screen: Screen; coming?: boolean }[] = [
  {
    time: "07:30",
    label: "Morning brief",
    title: "It starts your day with what matters.",
    body: "At the time you choose: what's due today, how much review is waiting, and the one thing to do first.",
    screen: "brief",
  },
  {
    time: "08:40",
    label: "Catches anything",
    title: "A message arrives. One tap keeps it.",
    body: "Share it from WhatsApp, select the words in any app, or hold the power button. Saekhi finds the time and the room on its own.",
    screen: "catch",
  },
  {
    time: "10:20",
    label: "Reads screenshots",
    title: "A screenshot becomes a reminder.",
    body: "Saekhi reads the words in it, on your phone, and finds \u201creport to SAC by 11 am\u201d. One more tap and it rings at 10:45.",
    screen: "shot",
  },
  {
    time: "11:15",
    label: "Plans your day",
    title: "One thing next, and the reason why.",
    body: "Not forty tasks. The one that matters now, and why: here, a topic you keep missing because it stands on one you never learned.",
    screen: "today",
  },
  {
    time: "13:00",
    label: "Rings on time",
    title: "Answer it right from the notification.",
    body: "A reminder you set always rings. Done or Later, right there, without opening anything.",
    screen: "ring",
  },
  {
    time: "15:10",
    label: "Keeps up",
    title: "The interview moves. Your day moves with it.",
    body: "When one thing moves, Saekhi re-plans the rest of the day and tells you, in one line, what changed.",
    screen: "moved",
    coming: true,
  },
  {
    time: "17:30",
    label: "Study mode",
    title: "A quiet phone for the block you planned.",
    body: "Only alarms and the people you star get through, until the time you set. Then everything comes back.",
    screen: "quiet",
  },
  {
    time: "19:10",
    label: "Before it slips",
    title: "Two minutes now keeps what you learned.",
    body: "Saekhi brings a topic back just before you'd forget it, a little further apart each time.",
    screen: "recall",
  },
  {
    time: "22:30",
    label: "Evening look-back",
    title: "The day, closed kindly.",
    body: "What got done, what moves to tomorrow, and one tap for how it felt. Nothing piles up, and nothing nags.",
    screen: "lookback",
  },
];

/**
 * Everything Saekhi does in the beta today, counted on the page. Each line is
 * built and checked against the guide and the ADRs (30 Oct 2026; recounted
 * against docs/feature-ledger.md §2 on 19 Nov 2026, through ADR-0185);
 * nothing here is Next. Built but not switched on - Horizon, the connectors,
 * the small model - is under BUILDING. Add a line when a feature ships,
 * never before.
 */
export const EVERYTHING: { id: string; title: string; what: string; items: string[] }[] = [
  {
    id: "catch",
    title: "Catches anything",
    what: "From any app, in one tap.",
    items: [
      "Share from any app",
      "Select words in any app and keep them",
      "Keep the whole screen from a Quick Settings tile",
      "Hold the power button on any screen",
      "Many photos at once",
      "Scan a page with the camera",
      "PDFs, read on your phone",
      "Your Screenshots folder, linked: new ones wait for a look",
      "Say it, and it is written down",
      "What you copy, if you allow it",
      "Bookmarks from Pocket, Raindrop, Instapaper or your browser",
      "A browser extension for your laptop",
    ],
  },
  {
    id: "read",
    title: "Reads it for you",
    what: "The smart part runs on your phone.",
    items: [
      "Reads the words in a screenshot or a photo",
      "Finds the dates, times and places in what you keep",
      "\u201cRemind me to call Mum at 6\u201d becomes a task at 6 pm",
      "Spots the to-dos hiding in your notes",
      "Keeps a link's words, so the page reads offline",
      "Finds what else you kept about the same thing",
      "Pulls the deadlines, meeting links, forms, numbers and fees out of a screenshot or PDF, each one tap from use",
    ],
  },
  {
    id: "plan",
    title: "Plans your day",
    what: "Around what's due and how you are.",
    items: [
      "A plan for today, built around what's due",
      "One thing next, and the reason why",
      "A morning brief at the time you choose",
      "Dates go to your calendar in one tap",
      "A short night makes the next day lighter",
      "A long screen day brings a rest; a still one, a walk",
      "A low evening makes tomorrow lighter",
      "Study mode: a quiet phone for a block you planned",
      "Your week from a timetable photo, an iCal link or a WhatsApp group export",
      "Plans around your calendar's busy hours, with your yes",
      "Your own rules, said once: \u201ckeep Sundays free\u201d",
      "What can wait, when the day won't fit, and never what's due today",
      "What if: a new commitment weighed against your week before you say yes",
      "Practice and the gym placed where they fit",
    ],
  },
  {
    id: "remind",
    title: "Speaks up",
    what: "A few notifications, each one useful.",
    items: [
      "Reminders that ring at the time you said",
      "Done or Later, right from the notification",
      "A nudge when your study block starts",
      "A nudge before something you learned slips away",
      "An evening look-back, with one tap for how the day felt",
      "A Sunday look back at your week",
      "Four home-screen widgets: today, the days ahead, your landscape, and one key to speak",
      "Nudges that learn: ignore a kind and it stops",
    ],
  },
  {
    id: "keep",
    title: "Keeps up",
    what: "When the day goes sideways.",
    items: [
      "What didn't get done moves to tomorrow",
      "Later, in one tap",
      "What you kept comes back when you study it",
      "Miss a week and nothing is lost",
      "Say it, then one tap: \u201cgym done\u201d, \u201cmove the report to tomorrow at 6\u201d",
      "Everything waiting on a tap, in one place",
    ],
  },
  {
    id: "remember",
    title: "Remembers",
    what: "A second brain you can ask.",
    items: [
      "Notes with links, #tags and checklists",
      "Pin, archive and tick, like Keep",
      "One search over notes, pages and highlights",
      "Ask what you kept, and see where each answer came from",
      "Your own AI key can word the answers, if you want",
      "Ask about your day: \u201cAm I free at 5?\u201d, \u201cWhat's due?\u201d",
      "\u201cEmail my professor\u201d or \u201cschedule coffee at 4\u201d comes back as a draft or an event",
    ],
  },
  {
    id: "grow",
    title: "Helps you do your best",
    what: "With the room it makes.",
    items: [
      "What you learn comes back just before you'd forget it",
      "Cards made from your notes, linked back to them",
      "Roadmaps for exams, careers and interview roles",
      "Follow several at once; what they share, you learn once",
      "The Atlas: a map of what you know",
      "Lessons with an everyday example, a diagram and a test",
      "Goals sized to your real weeks, with a weekly check-in",
      "Practice towards a skill, timed, with a heat instead of a streak",
    ],
  },
  {
    id: "life",
    title: "Looks after the rest",
    what: "The things a full day pushes out.",
    items: [
      "A spending log: say \u201cspent 120 on lunch\u201d and tap",
      "Water and meals, one tap each",
      "Workouts from your watch count toward your plan",
      "A letter from Saekhi each month, from your own record",
    ],
  },
  {
    id: "yours",
    title: "Stays yours",
    what: "On your phone, under your control.",
    items: [
      "Works offline, with no account",
      "Every signal stays off until you turn it on",
      "A backup file, and a restore on a new phone",
      "Your assistant can go by a name you choose",
    ],
  },
];

export const EVERYTHING_COUNT = EVERYTHING.reduce((n, g) => n + g.items.length, 0);

/** What we are building now, then what comes next (see badge.tsx). */
export const BUILDING = [
  "Saekhi Horizon, the AI in the cloud, off until you turn it on: answers in depth, a road from any goal in your own words, and a road that reshapes around your week",
  "Your day in your own AI app: Claude, ChatGPT or any MCP app reads what's left of today and the week, never a meeting's name",
  "A small model on the phone that understands what the rules miss, in English and Hinglish, offline",
  "Messages while you're busy: the people you pick hear when you're free, once each, and afterwards you see who wrote and can reply in a tap",
  "Sleep sensed by the phone, for nights without a watch",
  "Your work hours in your day, and meeting names with a second yes",
];

export const COMING = [
  "Re-planning the whole day when one thing moves",
  "Reminders by place: reach the market, and see what you said you'd get there (only if you turn location on)",
  "Google Classroom",
  "Many more kinds of home-screen widget",
  "The right app to learn each thing, and a mock-interview tutor",
  "iPhone",
];

/** The six questions the home page answers; the guide answers them all. */
export const FAQ_HOME = [
  "Is Saekhi AI?",
  "Does Saekhi watch what I do?",
  "What will Saekhi Horizon see?",
  "Will Saekhi improve my grades?",
  "Is Saekhi free?",
  "Which phones?",
];

export const FAQ = [
  {
    q: "Can Saekhi do things for me?",
    a: "Some today, and more soon. Saekhi plans your day, rings at the right moment, keeps what you hand over and brings back what you learned. Re-planning the whole day when one thing moves is what we're building next. When something is out of reach, like booking a cab or paying fees, Saekhi says so plainly.",
  },
  {
    q: "Is Saekhi a chatbot?",
    a: "No. There's nothing you have to prompt. Saekhi plans, reminds and brings things back on its own, at the times you choose. You can ask your own notes any time, and Saekhi Horizon, the cloud AI we're building now, will let you ask about anything on your road, too.",
  },
  {
    q: "Will Saekhi improve my grades?",
    a: "No app can promise you a grade, and Saekhi won't. What it does is build in the habits research ties to doing well: a time for everything you mean to do, study spread out instead of crammed, and your time kept in hand on the weeks you can't. The rest is you.",
  },
  {
    q: "Does Saekhi watch what I do?",
    a: "Only what you turn on, one thing at a time: sleep, steps, workouts, screen time, which apps, Stop the scroll, your calendar's busy hours, what you copy, and how you study. Each is read on your phone and can be turned off again. How you study is kept with your notes, so it goes where they go, such as Android's backup or a paired browser. Saekhi itself sends none of the rest. Two things we're building now would change that, and only if you turn them on: an AI app you connect to Your day could see a busy hour, a short night, your screen time or a workout, and busy replies could tell the people you picked when you're free. No other app's screen is read unless you ask Saekhi to keep it.",
  },
  { q: "Is Saekhi free?", a: "Yes, during the beta. Anything that changes later will be said clearly, before it changes." },
  {
    q: "Does Saekhi read my messages or my screen?",
    a: "Your screen, only when you hand it over: a screenshot, words you select or a screen you ask to keep. Selected words with a link in them are kept at once; the rest waits until you tap Keep. Your messages as they arrive: not in the beta yet. We're building Messages while you're busy, which reads them only if you turn it on. Then, during a class, the gym, a busy hour in your calendar, Study mode, a practice session or your sleep hours, and at no other time, Saekhi reads who wrote and what the notification shows. It stays on your phone, is never sent anywhere, and is shown to you afterwards for a day; tapping Done, or turning this off, deletes it. You can tap a reply to send one. With Tell them you're busy on, someone you picked who writes then gets a short reply, in your words if you wrote some, once each time you're busy, and never to a group. A message's words never make Saekhi do anything on its own.",
  },
  {
    q: "Who is Saekhi for?",
    a: "Anyone with a full day. It started with students and their week of classes, deadlines, exams and placements, and since November it asks on the first day whether you study, work or both, and plans around the answer. Engineers and managers have their own page: what Saekhi does in a working day, and the roadmaps for their field.",
  },
  {
    q: "Is Saekhi AI?",
    a: "Yes: one AI on your phone that works today, and Saekhi Horizon, the AI in the cloud we're building now, for when you want it. The one on your phone reads the words in a screenshot, turns what you say into text, understands \u201cremind me to call Mum at 6\u201d, finds dates and places, and learns how fast you forget, without sending your things anywhere. Horizon will answer your questions in depth and reshape your road around your goal and your week. You can already add your own AI key. Either way an AI only suggests: Saekhi's engine decides what comes next, and tells you why.",
  },
  {
    q: "What will Saekhi Horizon see?",
    a: "What you ask it about, as with your own AI key: a question, with the passages from your notes and saved pages that answer it and their titles; a note to draft cards from; a saved item's title and address; or a topic to explain. A short note on what you are studying and how it is going goes with each. Our relay passes it to the AI model it uses, now Mistral Small 3.1 run by Cloudflare, and keeps nothing you asked. It is off until you turn it on, and off again whenever you like. Whether it costs anything will be said clearly before it is switched on.",
  },
  {
    q: "Why not a calendar or a to-do app?",
    a: "Use them too. But they only hold what you type in, and they don't move when your day does. Saekhi takes things in as they arrive from any app, finds their dates and times, and keeps today's plan in front of you. Re-planning the whole day when one thing moves is what we're building next.",
  },
  { q: "Which phones?", a: "The beta runs on Android 13 or newer, on a 64-bit phone. Saekhi is coming to the Play Store and the App Store: join the waitlist with your email, and we'll write once when it's there." },
  { q: "How do you say Saekhi?", a: "SAY-khee: the founder's nickname." },
];

/**
 * Every word on the home page (src/pages/Home.tsx), in one place, since 10 Dec
 * 2026: the Pastel planner home that took the film's place (the film is on
 * hold at /film). The hero's headline is the third of the three the owner was
 * shown ("Pastel planner +3"); the four verbs, the promises, the questions and
 * the waitlist are the film page's words as they stood, checked against the
 * code. Each small thing to tap shows a thing the beta does today: sharing to
 * Saekhi, Done or Later from the notification, what can wait when the day
 * won't fit (EVERYTHING, "plan"), and a card back before you'd forget it.
 */
/**
 * The privacy plate's words, shared by the home's On your phone section and
 * the privacy policy. On its own so the privacy page's script takes these two
 * lines and not the whole of HOME.
 */
export const PRIVACY_PLATE = {
  alt: "The app's Privacy settings: Each of these was off until you turned it on. Turn one off and it stops at once. Sleep, Steps and Workouts from your watch, each set to Off, each with a line on what it reads and what it changes.",
  label: "Settings, Privacy. Each switch says what it reads and what it changes, and each starts at Off.",
};

export const HOME = {
  hero: {
    title: ["From where you are to ", "where you're going."],
    lede: "Saekhi is a personal assistant on your phone. It catches what comes at you from every app, plans your day, reminds you at the right moment and keeps up when things change.",
    /** True today, and what people check first (positioning: "no analytics, no ads"; HOME.join.sub, HOME.yours). */
    proof: ["Free in the beta", "No account", "No ads", "Works offline", "Android 13 or newer"],
    join: "Join the waitlist",
    tryIt: "Try it on tomorrow",
    replay: "Play the day again",
    /** What came in, from four places, in the order it fell. */
    pile: [
      { src: "WhatsApp · CN class group", who: "Riya:", body: "CN quiz is at 9 on Thursday, not 10", kind: "chat", rot: -3 },
      { src: "Shared from YouTube", body: "DBMS normalisation in 20 minutes", kind: "video", rot: 2.5 },
      { src: "Said to Saekhi", body: "“Remind me to call Mum at 6”", kind: "voice", rot: -1.5 },
      { src: "Screenshot · hostel notice", body: "Hostel fee: last date Friday", kind: "shot", rot: 3 },
    ],
    caught: "In today",
    day: "Thursday",
    chip: "Today",
    by: "Planned by Saekhi",
    /** The day it became. `from` is the pile card it came from; Gym came from nowhere: Saekhi found the hour. */
    rows: [
      { t: "9:00", a: "am", title: "CN quiz", sub: "From the class group", k: "class", from: 0 },
      { t: "2:00", a: "pm", title: "Study DBMS", sub: "With the video you kept", k: "study", from: 1 },
      { t: "6:00", a: "pm", title: "Call Mum", sub: "You said it", k: "personal", from: 2 },
      { t: "7:30", a: "pm", title: "Gym", sub: "Saekhi found the hour", k: "exercise", from: null },
      { t: "Fri", a: "", title: "Pay the hostel fee", sub: "Due Friday, from a screenshot", k: "deadline", from: 3 },
    ],
  },
  /** Four real screens of the app, hung as prints (scripts/plates.py cuts them from the app's own camera). */
  plates: {
    title: ["It takes care of the day, ", "and helps you do your best."],
    sub: "Every picture here is a real screen of the app, drawn by its own code with a sample day, in the new look we're testing now.",
    items: [
      {
        verb: "Catches it.",
        img: "found",
        w: 760,
        h: 1269,
        fill: "rose",
        alt: "The app's sheet for a shared PDF, a hostel notice. Under Found in this: Hostel fee, by Mon 30 Nov; a form, forms.gle, with Copy; Rs. 12,500, with Copy. A line says a one-time code or card number was left out. Buttons: Keep the words as a note, and Not this one.",
        label: "A hostel notice, shared as a PDF. Saekhi found the fee, the last date and the form, each a tap or two from use, and leaves out one-time codes and card numbers.",
        status: "Works now",
      },
      {
        verb: "Plans it.",
        img: "ask",
        w: 760,
        h: 1055,
        fill: "sky",
        alt: "The app's Ask sheet. What's next? Physics until 11:00 am, then Review at 11:15 am, followed by Review, Chemistry and the gym with their times. Can I miss Physics? Physics: 9 of 11 attended. You can miss 1 more class.",
        label: "Ask what's next, or whether you can miss a class. Saekhi answers from your own plan and timetable, on the phone, with no AI model.",
        status: "Works now",
      },
      {
        verb: "Keeps up.",
        img: "evening",
        w: 760,
        h: 1099,
        fill: "butter",
        alt: "The app's evening sheet: Good evening. Here is today, and what moves to tomorrow. Done today: Submit the form; Reviewed Ratios, Bayes, Fractions and others. Moves to tomorrow: Call Mum, with a Tomorrow button. How did today feel? Low, Okay, Good.",
        label: "In the evening: what got done, and what moves to tomorrow, one tap each. Tap how the day felt, and a low day makes tomorrow lighter.",
        status: "Works now",
      },
      {
        verb: "Helps you do your best.",
        img: "path",
        w: 760,
        h: 1129,
        fill: "mint",
        alt: "The app's Path screen toward GMAT Focus: Integers next: 38 concepts stand on it. Next, Integers, unlocks 38, with Open. Review, 10 cards, about 5 minutes, with Start. From where you are to where you're going: 1 learned, 15 ready to learn, 25 ahead.",
        label: "What you learn comes back just before you'd forget it, and Path says what to learn next and why.",
        status: "Works now",
      },
    ],
  },
  /** The small questions a day asks, and what Saekhi answers. Each line is the app's own behaviour (positioning, Works now / Building now). */
  small: {
    title: ["Small things, ", "decided."],
    sub: "Your day keeps asking small questions. Saekhi answers them from your own day, on your phone, so your head is free for the work. You keep the last word.",
    items: [
      { q: "What now?", a: "One thing next, and the reason why. The rest of the day gets a time around your classes and what's due.", status: "Works now" },
      { q: "Can I miss Physics?", a: "“Physics: 9 of 11 attended. You can miss 1 more class.” Once you've set the attendance your college needs.", status: "Works now" },
      { q: "When do I revise this?", a: "Just before you'd forget it, and further apart each time you remember it.", status: "Works now" },
      { q: "Didn't get to it?", a: "Later is one tap from the reminder, and in the evening what's left moves to tomorrow, a tap each. A quiet week loses nothing.", status: "Works now" },
      { q: "Remind me to call Mum at 6.", a: "A task at 6 pm, one tap to add. When it rings, answer Done or Later right from the notification.", status: "Works now" },
      { q: "I need an hour to focus.", a: "Tap Start on a study block and the phone goes quiet until it ends. Alarms, calls from starred contacts and a second call from the same person still get through.", status: "Works now" },
      { q: "What if I take the internship, weekdays 10 to 6?", a: "Your week, planned twice, and what would change, before you say yes.", status: "Works now" },
      { q: "When do I remind myself about the essay?", a: "You don't. A deadline usually rings twice: at 8 the evening before, and at 9 on the day.", status: "Building now" },
    ],
  },
  /** What the phone's own signals change in a day, all decided on the phone. Each row checked against the core and the Android code. */
  phone: {
    title: ["The thinking happens ", "on your phone."],
    sub: "Turn a signal on and Saekhi's own rules use it to shape your day, right there on the phone. Every one starts off.",
    nights: {
      full: { head: "After a full night", slept: "Slept 7 h 40 min" },
      short: { head: "After a short night", slept: "Slept 5 h 10 min" },
      /** One sample day, twice. `short` is what a short night changes: the walk's title and reason are the core's own (life.rs), the study keeps 60% (day.rs AFTER_SHORT_NIGHT). The lighter day's reason is not drawn on the block, so the row says only what changed. */
      rows: [
        { t: "7:00", title: "Gym", sub: "A hard session", k: "exercise", short: { title: "A walk", sub: "Instead of gym, after a short night" } },
        { t: "9:00", title: "Physics", sub: "Class", k: "class" },
        { t: "2:00", title: "Study DBMS", sub: "90 minutes", k: "study", short: { title: "Study DBMS", sub: "54 minutes, not 90" } },
        { t: "6:00", title: "Call Mum", sub: "You said it", k: "personal" },
      ],
      caption: "A sample day. After a night under six hours the day keeps 60% of its study, and quiet starts half an hour before your bedtime. Sleep is read from Health Connect, from a watch or an app that records it, once you turn Sleep on.",
    },
    rows: [
      { signal: "Sleep", reads: "When you woke and how long your sleep lasted, from Health Connect.", does: "After a night under six hours: a lighter day, a session you marked hard becomes a 20-minute walk, and quiet starts half an hour before your bedtime.", status: "Works now" },
      { signal: "Your nights", reads: "Your last two weeks of nights.", does: "Works out when you usually sleep, so nothing is planned then, and offers you the hours to keep.", status: "Works now" },
      { signal: "Steps", reads: "Today's total, from Health Connect.", does: "From 3 pm, under 2,000 steps so far, and the plan opens with a ten-minute walk.", status: "Works now" },
      { signal: "Workouts", reads: "When each workout ended, how long it lasted and what kind it was, from a watch or app that shares with Health Connect.", does: "One that matches your plan counts as that day's session. A walk to class never counts as the gym.", status: "Works now" },
      { signal: "Screen time", reads: "Today's total, and with a second switch, the few apps that took most of it.", does: "Over four hours, and ten minutes away from the screen comes first, naming the app that took a third of it or more.", status: "Works now" },
      { signal: "Your calendar", reads: "When each busy event starts and ends. Never where, or who is there.", does: "Saekhi plans nothing on top of a busy hour.", status: "Works now" },
      { signal: "No watch?", reads: "When you slept, as Google Play services works it out from the phone's movement and light.", does: "The same lighter day after a short night, without a watch.", status: "Building now" },
    ],
    notRead: "Not read at all: your heart rate, and where you are.",
    fine: "Each signal is read on your phone only after you turn it on, and Saekhi's own rules decide there what it changes. None of it is sent to Saekhi, and Saekhi's own AI never sees it. Turn one off and it stops. Building now: Your day, which would let an AI app you connect see what was decided, such as a lighter day.",
    plateAlt: PRIVACY_PLATE.alt,
    plateLabel: PRIVACY_PLATE.label,
  },
  tomorrow: {
    kick: "Your turn",
    title: ["What's on your mind ", "tomorrow?"],
    sub: "Type one thing at a time. The reader inside the Saekhi app finds the time in it and lays it on the line.",
    label: "One thing on your mind tomorrow",
    placeholder: "Call home at 9 pm",
    or: "Or try",
    tries: ["Pay the hostel fee by Friday", "Lab viva tomorrow at 11"],
    listLabel: "Your tomorrow, as Saekhi read it",
    head: "Tomorrow",
    empty: "Nothing yet. What you type lands here.",
    small: "This runs in your browser. Nothing you type is sent anywhere or kept.",
  },
  who: {
    kick: "Who it's for",
    title: ["Made for students. ", "Useful to anyone with a full day."],
    body: "Students first: it started with college students. It is useful to anyone with a full day, and on the first day it asks whether you study, work or both, and plans around the answer.",
    guide: { label: "Everything it does", count: "things in the beta today" },
    work: { label: "For engineers and managers", count: "roadmaps for your field" },
  },
  yours: {
    kick: "Yours",
    title: ["AI on your phone, ", "the cloud if you ask."],
    sub: "Saekhi reads the words in a screenshot, turns what you say into text and plans your day on the phone itself.",
    promises: [
      { title: "Your notes live on your phone.", body: "Saekhi works offline. No account needed." },
      { title: "What you share waits for you.", body: "Tap Keep to save it. A link is kept at once, words and all." },
      { title: "Every signal starts off.", body: "You turn each one on, and you can turn it off again." },
      { title: "No ads, analytics or tracking of ours.", body: "Google's ML Kit tells Google how it performs." },
    ],
  },
  faq: {
    kick: "Fair questions",
    title: "Fair questions.",
    qs: [
      { q: "Is it free?", a: "Yes, during the beta. Anything that changes later will be said clearly, before it changes." },
      { q: "Which phones?", a: "The beta runs on Android 13 or newer, on a 64-bit phone. Saekhi is coming to the Play Store and the App Store: join the waitlist with your email, and we'll write once when it's there." },
      {
        q: "Does it read my messages or my screen?",
        a: "Your screen, only when you hand it over: a screenshot, words you select or a screen you ask to keep. Selected words with a link in them are kept at once; the rest waits until you tap Keep. Your messages as they arrive: not in the beta yet. We're building Messages while you're busy, which reads them only if you turn it on. Then, during a class, the gym, a busy hour in your calendar, Study mode, a practice session or your sleep hours, and at no other time, Saekhi reads who wrote and what the notification shows. It stays on your phone, is never sent anywhere, and is shown to you afterwards for a day; tapping Done, or turning this off, deletes it. You can tap a reply to send one. With Tell them you're busy on, someone you picked who writes then gets a short reply, in your words if you wrote some, once each time you're busy, and never to a group.",
      },
      { q: "Is it a chatbot?", a: "No. There's nothing you have to prompt. Saekhi plans, reminds and brings things back on its own, at the times you choose. You can type what you need in Ask, and it offers the change for one tap." },
      { q: "Why not a calendar or a to-do app?", a: "Use them too. But they only hold what you type in. Saekhi takes things in as they arrive from any app, finds their dates and times, plans the day around your classes or meetings, and keeps today's plan in front of you." },
    ],
  },
  join: {
    title: ["Less on your mind. ", "More in it."],
    sub: "Free in the beta. Android 13 or newer. No account needed.",
    label: "Your email",
    placeholder: "you@example.com",
    button: "Join the waitlist",
    note: "We write once, when Saekhi is in the Play Store and the App Store. Nothing else.",
  },
};

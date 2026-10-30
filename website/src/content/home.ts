// Every word on the home page that is not a headline, in one place, so it can
// be checked against the `positioning` skill's allowed claims in one read.
// Live = in the beta today. Coming = being built; never a date.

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

export const STEPS: { n: string; title: string; what: string; screen: "catch" | "plan" | "keep" | "grow"; feats: Feat[] }[] = [
  {
    n: "01",
    title: "Catches it",
    what: "Whatever comes at you, kept in one tap.",
    screen: "catch",
    feats: [
      { text: "Share, select or screenshot anything in any app, scan a page, or just say it" },
      { text: "Saekhi finds the dates, times and places on its own, even in a screenshot" },
      { text: "“Remind me to call Mum at 6” becomes a task with a time" },
      { text: "Your timetable from a photo, and Google Classroom", coming: true },
      { text: "More read out of a screenshot: links, facts and what to do next", coming: true },
    ],
  },
  {
    n: "02",
    title: "Plans it",
    what: "One thing next, not forty.",
    screen: "plan",
    feats: [
      { text: "A plan for today, built around your time and what's due" },
      { text: "A morning brief at the time you choose" },
      { text: "Study mode, when you need the phone to go quiet" },
      { text: "When there's too much, Saekhi says what can wait", coming: true },
    ],
  },
  {
    n: "03",
    title: "Keeps up",
    what: "When the plan changes, you don't start over.",
    screen: "keep",
    feats: [
      { text: "Reminders that ring, answered Done or Later right from the notification" },
      { text: "The evening look-back carries what didn't get done to tomorrow" },
      { text: "Miss a week and nothing is lost, and nothing nags" },
      { text: "When one thing moves, Saekhi re-plans the rest of your day", coming: true },
    ],
  },
  {
    n: "04",
    title: "Then helps you do your best",
    what: "The room Saekhi makes is yours.",
    screen: "grow",
    feats: [
      { text: "What you learn comes back just before you'd forget it" },
      { text: "Roadmaps for exams, careers and the roles you interview for" },
      { text: "Ask your own notes, and the Atlas: a map of what you know" },
      { text: "The app that teaches each thing best, at the time you usually go", coming: true },
    ],
  },
];

export const DAY: { time: string; said: string; note: string; coming?: boolean; quote?: boolean }[] = [
  {
    time: "07:30",
    said: "Morning. The lab record is due at 5, and there's a quiz at 2.",
    note: "The morning brief, at the time you chose.",
    quote: true,
  },
  {
    time: "10:20",
    said: "The interview shortlist lands in the class group. You keep the screenshot.",
    note: "One tap to keep it. Saekhi finds the time and the room, and one more tap makes it a reminder.",
  },
  { time: "13:00", said: "Lab record, due at 5.", note: "A reminder that rings; Done or Later from the notification.", quote: true },
  {
    time: "15:10",
    said: "Your interview moved to 7. Quiz revision now fits at 5:30.",
    note: "When one thing moves, the rest of the day moves with it.",
    coming: true,
    quote: true,
  },
  { time: "17:30", said: "Study mode, one quiet hour.", note: "Your own Do Not Disturb, only when you tap Start." },
  {
    time: "22:30",
    said: "What got done, what moves to tomorrow. How was today?",
    note: "The evening look-back, and one tap for your mood.",
    quote: true,
  },
];

export const PROMISES = [
  {
    title: "Nothing is kept without your tap.",
    body: "Not a screenshot, not the clipboard, not a page. You see it, then you choose.",
  },
  {
    title: "Every signal starts off.",
    body: "Sleep, steps, screen time, which apps: each needs your yes, and each can be turned off again.",
  },
  { title: "Everything stays on your phone.", body: "Saekhi works offline. No analytics, no ads, no tracking." },
  { title: "No streaks, no guilt.", body: "Nothing counts how many days in a row. Miss a week and nothing is lost." },
  {
    title: "Saekhi can always say why.",
    body: "Every suggestion comes from your own record, and when something is out of reach, Saekhi says so plainly.",
  },
];

/**
 * Everything Saekhi does in the beta today, counted on the page. Each line is
 * built and checked against the guide and the ADRs (30 Oct 2026); nothing
 * here is Coming. Add a line when a feature ships, never before.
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
      "A home-screen widget with today in one line",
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

/**
 * What Saekhi says on its own, as a lock screen shows it. Each kind is one
 * the app sends today (ADR-0122, 0124, 0128, 0131, 0138), unless marked.
 */
export const NOTICES: { time: string; title: string; body: string; actions?: string[]; label: string; coming?: boolean }[] = [
  { time: "07:30", label: "Morning brief", title: "Good morning", body: "Review, about 10 minutes. The lab record is due at 5." },
  { time: "09:00", label: "Study block", title: "Time for Ratios", body: "About 25 minutes, then the quiz notes." },
  { time: "13:00", label: "A reminder you set", title: "Lab record, due at 5", body: "Hand it in at the lab.", actions: ["Done", "Later"] },
  { time: "16:10", label: "Before it slips", title: "Bayes' rule is fading", body: "Two minutes now keeps it." },
  { time: "17:30", label: "Study mode", title: "Quiet until 6:30", body: "Alarms and starred contacts still get through.", actions: ["End now"] },
  { time: "18:20", label: "Reminders by place", title: "At the campus market", body: "You noted: a notebook and a phone charger.", coming: true },
  { time: "22:30", label: "Evening look-back", title: "This evening", body: "Done: the lab record, the quiz. The notes move to tomorrow. How was today?" },
  { time: "Sun", label: "Your week", title: "Your week", body: "One quiet look back, once a week." },
];

export const COMING = [
  "Re-planning the day when one thing moves",
  "Reminders by place: reach the market, and see what you said you'd get there (only if you turn location on)",
  "Saying what can wait when there's too much",
  "Your timetable from a photo, and Google Classroom",
  "More read out of a screenshot: links, facts and what to do next",
  "A spending log, and many kinds of home-screen widget",
  "The right app to learn each thing, and a mock-interview tutor",
  "iPhone",
];

export const FAQ = [
  {
    q: "Can Saekhi do things for me?",
    a: "Some today, and more soon. Saekhi plans your day, rings at the right moment, keeps what you hand over and brings back what you learned. Re-planning when things move, and reading your timetable, are what I'm building next. When something is out of reach, like booking a cab or paying fees, Saekhi says so plainly.",
  },
  {
    q: "Is Saekhi a chatbot?",
    a: "No. There's nothing to prompt. Saekhi plans, reminds and brings things back at the times you choose, and you can ask your own notes whenever you want.",
  },
  {
    q: "Will Saekhi improve my grades?",
    a: "No app can promise you a grade, and Saekhi won't. What it does is build in the habits research ties to doing well: a time for everything you mean to do, study spread out instead of crammed, and your time kept in hand on the weeks you can't. The rest is you.",
  },
  { q: "Is Saekhi free?", a: "Yes, during the beta. Anything that changes later will be said clearly, before it changes." },
  {
    q: "Does Saekhi read my messages or my screen?",
    a: "No. Saekhi reads only what you hand over: a share, a selection, a screen you ask to keep. Nothing is saved until you tap Keep.",
  },
  {
    q: "Who is Saekhi for?",
    a: "Students first: it is built around a student's week of classes, deadlines, exams and placements. But nothing in it is only for students. Anyone whose days don't go to plan gets the same help, and young professionals are next, because the mess doesn't stop at the campus gate.",
  },
  {
    q: "Is Saekhi AI?",
    a: "Yes, and it runs on your phone. Saekhi reads the words in a screenshot, turns what you say into text, understands \u201cremind me to call Mum at 6\u201d, finds dates and places, plans your day and learns when to stay quiet, all without sending your things to a cloud. If you want an AI model to word its answers, you can add your own key. There is no chatbot to prompt: Saekhi does the work and speaks up when it helps.",
  },
  {
    q: "Why not a calendar or a to-do app?",
    a: "Use them too. But they only hold what you type in, and they don't move when your day does. Saekhi takes things in as they arrive from any app, finds their dates and times, and keeps today's plan in front of you. Re-planning the whole day when one thing moves is what I'm building next.",
  },
  { q: "Which phones?", a: "Android 13 or newer, on a 64-bit phone. iPhone is coming later." },
  { q: "How do you say Saekhi?", a: "SAY-khee: the founder's nickname." },
];

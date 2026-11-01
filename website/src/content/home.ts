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
      "Three home-screen widgets: today, your landscape, and one key to speak",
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

/** What we are building now, then what comes next (see badge.tsx). */
export const BUILDING = [
  "Saekhi Horizon, the AI in the cloud, off until you turn it on: answers in depth, a road from any goal in your own words, and a road that reshapes around your week",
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
    a: "Some today, and more soon. Saekhi plans your day, rings at the right moment, keeps what you hand over and brings back what you learned. Re-planning when things move, and reading your timetable, are what I'm building next. When something is out of reach, like booking a cab or paying fees, Saekhi says so plainly.",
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
    a: "Only what you turn on, one thing at a time: sleep, steps, screen time, which apps. Each is read on your phone to plan your day, never written down, and can be turned off again. Nothing on your screen is read unless you ask Saekhi to keep it.",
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
    a: "Yes: one AI on your phone that works today, and Saekhi Horizon, the AI in the cloud we're building now, for when you want it. The one on your phone reads the words in a screenshot, turns what you say into text, understands \u201cremind me to call Mum at 6\u201d, finds dates and places, and learns how fast you forget, without sending your things anywhere. Horizon will answer your questions in depth and reshape your road around your goal and your week. You can already add your own AI key. Either way an AI only suggests: Saekhi's engine decides what comes next, and tells you why.",
  },
  {
    q: "What will Saekhi Horizon see?",
    a: "Only what a question needs: a short brief about your road and your week, never your notes or what you kept unless you choose to send a passage. It is off until you turn it on, and off again whenever you like. Whether it costs anything will be said clearly before it is switched on.",
  },
  {
    q: "Why not a calendar or a to-do app?",
    a: "Use them too. But they only hold what you type in, and they don't move when your day does. Saekhi takes things in as they arrive from any app, finds their dates and times, and keeps today's plan in front of you. Re-planning the whole day when one thing moves is what I'm building next.",
  },
  { q: "Which phones?", a: "The beta runs on Android 13 or newer, on a 64-bit phone. Saekhi is coming to the Play Store and the App Store: join the waitlist, pick your phone, and we'll write once when it's there." },
  { q: "How do you say Saekhi?", a: "SAY-khee: the founder's nickname." },
];

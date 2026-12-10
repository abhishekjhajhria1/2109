// Every word on saekhi.com/work that is not generated, in one place, so it can
// be checked against the `positioning` skill in one read. The page answers the
// owner's ask of 19 Nov 2026 - "Make the website looks as if it's gold mine
// for engineers and managers" - with three things that are each true today:
// their working day and what Saekhi does about it, the roadmaps for their
// field (counted from content/ by scripts/roadmaps.mjs, never typed here), and
// how Saekhi is built. Works now = in the beta. Building now = built and not
// switched on. Next = planned. Never a date for the last two.

import { SHELVES } from "./roadmaps.gen";

export const ROADMAPS = SHELVES.flatMap((s) => s.paths);
export const ROADMAP_COUNT = ROADMAPS.length;
export const STEP_COUNT = ROADMAPS.reduce((n, p) => n + p.steps, 0);
export const CARD_COUNT = ROADMAPS.reduce((n, p) => n + p.cards, 0);
export const FOR_ENGINEERS = ROADMAPS.filter((p) => p.engineers).length;
export const FOR_MANAGERS = ROADMAPS.filter((p) => p.managers).length;

/**
 * What a working day costs a head, from the claims the `positioning` skill
 * allows (each with its source). They say the struggle is normal, never that
 * Saekhi treats anything, and never how many hours Saekhi saves: nothing has
 * measured that yet.
 */
export const LOAD: { value: string; label: string; source: string; href: string; site: string; answer: string }[] = [
  {
    value: "Nearly 1,200",
    label: "switches between apps a day, for people at work, and about four hours a week lost getting back on track.",
    source: "Murty, Dadlani & Das, Harvard Business Review, 2022: 137 workers at three Fortune 500 companies.",
    href: "https://hbr.org/2022/08/how-much-time-and-energy-do-we-waste-toggling-between-applications",
    site: "hbr.org",
    answer: "Saekhi takes in what arrives from any app, and keeps one plan.",
  },
  {
    value: "64%",
    label: "of everyday memory slips were forgetting to do something: the follow-up, the reply, the thing you said you'd send.",
    source: "Nied\u017awie\u0144ska et al., PLOS ONE, 2020: a week-long diary study of 152 adults.",
    href: "https://doi.org/10.1371/journal.pone.0239581",
    site: "doi.org",
    answer: "Saekhi gives what you said you'd do a time, and rings.",
  },
  {
    value: "About 4",
    label: "things are what a mind holds at once. A working day hands you far more than that before lunch.",
    source: "Cowan, Behavioral and Brain Sciences, 2001.",
    href: "https://doi.org/10.1017/S0140525X01003922",
    site: "doi.org",
    answer: "Saekhi holds the rest, so your head is free for the work.",
  },
];

/**
 * Things that slip in a working week, for the reader to tick (the owner,
 * 19 Nov 2026: "make viewer think how urgently they need it"). The urgency
 * comes from their own week, not from a story we tell; each slip names what
 * Saekhi does about it, and says whether that works now (EVERYTHING in
 * content/home.ts) or is still being built (BUILDING there). Only a slip
 * that works now counts toward what Saekhi "already handles" on the page.
 */
export const SLIPS: { id: string; slip: string; answer: string; feature: string; status: "Works now" | "Building now" }[] = [
  {
    id: "followup",
    slip: "A follow-up you meant to send didn't go.",
    answer: "Say \u201cremind me to send Priya the deck at 6\u201d. It becomes a task, rings at six, and takes Done or Later from the notification.",
    feature: "Reminders",
    status: "Works now",
  },
  {
    id: "waited",
    slip: "Someone waited on you while you were stuck in a meeting.",
    answer: "During a busy hour on your calendar, the people you picked hear your own \u201cin a meeting till 3:30\u201d, once. Afterwards: who wrote, about what, and replies one tap away.",
    feature: "Messages while you're busy",
    status: "Building now",
  },
  {
    id: "screenshot",
    slip: "A deadline lived in a screenshot, and you remembered it late.",
    answer: "Share the screenshot or PDF. Saekhi pulls out the dates, links, forms and numbers, each a tap or two from use.",
    feature: "Found in this",
    status: "Works now",
  },
  {
    id: "yes",
    slip: "You said yes to something, then found out what it cost your week.",
    answer: "Ask \u201cwhat if I start the vendor review, weekdays 2 hours a day?\u201d. Saekhi plans your week twice and says what changes, before you answer.",
    feature: "What if",
    status: "Works now",
  },
  {
    id: "toomuch",
    slip: "The day had more in it than the hours.",
    answer: "Today says what can wait, never what's due today, and offers a free time to bring each one back where the day has one.",
    feature: "What can wait",
    status: "Works now",
  },
  {
    id: "forgot",
    slip: "You read something worth keeping, and it was gone within days.",
    answer: "Keep it in one tap, turn it into cards, and Saekhi brings it back just before you'd forget it.",
    feature: "Spaced recall",
    status: "Works now",
  },
  {
    id: "fiveapps",
    slip: "You opened five apps just to work out what today was.",
    answer: "A morning brief at the time you choose: the first things in today's plan, each with its reason, and the next date in your notes.",
    feature: "Morning brief",
    status: "Works now",
  },
  {
    id: "where",
    slip: "You knew you'd written it down somewhere.",
    answer: "Ask what you kept. One search over notes, pages and highlights, answered on your phone with where each part came from.",
    feature: "Ask your notes",
    status: "Works now",
  },
  {
    id: "week",
    slip: "The week ended, and you couldn't say where it went.",
    answer: "A Sunday look back at your week, and a letter each month written from your own record.",
    feature: "Your week, your month",
    status: "Works now",
  },
];

/**
 * Each group of EVERYTHING (content/home.ts, the one inventory of what the
 * beta does), explained for a working person. The items under each come from
 * EVERYTHING itself, so the page and the count never disagree.
 */
export const EXPLAIN: Record<string, { lead: string; example?: string }> = {
  catch: {
    lead: "Things reach you from every app at once. Saekhi takes them in wherever they land, with one tap, so nothing depends on you remembering where you saw it.",
    example: "The release plan in the team group, the address in an email, the slide someone photographed.",
  },
  read: {
    lead: "Kept is not the same as handled. Saekhi reads what you hand it, on your phone, and finds what you would otherwise have to copy out by hand.",
    example: "\u201cReview moved to Thursday 4 pm, Room 2\u201d becomes a time and a place, one tap from your calendar.",
  },
  plan: {
    lead: "A list is not a day. Saekhi turns what's due, your calendar's busy hours and your own rules into a plan for today, with the reason for each thing in it.",
    example: "Before you take on more, it weighs the new thing against your week.",
  },
  remind: {
    lead: "A few notifications, each one useful, at the moment it matters. A kind you ignore stops coming.",
  },
  keep: {
    lead: "Days go sideways. Saekhi moves what didn't get done, takes changes said in a sentence, and keeps everything waiting on you in one place.",
  },
  remember: {
    lead: "A second brain you can ask. Your notes, kept pages and highlights in one search, answered with where each part came from.",
  },
  grow: {
    lead: "The other half of the job: getting better at it. Roadmaps for your field, cards from your own notes, and recall timed to just before you'd forget.",
  },
  life: {
    lead: "The things a full week pushes out first, kept in view without becoming another chore.",
  },
  yours: {
    lead: "It works offline, without an account, and nothing is read until you say so.",
  },
};

/** How Saekhi is built, for an engineer reading the page. Each line is the code today. */
export const BUILT: { title: string; body: string }[] = [
  {
    title: "One Rust core, every surface.",
    body: "The phone calls it through C, the browser extension runs it as WebAssembly. Every rule lives in the core, so the two always agree.",
  },
  {
    title: "An append-only log.",
    body: "Every fact is an op, never edited or deleted; a correction is a new op. Mastery, the graph and today's plan are computed from the log, so nothing derived can drift from it.",
  },
  {
    title: "The same answer on every device.",
    body: "The core keeps the clock out of replay and sorts with total keys: the same log gives the same plan anywhere.",
  },
  {
    title: "FSRS-6, then tuned to you.",
    body: "An open memory model brings each step back just before you'd forget it. After 200 of your own reviews it fits four numbers to you, and only if they beat the default.",
  },
  {
    title: "Consent is data.",
    body: "Every signal, from your calendar to your sleep, is off until you turn it on, and the yes is itself an op: auditable a year later, withdrawable any time.",
  },
  {
    title: "Offline, with nothing watching.",
    body: "No account needed, no analytics, no ads, no tracking. The AI that reads screenshots and speech runs on the phone.",
  },
];

/** Built and not switched on yet, said as such. */
export const BUILT_BUILDING = [
  "Your day in Claude, ChatGPT or any MCP app: what's left of today, the week and what's due, never a meeting's name.",
  "Saekhi Horizon, the AI in the cloud, off until you turn it on.",
];

/** Counted on the day, never copied from an earlier count. */
export const CORE_TESTS = { count: "1,409", on: "19 Nov 2026" };

/**
 * The two screens of the app hung on this page (Plate.tsx), each said only as
 * far as it works. The work day shows work hours and a meeting by its name
 * (ADR-0192, feat-work-day): built on 6 Dec 2026 but never run on a phone and
 * in no build that installs, and BUILDING in content/home.ts lists meeting
 * names, so that part is Building now. Planning around the calendar's busy
 * hours is in EVERYTHING (Works now). Roadmaps: app/lib/sheets/roadmaps.dart,
 * where "40 shared" is how many concepts a roadmap shares with what you follow.
 */
export const PLATES = {
  workday: {
    alt: "The app's Today for Thursday 10 December, headed Design review at 2., with Day and Week tabs. 9:00, At work until 6:00. 2:00, Design review, In your calendar, on a butter row. Needs you: From Saekhi, 1. Later today: 4:00, Busy, on a butter row. Then Edit Today.",
    live: "Thursday, planned around your calendar: nothing lands on a busy hour.",
    building: "Your hours at work, and each meeting by its name once you give a second yes.",
  },
  roadmaps: {
    alt: "The app's Roadmaps sheet: Adding one is an overlay, not a restart. Anything the two share is already done. Yours: GMAT Focus, Following. Exams: CAT Quant, 40 shared; GRE Quant, 40 shared.",
    label: "Following GMAT Focus, CAT Quant shares 40 concepts with it. Add a second roadmap and what the two share, you learn once.",
  },
};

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

export type Turn = {
  id: string;
  time: string;
  happens: string;
  without: string;
  /** How many more things this leaves you holding, without Saekhi. */
  held: number;
  with: string;
  feature: string;
};

/**
 * One Tuesday, played two ways. Every "with" line is a feature in the beta
 * today (docs/feature-ledger.md §2); the "without" lines are the same day
 * carried in your head. An example day, and said so on the page.
 */
export const TUESDAY: Turn[] = [
  {
    id: "morning",
    time: "08:45",
    happens: "Before the first meeting.",
    without: "Five apps open to work out what today even is.",
    held: 2,
    with: "The morning brief: what's due, what's waiting on you, and the one thing to do first.",
    feature: "Morning brief",
  },
  {
    id: "meeting",
    time: "10:00",
    happens: "The review runs until 11:30. Three people message.",
    without: "They wait, wonder, and write again. You owe three replies.",
    held: 3,
    with: "The people you picked hear \u201cIn a meeting till 11:30\u201d, once. Afterwards: who wrote, about what, and replies one tap away.",
    feature: "Messages while you're busy",
  },
  {
    id: "screenshot",
    time: "12:20",
    happens: "A screenshot of the release plan lands in the team group.",
    without: "It sits in your gallery. The date lives in your head, for now.",
    held: 1,
    with: "Shared to Saekhi: the deadline, the meeting link and the form pulled out, each one tap from a reminder.",
    feature: "Found in this",
  },
  {
    id: "ask",
    time: "14:05",
    happens: "\u201cCould you also take the vendor review? Two hours a day.\u201d",
    without: "You say yes, and find out on Thursday what it cost.",
    held: 1,
    with: "\u201cWhat if I start the vendor review, weekdays 2 hours a day?\u201d Your week, planned twice, and what changes, before you answer.",
    feature: "What if",
  },
  {
    id: "remind",
    time: "16:30",
    happens: "\u201cI'll send Priya the deck at six.\u201d",
    without: "You'll remember. Probably.",
    held: 1,
    with: "\u201cRemind me to send Priya the deck at 6\u201d becomes a task that rings at six. Done or Later, from the notification.",
    feature: "Reminders",
  },
  {
    id: "full",
    time: "18:10",
    happens: "Seven things left, and an evening that holds three.",
    without: "Everything feels urgent, so everything stays.",
    held: 2,
    with: "Today says what can wait, never what's due today, and offers a free time to bring each back.",
    feature: "What can wait",
  },
  {
    id: "learn",
    time: "21:00",
    happens: "The system design piece you read at lunch.",
    without: "Gone by Friday.",
    held: 1,
    with: "Kept in one tap, turned into cards, and brought back just before you'd forget it.",
    feature: "Spaced recall",
  },
  {
    id: "night",
    time: "22:30",
    happens: "The day ends.",
    without: "Tomorrow starts with whatever today dropped.",
    held: 0,
    with: "The evening look-back: what got done, what moves to tomorrow, one tap for how it felt.",
    feature: "Evening look-back",
  },
];

export const TUESDAY_HELD = TUESDAY.reduce((n, t) => n + t.held, 0);

/** The rest of a working day that the Tuesday does not show. */
export type Moment = { id: string; title: string; says?: string; body: string; state: "live" | "building" | "next" };
export const ALSO: Moment[] = [
  {
    id: "jobs",
    title: "Say it once, get a draft back.",
    says: "Schedule coffee with Max at 4",
    body: "Typed in Ask, it comes back as an event, or an email as a draft, for your own calendar or mail.",
    state: "live",
  },
  {
    id: "ask",
    title: "\u201cWhere did I write that?\u201d",
    body: "One search over your notes, kept pages and highlights, answered on your phone with the source of each part.",
    state: "live",
  },
  {
    id: "rules",
    title: "Your evenings, kept.",
    says: "Keep Sundays free",
    body: "Said once and kept with a tap: every plan after it places learning inside the rule, and Today says when a rule is why.",
    state: "live",
  },
  {
    id: "hours",
    title: "Work hours and meetings as blocks.",
    body: "Saekhi plans around your calendar's busy hours today. Working hours and meetings as their own blocks come next.",
    state: "next",
  },
];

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
    body: "Every signal, from your calendar to your messages, is off until you turn it on, and the yes is itself an op: auditable a year later, withdrawable any time.",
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

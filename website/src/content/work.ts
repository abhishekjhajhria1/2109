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

export type Moment = {
  id: string;
  when: string;
  title: string;
  says?: string;
  body: string;
  state: "live" | "building" | "next";
};

/** A working day, and what Saekhi does at each turn of it. */
export const DAY: Moment[] = [
  {
    id: "brief",
    when: "Before the first meeting",
    title: "The day, in one look.",
    body: "A morning brief at the time you choose: what's due, what's waiting on you, and the one thing to do first.",
    state: "live",
  },
  {
    id: "busy",
    when: "In a meeting",
    title: "The people who matter hear when you're free.",
    says: "In a meeting till 3:30, will call you after.",
    body: "During a busy hour on your calendar, the people you picked get your own sentence with the time you're free, once. Afterwards, Saekhi says who wrote and about what, with replies to send in a tap. Never a group, never a stranger, and a message's words never make Saekhi do anything on its own.",
    state: "live",
  },
  {
    id: "found",
    when: "A screenshot of the release plan",
    title: "The dates, links and numbers, pulled out.",
    body: "Share a screenshot or a PDF and Saekhi finds the deadlines, the meeting link, the form, the phone number and the fee, each one tap from a reminder, your calendar or a call. Read on your phone; login codes and card numbers are left out.",
    state: "live",
  },
  {
    id: "jobs",
    when: "Between two calls",
    title: "Say it once. Get a draft or an event back.",
    says: "Schedule coffee with Max at 4",
    body: "Type it in Ask and it comes back as an event, or an email as a draft, handed to your own calendar or mail. Say “move the report to tomorrow at 6” and the task moves, after one tap.",
    state: "live",
  },
  {
    id: "wait",
    when: "When the day won't fit",
    title: "What can wait, and why.",
    body: "When the tasks won't fit the time before bed, Today says which can wait, never anything due today, and offers to bring each back at a free time.",
    state: "live",
  },
  {
    id: "whatif",
    when: "Before you say yes",
    title: "A new commitment, weighed against your week.",
    says: "What if I start the side project, weekdays 2 hours a day?",
    body: "Saekhi plans the week twice, as it is and with the new thing in it, and says plainly what changes: the free time left, the time to learn, the gym. Nothing is written until you decide.",
    state: "live",
  },
  {
    id: "ask",
    when: "“Where did I write that?”",
    title: "Ask what you kept, with the source.",
    body: "One search over your notes, the pages you kept and your highlights, answered on your phone, with where each part of the answer came from.",
    state: "live",
  },
  {
    id: "rules",
    when: "Evenings and weekends",
    title: "Your own rules, kept.",
    says: "Keep Sundays free",
    body: "Say a rule once and keep it with a tap; every plan after it places learning inside it, and Today says when a rule is the reason.",
    state: "live",
  },
  {
    id: "hours",
    when: "Work hours and meetings",
    title: "Your working hours as part of the plan.",
    body: "Saekhi already plans around your calendar's busy hours. Work hours and meetings as their own blocks in your day come next.",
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

/*
 * The evening Saekhi plans, worked out in the browser for the home page's
 * "It plans around your life". These are the rules the real engine follows,
 * copied with their numbers from where they are decided - crates/core/src/
 * day.rs (ADR-0103), butler.rs (ADR-0138) and the signals (ADR-0141) - and
 * nothing more. The page says it is an illustration: the app's own plan is
 * computed on the phone, from the reader's own day.
 */

export type DayInputs = {
  /** How long the reader said they work, in their routine. */
  routine: 30 | 60 | 90;
  sleep: "full" | "short";
  screens: "light" | "heavy";
  steps: "moving" | "still";
  evening: "good" | "low";
  exam: "far" | "near";
};

export type Block = { at: string; minutes: number; title: string; sub: string; kind: "rest" | "walk" | "work" | "break" };

export type Plan = { blocks: Block[]; reasons: string[]; minutes: number; nudge: string; quiet: string };

/** What is waiting this evening, in the order the engine takes it. */
const WAITING = [
  { title: "Lab record", sub: "Due today", minutes: 20 },
  { title: "Reviews", sub: "14 cards", minutes: 20 },
  { title: "Ratios", sub: "Next to learn", minutes: 15 },
  { title: "Quiz notes", sub: "Due tomorrow", minutes: 20 },
];

const START = 18 * 60;

function clock(m: number) {
  return `${String(Math.floor(m / 60)).padStart(2, "0")}:${String(m % 60).padStart(2, "0")}`;
}

export function planDay(i: DayInputs): Plan {
  const reasons: string[] = [];
  let capacity: number = i.routine;
  // A night under six hours keeps 60% of the day (day.rs).
  if (i.sleep === "short") {
    capacity *= 0.6;
    reasons.push("You slept 5 hours, so tonight is lighter.");
  }
  // After a low evening the next day keeps 80% of itself, never stacked on a short night (day.rs).
  else if (i.evening === "low") {
    capacity *= 0.8;
    reasons.push("Yesterday felt low, so today is lighter.");
  }
  // Inside the last fortnight before an exam, 30% more (day.rs).
  if (i.exam === "near") {
    capacity *= 1.3;
    reasons.push("The exam is 10 days out, so a little more today.");
  }
  capacity = Math.round(capacity);

  const blocks: Block[] = [];
  let t = START;
  // Over four hours on screens: a ten-minute rest first, naming the app that
  // took a third of it. Otherwise, under 2,000 steps by 15:00: a walk.
  if (i.screens === "heavy") {
    blocks.push({ at: clock(t), minutes: 10, title: "A rest, away from screens", sub: "5 hours on screens, 2 of them in Instagram", kind: "rest" });
    t += 10;
  } else if (i.steps === "still") {
    blocks.push({ at: clock(t), minutes: 10, title: "A walk", sub: "1,200 steps so far today", kind: "walk" });
    t += 10;
  }

  let work = 0;
  let since = 0;
  for (const w of WAITING) {
    const left = capacity - work;
    if (left < 10) break;
    // Ten minutes off after fifty minutes of work (day.rs).
    if (since >= 50) {
      blocks.push({ at: clock(t), minutes: 10, title: "A break", sub: "Fifty minutes done", kind: "break" });
      t += 10;
      since = 0;
    }
    const m = Math.min(w.minutes, left);
    blocks.push({ at: clock(t), minutes: m, title: w.title, sub: w.sub, kind: "work" });
    t += m;
    work += m;
    since += m;
  }

  return {
    blocks,
    reasons,
    minutes: work,
    // Nudges come at the start the routine names - and nobody is nudged who never said when.
    nudge: "One nudge, at 18:00, when you said you'd start.",
    quiet: i.sleep === "short" ? "Quiet from 22:30 tonight, half an hour before bed, after a short night." : "Nothing planned or rung between 23:00 and 07:00.",
  };
}

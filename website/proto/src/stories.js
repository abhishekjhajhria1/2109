// What goes wrong on the island, and how Saekhi clears it (1 Dec 2026, the
// owner: "just show popping up problems in all the buildings (as per
// suspected user type) and then saekhi clearing them up").
//
// The page opens with a problem popping up over every building. Each problem
// belongs to one chapter - the thing Saekhi does that clears it - so as you
// scroll, Saekhi's light visits those buildings and their problems clear, one
// chapter at a time, until the island is calm. Which problems: a student's
// for a visitor on a campus network, work problems for an office network or a
// city full of offices, anyone's otherwise (/api/story, website/story.js). A
// refresh picks a different set from the same group.
//
// Chapters: 1 catches, 2 plans, 3 keeps up, 4 speaks up, 5 helps you improve,
// 6 stays yours (nothing to clear: it all stays on their phones). Every
// "cleared" line is something the beta does (src/content/home.ts).

const P = (was, now, ch) => ({ was, now, ch });

export const PROBLEMS = {
  student: {
    college: { who: "Riya, first year", list: [P("Lab moved to B-204", "Kept from the chat: B-204, 14:00", 1), P("Lab report due Thursday", "In the Wednesday 15:00 gap", 2), P("Lecture ran 40 min over", "The rest of her day moved", 3)] },
    home: { who: "Ananya, in the hostel", list: [P("Mess fee notice, a photo", "Read from it: 450, due Friday", 1), P("Call home at 9", "Reminder at 20:55", 4), P("Exam moved to Friday", "Revision rearranged", 3)] },
    office: { who: "Kabir, intern", list: [P("Interview moved to 16:00", "His afternoon moved with it", 3), P("Offer letter, a PDF", "Joining date read from it", 1)] },
    gym: { who: "Sana, on the team", list: [P("Three days without training", "Kept at 18:30, after class", 2), P("Forgot her kit again", "Reminded the night before", 4)] },
    cafe: { who: "Dev, part-time shifts", list: [P("Group project: when?", "From the chat: Saturday 11:00", 1), P("Shift ran two hours late", "Mock test moved to Sunday", 3)] },
    park: { who: "Arjun, preparing for CAT", list: [P("Quant slipping before CAT", "12 cards, just before he forgets", 5), P("Data structures fading", "Back on his path this week", 5)] }
  },
  work: {
    office: { who: "Kabir, product manager", list: [P("Deck feedback in a screenshot", "Kept as a task, with the note", 1), P("The 14:00 review ran late", "Team told: free at 16:00", 3), P("Four meetings, a deck due", "Deck in the 11:00 gap", 2)] },
    college: { who: "Neha, evening MBA", list: [P("Assignment due Sunday", "In Saturday's free morning", 2), P("Case notes slipping", "Back just before she forgets", 5)] },
    home: { who: "Rohan, sales lead", list: [P("Client voice note while driving", "Said out loud, kept with a time", 1), P("Follow up with Mehta", "Reminder at 16:00", 4)] },
    gym: { who: "Sana, new job", list: [P("Late meeting ate the gym", "Training moved to 7:00", 3), P("Skipping when days overflow", "Kept at 18:30", 2)] },
    cafe: { who: "Dev, freelancer", list: [P("Briefs on three apps", "One task, both notes", 1), P("Invoice not sent", "Reminder when the project closes", 4)] },
    park: { who: "Meera, team lead", list: [P("Learning slips every week", "Twenty minutes a day, on her path", 5), P("Offsite RSVP buried in email", "Read from it: Friday, 10:00", 1)] }
  },
  everyone: {
    home: { who: "Meera, nurse on shifts", list: [P("School circular, a photo", "Read from it: fee 450, Friday", 1), P("Shift ran two hours over", "Pickup moved, her sister told", 3), P("Pay the school fee", "Reminder at 18:00", 4)] },
    college: { who: "Riya, first year", list: [P("Lab moved to B-204", "Kept from the chat", 1), P("Report due Thursday", "In the Wednesday gap", 2)] },
    office: { who: "Kabir, manager", list: [P("Review ran an hour late", "What came after moved", 3), P("Deck due, no time", "In the 11:00 gap", 2)] },
    gym: { who: "Sana, trains at 6", list: [P("Training plan, a screenshot", "Days and times read from it", 1), P("Pack the kit", "Reminded the night before", 4)] },
    cafe: { who: "Dev, freelancer", list: [P("Deadline moved up a day", "His week rearranged", 3), P("Learning on the side", "Comes back before he forgets", 5)] },
    park: { who: "Arjun, preparing for CAT", list: [P("Mock dates in a PDF", "Dates read from the PDF", 1), P("Quant slipping", "12 cards before he forgets", 5)] }
  }
};

export const GROUP_NAME = { student: "a student's day", work: "a working day", everyone: "anyone's day" };

// One problem a building, spread across the chapters, then more until every chapter from 1 to 5 clears something.
function pickSet(group) {
  const set = [], blds = Object.keys(group).sort(() => Math.random() - 0.5), used = {};
  // each building's problem from the chapter used least so far, so every chapter clears one or two
  blds.forEach((b) => {
    const l = group[b].list.slice().sort(() => Math.random() - 0.5).sort((x, y) => (used[x.ch] || 0) - (used[y.ch] || 0));
    const p = l[0]; used[p.ch] = (used[p.ch] || 0) + 1; set.push(Object.assign({ b, who: group[b].who }, p));
  });
  for (let ch = 1; ch <= 5; ch++) {
    if (set.some((p) => p.ch === ch)) continue;
    const pool = []; blds.forEach((b) => group[b].list.forEach((p) => { if (p.ch === ch) pool.push(Object.assign({ b, who: group[b].who }, p)); }));
    if (pool.length) set.push(pool[Math.floor(Math.random() * pool.length)]);
  }
  return set;
}

// Which group: the visitor's choice if they made one, then the server's guess from the kind of network, then anyone.
export async function pickStory() {
  const q = new URLSearchParams(location.search).get("who");
  let who = q, why = q ? "chosen" : null;
  try { if (!who) { const s = localStorage.getItem("saekhi-story-who"); if (s) { who = s; why = "chosen"; } } } catch (e) {}
  if (!who) {
    try {
      const r = await fetch("/api/story", { cache: "no-store" });
      if (r.ok) { const j = await r.json(); if (j && PROBLEMS[j.who]) { who = j.who; why = j.why; } }
    } catch (e) {}
  }
  if (!PROBLEMS[who]) { who = "everyone"; why = why || "default"; }
  return { who, why, set: pickSet(PROBLEMS[who]) };
}
export function choose(who) { try { localStorage.setItem("saekhi-story-who", who); } catch (e) {} }

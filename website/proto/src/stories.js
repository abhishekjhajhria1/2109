// Who lives on the island, and whose day the page follows (1 Dec 2026, the
// owner: "in every building there's some one who's having trouble managing
// things and saekhi helps them ... each time a different when user refresh
// but user gets the one story as per users position").
//
// Everyone on the island starts the page with too much on their plate. As
// you scroll, Saekhi visits one building after another and each one calms.
// One of them is the story the page follows: a student's day for a visitor
// on a campus network, someone at work for an office network or a city full
// of offices, and anyone's day otherwise (pick: /api/story, see worker.js).
// A refresh picks a different story from the same group.
//
// Every help line is something the beta does (src/content/home.ts).

// The cast: one person per building, and what is wrong for them today.
export const CAST = {
  college: { name: "Riya", role: "first year, BTech", trouble: "Lab moved, heard late", calm: "Lab at B-204, 14:00", shirt: "#3d9df2", bag: "pack" },
  office: { name: "Kabir", role: "product manager", trouble: "4 meetings, a deck due", calm: "Deck in the 11:00 gap", shirt: "#f2eee6", bag: "brief" },
  gym: { name: "Sana", role: "new job, trains at 6", trouble: "Skips when days overflow", calm: "Gym kept at 18:30", shirt: "#1fbfa2", bag: "none" },
  cafe: { name: "Dev", role: "freelancer", trouble: "Clients on three apps", calm: "One list, one next", shirt: "#ff8661", bag: "none" },
  home: { name: "Meera", role: "nurse on shifts, two kids", trouble: "Fees, school, shifts", calm: "Fee reminder, Thu 18:00", shirt: "#f3c93f", bag: "none" },
  park: { name: "Arjun", role: "preparing for CAT", trouble: "Forgets what he learned", calm: "12 cards before he forgets", shirt: "#8fb38a", bag: "pack" }
};

// Each chapter of a story: what went wrong, what Saekhi did, the two labels
// over the building, and what the phone shows (screens in public/desk/screens).
const S = (who, role, place, intro, beats) => ({ who, role, place, intro, beats });
const B = (problem, help, tag, done, screen) => ({ problem, help, tag, done, screen });

export const STORIES = {
  student: [
    S("Riya", "first year, BTech", "college", "Riya is in her first year of BTech. Five subjects, two labs, a group chat that never stops.", [
      B("The lab moved to B-204. It was posted in a group chat she had muted.", "She shared it to Saekhi once. It went into her day with the room, and nothing else was kept.", "Lab moved to B-204", "Kept · from a share", "capture"),
      B("Lectures are fixed. A lab report is due Thursday, and the week is already full.", "Saekhi put the report in the gap between 15:00 and 16:00, and one thing is always next.", "Lab report due Thu", "In the 15:00 gap", "plan"),
      B("The professor ran forty minutes over.", "What came after moved. The gym went to tomorrow, not lost.", "Class ran 40 min late", "Gym moved to tomorrow", "todo"),
      B("She always leaves for the lab too late.", "A reminder at the right moment: leave now, it's a six minute walk. She answered it from the notification.", "Leave for B-204", "Answered: done", "today"),
      B("Data structures slip away a week after the class.", "Her roadmap brings back what she learned just before she'd forget it.", "Data structures", "Next on her path", "path"),
      B("She doesn't want her notes on someone's server.", "Everything stays on her phone, offline, with no account.", "Her notes", "On her phone only", "you")
    ]),
    S("Arjun", "preparing for CAT", "park", "Arjun is preparing for CAT while working evening shifts at the cafe.", [
      B("The mock test dates came as a PDF he never opened.", "Saekhi read the PDF on his phone and lifted out the dates.", "Mock dates in a PDF", "Dates lifted out", "capture"),
      B("Shifts are 16:00 to 21:00, and quant needs an hour a day.", "His shifts stay fixed. Quant goes in the morning gap.", "Quant, 1 h a day", "In the 8:00 gap", "plan"),
      B("His shift ran two hours late on a test day.", "The mock moved to Sunday, and his manager heard when he'd be free.", "Shift ran late", "Mock moved to Sunday", "todo"),
      B("He reviews at night, when he is too tired to.", "A brief at 7:30 instead, with twelve cards due.", "Review before bed", "Brief at 7:30", "today"),
      B("Data sufficiency never sticks.", "It comes back to him just before he'd forget it, a few cards at a time.", "Data sufficiency", "Next on his path", "path"),
      B("He studies in the metro, with no signal.", "It all works offline, and nothing leaves his phone.", "In the metro", "Works offline", "you")
    ]),
    S("Ananya", "exam week, BSc", "college", "Ananya has three exams this week and a timetable that keeps changing.", [
      B("The new timetable was a screenshot in a class group.", "She kept the screenshot. Saekhi read it and put each paper in her week.", "New timetable", "Read from a screenshot", "capture"),
      B("Three papers, two labs, and revision for all of it.", "The papers are fixed. Revision goes in the gaps, hardest subject first.", "3 papers this week", "Revision in the gaps", "plan"),
      B("Wednesday's paper moved to Friday.", "The week rearranged itself, and nothing she planned was lost.", "Paper moved to Fri", "Week rearranged", "todo"),
      B("She forgets to eat on exam days.", "A morning brief: two papers, one lab, lunch at 13:00.", "Morning brief", "2 papers, 1 lab", "today"),
      B("Organic chemistry is gone by the exam.", "It comes back on her path, just before she'd forget it.", "Organic chemistry", "Coming back on time", "path"),
      B("Her revision notes are hers.", "They stay on her phone, with no account and nothing sent.", "Revision notes", "On her phone only", "you")
    ])
  ],
  work: [
    S("Kabir", "product manager", "office", "Kabir is a product manager. Four meetings today, a deck due, and messages on every app.", [
      B("Feedback on the deck arrived as a screenshot of a chat.", "He shared it to Saekhi. It went into his day as a task, with the note.", "Deck feedback", "Kept · from a share", "capture"),
      B("Meetings at 9, 10, 14 and 16. The deck needs two hours.", "Meetings stay fixed. The deck goes in the 11:00 gap.", "Deck needs 2 h", "In the 11:00 gap", "plan"),
      B("The 14:00 review ran an hour late.", "What came after moved, and the people he picked heard when he'd be free.", "Review ran late", "Team told: free at 4", "todo"),
      B("He is always late for the client call.", "Leave now, it's ten minutes away. He answered it from the notification.", "Leave for the client", "Answered: on my way", "today"),
      B("He wants to get better at his job, but never has time.", "A roadmap for product managers, sized to his real weeks.", "PM roadmap", "20 min on the train", "path"),
      B("He keeps work notes off the company's servers.", "They stay on his phone, with no account.", "Work notes", "On his phone only", "you")
    ]),
    S("Neha", "software engineer, on call", "office", "Neha is a software engineer, on call this week.", [
      B("The on-call handover came in an email she skimmed.", "She kept it. The runbook and the dates went into her week.", "On-call handover", "Kept · from a share", "capture"),
      B("Standups are fixed. She needs two quiet hours to write code.", "Deep work goes in 10:00 to 12:00, and her calendar's busy hours are respected.", "2 h deep work", "Kept 10:00-12:00", "plan"),
      B("A production issue took her afternoon.", "Code review moved to tomorrow, and her team heard when she'd be free.", "Prod issue at 15:00", "Review moved, team told", "todo"),
      B("Standups start while she is mid-thought.", "A nudge five minutes before, and nothing else all morning.", "Standup in 5 min", "One nudge only", "today"),
      B("System design keeps slipping down her list.", "A roadmap for engineers: twenty minutes a day, what she learns comes back.", "System design", "Next on her path", "path"),
      B("Her notes mention work she can't put online.", "They stay on her phone, offline, with no account.", "Her notes", "On her phone only", "you")
    ]),
    S("Rohan", "sales lead", "office", "Rohan leads sales. Clients call, text and send voice notes all day.", [
      B("A client asked for a quote in a voice note while he was driving.", "He said it out loud to Saekhi. It became a task with a time.", "Quote for Mehta", "Said out loud, kept", "capture"),
      B("Three client calls, a forecast, and follow-ups he keeps losing.", "Calls stay fixed. Follow-ups go in the gaps between them.", "Follow-ups", "In the gaps", "plan"),
      B("The 12:00 call moved to 15:00.", "His afternoon rearranged, and the forecast moved to tomorrow morning.", "Call moved to 15:00", "Forecast to tomorrow", "todo"),
      B("He forgets follow-ups the moment a call ends.", "Follow up with Mehta at 16:00, answered from the notification.", "Follow up, 16:00", "Answered: done", "today"),
      B("He wants to negotiate better.", "What he notes after each call comes back before the next one.", "Negotiation notes", "Back before the call", "path"),
      B("His client notes are confidential.", "They stay on his phone, with no account.", "Client notes", "On his phone only", "you")
    ])
  ],
  everyone: [
    S("Meera", "nurse on shifts, two kids", "home", "Meera is a nurse on rotating shifts, with two kids in school.", [
      B("The school sent a circular as a photo: a fee, a date, a form.", "Saekhi read the photo on her phone and lifted out the amount and the date.", "School circular", "Fee 450, due Fri", "capture"),
      B("Shifts change every week. Groceries, pickups and bills fall through.", "Her shifts stay fixed. The rest goes in the gaps.", "Shift 7 to 15", "Groceries at 16:00", "plan"),
      B("Her shift ran two hours over.", "Pickup moved, and her sister heard when she'd be free.", "Shift ran over", "Sister told: free at 5", "todo"),
      B("The fee is due today and she's on a ward.", "Pay the school fee: one reminder at 18:00, answered from the notification.", "Pay the fee", "Answered: paid", "today"),
      B("She studies for an exam in bits of time between shifts.", "What she learns comes back just before she'd forget it.", "Exam study", "Comes back on time", "path"),
      B("Her family's details are private.", "They stay on her phone, with no account.", "Family details", "On her phone only", "you")
    ]),
    S("Dev", "freelancer", "cafe", "Dev is a freelancer. Clients reach him on three different apps.", [
      B("A brief arrived on one app, the changes on another.", "He shared both to Saekhi. One task, both notes.", "Two briefs, two apps", "One task", "capture"),
      B("Three projects, no fixed hours.", "Client calls stay fixed. Work goes in blocks, one thing always next.", "3 projects", "One thing next", "plan"),
      B("A client moved the deadline up a day.", "His week rearranged, and nothing else was dropped.", "Deadline moved up", "Week rearranged", "todo"),
      B("He invoices late and gets paid late.", "Send the invoice: a reminder when the project closes.", "Send the invoice", "Answered: sent", "today"),
      B("He wants to learn something new for his clients.", "What he learns comes back just before he'd forget it, twenty minutes at a time.", "Learning on the side", "20 min a day", "path"),
      B("Client files are not his to share.", "His notes stay on his phone, with no account.", "Client notes", "On his phone only", "you")
    ]),
    S("Sana", "new job, trains at 6", "gym", "Sana started a new job last month and wants to keep training.", [
      B("Her trainer sent the new plan as a screenshot.", "She kept it. Saekhi read the days and the times.", "New training plan", "Read from a screenshot", "capture"),
      B("Work 9 to 6, training four times a week.", "Work stays fixed. Training goes at 18:30, and her watch counts it.", "Train 4x a week", "Kept at 18:30", "plan"),
      B("A late meeting ate her evening.", "Training moved to the morning, not lost.", "Meeting ran late", "Training to 7:00", "todo"),
      B("She skips when she forgets her kit.", "Pack your kit: one reminder the night before.", "Pack your kit", "Answered: packed", "today"),
      B("She wants to learn the new job faster.", "What she learns comes back just before she'd forget it.", "New job, new skills", "Comes back on time", "path"),
      B("Her health data is hers.", "Workouts and notes stay on her phone, with no account.", "Health data", "On her phone only", "you")
    ])
  ]
};

export const GROUP_NAME = { student: "a student's day", work: "a day at work", everyone: "anyone's day" };

// Which story: the visitor's choice if they made one, then the server's guess
// from the kind of network (/api/story), then anyone. A refresh never shows
// the same story twice in a row.
export async function pickStory() {
  const q = new URLSearchParams(location.search).get("who");
  let who = q, why = q ? "chosen" : null;
  try { if (!who) { const s = localStorage.getItem("saekhi-story-who"); if (s) { who = s; why = "chosen"; } } } catch (e) {}
  if (!who) {
    try {
      const r = await fetch("/api/story", { cache: "no-store" });
      if (r.ok) { const j = await r.json(); if (j && STORIES[j.who]) { who = j.who; why = j.why; } }
    } catch (e) {}
  }
  if (!STORIES[who]) { who = "everyone"; why = why || "default"; }
  const list = STORIES[who];
  let last = null; try { last = localStorage.getItem("saekhi-story-last"); } catch (e) {}
  const pool = list.filter((s) => s.who !== last);
  const story = pool[Math.floor(Math.random() * pool.length)] || list[0];
  try { localStorage.setItem("saekhi-story-last", story.who); } catch (e) {}
  return { who, why, story };
}
export function choose(who) { try { localStorage.setItem("saekhi-story-who", who); } catch (e) {} }

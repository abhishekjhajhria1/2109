// The words of the home page film (dec-site-model-film, 4 Dec 2026): a scale
// model of a student's district on a black stone plinth, where the day's places
// ask one after another and Saekhi's line of lamp-gold light draws through the
// streets connecting them; then five full-size spaces in the hours of the day -
// the monsoon arcade (8:05), the noon court (12:40), the pergola street where
// the line forks (1:15), the book canyon (3:00), the night terrace (11:30).
// Every word the film says is here, in one place, so it can be read against the
// `positioning` skill and against EVERYTHING in home.ts in one sitting.
//
// The rules these words keep:
// - A card's `done` is something the beta does today. `from` names the line
//   of EVERYTHING (home.ts) it comes from, word for word, so a reader can
//   check it; a card whose line leaves EVERYTHING leaves the film. Nothing
//   here is Building now or Next: no re-planning the whole day.
// - `problem` is under six words, `done` under eight.
// - The site picks for the visitor (dec-site-no-chooser, 4 Dec 2026): a
//   student's day, or a working day when /api/story (story.js) sees a
//   company's own network. There is no chooser on the page.
// - A place in the model is a name and an hour, never a claim.
// - The people are illustrations, and the page says so (ILLUSTRATIONS).

export type Persona = "student" | "work";

/** Where a card is pinned in the film: the message and the screenshot on the
 *  arcade's wet floor (w1, w2), the report and the call home in the noon court
 *  (p0, p1), the piece the fork sets aside on the pergola street (p2), and the
 *  card back on the line in the book canyon (student) - a young woman's, so her
 *  card names a woman in every set. */
export type Anchor = "w1" | "w2" | "p0" | "p1" | "p2" | "student";

export type Card = {
  id: string;
  /** What landed on them, under six words. */
  problem: string;
  /** Who it is, said as an illustration. */
  who: string;
  /** Exactly what Saekhi did, under eight words. */
  done: string;
  /** The line of EVERYTHING in home.ts that `done` comes from. Not shown. */
  from: string;
};

export type Beat = { headline: string; line?: string };

/** A place in the model: its name and hour as the line reaches it; `min` is
 *  minutes after midnight, for marking the visitor's own hour (their clock). */
export type Place = { id: string; label: string; time: string; min: number };

export type FilmWords = {
  cards: Record<Anchor, Card>;
  places: Place[];
  s1: Required<Beat>;
  q: Beat;
  s2: Beat;
  s3: Required<Beat>;
  court: Required<Beat>;
  fork: Beat;
  s4: Required<Beat>;
  s5: Required<Beat>;
};

export const ANCHORS: Anchor[] = ["w1", "w2", "p0", "p1", "p2", "student"];

/** The chapters on the hour rail. */
export const RAIL = [
  { part: "m1", label: "The day" },
  { part: "a1", label: "8:05" },
  { part: "c1", label: "12:40" },
  { part: "f1", label: "1:15" },
  { part: "l1", label: "3:00" },
  { part: "n1", label: "11:30" },
];

export const ILLUSTRATIONS = "The people in the film are illustrations.";

const S2: Beat = { headline: "Saekhi carries it." };
const Q: Beat = { headline: "Every place wants something from you." };
const COURT = { headline: "One thing next, and the reason why.", line: "And every reminder answered Done or Later, right from the notification." };
const FORK: Beat = { headline: "What can wait, when the day won't fit.", line: "And never what's due today." };
const S5 = {
  headline: "Less on your mind. More in it.",
  line: "Join the waitlist with your email, and we write once, when Saekhi is in the stores.",
};

export const FILM: Record<Persona, FilmWords> = {
  student: {
    cards: {
      w1: {
        id: "student-w1",
        problem: "Lab moved, said in WhatsApp",
        who: "Riya, first year",
        done: "Shared once; the room and time found",
        from: "Finds the dates, times and places in what you keep",
      },
      w2: {
        id: "student-w2",
        problem: "Fee notice in a screenshot",
        who: "Ananya, in the hostel",
        done: "The fee and due date pulled out",
        from: "Pulls the deadlines, meeting links, forms, numbers and fees out of a screenshot or PDF, each one tap from use",
      },
      p0: {
        id: "student-p0",
        problem: "Report due tonight, not started",
        who: "Kabir, second year",
        done: "First in today's plan, with the reason",
        from: "One thing next, and the reason why",
      },
      p1: {
        id: "student-p1",
        problem: "Calling home, always forgotten",
        who: "A day like Sana's",
        done: "Rang at nine; Done from the notification",
        from: "Done or Later, right from the notification",
      },
      p2: {
        id: "student-p2",
        problem: "Too much for one evening",
        who: "Dev, final year",
        done: "Said what can wait, kept what's due",
        from: "What can wait, when the day won't fit, and never what's due today",
      },
      student: {
        id: "student-student",
        problem: "Quant slipping before CAT",
        who: "Ishita, preparing for CAT",
        done: "Cards back just before she'd forget",
        from: "What you learn comes back just before you'd forget it",
      },
    },
    places: [
      { id: "hostel", label: "Hostel", time: "6:40 am", min: 400 },
      { id: "chai", label: "Chai stall", time: "7:30 am", min: 450 },
      { id: "metro", label: "Metro", time: "8:05 am", min: 485 },
      { id: "college", label: "College", time: "9:30 am", min: 570 },
      { id: "canteen", label: "Canteen", time: "1:15 pm", min: 795 },
      { id: "library", label: "Library", time: "3:00 pm", min: 900 },
      { id: "coaching", label: "Coaching", time: "6:00 pm", min: 1080 },
      { id: "night", label: "Back home", time: "11:30 pm", min: 1410 },
    ],
    s1: {
      headline: "Your semester is too much to carry.",
      line: "Saekhi is a personal assistant on your phone, made for the week a student actually has.",
    },
    q: Q,
    s2: S2,
    s3: {
      headline: "From every app, into one day.",
      line: "Share the message from the class group and Saekhi finds the time, puts it in today's plan and rings at the time you said.",
    },
    court: COURT,
    fork: FORK,
    s4: {
      headline: "Do your best, and keep improving.",
      line: "Saekhi keeps your phone quiet for the block you planned, lays the road to your exam, and brings back what you learn just before you'd forget it.",
    },
    s5: S5,
  },

  work: {
    cards: {
      w1: {
        id: "work-w1",
        problem: "Deck feedback in a screenshot",
        who: "Kabir, product manager",
        done: "The deadline pulled out, one tap away",
        from: "Pulls the deadlines, meeting links, forms, numbers and fees out of a screenshot or PDF, each one tap from use",
      },
      w2: {
        id: "work-w2",
        problem: "Client voice note, while driving",
        who: "Rohan, sales lead",
        done: "Said aloud, written down, kept",
        from: "Say it, and it is written down",
      },
      p0: {
        id: "work-p0",
        problem: "Back-to-back meetings, messages piling",
        who: "Neha, analyst",
        done: "Her chosen few heard when she's free",
        from: "While you're busy, the people you pick hear when you're free, once each",
      },
      p1: {
        id: "work-p1",
        problem: "Follow-up with Mehta, forgotten",
        who: "A day like Dev's",
        done: "Rang at four; Later, in one tap",
        from: "Later, in one tap",
      },
      p2: {
        id: "work-p2",
        problem: "New project offered, week full",
        who: "Meera, team lead",
        done: "Weighed against her week before saying yes",
        from: "What if: a new commitment weighed against your week before you say yes",
      },
      student: {
        id: "work-student",
        problem: "SQL slipping, new data role",
        who: "Zoya, in her first job",
        done: "Back just before she'd forget it",
        from: "What you learn comes back just before you'd forget it",
      },
    },
    places: [
      { id: "hostel", label: "Home", time: "7:00 am", min: 420 },
      { id: "chai", label: "Chai stall", time: "8:00 am", min: 480 },
      { id: "metro", label: "Metro", time: "8:40 am", min: 520 },
      { id: "college", label: "Office", time: "9:30 am", min: 570 },
      { id: "canteen", label: "Canteen", time: "1:15 pm", min: 795 },
      { id: "library", label: "Meeting rooms", time: "3:00 pm", min: 900 },
      { id: "coaching", label: "Evening class", time: "7:00 pm", min: 1140 },
      { id: "night", label: "Back home", time: "11:30 pm", min: 1410 },
    ],
    s1: {
      headline: "Your sprint is too much to carry.",
      line: "Saekhi is a personal assistant on your phone, for a working day that never stays the way it started.",
    },
    q: Q,
    s2: S2,
    s3: {
      headline: "From every app, into one day.",
      line: "Share the email or the screenshot, or just say it, and Saekhi finds the time, puts it in today's plan and rings at the time you said.",
    },
    court: COURT,
    fork: FORK,
    s4: {
      headline: "Do your best, and keep improving.",
      line: "Saekhi keeps your phone quiet for the block you planned, lays the road to the role you want, and brings back what you learn just before you'd forget it.",
    },
    s5: S5,
  },
};

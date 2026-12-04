// The words of the home page film (dec-site-masterpiece-film, 4 Dec 2026): a
// white twisting tower at blue hour, then a white atrium where Saekhi, a soft
// warm-white light, settles people's problems. Every word the film says is
// here, in one place, so it can be read against the `positioning` skill and
// against EVERYTHING in home.ts in one sitting.
//
// The rules these words keep:
// - A card's `done` is something the beta does today. `from` names the line
//   of EVERYTHING (home.ts) it comes from, word for word, so a reader can
//   check it; a card whose line leaves EVERYTHING leaves the film. Nothing
//   here is Building now or Next: no re-planning the whole day.
// - `problem` is under six words, `done` under eight.
// - The site picks for the visitor (dec-site-no-chooser, 4 Dec 2026): a
//   student's day, or a working day when /api/story (story.js) sees a
//   company's own network. There is no chooser on the page; the `everyone`
//   set is no longer shown and goes when the film's words are rewritten.
// - The people are illustrations, and the page says so (ILLUSTRATIONS).

export type Persona = "student" | "work" | "everyone";

/** Where a card is pinned in the film: two lit windows of the tower in the
 *  opening (w1, w2), three people on balconies in the atrium, cleared in this
 *  order as Saekhi's light passes (p0, p1, p2), and one person at a table
 *  whose problems settle (student) - a young woman in the film, so her card
 *  names a woman in every set. */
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

export type FilmWords = {
  cards: Record<Anchor, Card>;
  s1: Required<Beat>;
  s2: Beat;
  s3: Required<Beat>;
  s4: Required<Beat>;
  s5: Required<Beat>;
};

export const ANCHORS: Anchor[] = ["w1", "w2", "p0", "p1", "p2", "student"];

export const ILLUSTRATIONS = "The people in the film are illustrations.";

const S2: Beat = { headline: "Saekhi carries it." };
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
    s1: {
      headline: "Your semester is too much to carry.",
      line: "Saekhi is a personal assistant on your phone, made for the week a student actually has.",
    },
    s2: S2,
    s3: {
      headline: "From every app, into one day.",
      line: "Share the message from the class group and Saekhi finds the time, puts it in today's plan and rings at the time you said.",
    },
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
        from: "While you're busy, the people you pick hear when you're free, once",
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
    s1: {
      headline: "Your sprint is too much to carry.",
      line: "Saekhi is a personal assistant on your phone, for a working day that never stays the way it started.",
    },
    s2: S2,
    s3: {
      headline: "From every app, into one day.",
      line: "Share the email, the screenshot or the voice note and Saekhi finds the time, puts it in today's plan and rings at the time you said.",
    },
    s4: {
      headline: "Do your best, and keep improving.",
      line: "Saekhi keeps your phone quiet for the block you planned, lays the road to the role you want, and brings back what you learn just before you'd forget it.",
    },
    s5: S5,
  },

  everyone: {
    cards: {
      w1: {
        id: "everyone-w1",
        problem: "School circular in a screenshot",
        who: "Meera, a parent",
        done: "The fee and due date pulled out",
        from: "Pulls the deadlines, meeting links, forms, numbers and fees out of a screenshot or PDF, each one tap from use",
      },
      w2: {
        id: "everyone-w2",
        problem: "Dentist date lost in chat",
        who: "Sana, freelance designer",
        done: "Sent to the calendar in one tap",
        from: "Dates go to your calendar in one tap",
      },
      p0: {
        id: "everyone-p0",
        problem: "Money gone, no idea where",
        who: "Rohan, runs a shop",
        done: "Each spend said, then one tap",
        from: "A spending log: say “spent 120 on lunch” and tap",
      },
      p1: {
        id: "everyone-p1",
        problem: "Shift ran two hours over",
        who: "A day like Asha's",
        done: "What didn't get done moved to tomorrow",
        from: "What didn't get done moves to tomorrow",
      },
      p2: {
        id: "everyone-p2",
        problem: "Call Mum, again forgotten",
        who: "Dev, new in the city",
        done: "Said once; a task at 6 pm",
        from: "“Remind me to call Mum at 6” becomes a task at 6 pm",
      },
      student: {
        id: "everyone-student",
        problem: "Night-class notes keep slipping",
        who: "Nisha, learning on the side",
        done: "Cards from his notes, back on time",
        from: "Cards made from your notes, linked back to them",
      },
    },
    s1: {
      headline: "Your week is too much to carry.",
      line: "Saekhi is a personal assistant on your phone, for anyone with a full day.",
    },
    s2: S2,
    s3: {
      headline: "From every app, into one day.",
      line: "Share the photo, the chat or the note and Saekhi finds the time, puts it in today's plan and rings at the time you said.",
    },
    s4: {
      headline: "Do your best, and keep improving.",
      line: "Saekhi sizes your goals to your real weeks, checks in once a week, and brings back what you learn just before you'd forget it.",
    },
    s5: S5,
  },
};

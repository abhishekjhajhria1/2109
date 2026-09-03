// A brain, without the brain.
//
// These payloads are exactly the shapes `crates/wasm/src/lib.rs` serialises —
// TodayDto, ItemDto, NodeDto, DueCardDto — so popup.js cannot tell the
// difference. The scheduler is not here: intervals are the ones FSRS-6 actually
// produced for these histories, copied from a run rather than invented, but
// nothing recomputes when you grade. What is real is every line of interface
// code between the message and the pixels.

const DAY = 86400000;

const CONCEPTS = [
  ["quant/probability/bayes-theorem", "cooling", 0.62],
  ["verbal/grammar/misplaced-modifiers", "cooling", 0.84],
  ["quant/arithmetic/compound-interest", "mastered", 0.93],
  ["quant/combinatorics/permutations", "encoded", 0.88],
  ["quant/arithmetic/ratio-proportion", "mastered", 0.96],
  ["quant/probability/conditional-probability", "unlit", 1],
  ["quant/statistics/standard-deviation", "seen", 1],
  ["quant/probability/sample-space", "mastered", 0.97],
  ["quant/probability/independence", "encoded", 0.91],
  ["verbal/reading/assumption-questions", "encoded", 0.9],
];

/** The rest of the sky, so the map has something to be. */
function scatter() {
  const nodes = CONCEPTS.map(([id, state, recall]) => ({ id, state, recall }));
  const mix = ["mastered", "encoded", "seen", "unlit", "unlit", "cooling"];
  for (let i = 0; i < 48; i++) {
    const state = mix[(i * 7 + 3) % mix.length];
    nodes.push({
      id: `syllabus/topic-${i}`,
      state,
      recall: state === "cooling" ? 0.7 + (i % 9) / 60 : 0.9 + (i % 7) / 100,
    });
  }
  return nodes;
}

let nodes = scatter();

const QUESTIONS = [
  ["quant/probability/bayes-theorem",
   "A test is 99% accurate. The condition affects 1 in 10 000. A result comes back positive — what is the chance it is real?",
   "About 1%. Of 10 000 people, one true case is caught and ninety-nine healthy people are told they have it. The base rate swamps the accuracy.",
   0.58, 3, [1.2, 4.1, 12.4, 31.0]],
  ["verbal/grammar/misplaced-modifiers",
   "Why is “Walking to class, the rain soaked my notes” wrong?",
   "The opening phrase has no subject to attach to, so grammatically the rain is doing the walking. Give the clause an owner: “Walking to class, I watched the rain soak my notes.”",
   0.64, 1, [1.0, 2.3, 6.1, 15.2]],
  ["quant/arithmetic/compound-interest",
   "Why does doubling time barely move once the rate is already high?",
   "Doubling time is ln 2 / r — a reciprocal. Going from 2% to 4% halves it; going from 20% to 22% barely touches it.",
   0.79, 0, [1.0, 3.4, 9.2, 22.6]],
  ["quant/combinatorics/permutations",
   "When do you use nPr rather than nCr?",
   "When order matters. nPr counts arrangements, nCr counts selections — nPr = nCr × r!, which is the same choices with every ordering of each one.",
   0.83, 0, [1.0, 4.8, 14.0, 35.5]],
  ["quant/arithmetic/ratio-proportion",
   "a : b = 3 : 4 and b : c = 6 : 5. What is a : c?",
   "9 : 10. Scale so b matches: a : b = 9 : 12 and b : c = 12 : 10.",
   0.86, 0, [1.1, 6.2, 18.7, 46.0]],
  ["quant/probability/independence",
   "Two events have P(A) = 0.4 and P(B) = 0.5, and P(A and B) = 0.2. Independent?",
   "Yes. 0.4 × 0.5 = 0.2, which is exactly P(A and B) — that equality is the definition, not a consequence of it.",
   0.87, 0, [1.0, 3.9, 11.1, 27.4]],
  ["verbal/reading/assumption-questions",
   "What makes something a necessary assumption rather than a sufficient one?",
   "Negate it. If the argument collapses when the statement is false, it was necessary. A sufficient assumption would prove the conclusion on its own, which is a stronger claim.",
   0.88, 0, [1.0, 3.1, 8.8, 21.0]],
  ["quant/statistics/standard-deviation",
   "Two sets have the same mean. One has a larger standard deviation. What does that tell you?",
   "Its values sit further from the mean on average — the same centre, more spread. It says nothing about which set contains the largest single value.",
   0.885, 0, [1.0, 2.8, 7.4, 18.1]],
];

function queue() {
  return QUESTIONS.map(([concept, prompt, answer, recall, lapses, intervals], i) => ({
    card: `card-${i + 1}`,
    concept,
    prompt,
    answer,
    recall,
    lapses,
    schedule: [1, 2, 3, 4].map((grade, g) => ({
      grade,
      intervalDays: intervals[g],
      stability: intervals[g] * 1.04,
    })),
  }));
}

let due = queue();

let inbox = [
  { id: "cap-1", title: "Base rates and why we ignore them", url: "https://example.test/base-rates",
    kind: "article", minutes: 8, highlights: 2, saved_at: Date.now() - 2 * DAY },
  { id: "cap-2", title: "Permutations, visually", url: "https://example.test/permutations",
    kind: "video", minutes: 14, highlights: 0, saved_at: Date.now() - 3 * DAY },
  { id: "cap-3", title: "“the modifier must touch what it modifies”", url: "https://example.test/modifiers",
    kind: "selection", minutes: 1, highlights: 0, saved_at: Date.now() - 4 * DAY },
  { id: "cap-4", title: "CAT 2024 quant, solved", url: "https://example.test/cat-2024",
    kind: "pdf", minutes: 62, highlights: 0, saved_at: Date.now() - 6 * DAY },
  { id: "cap-5", title: "A short history of the normal distribution", url: "https://example.test/normal",
    kind: "article", minutes: 11, highlights: 1, saved_at: Date.now() - 9 * DAY },
];

function census() {
  const counts = {};
  for (const node of nodes) counts[node.state] = (counts[node.state] ?? 0) + 1;
  return counts;
}

function today() {
  const slipping = nodes.filter((n) => n.state === "cooling").length;
  return {
    due_cards: due.length,
    due_minutes: Math.max(1, Math.ceil((due.length * 30) / 60)),
    inbox_count: inbox.length,
    inbox_minutes: inbox.reduce((sum, item) => sum + (item.minutes ?? 0), 0),
    slipping,
    next_to_learn: [
      "quant/probability/conditional-probability",
      "quant/statistics/standard-deviation",
      "verbal/reading/inference-questions",
    ],
    census: census(),
    offer: "prerequisite_diagnosis",
    concepts_known: nodes.filter((n) => n.state !== "unlit").length,
    mastered: nodes.filter((n) => n.state === "mastered").length / nodes.length,
  };
}

/**
 * Grading, as the projection would do it.
 *
 * Not the real scheduler — but the state transition is the one `Knowledge`
 * makes: a recalled concept warms, and it only reaches mastered once it has
 * been recalled more than once. Enough for the close screen to be telling the
 * truth about its own fixture.
 */
function grade(cardId, value) {
  const card = due.find((c) => c.card === cardId);
  if (!card) return;

  const node = nodes.find((n) => n.id === card.concept);
  if (node) {
    if (value === 1) {
      node.state = "cooling";
      node.recall = 0.55;
    } else if (value === 2) {
      node.state = node.state === "unlit" || node.state === "seen" ? "encoded" : node.state;
      node.recall = 0.93;
    } else {
      node.state = node.state === "cooling" || node.state === "encoded" ? "mastered" : node.state;
      node.recall = value === 4 ? 0.99 : 0.97;
    }
  }

  due = due.filter((c) => c.card !== cardId);
}

/**
 * The theme switch, made to look like the operating system.
 *
 * popup.js already listens for `prefers-color-scheme` changing and redraws the
 * canvas when it does — an OS that flips at sunset while a popup is open would
 * otherwise leave the sky painted in yesterday's ink. Standing in front of that
 * listener is how this page gets both themes out of one running instance,
 * rather than adding a preview-only hook to shipped code.
 */
const realMatchMedia = window.matchMedia.bind(window);
const darkListeners = new Set();
let darkNow = realMatchMedia("(prefers-color-scheme: dark)").matches;

window.matchMedia = (query) => {
  if (!/prefers-color-scheme:\s*dark/.test(query)) return realMatchMedia(query);
  return {
    media: query,
    get matches() {
      return darkNow;
    },
    addEventListener: (_type, fn) => darkListeners.add(fn),
    removeEventListener: (_type, fn) => darkListeners.delete(fn),
    addListener: (fn) => darkListeners.add(fn),
    removeListener: (fn) => darkListeners.delete(fn),
    dispatchEvent: () => true,
    onchange: null,
  };
};

window.__setDark = (value) => {
  if (darkNow === value) return;
  darkNow = value;
  for (const fn of darkListeners) fn({ matches: value, media: "(prefers-color-scheme: dark)" });
};

// The one seam. Everything above answers it; everything below it is shipped code.
window.chrome = {
  runtime: {
    sendMessage(message) {
      switch (message?.cmd) {
        case "today":
          return Promise.resolve(today());
        case "inbox":
          return Promise.resolve(inbox.map((item) => ({ ...item })));
        case "mapNodes":
          return Promise.resolve(nodes.map((node) => ({ ...node })));
        case "dueCards":
          return Promise.resolve(due.map((card) => ({ ...card })));
        case "grade":
          grade(message.card, message.grade);
          return Promise.resolve({ ok: true });
        case "triage":
          inbox = inbox.filter((item) => item.id !== message.capture);
          return Promise.resolve({ ok: true });
        default:
          return Promise.resolve({ error: `unknown command ${message?.cmd}` });
      }
    },
  },
  tabs: {
    query: () => Promise.resolve([{ id: 1, url: "https://example.test/base-rates" }]),
    create: ({ url }) => {
      window.open(url, "_blank", "noopener");
      return Promise.resolve({});
    },
    sendMessage: () =>
      Promise.reject(new Error("Saving needs a real page. Load the extension to try it.")),
  },
};

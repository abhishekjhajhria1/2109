import { whenChoices } from "./lib/when.js";
import { hashToUnit, paintScene, readScene, toHex } from "./lib/scene.js";
// The popup. Renders what the service worker knows; decides nothing itself.
//
// Everything shown here comes from one `today` call, one `inbox` call and one
// `mapNodes` call. Each crossing of the WASM boundary costs a serialisation and
// the popup opens on a keystroke, so the boundary is designed around whole
// screens rather than individual fields.
//
// No colour is chosen here. Every value comes from a CSS custom property, so
// the palette lives in exactly one file and the canvas cannot drift from the
// DOM. See the header of popup.css for the rule.

/** Warmest first — the order the eye should read them in. */
const TEMPERATURES = ["mastered", "encoded", "seen", "cooling", "unlit"];

// **The phone's words, exactly** - the glossary's five temperatures. The popup
// said "learned", "slipping" and "untouched" until 24 Sep 2026, which made one
// learner two vocabularies depending on which device they were looking at.
const TEMPERATURE_WORDS = {
  mastered: "mastered",
  encoded: "encoded",
  seen: "seen",
  cooling: "cooling",
  unlit: "unlit",
};

/** A temperature's word, capitalised, for the start of a subline. */
const wordFor = (state) => {
  const word = TEMPERATURE_WORDS[state] ?? state;
  return word.charAt(0).toUpperCase() + word.slice(1);
};

const OFFERS = {
  highlighting: ["Mark what matters", "You have saved a few things. You can start marking the parts worth keeping."],
  flashcards: ["Turn marks into questions", "The parts you highlighted can become questions you actually remember."],
  review_queue: ["Your review queue", "You reviewed your first card. There is a queue ready when you are."],
  map: ["See the shape of it", "Enough concepts to draw. Your map is ready."],
  roadmap_lens: ["Order by what is next", "The map can arrange itself by what to learn next."],
  prerequisite_diagnosis: ["Look underneath", "You keep missing the same card. Something beneath it may be missing."],
  decay_view: ["What is slipping", "Something you learned is starting to fade. You can see exactly what."],
  triage_tools: ["Faster ways through", "Your inbox is filling up. There are quicker ways to clear it."],
  watch_queue: ["A queue for video", "You have been saving video. It can have a queue of its own."],
  linking: ["Connect your notes", "You wrote a note. Notes can point at each other."],
  suggested_links: ["Notes that belong together", "Some of your notes look like they are about the same thing."],
  progress_over_time: ["A month of history", "There is enough history now to show what changed."],
  subject_filters: ["One subject at a time", "Two subjects going at once. You can narrow to one."],
  free_recall: ["Something harder", "You have been consistent. Ready for more than flashcards?"],
  overlap_view: ["What the exams share", "Your second exam shares a lot with your first."],
};

const $ = (id) => document.getElementById(id);
const plural = (n, one, many) => `${n} ${n === 1 ? one : many}`;

function ask(cmd, extra = {}) {
  return chrome.runtime.sendMessage({ cmd, ...extra });
}

function fault(message) {
  const el = $("fault");
  el.textContent = message;
  el.hidden = false;
}

/** Reads a token, so the canvas and the DOM can never disagree about colour. */
const styles = () => getComputedStyle(document.documentElement);
const token = (name) => styles().getPropertyValue(name).trim();

// ---- small pieces ----

const SVG_NS = "http://www.w3.org/2000/svg";

/**
 * Glyphs, as stroke shapes on a 24-unit grid.
 *
 * Drawn rather than fetched: an icon font would not load (MV3 blocks remote
 * fonts) and an image file per icon would need eight round trips and eight
 * entries in the manifest. These are a line or two each.
 *
 * Held as data rather than as markup strings, so they are built with
 * `createElementNS` and this file contains no `innerHTML` at all. The glyphs
 * are our own literals today, but a list of shapes cannot turn into an
 * injection the way a template string can once someone derives one from a
 * saved item.
 */
const GLYPHS = {
  review: [
    ["rect", { x: 3.5, y: 5.5, width: 17, height: 13, rx: 2.5 }],
    ["path", { d: "M3.5 10h17" }],
  ],
  slipping: [["path", { d: "M12 5.5v10" }], ["path", { d: "M7.8 11.8 12 16l4.2-4.2" }]],
  saved: [["path", { d: "M6.5 4.5h11v15l-5.5-4-5.5 4z" }]],
  concept: [["circle", { cx: 12, cy: 12, r: 6.2 }]],
  article: [["path", { d: "M6 3.5h7.5L18 8v12.5H6z" }], ["path", { d: "M13.5 3.5V8H18" }]],
  video: [["path", { d: "M8.5 5.5v13l10.5-6.5z" }]],
  pdf: [["path", { d: "M6 3.5h7.5L18 8v12.5H6z" }], ["path", { d: "M9 15h6" }]],
  selection: [
    ["path", { d: "M6 8h12" }],
    ["path", { d: "M6 12h12" }],
    ["path", { d: "M6 16h7" }],
  ],
  bookmark: [["path", { d: "M6.5 4.5h11v15l-5.5-4-5.5 4z" }]],
  chevron: [["path", { d: "m1.5 1.5 5 5.5-5 5.5" }]],
  arrow: [["path", { d: "M4 12h15" }], ["path", { d: "M14 7.5 18.5 12 14 16.5" }]],
  later: [["circle", { cx: 12, cy: 12, r: 7.2 }], ["path", { d: "M12 8v4.3l2.8 1.7" }]],
  done: [["path", { d: "M5.5 12.5 10 17l8.5-9" }]],
  // A bell, not a second clock: `later` is already a clock and means "move this
  // down the queue". Asking to be brought back is a different promise.
  remind: [
    ["path", { d: "M7 10.5a5 5 0 0 1 10 0c0 4 1.5 5.5 1.5 5.5h-13S7 14.5 7 10.5z" }],
    ["path", { d: "M10.3 19a2 2 0 0 0 3.4 0" }],
  ],
  remindOff: [
    ["path", { d: "M7 10.5a5 5 0 0 1 10 0c0 4 1.5 5.5 1.5 5.5h-13S7 14.5 7 10.5z" }],
    ["path", { d: "M4.5 4.5 19.5 19.5" }],
  ],
};

// ---- the renderers, which were in the wrong file ----
//
// Every function below was sitting in `lib/when.js`, unexported, while this
// file called all of them. So `row`, `pip`, `chevron`, `svgOf`, `KIND_GLYPHS`,
// `conceptName`, `triageButton`, `formatMinutes`, `census` and `renderToday`
// were **undefined at runtime** here, and the popup threw a `ReferenceError`
// on its first render - the library, the companion plan and the whole Today
// pane included.
//
// Nothing caught it. `wiring.cjs` compares the manifest against the markup and
// never executes a line; no harness loaded this file at all until `popup.cjs`
// was written on 20 Sep 2026, which does, and which is what found it.
//
// The two halves were each other's missing pieces: `when.js` held the
// functions and referenced `SVG_NS` and `GLYPHS`, which are defined here;
// this file held the constants and called the functions. Put back together on
// the side that has the constants.

/** Builds an `<svg>` from a shape list. */
function svgOf(shapes, viewBox = "0 0 24 24") {
  const svg = document.createElementNS(SVG_NS, "svg");
  svg.setAttribute("viewBox", viewBox);
  svg.setAttribute("aria-hidden", "true");
  for (const [tag, attrs] of shapes) {
    const shape = document.createElementNS(SVG_NS, tag);
    for (const [name, value] of Object.entries(attrs)) shape.setAttribute(name, value);
    svg.appendChild(shape);
  }
  return svg;
}

/** Which glyph a saved thing gets, by what kind of thing it is. */
const KIND_GLYPHS = {
  article: "article",
  video: "video",
  pdf: "pdf",
  selection: "selection",
  bookmark: "bookmark",
};

/**
 * The leading tile: a saturated rounded square carrying the temperature.
 *
 * The glyph is punched out in the ground colour, which is near-white on the
 * chart and near-black in the sky — so one rule keeps it legible in both
 * themes without a second set of tokens.
 */
/**
 * A row's leading mark: a glyph in ink, and **never a colour** (ADR-0053).
 *
 * It used to be a saturated square in a temperature, which put `encoded` amber
 * on a *Review* row that has no temperature at all and spent a real one on a
 * block large enough that five rows read as five buttons. `state` is accepted
 * and ignored so every caller keeps working; the temperature, where a row has
 * one, travels as a pip beside its own word in the subline (see `row`).
 */
function tile(_state, glyph) {
  const el = document.createElement("span");
  el.className = "tile";
  el.appendChild(svgOf(GLYPHS[glyph] ?? GLYPHS.concept));
  return el;
}

/** The arrow that says a row goes somewhere - the phone's ledger mark. */
function chevron() {
  const el = document.createElement("span");
  el.className = "chev";
  el.setAttribute("aria-hidden", "true");
  el.textContent = "\u2192";
  return el;
}

function pip(state) {
  const el = document.createElement("span");
  el.className = "pip";
  if (state) el.dataset.state = state;
  return el;
}

/**
 * One row of a ledger: type between hairlines (ADR-0054).
 *
 * `state` is a **temperature** and only rows about a concept have one: it is
 * drawn as a pip immediately before its own word, so colour never travels
 * alone (I-35). `glyph` is optional and only the library passes one, because
 * there the kind of thing saved is worth seeing at a glance.
 */
function row({ state, glyph, title, sub, count, onClick }) {
  const el = document.createElement(onClick ? "button" : "div");
  el.className = "row";
  if (onClick) {
    el.type = "button";
    el.addEventListener("click", onClick);
  }

  const main = document.createElement("div");
  main.className = "row-main";

  const heading = document.createElement("div");
  heading.className = "row-t";
  heading.textContent = title;
  main.appendChild(heading);

  if (sub || state) {
    const detail = document.createElement("div");
    detail.className = "row-s";
    if (state) {
      detail.append(pip(state), document.createTextNode(wordFor(state) + (sub ? " \u00b7 " : "")));
    }
    if (sub) detail.append(document.createTextNode(sub));
    main.appendChild(detail);
  }

  if (glyph) el.appendChild(tile(null, glyph));
  el.appendChild(main);

  if (count !== undefined) {
    const tally = document.createElement("span");
    tally.className = "row-n";
    tally.textContent = count;
    el.appendChild(tally);
  }

  if (onClick) el.appendChild(chevron());

  return el;
}

/** "4h 20m" reads better than "260 min" once a backlog gets real. */
function formatMinutes(total) {
  if (total < 60) return `${total}m`;
  const hours = Math.floor(total / 60);
  const minutes = total % 60;
  return minutes === 0 ? `${hours}h` : `${hours}h ${minutes}m`;
}

// ---- Today ----

/**
 * The one display sentence on Today, and it goes to the finding (ADR-0053).
 *
 * **The core writes it.** The popup used to compose its own from the counts
 * ("12 cards ready to review") while the phone read `today.headline`, which is
 * the most specific true thing - something slipping by name, else the next
 * gateway, else the queue (ADR-0058). One question with two answers is what
 * I-9 exists to stop; `test/popup.cjs` had been saying so since 20 Sep 2026.
 *
 * Where the core has found a missing foundation, that leads instead, in the
 * phone's own words (`_Lead` in `app/lib/screens/today.dart`): the sentence
 * this product exists to say. Every name in it is the core's.
 */
function headline(today, diagnoses = []) {
  const el = $("headline");
  const sub = $("headline-sub");
  const worst = diagnoses
    .filter((d) => d.verdict === "missing_foundation")
    .sort((a, b) => (b.lapses ?? 0) - (a.lapses ?? 0))[0];

  if (worst) {
    el.textContent = `You keep missing ${conceptName(worst.concept)}.`;
    const missing = (worst.missing_prerequisites ?? []).length;
    sub.textContent = missing === 1
      ? "It stands on something you have not learned yet."
      : `It stands on ${missing} things you have not learned yet.`;
    sub.hidden = false;
    return;
  }

  el.textContent = today.headline || "Nothing here yet. Save something worth keeping.";
  sub.hidden = true;
}

/**
 * The census bar: the whole syllabus as one line of temperature.
 *
 * Width is proportion and colour is state, so "how much do I know" is one
 * glance rather than a number to interpret. Unlit is included deliberately —
 * a bar that only showed progress would hide how far there is to go.
 */
function census(counts) {
  const total = Object.values(counts).reduce((sum, n) => sum + n, 0);
  $("census-group").hidden = total === 0;
  const ticks = $("ticks");
  ticks.replaceChildren();
  ticks.hidden = total === 0;
  if (total === 0) return;

  const legend = $("census-legend");
  legend.replaceChildren();

  // **One tick per concept**, warmest first, standing on the sky's horizon -
  // the phone's census since the instrument pass (ADR-0054). Past a hundred
  // and twenty a tick stands for several, because a hairline narrower than a
  // pixel is not a mark; the legend below still says every count exactly.
  const per = Math.max(1, Math.ceil(total / 120));
  for (const state of TEMPERATURES) {
    const n = counts[state] ?? 0;
    for (let i = 0; i < Math.ceil(n / per); i++) {
      const tick = document.createElement("i");
      tick.dataset.state = state;
      ticks.appendChild(tick);
    }
  }

  for (const state of TEMPERATURES) {
    const n = counts[state] ?? 0;
    if (n === 0) continue;
    const item = document.createElement("li");
    const value = document.createElement("b");
    value.textContent = String(n).padStart(2, "0");
    item.append(pip(state), value, document.createTextNode(` ${TEMPERATURE_WORDS[state]}`));
    legend.appendChild(item);
  }
}

/**
 * Today, drawn.
 *
 * `offered` is what the companion's plan already says - its kinds. A summary
 * row for the same thing stands down, because Today said *"Due for review 10"*
 * and, two rows later, *"Review 10 cards - about 5 minutes"*: one fact in the
 * two most expensive places on the screen (the phone's ADR-0043 and ADR-0060
 * found the same on its own Today, and each thing is said once).
 */
function renderToday(today, diagnoses = [], offered = new Set()) {
  headline(today, diagnoses);
  census(today.census ?? {});
  $("today-paths").textContent = pathsLabel(today.exams ?? []);

  const rows = $("today-rows");
  rows.classList.remove("skeleton");
  rows.replaceChildren();

  // Verbs, not concepts: none of these rows has a temperature, so none of them
  // is drawn in one (ADR-0053).
  if (today.due_cards > 0 && !offered.has("review")) {
    rows.appendChild(row({
      title: "Due for review",
      sub: `about ${today.due_minutes} min`,
      count: today.due_cards,
      onClick: startReview,
    }));
  }

  if (today.slipping > 0) {
    rows.appendChild(row({
      state: "cooling",
      title: "Slipping away",
      sub: "recall below target",
      count: today.slipping,
    }));
  }

  const readingOffered = offered.has("read") || offered.has("watch") || offered.has("look");
  if (today.inbox_count > 0 && !readingOffered) {
    rows.appendChild(row({
      title: "Saved, unread",
      sub: today.inbox_minutes > 0 ? `${formatMinutes(today.inbox_minutes)} of reading` : "length unknown",
      count: today.inbox_count,
      onClick: () => selectPane("library"),
    }));
  }

  // Caught up only when nothing is due and nothing is waiting - not merely
  // because the companion is the one saying it.
  const nothing = today.due_cards === 0 && today.slipping === 0 && today.inbox_count === 0;
  rows.hidden = rows.childElementCount === 0 && !nothing;
  if (nothing) {
    rows.appendChild(row({
      title: "Nothing waiting",
      sub: "you are caught up",
    }));
  }

  // Drop what the headline or the diagnosis just named: one fact in the two
  // most expensive places on the screen reads as a bug (the phone's ADR-0060,
  // where "Integers next" sat directly above a row saying "Integers").
  const named = new Set([today.headline_concept, ...diagnoses.map((d) => d.concept)].filter(Boolean));
  const next = (today.next_to_learn ?? []).filter((concept) => !named.has(concept));
  $("next-group").hidden = next.length === 0;
  if (next.length > 0) {
    const list = $("next-rows");
    list.replaceChildren();
    for (const concept of next.slice(0, 3)) {
      list.appendChild(row({
        // Its real temperature: "next" means not yet learned, which includes
        // something met and not held, not only something never touched.
        state: stateOf.get(concept) ?? "unlit",
        title: conceptName(concept),
        onClick: () => openWorkings(concept),
      }));
    }
  }

  const offer = $("offer");
  const copy = today.offer && OFFERS[today.offer];
  offer.hidden = !copy;
  if (copy) {
    offer.replaceChildren();
    const title = document.createElement("strong");
    title.textContent = copy[0];
    offer.append(title, document.createTextNode(copy[1]));
  }
}

/**
 * What a concept is called, **by the core** (ADR-0026: names live there).
 *
 * The popup made names from ids until 24 Sep 2026 - "Factors multiples" for
 * *Factors and multiples* - because the WASM boundary had no door to the
 * lexicon. It has one now (`titles`), asked once per popup and cached. The
 * slug is only the fallback for a concept the lexicon does not know, which is
 * a bundle mistake rather than a name.
 */
let titles = {};
function conceptName(id) {
  if (titles[id]) return titles[id];
  const leaf = id.split("/").pop() ?? id;
  return leaf.replace(/-/g, " ").replace(/^./, (c) => c.toUpperCase());
}

/** Each concept's temperature, as the sky last reported it. */
let stateOf = new Map();

/** Which paths Today is measured against: two names, or a count past two. */
function pathsLabel(exams) {
  if (exams.length > 2) return `${exams.length} paths`;
  return exams.map(examName).join(" + ");
}

// ---- Library ----

/**
 * A trailing control on an inbox row.
 *
 * Always visible rather than revealed on hover: hover-only controls are
 * undiscoverable, and on a 372px surface there is no room to be coy about the
 * two things you actually do with an inbox.
 */
function triageButton({ glyph, label, onClick }) {
  const button = document.createElement("button");
  button.type = "button";
  button.className = "triage";
  button.title = label;
  button.setAttribute("aria-label", label);
  button.appendChild(svgOf(GLYPHS[glyph]));
  button.addEventListener("click", (event) => {
    // The row underneath opens the link; this must not do both.
    event.stopPropagation();
    onClick();
  });
  return button;
}

function renderInbox(items) {
  const rows = $("inbox-rows");
  rows.replaceChildren();

  $("inbox-empty").hidden = items.length > 0;
  $("library-count").textContent = items.length > 0 ? plural(items.length, "item", "items") : "";

  for (const item of items) {
    const parts = [item.kind];
    if (item.minutes !== null && item.minutes !== undefined) parts.push(`${item.minutes} min`);
    if (item.highlights > 0) parts.push(`${item.highlights} marked`);
    // A reminder the reader set is the most important thing this row can say,
    // so it goes last, where the eye lands after the rest.
    if (item.remind_at !== undefined) parts.push(remindsAt(item.remind_at));

    // A saved page is not a concept, so it has no temperature to show; its
    // kind is the one thing worth a mark at the leading edge.
    const entry = row({
      glyph: KIND_GLYPHS[item.kind] ?? "article",
      title: item.title || item.url,
      sub: parts.join(" · "),
      onClick: () => chrome.tabs.create({ url: item.url }),
    });

    // The chevron said "this goes somewhere"; the two controls say where else
    // it can go. Both together is one affordance too many, so the chevron goes.
    entry.querySelector(".chev")?.remove();

    const actions = document.createElement("span");
    actions.className = "actions";

    const normal = () => {
      actions.replaceChildren(
        item.remind_at === undefined
          ? triageButton({
              glyph: "remind",
              label: "Remind me about this",
              onClick: () => asking(),
            })
          : triageButton({
              glyph: "remindOff",
              label: `Stop reminding me — currently ${remindsAt(item.remind_at)}`,
              onClick: () => setReminder(item.id, null),
            }),
        triageButton({
          glyph: "later",
          label: "Read later",
          onClick: () => triage(item.id, "later"),
        }),
        triageButton({
          glyph: "done",
          label: "Archive",
          onClick: () => triage(item.id, "archived"),
        })
      );
    };

    // The choices replace the row's controls rather than floating over them: a
    // popup 372px wide has nowhere to put a popover, and a menu that covers the
    // thing it is about is a menu you cannot check yourself against.
    const asking = () => {
      const choices = whenChoices().map((choice) => {
        const button = document.createElement("button");
        button.type = "button";
        button.className = "when";
        button.textContent = choice.label;
        // The label is short enough to scan; the title and the screen reader
        // both get the instant it actually sets. ADR-0044.
        button.title = choice.says;
        button.setAttribute("aria-label", `Remind me ${choice.says}`);
        button.addEventListener("click", (event) => {
          event.stopPropagation();
          setReminder(item.id, choice.when.getTime());
        });
        return button;
      });

      const cancel = triageButton({
        glyph: "remindOff",
        label: "Not now",
        onClick: () => normal(),
      });

      actions.replaceChildren(...choices, cancel);
    };

    normal();
    entry.appendChild(actions);

    rows.appendChild(entry);
  }
}

/** A reminder's instant, as something a person reads. */
function remindsAt(ms) {
  const when = new Date(ms);
  const today = new Date();
  const sameDay = when.toDateString() === today.toDateString();
  const clock = when.toLocaleTimeString([], { hour: "numeric", minute: "2-digit" });

  if (when.getTime() < today.getTime()) return "was due";
  if (sameDay) return `at ${clock}`;
  return `${when.toLocaleDateString([], { weekday: "short" })} ${clock}`;
}

/**
 * Sets a reminder, or clears it when `atMs` is null.
 *
 * Redraws from the core afterwards rather than editing the row in place: the
 * library is the answer and a surface that patches its own copy is a surface
 * that will eventually disagree with it.
 */
async function setReminder(capture, atMs) {
  const result =
    atMs === null
      ? await ask("clearReminder", { capture })
      : await ask("setReminder", { capture, atMs });

  if (result?.error) return fault(result.error);
  renderInbox(await ask("inbox"));
}

/**
 * Moves a capture out of the inbox.
 *
 * Optimistic: the row leaves immediately and the op is written behind it. If
 * the write fails the list is reloaded, which puts the row back - better than
 * making someone wait on a round trip to clear an inbox item.
 */
async function triage(capture, state) {
  const result = await ask("triage", { capture, state });
  if (result?.error) {
    fault(`Could not file that: ${result.error}`);
  }
  await refresh();
}

// ---- the sky ----
//
// Concepts drawn by temperature, with a deterministic layout seeded from each
// id, so a node keeps its position between openings. A map whose stars move is
// not a map.

/**
 * Matches the drawing buffer to the element's real size and pixel density.
 *
 * Without this the canvas is stretched from its attribute size and every star
 * is soft — most visible on the Map pane, which is laid out by flex and so has
 * no size at all until it is on screen.
 */
function fit(canvas) {
  const ratio = window.devicePixelRatio || 1;
  const width = canvas.clientWidth;
  const height = canvas.clientHeight;
  if (width === 0 || height === 0) return null;

  if (canvas.width !== Math.round(width * ratio)) canvas.width = Math.round(width * ratio);
  if (canvas.height !== Math.round(height * ratio)) canvas.height = Math.round(height * ratio);

  const ctx = canvas.getContext("2d");
  ctx.setTransform(ratio, 0, 0, ratio, 0, 0);
  return { ctx, width, height };
}

/**
 * Draws the sky and returns where every star landed.
 *
 * The placements come back because the Map is not only a picture: a star is
 * the way into that concept's workings page, and hit-testing needs the same
 * coordinates the paint used. Recomputing them at click time would be a second
 * copy of the layout rule, and the two would drift.
 */
function drawSky(canvas, nodes, { density = 2600, scale = 1 } = {}) {
  const fitted = fit(canvas);
  if (!fitted) return [];
  const { ctx, width, height } = fitted;

  const glowing = token("--glow") === "1";
  const palette = Object.fromEntries(
    TEMPERATURES.map((state) => [state, token(`--t-${state}`)])
  );

  ctx.clearRect(0, 0, width, height);

  if (nodes.length === 0) {
    // An empty sky, not an empty box. The first concept lights the first star.
    ctx.fillStyle = palette.unlit;
    ctx.globalAlpha = 0.55;
    for (let i = 0; i < Math.round((width * height) / 900); i++) {
      ctx.beginPath();
      ctx.arc(hashToUnit(`empty-${i}`, 7) * width, hashToUnit(`empty-${i}`, 13) * height, 1.3, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.globalAlpha = 1;
    return [];
  }

  // Touched concepts first, so a cap never drops one the reader has been to.
  const inset = 14 * scale;
  const ordered = [...nodes].sort((a, b) => (a.state === "unlit") - (b.state === "unlit"));
  const placed = ordered.slice(0, 220).map((node) => ({
    ...node,
    x: inset + hashToUnit(node.id, 3) * (width - inset * 2),
    y: inset + hashToUnit(node.id, 11) * (height - inset * 2),
    // Size carries state, and recall modulates it — a mastered concept you have
    // not seen in months should look like it is fading, not like it is fine.
    r: scale * (1.8 + (node.state === "mastered" ? 2.4 : node.state === "encoded" ? 1.5 : 0.7))
      * (0.72 + 0.28 * (node.recall ?? 1)),
  }));

  // Faint links between near neighbours. Structure, not data — the real graph
  // lives in the core; this only has to read as a sky.
  ctx.strokeStyle = token("--d-link");
  ctx.lineWidth = 1;
  ctx.globalAlpha = 0.6;
  for (let i = 0; i < placed.length; i++) {
    for (let j = i + 1; j < placed.length; j++) {
      const dx = placed[i].x - placed[j].x;
      const dy = placed[i].y - placed[j].y;
      if (dx * dx + dy * dy < density) {
        ctx.beginPath();
        ctx.moveTo(placed[i].x, placed[i].y);
        ctx.lineTo(placed[j].x, placed[j].y);
        ctx.stroke();
      }
    }
  }
  ctx.globalAlpha = 1;

  for (const node of placed) {
    const fill = palette[node.state] ?? palette.unlit;
    // **Unlit is a ring, everything above it a disc** (ADR-0053): the one
    // distinction on the map that is not a hue, so it survives light mode,
    // greyscale and a colour vision deficiency - and it is the truer drawing,
    // an outline of a thing rather than a dimmer copy of it.
    if (node.state === "unlit") {
      ctx.shadowBlur = 0;
      ctx.strokeStyle = token("--t-unlit-ring") || fill;
      ctx.lineWidth = 1.2 * scale;
      ctx.beginPath();
      ctx.arc(node.x, node.y, Math.max(1.6, node.r * 0.9), 0, Math.PI * 2);
      ctx.stroke();
      continue;
    }
    ctx.fillStyle = fill;
    if (glowing && (node.state === "mastered" || node.state === "encoded")) {
      ctx.shadowColor = fill;
      ctx.shadowBlur = (node.state === "mastered" ? 11 : 6) * scale;
    } else {
      ctx.shadowBlur = 0;
    }
    ctx.beginPath();
    ctx.arc(node.x, node.y, node.r, 0, Math.PI * 2);
    ctx.fill();
  }
  ctx.shadowBlur = 0;

  return placed;
}

function renderMap(nodes) {
  $("map-empty").hidden = nodes.length > 0;
  $("map-count").textContent = nodes.length > 0 ? plural(nodes.length, "concept", "concepts") : "";

  const legend = $("map-legend");
  legend.replaceChildren();
  const counts = {};
  for (const node of nodes) counts[node.state] = (counts[node.state] ?? 0) + 1;
  for (const state of TEMPERATURES) {
    if (!counts[state]) continue;
    const item = document.createElement("li");
    const value = document.createElement("b");
    value.textContent = String(counts[state]).padStart(2, "0");
    item.append(pip(state), value, document.createTextNode(` ${TEMPERATURE_WORDS[state]}`));
    legend.appendChild(item);
  }

  drawSliver(nodes);
  if ($("map").classList.contains("on")) atlas(nodes);
}

/** Draws the Map's sky and remembers where each star landed, so it can be hit. */
function atlas(nodes) {
  atlasStars = drawSky($("atlas"), nodes, { density: 5200, scale: 1.35 });
}

/**
 * The star under a click, if there is one.
 *
 * Generous by 6px: a mastered star is about four pixels across and an unlit one
 * is under two, and a target you have to hit exactly is a target nobody presses
 * twice. Nearest wins, so overlapping stars still resolve to one answer.
 */
function starAt(x, y) {
  let best = null;
  let bestDistance = Infinity;

  for (const node of atlasStars) {
    const dx = node.x - x;
    const dy = node.y - y;
    const distance = Math.sqrt(dx * dx + dy * dy);
    if (distance <= node.r + 6 && distance < bestDistance) {
      best = node;
      bestDistance = distance;
    }
  }

  return best;
}

/**
 * Today's picture: **the landscape once a path is followed, the sky before**,
 * exactly as the phone's Today and its home-screen widget choose (ADR-0094).
 *
 * The scene is the core's (`brain.scene`, in the reader's own clock) and the
 * painter is a port of the phone's (`lib/scene.js`); the moon's lit share is
 * the recall `today` answers. Still, never moving - motion is the phone's.
 */
function drawSliver(nodes) {
  const canvas = $("sliver");
  if (!lastScene || lastScene.peaks.length === 0) {
    drawSky(canvas, nodes, { density: 2400, scale: 1 });
    return;
  }
  const fitted = fit(canvas);
  if (!fitted) return;
  const { ctx, width, height } = fitted;
  const palette = { ground: toHex(token("--ground")) };
  for (const state of TEMPERATURES) palette[state] = toHex(token(`--t-${state}`));
  const radius = Math.min(15, height * 0.14);
  const moon = typeof lastRecall === "number"
    ? { lit: Math.max(0, Math.min(1, lastRecall)), x: width - 14 - radius, y: 8 + radius, r: radius }
    : null;
  ctx.clearRect(0, 0, width, height);
  paintScene(ctx, lastScene, { width, height, palette, moon });
}

// ---- Review ----

/**
 * A session lives here and nowhere else.
 *
 * The queue is in memory; the answers are not. Every grade is appended and
 * persisted the instant it is given, so closing the popup mid-session loses
 * only the remaining queue — which is one call to rebuild. There is no session
 * object on disk to go stale, which is the whole point of an append-only log.
 */
const session = {
  active: false,
  queue: [],
  index: 0,
  revealed: false,
  shownAt: 0,
  before: new Map(),
};

const GRADE_NAMES = { 1: "Again", 2: "Hard", 3: "Good", 4: "Easy" };

/** Answered-card colours: how the session went, not what the map now says. */
const GRADE_MARKS = { 1: "cooling", 2: "encoded", 3: "mastered", 4: "mastered" };

const calm = () => window.matchMedia("(prefers-reduced-motion: reduce)").matches;

/**
 * Days, as something readable at a glance.
 *
 * `Again` never comes through here: the core has no learning steps, so its
 * shortest honest interval is a day, and a failed card returning before the
 * session ends is this file's policy rather than the scheduler's. See ADR-0100 §2.
 */
function formatInterval(days) {
  if (days < 1.5) return "tomorrow";
  if (days < 30) return `${Math.round(days)} d`;
  if (days < 365) return `${Math.round(days / 30)} mo`;
  return `${(days / 365).toFixed(1)} y`;
}

function buildRibbon(count) {
  const ribbon = $("ribbon");
  ribbon.replaceChildren();
  for (let i = 0; i < count; i++) ribbon.appendChild(document.createElement("i"));
}

function mark(index, state) {
  const cell = $("ribbon").children[index];
  if (!cell) return;
  cell.classList.remove("now");
  cell.dataset.state = state;
}

function here(index) {
  for (const cell of $("ribbon").children) cell.classList.remove("now");
  const cell = $("ribbon").children[index];
  if (!cell) return;
  // A re-asked card is unanswered again, so its mark goes back to the cursor.
  // Without this a failed card returns later with no visible position at all.
  delete cell.dataset.state;
  cell.classList.add("now");
}

/**
 * The four buttons.
 *
 * Each shows the interval it would schedule and nothing else. An earlier
 * design put a temperature pip under every one of them — "this is where the
 * concept lands" — and building the query for it proved the idea wrong: at the
 * instant of review elapsed time is zero, so recall is 1.0 whatever grade you
 * gave, and all four pips would have read the same colour. See ADR-0100 §2.
 */
function renderGrades(card) {
  const grades = $("grades");
  grades.replaceChildren();

  for (const step of card.schedule) {
    const button = document.createElement("button");
    button.type = "button";
    // Good is the honest answer most of the time, so it is the filled one.
    button.className = step.grade === 3 ? "grade lead" : "grade";

    const name = document.createElement("span");
    name.textContent = GRADE_NAMES[step.grade];

    const interval = document.createElement("span");
    interval.className = "iv";
    interval.textContent = step.grade === 1 ? "again today" : formatInterval(step.intervalDays);

    button.append(name, interval);
    button.addEventListener("click", () => answer(step.grade));
    grades.appendChild(button);
  }
}

function renderCard(entry) {
  const { card } = entry;

  $("review-count").textContent =
    `Card ${entry.ribbonIndex + 1} of ${$("ribbon").childElementCount}`;
  here(entry.ribbonIndex);

  const temperature = session.before.get(card.concept);
  const marker = $("q-pip");
  if (temperature) marker.dataset.state = temperature;
  else delete marker.dataset.state;

  // The concept and its temperature's word, beside the pip that draws it (I-35)
  // - not a percentage. "Fractions · 0%" was a number about the person, the
  // thing the phone's You screen stopped drawing (ADR-0040), and for a card
  // never reviewed it claimed a zero where the truth is "not known yet".
  const lapses = card.lapses > 0 ? ` · missed ${card.lapses}×` : "";
  $("q-concept").textContent =
    `${conceptName(card.concept)} · ${TEMPERATURE_WORDS[temperature ?? "unlit"]}${lapses}`;
  $("q-prompt").textContent = card.prompt;
  $("q-answer").textContent = card.answer;

  session.revealed = false;
  session.shownAt = Date.now();
  $("qcard").setAttribute("aria-expanded", "false");
  $("q-veil").hidden = false;
  $("q-answer").hidden = true;
  $("grades").hidden = true;
  $("q-hint").textContent = "Answer honestly. The schedule is only as good as the grade.";

  renderGrades(card);
}

function reveal() {
  if (!session.active || session.revealed) return;
  session.revealed = true;

  const card = session.queue[session.index]?.card;
  $("qcard").setAttribute("aria-expanded", "true");
  $("q-veil").hidden = true;
  $("q-answer").hidden = false;
  $("grades").hidden = false;

  const good = card?.schedule?.find((step) => step.grade === 3);
  $("q-hint").textContent = good ? `Good puts this ${formatInterval(good.intervalDays)} out.` : "";
}

async function answer(grade) {
  if (!session.active || !session.revealed) return;

  const entry = session.queue[session.index];
  if (!entry) return;

  // Closes the window where a double press lands two ops for one card.
  session.revealed = false;
  const tookMs = Math.min(120000, Math.max(0, Date.now() - session.shownAt));

  mark(entry.ribbonIndex, GRADE_MARKS[grade]);

  const response = await ask("grade", { card: entry.card.card, grade, tookMs });
  if (response?.error) {
    fault(`Could not record that answer: ${response.error}`);
    session.revealed = true;
    return;
  }

  // Queue policy, not schedule: a failed card comes back before you stand up.
  if (grade === 1) session.queue.push({ ...entry });

  session.index += 1;
  advance();
}

function advance() {
  const entry = session.queue[session.index];
  if (!entry) {
    finish().catch((error) => fault(`Could not close the session: ${error.message}`));
    return;
  }

  const card = $("qcard");
  const beat = calm() ? 0 : 200;

  card.classList.add("leaving");
  setTimeout(() => {
    renderCard(entry);
    card.classList.remove("leaving");
    if (beat === 0) return;

    // Two frames: one for the browser to accept the start position, one for it
    // to notice the change. With one, the arrival is not animated at all.
    card.classList.add("arriving");
    requestAnimationFrame(() =>
      requestAnimationFrame(() => card.classList.remove("arriving"))
    );
  }, beat);
}

/**
 * What the session did, told as a census diff.
 *
 * Never a streak and never a score. "Four stars moved" is a fact the user can
 * check against their own map, and a number they know we invented is worth
 * less than a smaller one they can.
 */
async function finish() {
  session.active = false;
  $("asking").hidden = true;
  $("closing").hidden = false;

  const nodes = await ask("mapNodes");
  if (nodes?.error) throw new Error(nodes.error);

  lastNodes = nodes;
  renderMap(nodes);
  drawSky($("afterglow"), nodes, { density: 2800, scale: 1.05 });

  const moved = nodes.filter((node) => {
    const was = session.before.get(node.id);
    return was !== undefined && was !== node.state;
  });

  const line = $("close-line");
  line.replaceChildren();
  if (moved.length > 0) {
    const value = document.createElement("em");
    value.textContent = String(moved.length);
    line.append(
      document.createTextNode("You moved "),
      value,
      document.createTextNode(moved.length === 1 ? " star." : " stars.")
    );
  } else {
    line.textContent = "Nothing changed colour — but all of it is scheduled further out.";
  }

  const rows = $("moved");
  rows.replaceChildren();
  for (const node of moved.slice(0, 5)) {
    const item = document.createElement("div");
    item.className = "moved-row";

    const name = document.createElement("span");
    name.className = "nm";
    name.textContent = conceptName(node.id);

    const arrow = document.createElement("span");
    arrow.className = "arrow";
    arrow.appendChild(svgOf(GLYPHS.arrow));

    const shift = document.createElement("span");
    shift.className = "shift";
    shift.append(pip(session.before.get(node.id)), arrow, pip(node.state));

    item.append(name, shift);
    rows.appendChild(item);
  }

  $("close-sub").textContent =
    `${plural(session.index, "answer", "answers")} recorded, each one already on disk.`;
}

async function startReview() {
  const cards = await ask("dueCards");

  if (cards?.error) {
    fault(`Could not load the queue: ${cards.error}`);
    return;
  }
  if (!Array.isArray(cards) || cards.length === 0) {
    fault("Nothing is due right now.");
    return;
  }

  session.active = true;
  session.queue = cards.map((card, index) => ({ card, ribbonIndex: index }));
  session.index = 0;
  // Snapshot before the first answer, so the close screen compares like with like.
  session.before = new Map(lastNodes.map((node) => [node.id, node.state]));

  buildRibbon(cards.length);
  $("asking").hidden = false;
  $("closing").hidden = true;
  $("review").hidden = false;
  document.addEventListener("keydown", onReviewKey);

  renderCard(session.queue[0]);
  $("qcard").focus();
}

function leaveReview() {
  session.active = false;
  session.queue = [];
  $("review").hidden = true;
  document.removeEventListener("keydown", onReviewKey);
  refresh().catch((error) => fault(`Could not refresh: ${error.message}`));
}

function onReviewKey(event) {
  if (event.key === "Escape") {
    event.preventDefault();
    leaveReview();
    return;
  }
  if (!session.active) return;

  if (event.key === " " || event.key === "Enter") {
    event.preventDefault();
    if (session.revealed) answer(3);
    else reveal();
    return;
  }

  const grade = Number(event.key);
  if (grade >= 1 && grade <= 4 && session.revealed) {
    event.preventDefault();
    answer(grade);
  }
}

// ---- The companion ----
//
// One observation, then what to do with the time. Everything here is rendering:
// which notice fires, whether now is the moment, and what fits in the minutes
// available are all decided in the core, and the sentence arrives already
// written. See ADR-0015.
//
// The one rule this file owns: a notice is spent when it is *shown*. Recording
// on dismissal instead would repeat the same line forever at anyone who never
// clicks, which is the exact behaviour that makes people turn a companion off.

// The plan's rows used to be drawn in a temperature per kind - "work is warm;
// curiosity is not" - which is colour meaning something other than how well a
// concept is held. They are offers, and an offer is ink (ADR-0053).

const TONES = [
  ["plain", "Plain", "States it and stops."],
  ["warm", "Warm", "Kind about it."],
  ["roast", "Roast", "Blunt, and allowed to be funny."],
];

const DAYS = [
  ["mon", "M"],
  ["tue", "T"],
  ["wed", "W"],
  ["thu", "T"],
  ["fri", "F"],
  ["sat", "S"],
  ["sun", "S"],
];

/** What the companion said last, so it is recorded once and not once per paint. */
let heard = null;

function renderCompanion(check) {
  const block = $("companion");
  const said = $("companion-said");
  const plan = $("companion-plan");

  plan.replaceChildren();

  const hasWords = Boolean(check?.said);
  const steps = check?.plan ?? [];

  // Nothing to say and nothing to suggest is the ordinary state of a companion
  // that only speaks when it has something. Hiding the block entirely is the
  // honest rendering of that; an empty panel would read as a broken one.
  block.hidden = !hasWords && steps.length === 0;
  if (block.hidden) return;

  said.hidden = !hasWords;
  said.textContent = check.said ?? "";

  for (const step of steps.slice(0, 3)) {
    // No minutes line: the core's sentence already says how long.
    plan.appendChild(row({
      title: step.said,
      onClick: () => followPlan(step),
    }));
  }

  // Spent on being shown. `heard` guards the repaint, the op guards forever.
  if (check.notice && heard !== check.notice) {
    heard = check.notice;
    ask("noticeHeard", { notice: check.notice }).catch(() => {
      // A lost recording means the line may return once. That is a far better
      // failure than a popup that will not open because a nicety did not save.
      heard = null;
    });
  }
}

/**
 * Taking the companion up on something.
 *
 * The click is recorded before the thing opens, and deliberately not awaited:
 * this is the only feedback signal in the system, and it must never be able to
 * delay or block the thing the user actually asked for.
 */
function followPlan(step) {
  ask("suggestionFollowed", { kind: step.kind }).catch(() => {
    // A lost signal costs a little learning. Blocking the click would cost the
    // user the thing they wanted, which is a far worse trade.
  });

  if (step.kind === "review") return startReview();
  if (step.kind === "wander" && step.concept) return openWorkings(step.concept);
  if (step.url) return chrome.tabs.create({ url: step.url });
}

// ---- tuning it ----

function choice(group, value, label, detail, selected, onPick) {
  const button = document.createElement("button");
  button.type = "button";
  button.className = "choice";
  button.role = "radio";
  button.setAttribute("aria-checked", String(selected));
  button.dataset.value = value;

  const name = document.createElement("b");
  name.textContent = label;
  button.appendChild(name);

  if (detail) {
    const sub = document.createElement("span");
    sub.textContent = detail;
    button.appendChild(sub);
  }

  button.addEventListener("click", () => onPick(value));
  group.appendChild(button);
  return button;
}

/** The live state of the setup screen, so a save sends one whole routine. */
const setup = {
  tone: "plain",
  days: [],
  hour: 19,
  minutes: 25,
  watching: false,
  // Where the reader drifts (ADR-0099), as the core last answered it, and
  // whether the form to name places is open.
  drifting: { granted: false, places: [], minutes: 30 },
  naming: false,
  exams: [],
  chosen: [],
};

function renderSetup() {
  // What you are preparing for, first, because everything below it is about
  // how the companion behaves and this is about what the product is for. A
  // reader with no exam has an empty roadmap and a census measured against
  // the whole graph rather than their syllabus.
  const exams = $("exam-choices");
  exams.replaceChildren();
  for (const exam of setup.exams) {
    const on = setup.chosen.includes(exam.id);
    const detail = exam.shares > 0
      ? `${exam.concepts} concepts · shares ${exam.shares} with what you picked`
      : `${exam.concepts} concepts`;
    const button = choice(exams, exam.id, examName(exam.id), detail, on, async (picked) => {
      setup.chosen = setup.chosen.includes(picked)
        ? setup.chosen.filter((one) => one !== picked)
        : [...setup.chosen, picked];
      renderSetup();
      await saveExams();
    });
    button.role = "switch";
  }

  const tones = $("tone-choices");
  tones.replaceChildren();
  for (const [value, label, detail] of TONES) {
    choice(tones, value, label, detail, setup.tone === value, async (picked) => {
      setup.tone = picked;
      renderSetup();
      await ask("setTone", { tone: picked });
      await refresh();
    });
  }

  // The sample is the point of the picker: nobody can choose a tone from the
  // word "roast", and everybody can choose one from a sentence.
  $("tone-sample").textContent = TONE_SAMPLES[setup.tone] ?? "";

  const days = $("day-choices");
  days.replaceChildren();
  for (const [value, label] of DAYS) {
    const on = setup.days.includes(value);
    const button = choice(days, value, label, null, on, async (picked) => {
      setup.days = setup.days.includes(picked)
        ? setup.days.filter((day) => day !== picked)
        : [...setup.days, picked];
      renderSetup();
      await saveRoutine();
    });
    button.role = "switch";
    button.title = value;
  }

  const watching = $("watch-choices");
  watching.replaceChildren();
  choice(watching, "no", "No", "It waits to be opened.", !setup.watching, () =>
    setWatching(false)
  );
  choice(watching, "yes", "Yes", "Idle to active, nothing else.", setup.watching, () =>
    setWatching(true)
  );

  // Drifting: "Yes" opens the form, and nothing is granted until the reader
  // has named at least one place and pressed Save - a grant with no place in
  // it would be a grant for nothing. "No" withdraws at once.
  const drifting = $("drift-choices");
  drifting.replaceChildren();
  const on = setup.drifting.granted;
  choice(drifting, "no", "No", "It never looks.", !on && !setup.naming, () => setDrifting(false));
  choice(
    drifting,
    "yes",
    "Yes",
    on ? `${setup.drifting.places.join(", ")}, after ${formatMinutes(setup.drifting.minutes)}` : "Only where you say.",
    on || setup.naming,
    () => {
      setup.naming = true;
      renderSetup();
      $("drift-places").focus();
    },
  );
  $("drift-set").hidden = !(on || setup.naming);
}

async function setDrifting(granted) {
  setup.naming = false;
  if (!granted) {
    const result = await ask("setDrifting", { granted: false, places: [], minutes: setup.drifting.minutes });
    if (result?.error) fault(`Could not save that: ${result.error}`);
    else setup.drifting = result;
    renderSetup();
    return;
  }
  // Commas, spaces or new lines between them; the core decides what is a place.
  const places = $("drift-places").value.split(/[s,]+/).filter(Boolean);
  const minutes = Number($("drift-minutes").value) || 30;
  const result = await ask("setDrifting", { granted: true, places, minutes });
  if (result?.error) {
    fault(`Could not save that: ${result.error}`);
    setup.naming = true;
    renderSetup();
    return;
  }
  setup.drifting = result;
  $("drift-places").value = result.places.join(", ");
  renderSetup();
}

const TONE_SAMPLES = {
  plain: "“14 saved things are still unopened. The oldest has waited 31 days.”",
  warm: "“14 things are still waiting, one of them 31 days. No rush — but archiving what you will never read is allowed too.”",
  roast: "“14 unopened, oldest 31 days. At this point it is not a reading list, it is a museum.”",
};

/**
 * The exam id, made readable.
 *
 * The core carries ids and nothing else - it renders nothing - and this popup
 * does not read the content bundle, so upper-casing the id is the whole of
 * what it honestly knows. The phone reads the bundle and shows "CAT Quant".
 */
/** What an exam is called, as the bundle names it; the id until that arrives. */
let examNames = {};
function examName(id) {
  return examNames[id] ?? id.toUpperCase();
}

async function saveExams() {
  const result = await ask("chooseExams", { wanted: setup.chosen });
  if (result?.error) {
    fault(`Could not save that: ${result.error}`);
    return;
  }
  setup.exams = (await ask("exams")) ?? [];
  renderSetup();
  await refresh();
}

async function saveRoutine() {
  // Days off entirely is a legal answer and means "never speak first", but the
  // core refuses an empty day list, so that answer is recorded by withdrawing
  // the routine's reach rather than by writing a routine with nothing in it.
  if (setup.days.length === 0) return;

  const result = await ask("setRoutine", {
    days: setup.days.join(","),
    hour: setup.hour,
    minutes: setup.minutes,
  });
  if (result?.error) fault(`Could not save that: ${result.error}`);
}

async function setWatching(granted) {
  // Chrome's permission is already held; this is the user's answer to being
  // asked, which is a different thing and the one worth recording.
  setup.watching = granted;
  renderSetup();
  const result = await ask("setWatching", { granted });
  if (result?.error) fault(`Could not save that: ${result.error}`);
}

// ---- the record, out and back in ----
//
// This lives in the popup and not the service worker for a reason that is easy
// to rediscover the hard way: a worker has no DOM, so no `URL.createObjectURL`
// and no anchor to click. The alternative is the `downloads` permission, which
// is a third broad permission asked for one button. The popup is an extension
// page with a real document, so it does the file handling and the worker does
// the thinking - which is the same split as everywhere else here.

/** Writes the log to a file the user chooses a home for. */
async function exportArchive() {
  const result = await ask("exportArchive");
  if (result?.error) {
    fault(`Could not write that out: ${result.error}`);
    return;
  }

  const stamp = new Date().toISOString().slice(0, 10);
  const blob = new Blob([result.archive], { type: "application/json" });
  const url = URL.createObjectURL(blob);

  const link = document.createElement("a");
  link.href = url;
  link.download = `constellation-${stamp}.json`;
  link.click();

  // Without this the blob is held for the life of the page. Deferred because
  // revoking before the download has actually started cancels it.
  setTimeout(() => URL.revokeObjectURL(url), 30_000);

  note(`Saved ${result.ops} ${result.ops === 1 ? "thing" : "things"} to ${link.download}.`);
}

/** Reads an archive the user picked, and says plainly what it did. */
async function importArchive(file) {
  if (!file) return;

  note(`Reading ${file.name}…`);

  let text;
  try {
    text = await file.text();
  } catch (error) {
    fault(`Could not read that file: ${error?.message ?? error}`);
    return;
  }

  const result = await ask("importArchive", { text });
  if (result?.error) {
    // The core's refusals are written to be read by a person at the worst
    // possible moment, so they are shown as they are rather than wrapped.
    fault(result.error);
    return;
  }

  await refresh();
  note(said(result));
}

/** What an import did, in one sentence a person can act on. */
function said({ added, alreadyHad }) {
  if (added === 0 && alreadyHad === 0) return "That archive was empty.";
  if (added === 0) return `Nothing new — you already had all ${alreadyHad}.`;
  const brought = `Brought back ${added} ${added === 1 ? "thing" : "things"}`;
  return alreadyHad === 0
    ? `${brought}.`
    : `${brought}; you already had ${alreadyHad}.`;
}

/** A quiet line under the buttons. Not a fault - these are good outcomes. */
function note(message) {
  $("archive-note").textContent = message;
}

function fillDials() {
  const hours = $("routine-hour");
  hours.replaceChildren();
  for (let hour = 5; hour <= 23; hour++) {
    const option = document.createElement("option");
    option.value = String(hour);
    option.textContent = `${String(hour).padStart(2, "0")}:00`;
    hours.appendChild(option);
  }

  const minutes = $("routine-minutes");
  minutes.replaceChildren();
  for (const span of [10, 15, 25, 40, 60, 90]) {
    const option = document.createElement("option");
    option.value = String(span);
    option.textContent = formatMinutes(span);
    minutes.appendChild(option);
  }

  // The wait before a drift is mentioned: ten minutes to two hours, which is
  // what the core accepts (ADR-0099).
  const wait = $("drift-minutes");
  wait.replaceChildren();
  for (const span of [15, 20, 30, 45, 60, 90]) {
    const option = document.createElement("option");
    option.value = String(span);
    option.textContent = formatMinutes(span);
    wait.appendChild(option);
  }
}

async function openSetup() {
  const routine = await ask("routine");
  if (routine?.error) {
    fault(`Could not open that: ${routine.error}`);
    return;
  }

  setup.days = routine.days ?? [];
  setup.hour = routine.hour ?? 19;
  setup.minutes = routine.minutes ?? 25;
  setup.tone = routine.tone ?? "plain";
  setup.watching = Boolean(routine.watching);
  const drifting = await ask("drifting");
  if (drifting && !drifting.error) setup.drifting = drifting;
  setup.naming = false;
  $("drift-places").value = setup.drifting.places.join(", ");
  $("drift-minutes").value = String(
    [15, 20, 30, 45, 60, 90].includes(setup.drifting.minutes) ? setup.drifting.minutes : 30,
  );

  const exams = await ask("exams");
  setup.exams = Array.isArray(exams) ? exams : [];
  setup.chosen = setup.exams.filter((exam) => exam.chosen).map((exam) => exam.id);

  $("routine-hour").value = String(setup.hour);
  $("routine-minutes").value = String(setup.minutes);

  renderSetup();
  renderAiSetup().catch((error) => {
    $("ai-state").textContent = `Could not read that: ${error.message}`;
  });
  renderPhone().catch((error) => {
    $("phone-note").textContent = `Could not read that: ${error.message}`;
  });
  renderArrived().catch((error) => {
    $("arrived-note").textContent = `Could not read that: ${error.message}`;
  });
  renderPill().catch((error) => {
    $("pill-note").textContent = `Could not read that: ${error.message}`;
  });
  $("setup").hidden = false;
  document.addEventListener("keydown", onSetupKey);
  $("setup-close").focus();
}

// ---- the button on the page (ADR-0079) ----
//
// The pill can be turned off from the page itself, which means it has to be
// turnable back on from somewhere that is not the page - otherwise the last
// thing a reader pressed was a one-way door out of the only visible way into
// the product.
//
// **Not an op.** Where a button sits is a fact about one browser on one
// machine: the phone has no page to put it on, and a log that filled with
// window furniture would stop being a log anybody reads. It lives in the
// worker storage beside the phone key.

async function renderPill() {
  const choices = $("pill-choices");
  const note = $("pill-note");
  const sites = $("pill-sites");
  choices.replaceChildren();
  sites.replaceChildren();

  const state = await ask("pill");
  if (state?.error) {
    note.textContent = state.error;
    return;
  }

  const set = async (on) => {
    await ask("pillSet", { on });
    await renderPill();
  };

  choice(choices, "on", "Show it", "", state.on === true, () => set(true));
  choice(choices, "off", "Hide it", "", state.on === false, () => set(false));

  const hidden = state.hidden ?? [];
  if (!state.on) {
    note.textContent =
      "Off everywhere. Every other way in still works: Alt+S, the right-click " +
      "menu, and selecting text.";
    return;
  }

  if (hidden.length === 0) {
    note.textContent =
      "A small button at the bottom of every page, which saves what you are " +
      "reading. It never shows a count.";
    return;
  }

  note.textContent =
    `Hidden on ${plural(hidden.length, "site", "sites")}: ${hidden.join(", ")}.`;
  sites.appendChild(
    pill("Show it on those sites again", async (button) => {
      button.disabled = true;
      for (const host of hidden) await ask("pillSet", { showHost: host });
      await renderPill();
    })
  );
}

// ---- what arrived, and turning on the rest (ADR-0071) ----
//
// The disclosure ladder decides what to **volunteer**, and gates nothing. That
// distinction only means something if the reader can see the list and say they
// want the rest now - otherwise it is indistinguishable from a product with
// missing features, which is exactly what it would have looked like here: the
// extension had no ladder screen at all.
//
// Nothing below decides anything. The core holds the rungs, the triggers, what
// is met and what is enabled; this draws them and sends back one word.

/** A feature id as a reader would read it. The core sends ids and holds no
 *  display strings - the same fixed vocabulary the phone keeps. */
const FEATURE_NAMES = {
  highlighting: "Highlighting",
  flashcards: "Flashcards",
  review_queue: "Review queue",
  map: "The map",
  roadmap_lens: "Roadmap lens",
  prerequisite_diagnosis: "Prerequisite diagnosis",
  decay_view: "Decay view",
  triage_tools: "Triage tools",
  watch_queue: "Watch queue",
  linking: "Linking",
  progress_over_time: "Progress over time",
  subject_filters: "Subject filters",
  free_recall: "Free recall",
};

/** Why a feature arrived, in a phrase. */
function receipt(rung) {
  if (rung.enabled && !rung.met) return "Turned on by you";
  const n = rung.count;
  switch (rung.needs) {
    case "captures_saved": return `After saving ${n} things`;
    case "highlights_made": return `After ${n} highlights`;
    case "cards_reviewed": return n === 1 ? "After your first review" : `After ${n} reviews`;
    case "concepts_lit": return `After lighting ${n} concepts`;
    case "same_card_failed": return `After a card slipped ${n} times`;
    case "something_cooling": return "When something began to cool";
    case "inbox_unread": return `When ${n} were waiting unread`;
    case "videos_saved": return `After saving ${n} videos`;
    case "notes_written": return "After your first note";
    case "active_days": return `After ${n} active days`;
    // The count, not a hardcoded "second": two rungs use this trigger, and
    // saying "with a second roadmap" for the map named a condition the reader
    // had not met.
    case "exams_chosen":
      return n <= 1 ? "After choosing a roadmap" : "With a second roadmap";
    default: return "Available now";
  }
}

async function renderArrived() {
  const rows = $("arrived-rows");
  const choices = $("arrived-choices");
  const note = $("arrived-note");
  rows.replaceChildren();
  choices.replaceChildren();

  const rungs = await ask("ladder");
  if (rungs?.error) {
    note.textContent = rungs.error;
    return;
  }

  const here = rungs.filter((r) => r.enabled || r.handled);
  const waiting = rungs.filter((r) => !r.enabled && !r.handled);

  // Newest first. Without a per-feature arrival time the ladder position is
  // the honest proxy - later rungs became relevant later - so it is used as
  // one and not dressed up as a timeline.
  here.sort((a, b) => b.position - a.position);

  for (const rung of here) {
    rows.appendChild(
      row({
        glyph: "concept",
        title: FEATURE_NAMES[rung.feature] ?? rung.feature,
        sub: receipt(rung),
      })
    );
  }

  if (waiting.length === 0) {
    note.textContent = "Nothing has been held back.";
    return;
  }

  choices.appendChild(
    pill("Turn everything on", async (button) => {
      button.disabled = true;
      const done = await ask("enableEverything");
      if (done?.error) {
        note.textContent = done.error;
        button.disabled = false;
        return;
      }
      await renderArrived();
      await refresh();
    })
  );

  note.textContent =
    `${waiting.length} ${waiting.length === 1 ? "feature is" : "features are"} ` +
    "still waiting for a moment when they would be useful. Nothing is held " +
    "back as a reward, and you can have all of it now.";
}

// ---- your phone (ADR-0069) ----
//
// The phone listens and the browser calls it. This is the whole of that in the
// popup: a code typed once per network, six digits compared by a person, and a
// row that says when the two last met.
//
// **Nothing here decides anything.** The code, the digits, what crosses and in
// which order are all the core's; this draws three states and passes what the
// reader did back to the worker.

const clockOf = (ms) =>
  new Date(ms).toLocaleTimeString([], { hour: "numeric", minute: "2-digit" });

/** The word for the device: what it said it is since v2, a phone before that. */
const deviceWord = (kind) => (kind === "tablet" || kind === "laptop" ? kind : "phone");

/**
 * What to call the paired device in a sentence: `your phone`, `your tablet`.
 *
 * The phone's listener sends its kind word as its name - "Phone" - so the
 * name alone reads as "Paired with Phone." A name is used only when it says
 * more than the kind does.
 */
function deviceName({ name, kind }) {
  const yours = `your ${deviceWord(kind)}`;
  const said = String(name ?? "").trim();
  const plain = said.toLowerCase();
  return !said || plain === deviceWord(kind) || plain === yours ? yours : said;
}

const capitalised = (text) => text.charAt(0).toUpperCase() + text.slice(1);

/** A refusal as a sentence. The core's and the phone's start in lower case. */
const sentence = (text) => {
  const said = capitalised(String(text).trim());
  return /[.!?]$/.test(said) ? said : `${said}.`;
};

/** Which drawing of the phone section is on screen, so a late answer can tell. */
let phoneDrawn = 0;

/** A button in a `.choices` row. */
function pill(label, onClick) {
  const button = document.createElement("button");
  button.type = "button";
  button.className = "choice";
  button.textContent = label;
  button.addEventListener("click", () => {
    onClick(button).catch((error) => {
      $("phone-note").textContent = String(error?.message ?? error);
    });
  });
  return button;
}

/**
 * What an exchange did, in the plainest words available - and, after it, the
 * core's sentence when one side is waiting on an update (`say`), word for word.
 */
function exchanged(done, phone) {
  const parts = [];
  if (done.sent) parts.push(`sent ${plural(done.sent, "entry", "entries")}`);
  if (done.took) parts.push(`took ${plural(done.took, "entry", "entries")}`);
  const reached = `Reached ${deviceName(phone)}`;
  // "Nothing new either way" is not said beside the core's sentence: that
  // sentence is about changes waiting on an update, so there was something.
  const what = parts.length
    ? `${reached}: ${parts.join(", ")}.`
    : done.say
      ? `${reached}.`
      : `${reached}. Nothing new either way.`;
  return done.say ? `${what} ${done.say}` : what;
}

/** Why an exchange failed. */
function unreached(done, phone) {
  // The phone answered and said no, or the core would not take its answer:
  // it was reached, so telling the reader to open the app would be wrong.
  if (done?.answered && done?.why) return sentence(done.why);
  return `Could not reach it. ${done?.why ?? "It may not be open."} Open Saekhi on ${deviceName(phone)}, on this network.`;
}

async function renderPhone() {
  const drawn = ++phoneDrawn;
  const choices = $("phone-choices");
  const note = $("phone-note");
  choices.replaceChildren();

  const phone = await ask("phone");
  if (phone?.error) {
    note.textContent = phone.error;
    return;
  }

  if (phone.paired) {
    const named = deviceName(phone);
    const word = deviceWord(phone.kind);
    choices.append(
      pill("Send and receive now", async (button) => {
        button.disabled = true;
        note.textContent = `Reaching ${named}…`;
        const done = await ask("reachPhone");
        // Forgotten, or paired again, while it was being reached: the section
        // has been drawn again since, and this answer is about a phone that
        // is not on it any more.
        if (drawn !== phoneDrawn) return;
        button.disabled = false;
        if (done?.paired === false) {
          await renderPhone();
          return;
        }
        note.textContent = done?.reached ? exchanged(done, phone) : unreached(done, phone);
      }),
      pill(`Forget this ${word}`, async () => {
        await ask("forgetPhone");
        await renderPhone();
      })
    );
    const met = phone.reachedAt ? `last met at ${clockOf(phone.reachedAt)}` : "not met yet";
    // **Why the last try failed, when the phone answered it.** The phone said
    // no - it is too old, or it does not have this browser paired - or this
    // browser could not keep what came, and nothing crosses until that is
    // dealt with, so saying that everything crosses would be false. The
    // worker words each refusal for a browser and never passes on the
    // phone's own body (`refusal` in background.js). A try that reached
    // nothing is the ordinary case of the app not being open, and the
    // sentence after it already says what that needs.
    const how = phone.why && phone.answered
      ? sentence(phone.why)
      : (phone.why ? "The last try did not reach it. " : "") +
        `Everything you save crosses when both are on the same network and the app ` +
        `is open on the ${word}.`;
    note.textContent =
      `${capitalised(named)} at ${phone.host}, ${met}. ${how}` +
      // The core's own sentence when one side waits on an update, as it said it.
      (phone.say ? ` ${phone.say}` : "");
    return;
  }

  // Nothing paired: a code, typed once.
  const code = document.createElement("input");
  code.type = "text";
  code.className = "code-input";
  code.placeholder = "ABCD-EFGH";
  code.setAttribute("aria-label", "The code your phone shows");
  code.maxLength = 12;

  choices.append(
    code,
    pill("Pair", async (button) => {
      button.disabled = true;
      note.textContent = "Asking your phone…";
      const started = await ask("pairPhone", { code: code.value });
      button.disabled = false;
      if (started?.error) {
        // Worded by the worker for a browser: a 423 says where Show my code
        // is on the phone, and a status it has no words for is the number.
        note.textContent = sentence(started.error);
        return;
      }
      showDigits(started);
    })
  );
  note.textContent =
    "On your phone, open Saekhi and tap You, then Your devices, then Show my code. " +
    "Type that code here, with both on the same network. " +
    "Nothing leaves this browser until the two of you have compared six digits.";
}

/** The one step a person has to do by eye. */
function showDigits({ digits, name, kind }) {
  phoneDrawn++;
  const named = deviceName({ name, kind });
  const choices = $("phone-choices");
  choices.replaceChildren();

  const shown = document.createElement("p");
  shown.className = "digits";
  shown.textContent = digits;
  shown.setAttribute("aria-label", `The digits are ${digits.split("").join(" ")}`);

  choices.append(
    shown,
    pill("They match", async () => {
      await ask("confirmPhone");
      await renderPhone();
      $("phone-note").textContent =
        `Paired with ${named}. It will be reached when it is open on this network.`;
    }),
    pill("They do not", async () => {
      await ask("forgetPhone");
      await renderPhone();
      $("phone-note").textContent =
        "Nothing was paired. Two different numbers mean something else answered - " +
        "try again on a network you trust.";
    })
  );

  $("phone-note").textContent =
    `${capitalised(named)} is showing six digits. They have to be these, character for character.`;
}

function leaveSetup() {
  $("setup").hidden = true;
  document.removeEventListener("keydown", onSetupKey);
  refresh().catch((error) => fault(`Could not refresh: ${error.message}`));
}

function onSetupKey(event) {
  if (event.key === "Escape") {
    event.preventDefault();
    leaveSetup();
  }
}

// ---- Workings ----
//
// How one thing works, drawn at this reader's own temperature. The book this
// is named for is organised by principle rather than by machine, and its real
// payload is the cross-reference: the same idea turning up under a dozen
// unrelated objects is what makes learning the idea feel worth it.
//
// Two rules govern everything below, and both come from ADR-0013:
//
//   1. A gap is named, never a gate. A principle you do not hold annotates the
//      page and says where to go first. It never withholds it. Gating curiosity
//      behind prerequisites would destroy the one property this surface has
//      that the roadmap does not - that you can open it anywhere.
//   2. Every name is a door. The trail is the navigation, which is why this is
//      a mode rather than a pane.

/** Where the reader has been, oldest first. The last entry is the open page. */
const trail = [];

const YOU = {
  unlit: "You have not met this one yet.",
  seen: "You have read about this.",
  encoded: "You have written about this in your own words.",
  mastered: "You know this one.",
  cooling: "You knew this. It is slipping.",
};

/** One concept as a pressable star: its colour is this reader's warmth for it. */
function star(lit) {
  const el = document.createElement("button");
  el.type = "button";
  el.className = "star";
  el.dataset.state = lit.state;
  el.title = TEMPERATURE_WORDS[lit.state] ?? "";
  el.append(pip(lit.state), document.createTextNode(conceptName(lit.concept)));
  el.addEventListener("click", () => openWorkings(lit.concept));
  return el;
}

/**
 * One titled group of stars, or nothing at all.
 *
 * An empty section is omitted rather than shown empty: the graph is thin in
 * places, and four headings with nothing under them would read as a broken
 * page instead of an honest one.
 */
function part(label, lit, hidden = 0) {
  if (lit.length === 0) return null;

  const section = document.createElement("section");
  section.className = "part";

  const heading = document.createElement("span");
  heading.className = "label";
  heading.textContent = label;

  const stars = document.createElement("div");
  stars.className = "stars";
  for (const one of lit) stars.appendChild(star(one));

  // The count of what did not fit travels from the core, so this can say how
  // many are missing rather than letting the list appear to end.
  if (hidden > 0) {
    const more = document.createElement("span");
    more.className = "more";
    more.textContent = `+${hidden} more`;
    stars.appendChild(more);
  }

  section.append(heading, stars);
  return section;
}

/**
 * The one sentence that makes a gap useful.
 *
 * It names the missing principle and points at it - the honest version of a
 * paywall on understanding. The page below it renders in full either way.
 */
function gapline(page) {
  const el = $("workings-gap");
  el.replaceChildren();

  const gaps = page.gaps ?? [];

  // Nothing underneath means nothing to say. A page with no principles is not a
  // page with no gaps worth announcing - it is a page the graph does not reach
  // yet, and "you hold everything underneath this" would be a lie about an
  // empty set.
  if ((page.rests_on ?? []).length === 0) {
    el.hidden = true;
    return;
  }

  el.hidden = false;

  if (gaps.length === 0) {
    el.textContent = "You already hold everything underneath this.";
    return;
  }

  const first = document.createElement("button");
  first.type = "button";
  first.className = "name";
  first.textContent = conceptName(gaps[0]);
  first.addEventListener("click", () => openWorkings(gaps[0]));

  if (gaps.length === 1) {
    el.append(
      document.createTextNode("One part of this will not land yet: "),
      first,
      document.createTextNode(". Start there.")
    );
  } else {
    el.append(
      document.createTextNode(`${gaps.length} of the ideas underneath are not yours yet. Start with `),
      first,
      document.createTextNode(".")
    );
  }
}

function renderWorkings(page) {
  $("workings-title").textContent = conceptName(page.concept);
  $("workings-pip").dataset.state = page.state;

  const you = YOU[page.state] ?? "";
  // Curiosity feeds the same second brain: an evening spent reading leaves the
  // map measurably different in the morning, and the page says so once.
  $("workings-you").textContent = page.lit ? `${you} Opening this lit it on your map.` : you;

  gapline(page);

  const sections = $("workings-sections");
  sections.replaceChildren();

  const shown = page.same_principles ?? [];
  const built = [
    part("Stands on", page.rests_on ?? []),
    part("Inside it", page.made_of ?? []),
    part("Shown by", page.shown_by ?? []),
    part("The same idea elsewhere", shown, (page.same_principles_total ?? 0) - shown.length),
  ].filter(Boolean);

  for (const section of built) sections.appendChild(section);
  $("workings-empty").hidden = built.length > 0;

  const legend = $("workings-legend");
  legend.replaceChildren();
  const present = new Set(
    [page.rests_on ?? [], page.made_of ?? [], page.shown_by ?? [], shown]
      .flat()
      .map((one) => one.state)
  );
  for (const state of TEMPERATURES) {
    if (!present.has(state)) continue;
    const item = document.createElement("li");
    item.append(pip(state), document.createTextNode(TEMPERATURE_WORDS[state]));
    legend.appendChild(item);
  }

  const back = $("workings-back");
  const previous = trail[trail.length - 2];
  back.hidden = previous === undefined;
  if (previous !== undefined) {
    back.replaceChildren(svgOf(GLYPHS.chevron, "0 0 8 14"), document.createTextNode(conceptName(previous)));
  }

  renderAi(page.concept).catch((error) => {
    $("ai-concept-trouble").hidden = false;
    $("ai-concept-trouble").textContent = error.message;
  });

  $("workings-body").scrollTop = 0;
}

/** Fetches and draws one page. The trail is the caller's business. */
async function showWorkings(concept) {
  const page = await ask("workings", { concept });

  if (page?.error) {
    fault(`Could not open that: ${page.error}`);
    return false;
  }

  renderWorkings(page);
  return true;
}

/** Opens a concept, adding it to the trail. Every star on the page calls this. */
async function openWorkings(concept) {
  trail.push(concept);

  if (!(await showWorkings(concept))) {
    trail.pop();
    return;
  }

  $("workings").hidden = false;
  document.addEventListener("keydown", onWorkingsKey);
  // The title, not the Close button: focus has to leave whatever is behind the
  // overlay, and parking it on Close makes Enter throw the page away. Escape
  // works either way - the listener is on the document.
  $("workings-title").focus();
}

/**
 * One step back up the trail, or out if there is nowhere to go back to.
 *
 * Escape does this rather than closing outright, because on this surface
 * "where I just was" is a real place. Close is always one press away and is
 * labelled as such.
 */
async function backWorkings() {
  if (trail.length <= 1) {
    leaveWorkings();
    return;
  }
  trail.pop();
  await showWorkings(trail[trail.length - 1]);
}

function leaveWorkings() {
  trail.length = 0;
  $("workings").hidden = true;
  document.removeEventListener("keydown", onWorkingsKey);
  // Reading lights stars, so the map behind this is now out of date.
  refresh().catch((error) => fault(`Could not refresh: ${error.message}`));
}

function onWorkingsKey(event) {
  if (event.key === "Escape") {
    event.preventDefault();
    backWorkings();
  }
}

// ---- wiring ----


let lastNodes = [];

/** The core's landscape and the moon's share, as `refresh` last read them. */
let lastScene = null;
let lastRecall = null;

/** Where the Map's stars are, as the last paint left them. */
let atlasStars = [];

function selectPane(name) {
  for (const button of document.querySelectorAll(".nav-btn")) {
    button.setAttribute("aria-selected", String(button.dataset.pane === name));
  }
  for (const pane of document.querySelectorAll(".pane")) {
    pane.classList.toggle("on", pane.id === name);
  }
  // The sliver belongs to Today; the Map pane draws its own, larger sky - and
  // the ruler is the sliver's horizon, so it goes with it.
  $("sliver").hidden = name === "map";
  $("ticks").classList.toggle("off", name === "map");

  // A canvas laid out by flex has no size until its pane is shown, so the map
  // can only be drawn once it is visible.
  if (name === "map") atlas(lastNodes);
}

async function refresh() {
  const [today, inbox, nodes, check, named, diagnoses, exams, scene] = await Promise.all([
    ask("today"),
    ask("inbox"),
    // The path, not only what has been touched (ADR-0058): every concept on
    // the paths the reader follows, lit where they have been and a ring
    // everywhere else. `mapNodes` alone drew three dots in an empty box.
    ask("sky"),
    ask("checkIn", { minutes: setup.minutes }),
    Object.keys(titles).length ? Promise.resolve(titles) : ask("titles"),
    ask("diagnose"),
    Object.keys(examNames).length ? Promise.resolve(null) : ask("exams"),
    // The landscape (ADR-0094). Allowed to fail: a sky is drawn in its place.
    ask("scene"),
  ]);

  for (const response of [today, inbox, nodes]) {
    if (response?.error) throw new Error(response.error);
  }

  if (named && !named.error) titles = named;
  if (Array.isArray(exams)) examNames = Object.fromEntries(exams.map((exam) => [exam.id, exam.name]));
  stateOf = new Map(nodes.map((node) => [node.id, node.state]));
  lastNodes = nodes;
  lastScene = scene && !scene.error ? readScene(scene) : null;
  lastRecall = typeof today?.recall === "number" ? today.recall : null;
  const offered = new Set((check?.error ? [] : check?.plan ?? []).map((step) => step.kind));
  renderToday(today, Array.isArray(diagnoses) ? diagnoses : [], offered);
  renderInbox(inbox);
  renderMap(nodes);

  // The companion is the one thing here allowed to fail quietly. If it cannot
  // answer, the popup is still a working popup — everything above this line is
  // the app, and this line is the personality.
  renderCompanion(check?.error ? null : check);
}

async function savePage() {
  const button = $("save-page");
  button.disabled = true;
  button.textContent = "Saving…";

  try {
    const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
    if (!tab?.id) throw new Error("no active tab");

    // The content script does the extracting; it is the only context with the
    // page's DOM. The popup just asks.
    await chrome.tabs.sendMessage(tab.id, { cmd: "capturePage" });

    // The save is a round trip through the content script and back, so give it
    // a beat before asking what changed.
    await new Promise((resolve) => setTimeout(resolve, 350));
    await refresh();
    button.textContent = "Saved";
  } catch (error) {
    button.textContent = "Save this page";
    fault(
      /Receiving end does not exist/i.test(error.message)
        ? "This page will not let extensions run. Chrome blocks its own pages and the web store."
        : `Could not save: ${error.message}`
    );
  } finally {
    setTimeout(() => {
      button.disabled = false;
      button.textContent = "Save this page";
    }, 1200);
  }
}

// "WED 23 SEP", as the phone's eyebrow writes it - built by hand, because a
// locale's short month is "Sept" in one and "Sep." in another.
{
  const d = new Date();
  $("today-date").textContent =
    ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][d.getDay()] + " " + d.getDate() + " " +
    ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][d.getMonth()];
}

for (const button of document.querySelectorAll(".nav-btn")) {
  button.addEventListener("click", () => selectPane(button.dataset.pane));
}
$("save-page").addEventListener("click", savePage);

// The card reveals on a click as well as on space: the popup is opened with a
// keystroke and used with a mouse, and it should not care which you reach for.
// Every star is a door into how that thing works. The Map stopped being only a
// picture the moment there was a page to open underneath it.
$("atlas").addEventListener("click", (event) => {
  const box = $("atlas").getBoundingClientRect();
  const found = starAt(event.clientX - box.left, event.clientY - box.top);
  if (found) openWorkings(found.id);
});

// The pointer says which stars are doors. Without it the only way to discover
// that the map is pressable is to press an empty patch of sky and get nothing.
$("atlas").addEventListener("mousemove", (event) => {
  const box = $("atlas").getBoundingClientRect();
  $("atlas").style.cursor = starAt(event.clientX - box.left, event.clientY - box.top)
    ? "pointer"
    : "default";
});

fillDials();
$("companion-tune").addEventListener("click", openSetup);
$("setup-close").addEventListener("click", leaveSetup);

$("export-btn").addEventListener("click", exportArchive);

// The visible button drives the hidden input, because a bare file input cannot
// be styled to look like anything else and this one has to sit next to a
// button that is not one.
$("import-btn").addEventListener("click", () => $("import-file").click());
$("import-file").addEventListener("change", async (event) => {
  const [file] = event.target.files;
  // Cleared before the await so choosing the same file twice fires `change`
  // again — otherwise a failed import cannot be retried without picking a
  // different file first.
  event.target.value = "";
  await importArchive(file);
});

$("drift-save").addEventListener("click", () => setDrifting(true));

$("routine-hour").addEventListener("change", async (event) => {
  setup.hour = Number(event.target.value);
  await saveRoutine();
});

$("routine-minutes").addEventListener("change", async (event) => {
  setup.minutes = Number(event.target.value);
  await saveRoutine();
});

// ---- the reader's own AI (ADR-0070) ----
//
// Two questions and one rule: **nothing is asked without a press.** Every call
// spends the reader's own key, so an answer already paid for is drawn the
// moment a page opens — the cache is checked first, every time — and anything
// new needs a finger on it.
//
// The key never comes back to this file. The popup asks the worker for words
// and is given words; it never sees the key, the request, or the socket.

/** The concept the AI block on the workings page is about. */
let aiConcept = null;

/** Providers, as the core lists them. Fetched once per popup. */
let aiProviders = null;

/** What is set up right now, and whether a key is stored. */
let aiState = { setup: null, ready: false, safely: false };

/** Which provider the setup screen has selected, before Save. */
let aiPicked = null;

/**
 * Draws the block on a concept page.
 *
 * Three states: an answer already bought, an offer, or an offer that explains
 * it needs a key first. Never a spinner where an answer used to be — a reader
 * who has paid for one should see it again without paying twice.
 */
async function renderAi(concept) {
  aiConcept = concept;
  const said = $("ai-concept-said");
  const source = $("ai-concept-source");
  const trouble = $("ai-concept-trouble");
  const ask_ = $("ai-concept-ask");

  trouble.hidden = true;
  said.hidden = true;
  source.hidden = true;
  ask_.hidden = false;
  $("ai-concept-title").textContent = "Explain this to me";

  aiState = (await ask("aiSetup")) ?? aiState;
  $("ai-concept-sub").textContent = aiState.setup
    ? "One call, on your own key"
    : "Needs a key of your own · one press to add it";

  const held = await ask("aiRemembered", { about: "concept", subject: concept });
  if (held?.said) {
    said.textContent = held.said;
    said.hidden = false;
    source.hidden = false;
    ask_.hidden = true;
  }
}

/** Asks, and pays for it. */
async function askAi() {
  // No key yet: offer the thing that fixes it rather than an error.
  if (!aiState.setup) {
    leaveWorkings();
    await openSetup();
    $("ai-key").focus();
    return;
  }

  const concept = aiConcept;
  $("ai-concept-title").textContent = "Asking…";
  $("ai-concept-ask").disabled = true;
  $("ai-concept-trouble").hidden = true;

  const answer = await ask("aiAsk", { about: "concept", subject: concept });

  $("ai-concept-ask").disabled = false;
  $("ai-concept-title").textContent = "Explain this to me";

  // The page may have moved on while the provider was thinking.
  if (aiConcept !== concept) return;

  if (answer?.error) {
    $("ai-concept-trouble").textContent = answer.error;
    $("ai-concept-trouble").hidden = false;
    return;
  }

  $("ai-concept-said").textContent = answer.said;
  $("ai-concept-said").hidden = false;
  $("ai-concept-source").hidden = false;
  $("ai-concept-ask").hidden = true;
}

/** The provider list and the key field, on the setup screen. */
async function renderAiSetup() {
  aiState = (await ask("aiSetup")) ?? aiState;
  if (!aiProviders) aiProviders = (await ask("aiProviders")) ?? [];
  aiPicked = aiPicked ?? aiProviders.find((one) => one.id === aiState.setup?.provider) ?? null;

  const choices = $("ai-choices");
  choices.replaceChildren();
  for (const provider of aiProviders) {
    const button = document.createElement("button");
    button.type = "button";
    button.className = "choice";
    button.textContent = provider.name;
    button.setAttribute("aria-pressed", String(aiPicked?.id === provider.id));
    button.addEventListener("click", () => {
      aiPicked = provider;
      $("ai-model").value = provider.model ?? "";
      renderAiSetup();
    });
    choices.appendChild(button);
  }

  if ($("ai-model").value === "" && aiPicked) $("ai-model").value = aiPicked.model ?? "";

  // **Where the key sits, stated rather than implied.** A browser extension has
  // no keystore; the phone says the same thing when it falls back to a file.
  const note = aiPicked?.note ? `${aiPicked.note} ` : "";
  $("ai-state").textContent = aiState.ready
    ? `${aiState.setup.provider} · ${aiState.setup.model}. The key is kept in this browser, unencrypted — a browser extension has no keystore. It never enters your log.`
    : `${note}The key is kept in this browser, unencrypted — a browser extension has no keystore. It never enters your log.`;
}

async function saveAi() {
  $("ai-trouble").hidden = true;
  if (!aiPicked) {
    $("ai-trouble").textContent = "Choose a provider first.";
    $("ai-trouble").hidden = false;
    return;
  }

  const chosen = {
    provider: aiPicked.id,
    dialect: aiPicked.dialect,
    base_url: aiPicked.base_url,
    model: $("ai-model").value.trim() || aiPicked.model,
  };

  // The core checks the address before anything is stored, so "that would send
  // your key over the open internet" is said while the reader is still looking
  // at the field (I-53).
  const answer = await ask("aiUse", { chosen, key: $("ai-key").value });
  if (answer?.error) {
    $("ai-trouble").textContent = answer.error;
    $("ai-trouble").hidden = false;
    return;
  }

  $("ai-key").value = "";
  await renderAiSetup();
}

async function forgetAi() {
  await ask("aiForget");
  aiPicked = null;
  $("ai-key").value = "";
  $("ai-model").value = "";
  await renderAiSetup();
}

$("ai-concept-ask").addEventListener("click", () => {
  askAi().catch((error) => {
    $("ai-concept-trouble").textContent = error.message;
    $("ai-concept-trouble").hidden = false;
  });
});

$("ai-save").addEventListener("click", () => {
  saveAi().catch((error) => {
    $("ai-trouble").textContent = error.message;
    $("ai-trouble").hidden = false;
  });
});

$("ai-forget").addEventListener("click", () => {
  forgetAi().catch((error) => {
    $("ai-trouble").textContent = error.message;
    $("ai-trouble").hidden = false;
  });
});

$("workings-back").addEventListener("click", backWorkings);
$("workings-close").addEventListener("click", leaveWorkings);

$("qcard").addEventListener("click", reveal);
$("review-quit").addEventListener("click", leaveReview);
$("close-done").addEventListener("click", leaveReview);

// The palette changes with the OS, and the canvas has already been painted.
window.matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => {
  renderMap(lastNodes);
});

refresh().catch((error) => {
  console.error("[constellation]", error);
  fault(
    /newer build|schema/i.test(error.message)
      ? "Your saved items were written by a newer version. Nothing was lost, but this build cannot read them."
      : `Something went wrong: ${error.message}`
  );
});

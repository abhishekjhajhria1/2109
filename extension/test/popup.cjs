// The popup, actually running.
//
//   node extension/test/popup.cjs
//
// `popup.js` is 2,000 lines and the most-used interface in the product, and
// until 20 Sep 2026 **nothing had ever executed a line of it**. `wiring.cjs`
// compares the manifest and the markup against the source as text, which
// catches a missing id and an unhandled command; it cannot catch a function
// that does not exist.
//
// That is not hypothetical. Ten identifiers — `row`, `pip`, `chevron`,
// `svgOf`, `KIND_GLYPHS`, `conceptName`, `triageButton`, `formatMinutes`,
// `census` and `renderToday` — were sitting in `lib/when.js`, unexported,
// while this file called every one of them. The popup threw a
// `ReferenceError` on its first render and every static check in the repo was
// green.
//
// # What this proves, and what it does not
//
// It proves the module **loads and evaluates**: every top-level binding
// resolves, every listener registers, and the renderers can be called against
// a fake DOM without reaching for something that is not there. That is the
// class of bug above and it is the one no other harness can see.
//
// It is not a browser. Layout, canvas drawing, focus order and the real
// `chrome` API are all faked or absent, and the file says so rather than
// implying a coverage it does not have.

"use strict";

const fs = require("fs");
const path = require("path");
const vm = require("vm");

let failures = 0;
let checks = 0;
function check(label, condition, detail = "") {
  checks++;
  if (condition) console.log(`  ok    ${label}`);
  else {
    console.log(`  FAIL  ${label} ${detail}`);
    failures++;
  }
}

// ---- the smallest DOM popup.js will run against ----
//
// About thirty calls. Hand-rolled, per the README: no npm install, the same
// way `worker.cjs` hand-rolls `chrome` and IndexedDB.

class El {
  constructor(tag) {
    this.tagName = String(tag).toUpperCase();
    this.children = [];
    this.parent = null;
    this.style = {};
    this.dataset = {};
    this.classList = {
      _set: new Set(),
      add: (...c) => c.forEach((x) => this.classList._set.add(x)),
      remove: (...c) => c.forEach((x) => this.classList._set.delete(x)),
      toggle: (c, on) => (on ? this.classList._set.add(c) : this.classList._set.delete(c)),
      contains: (c) => this.classList._set.has(c),
    };
    this.textContent = "";
    this.hidden = false;
    this.listeners = {};
    this.attributes = {};
  }

  appendChild(child) {
    child.parent = this;
    this.children.push(child);
    return child;
  }

  append(...kids) {
    for (const kid of kids) this.appendChild(kid);
  }

  replaceChildren(...kids) {
    this.children = [];
    for (const kid of kids) this.appendChild(kid);
  }

  remove() {
    if (this.parent) this.parent.children = this.parent.children.filter((c) => c !== this);
  }

  setAttribute(name, value) {
    this.attributes[name] = String(value);
  }
  getAttribute(name) {
    return this.attributes[name] ?? null;
  }
  addEventListener(kind, fn) {
    (this.listeners[kind] ??= []).push(fn);
  }
  removeEventListener() {}
  focus() {}
  blur() {}
  click() {
    for (const fn of this.listeners.click ?? []) fn({ preventDefault() {}, stopPropagation() {} });
  }

  /** Canvas, so the sky and the atlas can be drawn at without a renderer. */
  getContext() {
    return new Proxy(
      {},
      {
        get: (_, key) => {
          if (key === "canvas") return this;
          return () => {};
        },
        set: () => true,
      },
    );
  }

  getBoundingClientRect() {
    return { left: 0, top: 0, right: 320, bottom: 200, width: 320, height: 200 };
  }

  all() {
    return [this, ...this.children.flatMap((c) => c.all())];
  }

  text() {
    return [this.textContent, ...this.children.map((c) => c.text())].join("");
  }

  querySelector() {
    return null;
  }
  querySelectorAll() {
    return [];
  }
  get firstChild() {
    return this.children[0] ?? null;
  }
  get lastElementChild() {
    return this.children[this.children.length - 1] ?? null;
  }
  get offsetWidth() {
    return 320;
  }
  get clientWidth() {
    return 320;
  }
}

/**
 * Every element `popup.html` declares, so `$("id")` finds what the real page
 * would.
 *
 * Read from the markup rather than listed here, deliberately: a hand-kept list
 * goes stale exactly when somebody adds the element that needed it, which is
 * the same argument `wiring.cjs` makes about its own derived lists.
 */
function idsInMarkup() {
  const html = fs.readFileSync(
    path.join(__dirname, "..", "src", "popup.html"),
    "utf8",
  );
  return [...html.matchAll(/id="([^"]+)"/g)].map((m) => m[1]);
}

function load() {
  const byId = new Map();
  const root = new El("html");
  root.documentElement = root;
  root.body = root.appendChild(new El("body"));

  for (const id of idsInMarkup()) {
    const el = new El(id.includes("canvas") || id === "sliver" ? "canvas" : "div");
    el.id = id;
    byId.set(id, el);
    root.body.appendChild(el);
  }

  root.createElement = (tag) => new El(tag);
  root.createElementNS = (_ns, tag) => new El(tag);
  root.createTextNode = (t) => {
    const n = new El("#text");
    n.textContent = t;
    return n;
  };
  root.getElementById = (id) => byId.get(id) ?? null;
  root.querySelector = () => null;
  root.querySelectorAll = () => [];
  root.addEventListener = (kind, fn) => (root.listeners[kind] ??= []).push(fn);
  root.removeEventListener = () => {};
  root.fire = (kind, event = {}) => {
    for (const fn of root.listeners[kind] ?? []) fn(event);
  };

  const sent = [];
  const sandbox = {
    document: root,
    window: {
      matchMedia: () => ({ matches: false, addEventListener() {} }),
      devicePixelRatio: 1,
      close() {},
      addEventListener() {},
    },
    navigator: { language: "en-GB" },
    chrome: {
      runtime: {
        sendMessage: (m) => {
          sent.push(m);
          return Promise.resolve(REPLIES[m?.cmd] ?? { ok: true });
        },
        getURL: (p) => p,
      },
      tabs: { query: async () => [{ id: 1, url: "https://example.test/" }], create() {} },
      action: { setBadgeText() {} },
    },
    setTimeout: () => 0,
    clearTimeout: () => {},
    requestAnimationFrame: () => 0,
    getComputedStyle: () => ({ getPropertyValue: () => "#888888" }),
    URL: { createObjectURL: () => "blob:x", revokeObjectURL() {} },
    Blob: class {},
    console: { error() {}, log() {}, warn() {} },
  };
  sandbox.globalThis = sandbox;
  sandbox.self = sandbox;

  const src = fs
    .readFileSync(path.join(__dirname, "..", "src", "popup.js"), "utf8")
    // The one rewrite, and the same one `worker.cjs` makes: `vm` has no module
    // loader, so the single import is replaced by the real function, loaded
    // here for real rather than faked.
    .replace(/^import \{ whenChoices \} from "\.\/lib\/when\.js";$/m, "")
    // And the landscape's painter (ADR-0094), a module of pure functions:
    // inlined whole with its `export`s dropped, so the popup calls the shipped
    // painter rather than a stand-in.
    .replace(/^import \{[^}]*\} from "\.\/lib\/scene\.js";$/m, "");

  const context = vm.createContext(sandbox);
  vm.runInContext(
    `const whenChoices = ${whenChoicesSource()};\n${sceneSource()}\n${src}`,
    context,
    { filename: "popup.js" },
  );
  // `const` and `let` at the top level of a script land in the context's
  // **lexical** environment, not on the global object - so `sandbox.plural` is
  // undefined for a binding that exists perfectly well. Evaluating an
  // expression in the same context is the way to see them.
  const probe = (expression) => vm.runInContext(expression, context);

  return { sandbox, root, byId, sent, probe };
}

/** `lib/scene.js` as a script: the same file, its `export` keywords removed. */
function sceneSource() {
  return fs
    .readFileSync(path.join(__dirname, "..", "src", "lib", "scene.js"), "utf8")
    .replace(/^export /gm, "");
}

/** The real `whenChoices`, as source, so the popup runs the shipped one. */
function whenChoicesSource() {
  const src = fs.readFileSync(
    path.join(__dirname, "..", "src", "lib", "when.js"),
    "utf8",
  );
  const from = src.indexOf("function whenChoices");
  return src.slice(from).replace(/^function whenChoices/, "function");
}

/** What the worker answers, per command. Only the shapes the popup reads. */
const REPLIES = {
  today: {
    headline: "Nothing due.",
    due_cards: 0,
    due_minutes: 0,
    inbox_count: 2,
    inbox_minutes: 7,
    slipping: 0,
    next_to_learn: [],
    census: { unlit: 4, seen: 1 },
    exams: [],
    offer: null,
    concepts_known: 1,
    mastered: 0,
  },
  inbox: [
    {
      id: "cap-1",
      title: "A lecture on priors",
      url: "https://example.test/a",
      kind: "video",
      minutes: 42,
      highlights: 0,
    },
    {
      id: "cap-2",
      title: "An article",
      url: "https://example.test/b",
      kind: "article",
      minutes: 6,
      highlights: 2,
      remind_at: 1_700_000_000_000,
    },
  ],
  mapNodes: [{ id: "prob/bayes", state: "seen", recall: 0.8 }],
  ladder: [
    { feature: "highlighting", position: 1, needs: "captures_saved", count: 5, met: true, enabled: true, handled: false },
    { feature: "flashcards", position: 2, needs: "highlights_made", count: 3, met: false, enabled: false, handled: false },
    { feature: "map", position: 4, needs: "exams_chosen", count: 1, met: false, enabled: false, handled: false },
  ],
  exams: [],
  routine: { days: [], hour: 19, minutes: 25 },
  checkIn: { said: null, plan: [] },
  phone: { paired: false },
  pill: { on: true, hidden: [], here: false, host: "" },
  enableEverything: { ok: true, turned: 2 },
};

// ---- it loads at all ----
//
// The check that was missing. Every top-level binding has to resolve and every
// listener has to register; a `ReferenceError` anywhere in the module body
// fails here rather than in somebody's browser.

let page;
{
  let thrown = null;
  try {
    page = load();
  } catch (error) {
    thrown = error;
  }
  check(
    "the popup module evaluates",
    thrown === null,
    thrown ? `${thrown.name}: ${thrown.message}` : "",
  );
  if (thrown) {
    console.log(`\n${failures} of ${checks} FAILED`);
    process.exit(1);
  }
}

// ---- and every renderer it calls actually exists ----
//
// Named one by one rather than swept, so a failure says which. Each was
// undefined in `popup.js` until the renderers were put back beside the
// constants they use.

for (const name of [
  "row",
  "pip",
  "tile",
  "chevron",
  "svgOf",
  "conceptName",
  "triageButton",
  "formatMinutes",
  "census",
  "headline",
  "renderToday",
  "renderInbox",
  "renderMap",
  "renderArrived",
  "renderPill",
  "renderSetup",
]) {
  check(`${name} is defined`, typeof page.sandbox[name] === "function");
}

for (const name of ["KIND_GLYPHS", "GLYPHS", "SVG_NS", "plural"]) {
  check(`${name} resolves`, page.probe(`typeof ${name}`) !== "undefined");
}

// ---- the renderers run ----

{
  const built = page.sandbox.row({
    state: "seen",
    glyph: "article",
    title: "A lecture on priors",
    sub: "42 min",
  });
  check("a row builds", built instanceof Object);
  check("and carries its title", built.text().includes("A lecture on priors"));
  check("and its detail", built.text().includes("42 min"));
}

{
  page.sandbox.renderInbox(REPLIES.inbox);
  const rows = page.byId.get("inbox-rows");
  check("the library draws a row per item", rows.children.length === 2);
  check("with the saved title on it", rows.text().includes("A lecture on priors"));
  check("the empty state goes when there is something", page.byId.get("inbox-empty").hidden);
}

{
  page.sandbox.renderInbox([]);
  check("and comes back when there is not", page.byId.get("inbox-empty").hidden === false);
}

{
  page.sandbox.renderToday(REPLIES.today);
  const said = page.byId.get("headline").text();
  check("today writes a headline", said.trim().length > 0, said);

  // **The core's sentence, as the phone reads it** (I-9). Until 24 Sep 2026
  // the popup composed its own from the counts ("2 things waiting") while the
  // phone used `today.headline`, and this harness said so in a comment.
  check(
    "and it is the one the core sent, not one composed from the counts",
    said.trim() === REPLIES.today.headline && !said.includes("things waiting"),
    said,
  );
  check("with nothing under it when there is no finding", page.byId.get("headline-sub").hidden === true);

  // Where the core found a missing foundation, that leads - in the phone's
  // words, with the core's names.
  page.sandbox.renderToday(REPLIES.today, [
    { card: "c1", concept: "quant/arithmetic/fractions", lapses: 3,
      missing_prerequisites: ["quant/arithmetic/integers"], verdict: "missing_foundation" },
  ]);
  const diagnosed = page.byId.get("headline").text();
  check("a missing foundation leads Today", diagnosed.startsWith("You keep missing "), diagnosed);
  check("and says what it stands on",
    page.byId.get("headline-sub").text().includes("something you have not learned yet"));
}

// ---- what arrived, and turning the rest on (ADR-0071) ----
//
// The extension had no ladder screen at all, which made progressive disclosure
// indistinguishable from missing features on the half most people install
// first.

async function ladderTests() {
  await page.sandbox.renderArrived();

  const rows = page.byId.get("arrived-rows");
  check("the receipt lists what has arrived", rows.children.length === 1);
  check("by name, not by id", rows.text().includes("Highlighting"));
  check("with the reason it did", rows.text().includes("After saving 5 things"));

  const note = page.byId.get("arrived-note");
  check("and says how many are still waiting", note.textContent.includes("2 features"));
  check(
    "without implying they are earned",
    note.textContent.includes("Nothing is held back as a reward"),
  );

  const choices = page.byId.get("arrived-choices");
  check("a way out is offered", choices.children.length === 1);
  check("and it says what it does", choices.text().includes("Turn everything on"));

  choices.children[0].click();
  await new Promise((r) => setImmediate(r));
  check(
    "pressing it asks the worker to turn them on",
    page.sent.some((m) => m.cmd === "enableEverything"),
  );

  // A reader with nothing outstanding is told so rather than shown a button
  // that would do nothing.
  REPLIES.ladder = REPLIES.ladder.map((r) => ({ ...r, enabled: true }));
  await page.sandbox.renderArrived();
  check(
    "a reader with everything on is told nothing was held back",
    page.byId.get("arrived-note").textContent === "Nothing has been held back.",
  );
  check("and offered no button", page.byId.get("arrived-choices").children.length === 0);

  // ---- the button on the page (ADR-0079) ----
  //
  // It can be turned off from the page, so it has to be turnable back on from
  // somewhere that is not the page - otherwise the last thing a reader pressed
  // was a one-way door out of the only visible way into the product.

  {
    await page.sandbox.renderPill();
    const choices = page.byId.get("pill-choices");
    check("the switch offers both states", choices.children.length === 2);
    check("and says which it is on", choices.children[0].getAttribute("aria-checked") === "true");
    check(
      "the note says what it is without promising a count",
      page.byId.get("pill-note").textContent.includes("never shows a count"),
    );
  }

  {
    REPLIES.pill = { on: false, hidden: [], here: false, host: "" };
    await page.sandbox.renderPill();
    check(
      "a reader who turned it off is told the other ways in still work",
      page.byId.get("pill-note").textContent.includes("Alt+S"),
    );
    check(
      "and can turn it back on",
      page.byId.get("pill-choices").children[0].getAttribute("aria-checked") === "false",
    );

    page.byId.get("pill-choices").children[0].click();
    await new Promise((r) => setImmediate(r));
    check(
      "which says so once",
      page.sent.some((m) => m.cmd === "pillSet" && m.on === true),
    );
  }

  {
    REPLIES.pill = { on: true, hidden: ["mail.example.test", "bank.example.test"], here: false, host: "" };
    await page.sandbox.renderPill();
    check(
      "sites it was hidden on are named, not counted at",
      page.byId.get("pill-note").textContent.includes("mail.example.test"),
    );

    const sites = page.byId.get("pill-sites");
    check("and can be undone in one press", sites.children.length === 1);
    sites.children[0].click();
    await new Promise((r) => setImmediate(r));
    check(
      "which names each site it is unhiding",
      page.sent.filter((m) => m.cmd === "pillSet" && m.showHost).length === 2,
    );
  }

  // ---- the phone (ADR-0069, link v2 since ADR-0190) ----
  //
  // The core says when one side waits on an update (`say`), and the popup
  // shows that sentence as it came. A phone that answered with a no was
  // reached, so the reader is not told to go and open the app.

  {
    const older =
      "The other device has an older Saekhi. Update Saekhi there to give it this device's changes.";
    // What the phone's listener really sends as its name: its kind word.
    REPLIES.phone = {
      paired: true, name: "Phone", kind: "phone", host: "192.168.1.20", port: 47312,
      reachedAt: null, why: null, answered: false, say: older, pending: false,
    };
    await page.sandbox.renderPhone();
    const note = page.byId.get("phone-note");
    check("the phone's status carries the core's sentence about an update, as it said it",
      note.textContent.includes(older), note.textContent);
    check("the phone is called your phone, not by the kind word it sends as its name",
      note.textContent.startsWith("Your phone at 192.168.1.20") && !note.textContent.includes("Phone at"),
      note.textContent);

    const reach = async (reply) => {
      REPLIES.reachPhone = reply;
      page.byId.get("phone-choices").children[0].click();
      await new Promise((r) => setImmediate(r));
      return note.textContent;
    };

    const newer =
      "The other device has a newer Saekhi. Update Saekhi on this device to get its changes.";
    const met = await reach({ paired: true, reached: true, sent: 2, took: 0, say: newer });
    check("an exchange says what crossed, then what waits on an update",
      met === `Reached your phone: sent 2 entries. ${newer}`, met);

    const update = "Update Saekhi on the phone. Its version cannot talk to this browser yet.";
    const stale = await reach({
      paired: true, reached: false, answered: true, why: update, sent: 0, took: 0, say: null,
    });
    check("a phone that has no /link/v2 asks for the update and nothing else",
      stale === update, stale);

    const swapped = await reach({
      paired: true, reached: false, answered: true, sent: 0, took: 0, say: null,
      why: "a message did not open: it was changed on the way, or it is from a device this one is not paired with",
    });
    check("an answer that did not open is said as a sentence, not as a phone that is not open",
      swapped.startsWith("A message did not open") && swapped.endsWith(".") &&
        !swapped.includes("Open Saekhi on your phone"),
      swapped);

    const away = await reach({
      paired: true, reached: false, answered: false, why: "Failed to fetch", sent: 0, took: 0, say: null,
    });
    check("a phone that is not open is still told to open it",
      away.startsWith("Could not reach it.") && away.includes("Open Saekhi on your phone"), away);

    // **Reached, with only the core's sentence to say.** The phone is older
    // and took none of this browser's changes, so nothing crossed - and yet
    // "nothing new either way" beside "the other device has an older Saekhi"
    // says two opposite things at once.
    const heldBack = await reach({ paired: true, reached: true, sent: 0, took: 0, say: older });
    check("a reach that crossed nothing but waits on an update does not also say nothing is new",
      heldBack === `Reached your phone. ${older}` && !heldBack.includes("Nothing new"), heldBack);
    const quiet = await reach({ paired: true, reached: true, sent: 0, took: 0, say: null });
    check("and with nothing waiting, it still says nothing is new",
      quiet === "Reached your phone. Nothing new either way.", quiet);
  }

  // ---- why the last try failed, at rest ----
  //
  // The popup used to say "everything you save crosses" under a phone that
  // had just refused every exchange, because the resting status never read
  // `why`. A phone that answered no has to be shown saying no.

  {
    const update = "Update Saekhi on the phone. Its version cannot talk to this browser yet.";
    REPLIES.phone = {
      paired: true, name: "Phone", kind: "phone", host: "192.168.1.20", port: 47312,
      reachedAt: null, why: update, answered: true, say: null, pending: false,
    };
    await page.sandbox.renderPhone();
    const note = page.byId.get("phone-note");
    check("a phone that refused the last exchange shows why at rest, in place of everything crossing",
      note.textContent.includes(update) && !note.textContent.includes("Everything you save crosses"),
      note.textContent);

    // The worker words every refusal for a browser and never passes on the
    // phone's own body ("this device" would read as the browser), so what it
    // gives is shown as it is.
    const notPaired =
      "The phone does not have this browser paired. If you have not tapped They match on it, " +
      "do that there. If it forgot this browser, tap Forget this phone here and pair again.";
    REPLIES.phone.why = notPaired;
    await page.sandbox.renderPhone();
    check("and the worker's words for a phone that does not have this browser paired are shown as they are",
      note.textContent.includes(notPaired) && !note.textContent.includes("Everything you save crosses"),
      note.textContent);

    REPLIES.phone.why = "The phone answered 400.";
    await page.sandbox.renderPhone();
    check("a status the worker has no words for is shown as the bare number, as one sentence",
      note.textContent.includes("The phone answered 400.") && !note.textContent.includes("400..") &&
        !note.textContent.includes("Everything you save crosses"),
      note.textContent);

    // A phone that is not open is the ordinary case: the try reached nothing,
    // and the sentence about being on the same network is the remedy.
    REPLIES.phone.why = "Failed to fetch";
    REPLIES.phone.answered = false;
    await page.sandbox.renderPhone();
    check("a last try that reached nothing says so plainly and keeps what it needs",
      note.textContent.includes("The last try did not reach it.") &&
        note.textContent.includes("Everything you save crosses") &&
        !note.textContent.includes("Failed to fetch"),
      note.textContent);
  }

  // ---- a tablet is a tablet ----
  //
  // The listener answers hello with its kind word as its name, and a tablet
  // listens since link v2. The popup words the device from the kind.

  {
    REPLIES.phone = {
      paired: true, name: "Tablet", kind: "tablet", host: "192.168.1.30", port: 47310,
      reachedAt: null, why: null, answered: false, say: null, pending: false,
    };
    await page.sandbox.renderPhone();
    const note = page.byId.get("phone-note");
    const choices = page.byId.get("phone-choices");
    check("a paired tablet is called your tablet, and is said to need the app open on it",
      note.textContent.startsWith("Your tablet at 192.168.1.30") &&
        note.textContent.includes("open on the tablet") && !/phone/i.test(note.textContent),
      note.textContent);
    check("and its button forgets this tablet",
      choices.children.some((c) => c.textContent === "Forget this tablet"),
      choices.children.map((c) => c.textContent).join(" | "));

    REPLIES.reachPhone = { paired: true, reached: true, sent: 1, took: 0, say: null };
    choices.children[0].click();
    await new Promise((r) => setImmediate(r));
    check("and an exchange with it reached your tablet",
      note.textContent === "Reached your tablet: sent 1 entry.", note.textContent);

    REPLIES.reachPhone = { paired: true, reached: false, answered: false, why: "Failed to fetch", sent: 0, took: 0 };
    choices.children[0].click();
    await new Promise((r) => setImmediate(r));
    check("and one that did not reach it says to open Saekhi on the tablet",
      note.textContent.includes("Open Saekhi on your tablet"), note.textContent);

    page.sandbox.showDigits({ digits: "123 456", name: "Tablet", kind: "tablet" });
    check("pairing with a tablet says your tablet is showing six digits",
      note.textContent.startsWith("Your tablet is showing six digits."), note.textContent);

    // A name that says more than the kind - a phone paired before link v2
    // sent kinds, or a name somebody gave it - is used as it is.
    page.sandbox.showDigits({ digits: "123 456", name: "The kitchen tablet", kind: "tablet" });
    check("and a name that says more than its kind is kept",
      note.textContent.startsWith("The kitchen tablet is showing six digits."), note.textContent);
  }

  // ---- forgotten while it was being reached ----
  //
  // The reader taps Send and receive, then Forget, before the phone answers.
  // The reach comes back saying the phone is not paired any more, and the
  // section is drawn as it now is rather than with a result about nothing.

  {
    REPLIES.phone = {
      paired: true, name: "Phone", kind: "phone", host: "192.168.1.20", port: 47312,
      reachedAt: null, why: null, answered: false, say: null, pending: false,
    };
    await page.sandbox.renderPhone();
    const note = page.byId.get("phone-note");
    const choices = page.byId.get("phone-choices");
    REPLIES.reachPhone = {
      paired: false, reached: false, why: "This phone is not paired any more.", sent: 0, took: 0,
    };
    REPLIES.phone = { paired: false };
    choices.children[0].click();
    await new Promise((r) => setImmediate(r));
    check("a reach that finds the phone forgotten draws the section unpaired",
      choices.children.some((c) => c.className === "code-input") && !note.textContent.includes("Reached"),
      `${choices.children.map((c) => c.className).join(" | ")}: ${note.textContent}`);

    // How to get a code, as the phone has it since link v2: Show my code is
    // under You, then Your devices.
    check("and the pairing hint points at You, then Your devices, then Show my code",
      /You, then Your devices, then Show my code/.test(note.textContent), note.textContent);

    // A phone not showing its code (a 423), as the worker words it for a
    // browser: where Show my code is on the phone.
    const notShowing =
      "The phone is not showing its code. On it, open You, then Your devices, and tap Show my code.";
    REPLIES.pairPhone = { error: notShowing };
    const pair = choices.children.find((c) => c.textContent === "Pair");
    pair.click();
    await new Promise((r) => setImmediate(r));
    check("a phone not showing its code is told as the worker words it, and nothing more",
      note.textContent === notShowing, note.textContent);

    // A reveal that lost a race to another device's hello (a 403).
    const raced = "Another device asked the phone at the same moment. Nothing was paired. Try again.";
    REPLIES.pairPhone = { error: raced };
    choices.children.find((c) => c.textContent === "Pair").click();
    await new Promise((r) => setImmediate(r));
    check("and a pairing that lost a race says so, and that nothing was paired",
      note.textContent === raced, note.textContent);
  }

  console.log(failures ? `\n${failures} of ${checks} FAILED` : `\n${checks} checks\n\nALL PASS`);
  process.exit(failures ? 1 : 0);
}

ladderTests();

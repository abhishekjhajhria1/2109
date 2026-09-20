// The content script, actually running.
//
//   node extension/test/page.cjs
//
// `content.js` is the most-seen interface in the product - it runs on every
// page a reader opens, and its toast confirms every single save - and until
// this file existed nothing executed a line of it. `palette.cjs` reads its
// colour literals as text, which catches a wrong hex and nothing else.
//
// That is the same shape of gap that let the save path stay broken: a file
// everything depends on, checked only by something that never ran it.
//
// # How
//
// `content.js` is a classic script, not a module: no top-level import or
// export, just declarations and listeners. So it runs under `vm` against fake
// globals with no rewriting of the source at all - unlike `worker.cjs`, which
// has to repoint one import specifier.
//
// The DOM fake covers only what the file touches, which is about twenty calls.
// It is not a browser and is not trying to be. What it proves is behaviour the
// real DOM would also produce: what gets built, what it says, when it leaves,
// and what it does when the reader has asked for less movement.
//
// No npm install, per the README - a hand-rolled fake, the way `worker.cjs`
// hand-rolls `chrome` and IndexedDB.

"use strict";

const fs = require("fs");
const path = require("path");
const vm = require("vm");
const { pathToFileURL } = require("url");

let failures = 0;
let checks = 0;
function check(label, condition, detail = "") {
  checks++;
  if (condition) {
    console.log(`  ok    ${label}`);
  } else {
    console.log(`  FAIL  ${label} ${detail}`);
    failures++;
  }
}

// ---- the fake page ----

class El {
  constructor(tag) {
    this.tagName = String(tag).toUpperCase();
    this.style = {};
    this.children = [];
    this.parent = null;
    this.listeners = new Map();
    this.id = "";
    this.textContent = "";
    this.innerHTML = "";
    // What `matches(":focus-visible")` answers. In a browser that is the
    // engine's judgement about whether focus arrived by keyboard; here the
    // test sets it, which is the only part the code under test can see.
    this.focusVisible = false;
  }

  get isConnected() {
    let node = this;
    while (node.parent) node = node.parent;
    return node === root;
  }

  appendChild(child) {
    child.parent = this;
    this.children.push(child);
    return child;
  }

  append(...kids) {
    for (const kid of kids) this.appendChild(kid);
  }

  remove() {
    if (!this.parent) return;
    this.parent.children = this.parent.children.filter((c) => c !== this);
    this.parent = null;
  }

  addEventListener(type, fn) {
    if (!this.listeners.has(type)) this.listeners.set(type, []);
    this.listeners.get(type).push(fn);
  }

  fire(type, event = {}) {
    for (const fn of this.listeners.get(type) ?? []) fn(event);
  }

  matches(selector) {
    return selector === ":focus-visible" ? this.focusVisible : false;
  }

  /** This node and everything under it, for the tests to search. */
  all() {
    return [this, ...this.children.flatMap((c) => c.all())];
  }

  /** The text of this node and everything under it. */
  text() {
    return [this.textContent, ...this.children.map((c) => c.text())].join("");
  }
}

let root;
let document;
let sent;
let clock;
let frames;
let selection = null;

/** Callbacks handed to setTimeout, runnable on demand instead of by waiting. */
function makeClock() {
  const queued = [];
  return {
    set(fn, ms) {
      const token = { fn, at: ms };
      queued.push(token);
      return token;
    },
    /** What `clearTimeout` does: the toast cancels its own dismissal. */
    clear(token) {
      const at = queued.indexOf(token);
      if (at >= 0) queued.splice(at, 1);
    },
    /** Runs everything due at or before `ms`, nearest first. */
    advance(ms) {
      for (const task of queued.filter((t) => t.at <= ms).sort((a, b) => a.at - b.at)) {
        const at = queued.indexOf(task);
        if (at >= 0) queued.splice(at, 1);
        task.fn();
      }
    },
    pending() {
      return queued.map((t) => t.at);
    },
  };
}

/** A selection of `text`, at a plausible rectangle. */
function selecting(text) {
  return {
    isCollapsed: text.length === 0,
    toString: () => text,
    getRangeAt: () => ({
      getBoundingClientRect: () => ({ left: 40, bottom: 80, width: 120, height: 18 }),
    }),
  };
}

/**
 * A fresh page, with `content.js` freshly run against it.
 *
 * `reduced` is what `prefers-reduced-motion` answers; `reply` is what the
 * service worker sends back to any message.
 */
function load({ reduced = false, reply = { ok: true } } = {}) {
  root = new El("html");
  document = root;
  root.documentElement = root;
  root.body = root.appendChild(new El("body"));
  root.createElement = (tag) => new El(tag);
  root.createTextNode = (text) => {
    const node = new El("#text");
    node.textContent = text;
    return node;
  };
  root.getElementById = (id) => root.all().find((e) => e.id === id) ?? null;

  sent = [];
  clock = makeClock();
  frames = [];

  const chrome = {
    runtime: {
      sendMessage: (message) => {
        sent.push(message);
        return Promise.resolve(reply);
      },
      onMessage: { addListener: () => {} },
      getURL: (p) => `chrome-extension://test/${p}`,
    },
  };

  const window = {
    matchMedia: (query) => ({
      matches: query.includes("reduced-motion") ? reduced : false,
    }),
    getSelection: () => selection,
    scrollX: 0,
    scrollY: 0,
  };

  const sandbox = {
    document: root,
    window,
    chrome,
    setTimeout: (fn, ms) => clock.set(fn, ms),
    clearTimeout: (token) => clock.clear(token),
    requestAnimationFrame: (fn) => frames.push(fn),
    console,
  };
  sandbox.globalThis = sandbox;

  const src = fs.readFileSync(path.join(__dirname, "..", "src", "content.js"), "utf8");
  vm.runInContext(src, vm.createContext(sandbox), { filename: "content.js" });
  return sandbox;
}

/** Runs whatever `requestAnimationFrame` was handed, as a browser would. */
function paint() {
  for (const fn of frames.splice(0, frames.length)) fn();
}

const toastEl = () => root.getElementById("__constellation_toast");
const buttonEl = () => root.getElementById("__constellation_selection_button");

console.log("the content script, actually running\n");

// ---- the toast ----

{
  const page = load();
  page.toast({ title: "Saved", detail: "6 min read" });
  const el = toastEl();

  check("a toast is built and attached", el !== null);
  check(
    "and it says what it was given",
    el.text().includes("Saved") && el.text().includes("6 min read"),
  );

  page.toast({ title: "Second" });
  check(
    "only one can exist at a time",
    root.all().filter((e) => e.id === "__constellation_toast").length === 1,
  );
}

{
  const page = load({ reduced: false });
  page.toast({ title: "Saved" });
  const el = toastEl();

  check(
    "with motion allowed it starts below, and invisible",
    el.style.opacity === "0" && el.style.transform === "translateY(10px)",
  );
  check("and carries the one curve", el.style.transition.includes("cubic-bezier(.32,.72,0,1)"));
  check("at the motion table's 160ms", el.style.transition.includes("160ms"));

  paint();
  check(
    "a frame later it has arrived",
    el.style.opacity === "1" && el.style.transform === "translateY(0)",
  );

  check("it holds for 2.4s", clock.pending().includes(2400));
  clock.advance(2400);
  check("then fades rather than vanishing", el.style.opacity === "0");
  check("and is still on the page while it fades", el.isConnected);
  clock.advance(200);
  check("and leaves once the fade is over", !el.isConnected);
}

{
  const page = load({ reduced: true });
  page.toast({ title: "Saved" });
  const el = toastEl();

  check("under Reduce Motion it is simply there", el.style.opacity === "1");
  check("with no travel", el.style.transform === "none");
  check("and no transition to run", el.style.transition === "none");
  check("nothing waits for the next frame", frames.length === 0);

  paint();
  check(
    "so painting changes nothing",
    el.style.opacity === "1" && el.style.transform === "none",
  );

  check("it holds for the same 2.4s - the wait is not travel", clock.pending().includes(2400));
  clock.advance(2400);
  check("then goes at once, with no fade to sit through", !el.isConnected);
}

{
  const page = load();
  page.toast({ title: "Saved", undo: async () => {} });
  const el = toastEl();
  const undo = el.all().find((e) => e.tagName === "BUTTON");

  check("an undoable toast offers the button", undo !== undefined);
  check("and says so", undo.text().includes("Undo"));
  check("and waits longer, because there is something to notice", clock.pending().includes(5000));

  undo.focusVisible = true;
  undo.fire("focus");
  check("the undo button rings when tabbed to", String(undo.style.outline).startsWith("2px solid"));

  undo.fire("blur");
  check("and stops ringing when focus leaves", undo.style.outline === "none");

  undo.focusVisible = false;
  undo.fire("focus");
  check("a mouse click leaves no ring", undo.style.outline === "none");
}

{
  const page = load();
  page.toast({ title: "Saved" });
  check(
    "a toast with nothing to undo offers no button",
    toastEl().all().every((e) => e.tagName !== "BUTTON"),
  );
}

// ---- the selection button ----

{
  load();
  selection = selecting("a selection long enough to be deliberate");
  root.fire("selectionchange");

  check("a real selection offers the button", buttonEl() !== null);
  check("and it says what it does", buttonEl().text().includes("Send to brain"));

  const send = buttonEl().all().find((e) => e.tagName === "BUTTON");
  send.focusVisible = true;
  send.fire("focus");
  check("the send button rings when tabbed to", String(send.style.outline).startsWith("2px solid"));

  root.fire("scroll");
  check("scrolling takes it away", buttonEl() === null);
}

{
  load();
  selection = selecting("short");
  root.fire("selectionchange");
  check("a short selection is an accident, not intent", buttonEl() === null);

  selection = selecting("");
  root.fire("selectionchange");
  check("and a collapsed one offers nothing", buttonEl() === null);
}

// ---- what a capture is said to cost ----
//
// The op has carried a video's real runtime since ADR-0066, and the sentence
// under the title derived minutes from `words` for every kind alike - so a
// forty-five minute lecture was filed correctly and then described as six
// minutes of reading, because the words on a video page are its description
// and its channel name. Nothing failed. These are the assertions that would
// have.

{
  const page = load();
  const { describe, runtime } = page;

  check("a video is measured in its runtime",
    describe({ kind: "video", seconds: 2_700, words: 1_300 }) === "Saved - 45 min to watch",
    describe({ kind: "video", seconds: 2_700, words: 1_300 }));

  check("and never in the words on the page around it",
    !describe({ kind: "video", seconds: 2_700, words: 1_300 }).includes("read"));

  check("a video whose page did not say its length claims no number",
    describe({ kind: "video", seconds: null, words: 1_300 }) === "Saved to watch later");

  check("an article is still measured in reading time",
    describe({ kind: "article", words: 1_100 }) === "Saved - about 5 min to read");

  check("a passage says how much of it there is",
    describe({ kind: "selection", words: 42, title: "Bayes" }) === "42 words from Bayes");

  check("a bookmark does not pretend to be reading",
    describe({ kind: "bookmark", words: 4 }).includes("bookmark"));

  // The unit is itself a claim about the size of the thing.
  check("a short clip is seconds", runtime(75) === "75 sec");
  check("under an hour is minutes", runtime(2_700) === "45 min");
  check("over an hour reads as hours and minutes", runtime(4_320) === "1h 12m");
  check("and a round hour drops the zero", runtime(3_600) === "1h");
}

// ---- later, from the page ----
//
// Wanting to come back to something is the commonest thought a person has
// about a page, and until 20 Sep 2026 the only way to say it was: save, open
// the popup, find the row, press the bell. Three surfaces for one sentence,
// while the core had held `ReminderSet` since ADR-0066.
//
// `calendar` is replaced rather than imported. `content.js` is a classic
// script, so its top-level declarations are properties of the sandbox's global
// and a test can swap one - which lets these assertions turn on three known
// instants instead of on whatever time it happens to be when CI runs.
// `when.cjs` proves the real calendar, at every hour of a week, and
// `wiring.cjs` proves this file can actually reach it in a browser.

function stubCalendar(page) {
  page.calendar = async () => ({
    whenChoices: () => [
      { label: "Tonight", when: new Date(1_700_000_000_000), says: "Friday at 8:00 pm" },
      { label: "Tomorrow", when: new Date(1_700_040_000_000), says: "Saturday at 9:00 am" },
      { label: "Weekend", when: new Date(1_700_100_000_000), says: "Saturday at 10:00 am" },
    ],
  });
}

/** Lets a chain of awaits inside the page settle before looking at the DOM. */
const settle = () => new Promise((r) => setImmediate(r));

/**
 * The real extractor, handed to the page instead of a dynamic import.
 *
 * `vm` has no module loader, so `import()` inside the sandbox throws. The
 * module itself is loaded here for real - by the same `pathToFileURL` route
 * `duration.cjs` uses - so `kindOfUrl` and `hash` under test are the shipped
 * ones and not a fake that agrees with the test by construction.
 */
async function realExtractor(page) {
  const here = pathToFileURL(path.join(__dirname, "..", "src", "lib", "extract.js"));
  const real = await import(here.href);
  page.extractor = async () => real;
}

async function laterTests() {
  {
    const page = load();
    stubCalendar(page);
    page.toast({ title: "Saved", later: "cap-1" });

    const el = toastEl();
    const buttons = el.all().filter((e) => e.tagName === "BUTTON");
    check("a capture that can be deferred offers Later",
      buttons.some((b) => b.text().includes("Later")));

    check("the toast waits longer when there is something to decide",
      clock.pending().includes(5000));

    buttons.find((b) => b.text().includes("Later")).fire("click");
    check("choosing Later stops the toast dismissing itself mid-choice",
      !clock.pending().includes(5000));

    await settle();

    const rows = toastEl().all().filter((e) => e.tagName === "BUTTON");
    check("and offers three instants", rows.length === 3, String(rows.length));

    // ADR-0044: every control says what it sets. "Tonight" is a different time
    // at four in the afternoon and at eleven at night, and a button labelled
    // only "Tonight" at 11pm is a button that fires immediately.
    check("each one says the instant, not only the word",
      rows[0].text().includes("Friday at 8:00 pm"), rows[0].text());
    check("the word is there too, since that is how people think of it",
      rows[0].text().includes("Tonight"));

    rows[1].fire("click");
    await settle();

    const set = sent.find((m) => m.cmd === "setReminder");
    check("pressing one asks the core to record it", set !== undefined);
    check("naming the capture, never a bare url", set && set.capture === "cap-1");
    check("at the instant the control said", set && set.atMs === 1_700_040_000_000);
  }

  {
    // Reduce Motion drops travel, never state: the same panel, the same three
    // choices, nothing sliding.
    const page = load({ reduced: true });
    stubCalendar(page);
    page.toast({ title: "Saved", later: "cap-2" });
    toastEl().all().find((e) => e.tagName === "BUTTON").fire("click");
    await settle();

    const rows = toastEl().all().filter((e) => e.tagName === "BUTTON");
    check("under Reduce Motion the choices are all still offered", rows.length === 3);
    check("with nothing to transition", rows.every((r) => r.style.transition === "none"));
  }

  {
    // A link kept without being opened - the way a lecture is actually kept.
    const page = load({ reply: { ok: true, capture: "cap-3" } });
    await realExtractor(page);
    // Awaited rather than settled: `hash` goes through `crypto.subtle`, which
    // resolves on its own tick and not on the microtask queue, so a fixed
    // number of `setImmediate`s is a race rather than a wait.
    await page.captureLink("https://www.youtube.com/watch?v=abc", "A lecture on priors");

    const save = sent.find((m) => m.cmd === "save");
    check("a link is saved from its address alone", save !== undefined);
    check("filed as a video, because the address said so",
      save && save.extracted.kind === "video");
    check("with no word count invented for a page nobody read",
      save && save.extracted.words === 0);
    check("and no runtime claimed either", save && save.extracted.seconds === null);
    check("the link text is the title",
      save && save.extracted.title === "A lecture on priors");
  }

  console.log(failures ? `\n${failures} of ${checks} FAILED` : `\n${checks} checks\n\nALL PASS`);
  process.exit(failures ? 1 : 0);
}

laterTests();

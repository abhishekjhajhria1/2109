// What is waiting on you, actually running.
//
//   node extension/test/todo.cjs
//
// `todo.js` is the page a companion notification opens, and every row on it is
// an answer the reader gives: open it, bring it back tomorrow, call it done, or
// leave it for today (ADR-0068). `wiring.cjs` proves the ids and the commands
// exist; nothing proved that *Tomorrow* sends a reminder for the row it is on,
// or that *Done* archives rather than clearing — the two mistakes that would
// look completely fine on screen.
//
// # How
//
// An ES module, unlike `content.js`, so it is imported rather than run under
// `vm`: the globals are set first, then the module is imported with a fresh
// query string so Node does not hand back the previous run's instance. `draw()`
// runs on import, which is what the page does in a tab.
//
// The DOM fake covers what the file touches and nothing else, the way
// `page.cjs` does. Needs no build and no browser.

"use strict";

const path = require("path");
const { pathToFileURL } = require("url");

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

// ---- the fake page ----

class El {
  constructor(tag) {
    this.tagName = String(tag).toUpperCase();
    this.children = [];
    this.listeners = new Map();
    this.dataset = {};
    this.id = "";
    this.className = "";
    this.textContent = "";
    this.title = "";
    this.type = "";
    // A sentinel, not a default: starting it where a check wants it would let
    // an unrun page pass. See the header of fading.cjs.
    this.hidden = true;
    this.disabled = false;
    this.attributes = {};
  }

  appendChild(child) {
    this.children.push(child);
    return child;
  }

  replaceChildren(...kids) {
    this.children = kids;
  }

  setAttribute(name, value) {
    this.attributes[name] = value;
  }

  addEventListener(type, fn) {
    if (!this.listeners.has(type)) this.listeners.set(type, []);
    this.listeners.get(type).push(fn);
  }

  /** Fires a listener and waits for whatever it started. */
  async click() {
    for (const fn of this.listeners.get("click") ?? []) await fn();
    await settle();
  }

  all() {
    return [this, ...this.children.flatMap((c) => c.all())];
  }

  querySelectorAll(selector) {
    const want = selector.toUpperCase();
    return this.all().filter((e) => e !== this && e.tagName === want);
  }

  querySelector(selector) {
    const wanted = selector.replace(".", "");
    return this.all().find((e) => e !== this && e.className.split(" ").includes(wanted)) ?? null;
  }

  text() {
    return [this.textContent, ...this.children.map((c) => c.text())].join(" ");
  }
}

/** Lets the page's own promises finish before anything is asserted. */
const settle = () => new Promise((resolve) => setImmediate(resolve));

const SOURCE = pathToFileURL(path.join(__dirname, "..", "src", "todo.js")).href;
let generation = 0;

let page;
let sent;
let tabs;
let openedPopup;

/** Draws the page against one answer from the worker. */
async function draw({ list, error, popup = true } = {}) {
  page = {};
  for (const id of ["headline", "standfirst", "rows", "empty", "fault"]) {
    const el = new El("div");
    el.id = id;
    el.textContent = "(not drawn)";
    page[id] = el;
  }

  sent = [];
  tabs = [];
  openedPopup = false;

  global.document = {
    getElementById: (id) => page[id] ?? null,
    createElement: (tag) => new El(tag),
  };

  global.chrome = {
    runtime: {
      sendMessage: async (message) => {
        sent.push(message);
        if (message.cmd !== "toDo") return { ok: true };
        return error ? { error } : list;
      },
      getURL: (rel) => `chrome-extension://test/${rel}`,
    },
    tabs: { create: ({ url }) => tabs.push(url) },
    action: {
      openPopup: async () => {
        if (!popup) throw new Error("not supported here");
        openedPopup = true;
      },
    },
  };

  generation += 1;
  await import(`${SOURCE}?v=${generation}`);
  await settle();
  await settle();
}

const rows = () => page.rows.children;
const row = (kind) => rows().find((li) => li.dataset.kind === kind);
const buttons = (li) => li.querySelectorAll("button");
const labels = (li) => buttons(li).map((b) => b.textContent);
const press = (li, label) => buttons(li).find((b) => b.textContent === label).click();

// The shape the core sends, with the key the worker adds to every row.
const LIST = {
  said: "Today: 2 things you knew are fading, one thing you asked to come back to and 14 cards due.",
  more_waiting: 2,
  hidden: 0,
  items: [
    {
      kind: "fading",
      title: "2 things you knew are starting to fade",
      said: "Reviewing is what stops it",
      capture: null,
      url: null,
      concept: "quant/arithmetic/ratio-proportion",
      minutes: null,
      since: null,
      count: 2,
      key: "fading",
    },
    {
      kind: "asked",
      title: "Ratios, properly",
      said: "You asked to come back to this today",
      capture: "cap-1",
      url: "https://example.test/ratios",
      concept: null,
      minutes: 6,
      since: 1_790_000_000_000,
      count: 1,
      key: "asked:cap-1",
    },
    {
      kind: "review",
      title: "14 cards are due",
      said: "About 7 minutes",
      capture: null,
      url: null,
      concept: null,
      minutes: 7,
      since: null,
      count: 14,
      key: "review",
    },
  ],
};

(async () => {
  console.log("what is waiting on you, drawn\n");

  // ---- the list, in the core's order and the core's words ----
  {
    await draw({ list: LIST });

    check("every row the core sent is drawn", rows().length === 3, `${rows().length}`);
    check(
      "in the order it sent them: what is being lost, then asked for, then due",
      rows().map((li) => li.dataset.kind).join(",") === "fading,asked,review",
      rows().map((li) => li.dataset.kind).join(",")
    );

    const fading = row("fading");
    check("the fading row carries the one mark of colour",
      fading.all().some((e) => e.className === "fading-pip"));
    check("and no other row does",
      ["asked", "review"].every((kind) =>
        row(kind).all().every((e) => e.className !== "fading-pip")),
      "a second hue would have to mean something");

    const asked = row("asked");
    check("a row says what the core said, not what the page thinks",
      asked.text().includes("Ratios, properly") &&
        asked.text().includes("You asked to come back to this today"),
      asked.text());
    check("and how long it takes, when that is known", asked.text().includes("6 min"));
    check("a count row says no minutes of its own",
      !row("fading").text().includes("min"), row("fading").text());
  }

  // ---- what each row offers ----
  {
    // Five since ADR-0070. *What is this?* is last of the capture answers and
    // ahead of *Not today*, which stays the final word on every row whatever
    // kind it is — the order is the argument here as everywhere: what to do
    // with the thing, then what it is, then leaving it alone.
    check("a saved thing offers five answers, in one order",
      labels(row("asked")).join(",") === "Open,Tomorrow,Done,What is this?,Not today",
      labels(row("asked")).join(","));
    check("what is fading offers the list of it, and nothing about a capture",
      labels(row("fading")).join(",") === "See them,Not today",
      labels(row("fading")).join(","));
    check("what is due offers the queue",
      labels(row("review")).join(",") === "Review,Not today",
      labels(row("review")).join(","));
  }

  // ---- and what each answer does ----
  {
    await draw({ list: LIST });
    await press(row("asked"), "Open");
    check("Open opens the thing itself", tabs.join(",") === "https://example.test/ratios",
      tabs.join(","));
    // **Writes**, not messages. Drawing a capture row asks the worker whether an
    // AI answer was already paid for (ADR-0070), which is a local cache read
    // and opens no socket — so the list is allowed to send it. What Open must
    // never do is change anything, and that is what this now says.
    const READS = new Set(["toDo", "aiRemembered", "aiSetup"]);
    check("and writes nothing", sent.filter((m) => !READS.has(m.cmd)).length === 0,
      JSON.stringify(sent));

    await draw({ list: LIST });
    await press(row("asked"), "Tomorrow");
    const reminder = sent.find((m) => m.cmd === "setReminder");
    const expected = new Date();
    expected.setDate(expected.getDate() + 1);
    expected.setHours(9, 0, 0, 0);
    check("Tomorrow sets a reminder on the row it is on",
      reminder?.capture === "cap-1", JSON.stringify(reminder));
    check("for nine tomorrow morning, which is what the button says",
      reminder?.atMs === expected.getTime(),
      `${new Date(reminder?.atMs ?? 0)} vs ${expected}`);

    await draw({ list: LIST });
    await press(row("asked"), "Done");
    const done = sent.find((m) => m.cmd === "triage");
    check("Done archives it rather than clearing a reminder",
      done?.capture === "cap-1" && done?.state === "archived", JSON.stringify(done));

    await draw({ list: LIST });
    await press(row("asked"), "Not today");
    const aside = sent.find((m) => m.cmd === "notToday");
    check("Not today hands back the key the worker gave the row",
      aside?.key === "asked:cap-1", JSON.stringify(aside));

    check("and every answer redraws from the core rather than patching the page",
      sent.filter((m) => m.cmd === "toDo").length === 2,
      JSON.stringify(sent.map((m) => m.cmd)));
  }

  // ---- the queue, on a browser too old to open its own popup ----
  {
    await draw({ list: LIST });
    await press(row("review"), "Review");
    check("Review opens the popup where it can", openedPopup);

    await draw({ list: LIST, popup: false });
    await press(row("review"), "Review");
    check("and says where the button is where it cannot",
      row("review").text().includes("toolbar"), row("review").text());
  }

  // ---- something the reader means to do (ADR-0103), as the real core sends it ----
  {
    const task = {
      kind: "task",
      title: "Hand in the essay",
      said: "Due today",
      capture: null,
      task: "task-essay",
      url: null,
      concept: null,
      minutes: 30,
      since: 1_788_359_400_000,
      count: 1,
      key: "task:task-essay",
    };
    await draw({ list: { said: "Today: one thing to do.", more_waiting: 0, hidden: 0, items: [task] } });
    check("a task offers done, and leaving it for today",
      labels(row("task")).join(",") === "Done,Not today", labels(row("task")).join(","));
    check("and says what the core said about it", row("task").text().includes("Due today"));

    await press(row("task"), "Done");
    await settle();
    const done = sent.find((m) => m.cmd === "taskDone");
    check("Done writes the task done, by its id - an op the phone will hear",
      done?.task === "task-essay", JSON.stringify(done));

    await draw({ list: { said: "Today: one thing to do.", more_waiting: 0, hidden: 0, items: [task] } });
    await press(row("task"), "Not today");
    await settle();
    check("Not today hands back the task's own key, not one shared by every task",
      sent.find((m) => m.cmd === "notToday")?.key === "task:task-essay");
  }

  // ---- the days with nothing on them, which are most of them ----
  {
    await draw({ list: { said: null, more_waiting: 0, hidden: 0, items: [] } });
    check("an empty list draws no rows", rows().length === 0);
    check("says so in the headline", page.headline.textContent === "Nothing is waiting on you",
      page.headline.textContent);
    check("and shows the sentence that tells the reader to go away",
      page.empty.hidden === false);
  }

  // ---- and the day the core cannot answer ----
  {
    await draw({ error: "the core did not open" });
    check("a fault is said rather than drawn as an empty page",
      page.fault.hidden === false && page.fault.textContent.includes("did not open"),
      page.fault.textContent);
  }

  // ---- what stands for the rows that are not named ----
  {
    await draw({ list: LIST });
    check("the saves waiting beyond the three named are still counted",
      page.standfirst.textContent.includes("2 older saves are waiting too"),
      page.standfirst.textContent);
    check("and the reader is told the choice is theirs",
      page.standfirst.textContent.includes("yours to say"),
      page.standfirst.textContent);
  }

  console.log(failures ? `\n${failures} of ${checks} FAILED` : `\n${checks} checks\n\nALL PASS`);
  process.exit(failures ? 1 : 0);
})();

// What is fading, actually drawn.
//
//   node extension/test/fading.cjs
//
// The page a reader reaches from "See them" on the day's list. Everything on it
// is a claim about their own memory, so the two things that matter are that the
// numbers are the core's - floored, never rounded up - and that a day with
// nothing slipping says so rather than drawing an empty list (ADR-0035).
//
// # How, and the trap this file walked into first
//
// `fading.js` runs under `vm` against fake globals, exactly as `page.cjs` runs
// `content.js`. The first version of this file imported it instead, with a
// fresh `?v=` query per draw the way `worker.cjs` does - and **Node evaluated
// it once**. `fading.js` has no static imports, and a second dynamic import of
// it resolved without re-running, so every draw after the first silently did
// nothing. It looked like a passing test, because the checks that survive an
// untouched page are exactly the ones about absence: `hidden` starts false and
// `textContent` starts empty.
//
// Hence both rules here: one fresh evaluation per draw, and **every fake starts
// at a sentinel**, so a check can only pass if the page actually wrote.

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

// ---- the fake page ----

class El {
  constructor(tag) {
    this.tagName = String(tag).toUpperCase();
    this.children = [];
    this.id = "";
    this.className = "";
    this.textContent = "";
    this.title = "";
    // Sentinels. The page sets both, and starting them at the value a check
    // wants would let an unrun page pass.
    this.hidden = true;
    this.attributes = {};
  }

  appendChild(child) {
    this.children.push(child);
    return child;
  }

  setAttribute(name, value) {
    this.attributes[name] = value;
  }

  all() {
    return [this, ...this.children.flatMap((c) => c.all())];
  }

  text() {
    return [this.textContent, ...this.children.map((c) => c.text())].join(" ");
  }
}

const SOURCE = fs.readFileSync(path.join(__dirname, "..", "src", "fading.js"), "utf8");
const settle = () => new Promise((resolve) => setImmediate(resolve));

let page;

/** A fresh page, with `fading.js` freshly run against one answer. */
async function draw(answer) {
  page = {};
  for (const id of ["headline", "standfirst", "rows", "empty", "fault"]) {
    const el = new El("div");
    el.id = id;
    el.textContent = "(not drawn)";
    page[id] = el;
  }

  const sandbox = {
    document: {
      getElementById: (id) => page[id] ?? null,
      createElement: (tag) => new El(tag),
    },
    chrome: {
      runtime: {
        sendMessage: async () => answer,
        getURL: (rel) => `chrome-extension://test/${rel}`,
      },
    },
    console,
    setImmediate,
  };

  vm.runInNewContext(SOURCE, sandbox, { filename: "fading.js" });
  await settle();
  await settle();
}

const rows = () => page.rows.children;
const titles = () =>
  rows().map((li) => li.all().find((e) => e.className === "fading-title")?.textContent);
const figures = () =>
  rows().map((li) => li.all().find((e) => e.className === "fading-recall")?.textContent);

(async () => {
  console.log("what is fading, drawn\n");

  // The core orders these, worst first. The page must not re-sort them: the
  // order is a judgement about what is closest to gone, and a surface with an
  // opinion about that is a second source of truth.
  const SLIPPING = [
    { concept: "quant/arithmetic/ratio-proportion", recall: 0.4127 },
    { concept: "quant/algebra/linear-equations", recall: 0.6169 },
    { concept: "verbal/reading/inference", recall: 0.8999 },
  ];

  {
    await draw(SLIPPING);

    check("a row for everything the core said is slipping", rows().length === 3, `${rows().length}`);
    check("in the order it sent them, worst first",
      titles().join(",") === "Ratio proportion,Linear equations,Inference", titles().join(","));
    check("the last segment of the id is the name, and the filing is not",
      titles()[0] === "Ratio proportion", String(titles()[0]));
    check("with the whole id kept for a hover, because a leaf can be ambiguous",
      rows()[0].all().some((e) => e.title === "quant/arithmetic/ratio-proportion"));

    check("recall is a whole percent", figures().join(",") === "41%,61%,89%", figures().join(","));
    check("floored, never rounded up - 89.99% is not 90% of somebody's memory",
      figures()[2] === "89%", String(figures()[2]));
    check("and read out as a sentence rather than a bare number",
      rows()[0].all().some((e) => e.attributes["aria-label"] === "41% recall"));

    check("every row says the one thing that stops it",
      rows().every((li) => li.text().includes("reviewing this is what stops it")));
    check("the headline counts them",
      page.headline.textContent === "3 things you knew are starting to fade",
      page.headline.textContent);
    check("and the page says the figure is now, not a forecast",
      page.standfirst.textContent.includes("recall right now"), page.standfirst.textContent);
    check("nothing about a fault is shown", page.fault.hidden === true);
  }

  {
    await draw([{ concept: "quant/arithmetic/fractions", recall: 0.5 }]);
    check("one thing is said as one thing",
      page.headline.textContent === "One thing you knew is starting to fade",
      page.headline.textContent);
  }

  // Silence is the common case and it is correct: a page that finds something
  // to worry about every day is one that is making it up.
  {
    await draw([]);
    check("nothing fading draws no rows", rows().length === 0);
    check("says so plainly", page.headline.textContent === "Nothing is fading",
      page.headline.textContent);
    check("and leaves nothing hanging under it", page.standfirst.textContent === "",
      page.standfirst.textContent);
    check("with the sentence saying this page speaks when it has something",
      page.empty.hidden === false);
  }

  {
    await draw({ error: "the core did not open" });
    check("a fault is said rather than drawn as an empty page",
      page.fault.hidden === false && page.fault.textContent.includes("did not open"),
      page.fault.textContent);
    check("and the headline stops claiming anything about the reader",
      page.headline.textContent === "This page could not be drawn", page.headline.textContent);
  }

  {
    await draw("not a list at all");
    check("an answer that is not a list is refused rather than half-drawn",
      page.fault.hidden === false && rows().length === 0, page.fault.textContent);
  }

  console.log(failures ? `\n${failures} of ${checks} FAILED` : `\n${checks} checks\n\nALL PASS`);
  process.exit(failures ? 1 : 0);
})();

// Finding a marked passage again after the page changed (ADR-0007, I-7).
//
//   node extension/test/highlight.cjs
//
// A highlight is a passage plus **how to find it again**. Marking one is easy;
// finding it on a page that has re-rendered, gained an advert, or been
// translated into a different word count is the entire problem, and it is the
// reason the three emphasis controls sat unbuilt in `content.js` for months
// with a comment saying so.
//
// This file runs `findAnchor` — the half that has to survive — against pages
// that changed underneath it. It does not fake a `TreeWalker` or a `Range`:
// `anchorOf` and `paint` need a real DOM and are exercised in a browser, which
// is stated here rather than quietly implied.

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

// ---- the smallest page `content.js` will load against ----
//
// It touches four things at load: two document listeners, the message
// listener, and one question to the worker about whether this page is saved.
// Answering "not saved" is what stops it reaching for a DOM that is not here.

function load() {
  const sandbox = {
    document: { addEventListener() {}, body: {} },
    window: { matchMedia: () => ({ matches: false }), getSelection: () => null },
    chrome: {
      runtime: {
        sendMessage: () => Promise.resolve({ capture: null }),
        onMessage: { addListener() {} },
        getURL: (p) => p,
      },
    },
    setTimeout: () => 0,
    requestAnimationFrame: () => 0,
    console: { error() {}, log() {} },
  };
  sandbox.globalThis = sandbox;
  const src = fs.readFileSync(path.join(__dirname, "..", "src", "content.js"), "utf8");
  vm.runInContext(src, vm.createContext(sandbox), { filename: "content.js" });
  return sandbox;
}

const { findAnchor } = load();

check("the content script exposes the finder", typeof findAnchor === "function");

// The page as it was when the passage was marked.
const WAS =
  "An introduction. Bayes' theorem turns the chance of the evidence " +
  "into the chance of the cause. A closing remark.";
const EXACT = "turns the chance of the evidence";
const START = WAS.indexOf(EXACT);

const anchor = {
  exact: EXACT,
  prefix: WAS.slice(Math.max(0, START - 40), START),
  suffix: WAS.slice(START + EXACT.length, START + EXACT.length + 40),
  startHint: START,
};

// ---- the page that did not change ----

check("an unchanged page is found at the offset it was left at",
  findAnchor(WAS, anchor) === START, String(findAnchor(WAS, anchor)));

// ---- the page that grew something above the passage ----
//
// The commonest case by a wide margin: a cookie banner, an advert, a byline
// that loads late. Every offset below it moves, and the hint is now wrong.

{
  const grew = "A late-loading advert nobody asked for. " + WAS;
  const at = findAnchor(grew, anchor);
  check("a page that grew above the passage still finds it",
    at === grew.indexOf(EXACT), `${at} vs ${grew.indexOf(EXACT)}`);
  check("and the text there is the text that was marked",
    grew.slice(at, at + EXACT.length) === EXACT);
}

// ---- the page where the same words appear twice ----
//
// The whole reason an anchor carries its context. An offset alone would land
// on whichever copy happened to come first.

{
  // **Both copies are followed by the same words**, so the suffix cannot tell
  // them apart and only the prefix can. An earlier version of this case let
  // the suffix rescue it, which meant deleting the prefix branch entirely left
  // the test green — found by a mutation check, 20 Sep 2026.
  const tail = WAS.slice(START + EXACT.length);
  const twice = EXACT + tail + " Then again: " + WAS;
  const at = findAnchor(twice, anchor);
  const second = twice.indexOf(EXACT, EXACT.length);

  check("a repeated passage resolves to the one that was marked",
    at === second, `landed at ${at}, the marked one is at ${second}`);
  check("not merely the first copy on the page", at !== 0);
  check("and the prefix is what did it, since both copies end alike",
    twice.slice(at - anchor.prefix.length, at) === anchor.prefix);
}

// ---- the page whose passage is gone ----

check("a passage that is no longer there is not guessed at",
  findAnchor("A completely different page about something else.", anchor) === -1);

// ---- an anchor with nothing in it ----

check("an empty anchor finds nothing rather than everything",
  findAnchor(WAS, { exact: "", prefix: "", suffix: "", startHint: 0 }) === -1);

// ---- an anchor that lost its context ----
//
// Old ops, or a passage at the very top of a page, carry no prefix. The finder
// must still work, just with less to go on.

{
  const bare = { exact: EXACT, prefix: "", suffix: "", startHint: 9999 };
  check("a hint pointing past the end falls back to searching",
    findAnchor(WAS, bare) === START, String(findAnchor(WAS, bare)));
}

// ---- what is deliberately not covered here ----

check("anchorOf and paint are not tested here, and the file says so",
  fs
    .readFileSync(__filename, "utf8")
    .includes("need a real DOM and are exercised in a browser"));

console.log(`\n${failures === 0 ? "ALL PASS" : `${failures} FAILED`}  (${checks} checks)`);
process.exit(failures === 0 ? 0 : 1);

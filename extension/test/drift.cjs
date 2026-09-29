// The sitting clock for noticing a drift (`src/lib/drift.js`, ADR-0099).
//
//   node extension/test/drift.cjs
//
// Pure, so it needs nothing built. `worker.cjs` drives the same clock through
// the real worker and the real core; this pins the arithmetic on its own,
// where a wrong minute is obvious rather than a notice that came late.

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
    failures++;
    console.log(`  FAIL  ${label}${detail ? ` - ${detail}` : ""}`);
  }
}

const source = fs
  .readFileSync(path.join(__dirname, "..", "src", "lib", "drift.js"), "utf8")
  .replace(/^export /gm, "");
const context = vm.createContext({ Math, Number, Boolean, URL });
vm.runInContext(source, context, { filename: "drift.js" });
const d = vm.runInContext(
  "({ empty, observe, minutes, running, roomToday, spent, hostOf, AWAY_MS, LONGEST_STEP_MS, MOST_A_DAY })",
  context,
);

const MIN = 60_000;

console.log("a sitting counts only the time on the reader's places");
{
  let s = d.empty();
  let t = 0;
  s = d.observe(s, "youtube.com", t);
  for (let i = 0; i < 20; i++) s = d.observe(s, "youtube.com", (t += MIN));
  check("twenty looks a minute apart is twenty minutes", d.minutes(s) === 20, String(d.minutes(s)));
  s = d.observe(s, "reddit.com", (t += MIN));
  check("moving between two of their places is one sitting", d.minutes(s) === 21);
  s = d.observe(s, null, (t += 30_000));
  check("the half minute before leaving still counts", d.minutes(s) === 21 && s.spent === 21.5 * MIN);
  s = d.observe(s, null, (t += 2 * MIN));
  check("a short detour keeps the sitting", d.running(s) && d.minutes(s) === 21);
  s = d.observe(s, "youtube.com", (t += 10_000));
  s = d.observe(s, "youtube.com", (t += MIN));
  check("and the time away is not counted", d.minutes(s) === 22, String(s.spent / MIN));
}

console.log("a real break ends it");
{
  let s = d.observe(d.empty(), "x.com", 0);
  s = d.observe(s, "x.com", 10 * MIN);
  s = { ...s, spoke: true };
  s = d.observe(s, null, 10 * MIN + 1);
  s = d.observe(s, null, 10 * MIN + d.AWAY_MS + 1);
  check("three minutes away is the end of the sitting", !d.running(s) && s.spent === 0);
  s = d.observe(d.observe(d.observe(d.empty(), "x.com", 0), null, MIN), "x.com", MIN + d.AWAY_MS);
  check("coming back after the break starts fresh, unspoken", s.spent === 0 && s.spoke === false);
}

console.log("a gap is not time spent");
{
  let s = d.observe(d.empty(), "x.com", 0);
  s = d.observe(s, "x.com", 3 * 60 * MIN);
  check("three hours between two looks adds at most one step",
    s.spent === d.LONGEST_STEP_MS, String(s.spent));
}

console.log("nothing is kept about anywhere else");
{
  const s = d.observe(d.empty(), null, 0);
  check("a look at no place starts nothing", !d.running(s) && s.place === null);
  const kept = JSON.stringify(d.observe(d.observe(d.empty(), "x.com", 0), null, MIN));
  check("leaving keeps only the reader's own place", !/wikipedia|example/.test(kept) && /x\.com/.test(kept));
}

console.log("the day's room");
{
  check("an empty day has room", d.roomToday(null, "Tue"));
  let said = null;
  for (let i = 0; i < d.MOST_A_DAY; i++) said = d.spent(said, "Tue");
  check(`${d.MOST_A_DAY} is the day full`, !d.roomToday(said, "Tue"));
  check("and tomorrow is a new day", d.roomToday(said, "Wed") && d.spent(said, "Wed").count === 1);
}

console.log("only a web page has a host");
check("https", d.hostOf("https://m.youtube.com/watch?v=1") === "m.youtube.com");
check("http", d.hostOf("http://example.test:8080/") === "example.test");
for (const url of ["chrome://newtab/", "file:///C:/a.pdf", "about:blank", "", null, "not a url"]) {
  check(`none for ${JSON.stringify(url)}`, d.hostOf(url) === null);
}

console.log(failures === 0 ? `\nALL PASS  (${checks} checks)` : `\n${failures} of ${checks} FAILED`);
process.exit(failures === 0 ? 0 : 1);

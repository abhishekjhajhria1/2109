// End-to-end smoke test of the WASM boundary.
//
// Exercises the exact call sequence the service worker uses: cold start, append,
// query, restart-and-replay. The Rust unit tests prove the core is right; this
// proves the bridge to JavaScript is, which is a different question and the one
// that actually breaks.
//
// Needs the nodejs-target build, which the `--target web` bundle in vendor/
// cannot provide (it uses fetch and import.meta.url):
//
//   wasm-pack build --target nodejs --out-dir ../../target/wasm-nodetest //     --out-name brain --release
//   node extension/test/smoke.cjs
//
const {
  Brain,
  captureSavedOp,
  cardReviewedOp,
  conceptReadOp,
  noticeShownOp,
  routineSetOp,
  toneChosenOp,
  watchingAllowedOp,
} = require("../../target/wasm-nodetest/brain.js");
const CURRENT = Brain.schemaVersion();

let failures = 0;
function check(label, condition, detail = "") {
  if (condition) { console.log(`  ok    ${label}`); }
  else { console.log(`  FAIL  ${label} ${detail}`); failures++; }
}

console.log("schema version:", Brain.schemaVersion());

// --- the service worker's cold-start path ---
const brain = new Brain();
check("starts empty", brain.opCount() === 0);

const stored = [];
for (let n = 1; n <= 6; n++) {
  const pending = captureSavedOp(
    `op_${n}`, 1700000000000 + n * 1000,
    `cap_${n}`, `https://example.test/${n}`, `Article ${n}`,
    n === 6 ? "video" : "article", `hash-${n}`, 660
  );
  stored.push(JSON.parse(brain.append(pending)));
}

check("six ops appended", brain.opCount() === 6);
check("head is 6", Number(brain.head()) === 6);
check("seqs are 1..6", stored.every((op, i) => op.seq === i + 1));

const today = JSON.parse(brain.today(1700000100000));
check("inbox counted", today.inbox_count === 6, JSON.stringify(today));
check("reading time derived", today.inbox_minutes === 18, `got ${today.inbox_minutes}`);
check("ladder fired at five saves", today.offer === "highlighting", `got ${today.offer}`);

const inbox = JSON.parse(brain.inbox());
check("inbox newest first", inbox[0].id === "cap_6", inbox[0] && inbox[0].id);
check("video kind survives the boundary", inbox[0].kind === "video", inbox[0] && inbox[0].kind);
check("per-item minutes", inbox[0].minutes === 3, `got ${inbox[0] && inbox[0].minutes}`);

// --- idempotency: the same op replayed ---
brain.append(JSON.stringify({ id: "op_1", at: 1, kind: { op: "session_started" } }));
check("duplicate op id lands once", brain.opCount() === 6, `got ${brain.opCount()}`);

// --- triage moves an item out of the inbox ---
brain.append(JSON.stringify({
  id: "op_triage", at: 1700000200000,
  kind: { op: "capture_triaged", capture: "cap_1", state: "archived" },
}));
const afterTriage = JSON.parse(brain.today(1700000300000));
check("triage shrinks the inbox", afterTriage.inbox_count === 5, `got ${afterTriage.inbox_count}`);

// --- the cold restart: a fresh Brain replaying persisted ops ---
const persisted = [];
for (let n = 1; n <= 6; n++) persisted.push(stored[n - 1]);
const reloaded = new Brain();
const count = reloaded.load(CURRENT, JSON.stringify(persisted));
check("load replays every op", count === 6, `got ${count}`);
const reloadedToday = JSON.parse(reloaded.today(1700000100000));
check("projections survive a restart", reloadedToday.inbox_count === 6 && reloadedToday.inbox_minutes === 18);

// --- errors are strings, not silent failures ---
try { brain.load(CURRENT, '[{"garbage":true}]'); check("malformed ops rejected", false); }
catch (e) { check("malformed ops rejected", String(e).includes("does not decode"), String(e)); }

try { captureSavedOp("o", 0, "c", "u", "t", "podcast", "h", 1); check("bad kind rejected", false); }
catch (e) { check("bad kind names the value", String(e).includes("podcast"), String(e)); }

// --- the map ---
check("map is empty with no concepts", brain.mapNodes(1700000100000) === "[]");

// --- migration: yesterday's data still loads ---
const v1 = new Brain();
const v1Log = JSON.stringify([{
  id: "op-old", seq: 1, at: 1700000000000,
  kind: {
    op: "capture_saved", capture: "cap-old", url: "https://example.test/old",
    title: "Written by a v1 build", kind: "article", content_hash: "hash-old"
  }
}]);
check("a v1 log migrates on load", v1.load(1, v1Log) === 1);
const v1Today = JSON.parse(v1.today(1700000100000));
check("migrated op reaches the projections", v1Today.inbox_count === 1);
check("unmeasured, not invented", v1Today.inbox_minutes === 0);
check("migration plan explains itself", JSON.parse(Brain.migrationPlan(1))[0].includes("words"));

try { new Brain().load(CURRENT + 1, "[]"); check("a newer log is refused", false); }
catch (e) { check("a newer log is refused", String(e).includes("newer build"), String(e)); }

// --- endpoints that came free from moving onto the Session facade ---
check("diagnose returns json", brain.diagnose(1700000100000) === "[]");
check("forgetting returns json", brain.forgetting(1700000100000) === "[]");
const shaped = JSON.parse(brain.today(1700000100000));
check("today carries a slipping count", typeof shaped.slipping === "number");
check("today carries a mastery fraction", typeof shaped.mastered === "number");
check("today carries next steps", Array.isArray(shaped.next_to_learn));

// --- cross-target parity (invariant I-9) ---
//
// The same review history that `session::tests::cross_target_parity_fixture`
// runs natively, driven through the WASM build. The answer depends on `exp`,
// `ln` and `powf`, whose implementations differ between a native target and
// wasm32 - so this is the only check in the repo that would catch the extension
// and the Flutter app quietly disagreeing about a user's review queue.
//
// Keep the chain identical to the Rust fixture. Changing one without the other
// makes this compare two different things and pass for the wrong reason.

const DAY = 86400000;
const parity = new Brain();
let pn = 0;
const record = (day, kind) => parity.append(JSON.stringify({
  id: `op-${++pn}`, at: day * DAY, kind,
}));

record(0, { op: "card_created", card: "card-p", concept: "ratio", source: null, prompt: "q", answer: "a" });
for (const [day, grade] of [[0, "good"], [1, "hard"], [4, "good"], [12, "again"], [13, "good"]]) {
  record(day, { op: "card_reviewed", card: "card-p", grade, took_ms: 5000 });
}

const cooling = JSON.parse(parity.forgetting(60 * DAY));
check("parity fixture produces one cooling concept", cooling.length === 1, JSON.stringify(cooling));

// Native value, from session.rs. Compared far tighter than any scheduling
// decision needs, because the question is whether the two targets agree at all
// - a loose tolerance here would hide exactly what this test exists to find.
const NATIVE_RECALL = 0.6529327963796208;
const drift = Math.abs((cooling[0] || {}).recall - NATIVE_RECALL);
check("wasm and native agree on recall", drift < 1e-12,
  `wasm ${(cooling[0] || {}).recall} vs native ${NATIVE_RECALL} (drift ${drift.toExponential(3)})`);
console.log(`        drift: ${drift === 0 ? "exactly zero" : drift.toExponential(3)}`);

// --- the review flow, end to end ---
//
// The path a session actually takes: ask for the queue, read a card out of it,
// grade it, and watch it leave. Every one of these steps is a place where the
// boundary can lose something silently - a prompt that does not survive
// serialisation looks exactly like a card with no question on it.

const due = JSON.parse(parity.dueCards(60 * DAY));
check("the queue crosses the boundary", due.length === 1, JSON.stringify(due));

const card = due[0] || {};
check("a due card carries its words", card.prompt === "q" && card.answer === "a",
  `prompt ${JSON.stringify(card.prompt)}, answer ${JSON.stringify(card.answer)}`);
check("a due card carries its recall", Math.abs(card.recall - NATIVE_RECALL) < 1e-12,
  String(card.recall));
check("a due card knows its lapses", card.lapses === 1, String(card.lapses));

// The four buttons. Order is the core's job, not the popup's - a UI that has to
// sort this is a UI that will one day sort it wrong.
const schedule = card.schedule || [];
check("four grades are offered", schedule.length === 4);
check("grades arrive worst-first",
  schedule.map((s) => s.grade).join(",") === "1,2,3,4",
  schedule.map((s) => s.grade).join(","));
check("better grades schedule further out",
  schedule.every((step, i) => i === 0 || step.intervalDays >= schedule[i - 1].intervalDays),
  schedule.map((s) => s.intervalDays.toFixed(2)).join(" "));
check("a failed card still waits at least a day", (schedule[0] || {}).intervalDays >= 1,
  String((schedule[0] || {}).intervalDays));

// The popup calls this rather than hand-writing the most important op in the
// system. An off-by-one in the grade would corrupt every schedule silently.
check("a bad grade is refused by name", (() => {
  try { cardReviewedOp("op-x", 60 * DAY, "card-p", 7, 1000); return false; }
  catch (e) { return String(e).includes("7"); }
})());

parity.append(cardReviewedOp("op-grade", 60 * DAY, "card-p", 3, 4200));
check("grading empties the queue", JSON.parse(parity.dueCards(60 * DAY)).length === 0);
check("and the card comes back later",
  JSON.parse(parity.dueCards(400 * DAY)).length === 1);

// Recall on a future date - what the forgetting curve is drawn from. Memory
// only decays, so walking forward must never go up.
let previous = 1.1;
let monotonic = true;
for (const day of [61, 70, 90, 140, 300]) {
  const value = parity.recallOn("ratio", day * DAY);
  if (value > previous + 1e-12 || value < 0 || value > 1) monotonic = false;
  previous = value;
}
check("recall can be sampled forward and only falls", monotonic);

// --- workings: how one thing works, at this reader's temperature ---
//
// The service worker's exact sequence for opening a page: ask, and if the
// subject is unlit, record that it was read about and ask again. The claim
// being tested is the one the feature exists for - that the same page comes
// back different for a reader who has been somewhere before. A boundary that
// returned concept ids without temperatures would pass every other test in
// this file and still make the feature impossible.

const shelf = new Brain();
let sn = 0;
const edge = (from, kind, to) => shelf.append(JSON.stringify({
  id: `op-w${++sn}`, at: 1700000000000 + sn * 1000,
  kind: { op: "edge_asserted", from, to, kind },
}));

edge("inclined-plane", "requires", "zipper");
edge("friction", "requires", "zipper");
edge("slider", "part_of", "zipper");
edge("inclined-plane", "requires", "screw");

const NOW = 1700000900000;
const cold = JSON.parse(shelf.workings("zipper", NOW));

check("a workings page crosses the boundary", cold.concept === "zipper", JSON.stringify(cold));
check("its principles arrive with it",
  cold.rests_on.map((one) => one.concept).join(",") === "friction,inclined-plane",
  JSON.stringify(cold.rests_on));
check("the cutaway reads edges the other way round",
  cold.made_of.map((one) => one.concept).join(",") === "slider",
  JSON.stringify(cold.made_of));
check("the cross-reference finds the screw",
  cold.same_principles.map((one) => one.concept).join(",") === "screw",
  JSON.stringify(cold.same_principles));
check("nothing is held, so everything underneath is a gap",
  cold.gaps.length === 2, JSON.stringify(cold.gaps));
check("and the page still arrives whole",
  cold.rests_on.length === 2 && cold.state === "unlit");

// Reading lights a star. This is what makes curiosity feed the same brain
// rather than be a side trip: the map is measurably different afterwards.
shelf.append(conceptReadOp("op-read-1", NOW, "inclined-plane"));

const warm = JSON.parse(shelf.workings("zipper", NOW + 1000));
check("the same page reads differently once a principle is lit",
  warm.rests_on.map((one) => one.state).join(",") === "unlit,seen",
  JSON.stringify(warm.rests_on));
check("a gap is named, never a gate",
  warm.gaps.length === 2 && warm.rests_on.length === cold.rests_on.length,
  "seen is exposure without effort, so it is still not a foundation");

shelf.append(conceptReadOp("op-read-2", NOW + 2000, "zipper"));
const lit = JSON.parse(shelf.workings("zipper", NOW + 3000));
check("reading a page lights its subject", lit.state === "seen", lit.state);
check("and nothing else on it",
  lit.made_of.every((one) => one.state === "unlit"),
  "a name listed on a page is not a thing you read about");
check("the map has the stars to prove it",
  JSON.parse(shelf.mapNodes(NOW + 3000)).length === 2,
  shelf.mapNodes(NOW + 3000));

// Curiosity has to be able to land anywhere, including on a concept the graph
// has never heard of. An error here would be a gate on the one surface that
// must not have one.
const nowhere = JSON.parse(shelf.workings("the-mammoth", NOW));
check("an unknown concept is an empty page, not an error",
  nowhere.concept === "the-mammoth" && nowhere.rests_on.length === 0 && nowhere.gaps.length === 0,
  JSON.stringify(nowhere));

// --- the companion ---
//
// The whole tier, through the real boundary: it speaks without a model, the
// evidence travels with the sentence, tone changes the words and not the
// finding, a heard line does not come back, and consent is never assumed.

const friend = new Brain();
for (let n = 1; n <= 6; n++) {
  friend.append(captureSavedOp(
    `op_c${n}`, 1700000000000 + n * 1000,
    `cap_c${n}`, `https://example.test/c${n}`, `Saved thing ${n}`,
    n === 6 ? "video" : "article", `hash-c${n}`, 660
  ));
}

const AFTER = 1700000600000;
const plainly = JSON.parse(friend.checkIn(AFTER, 30, 0));

check("the companion speaks with no model involved", Boolean(plainly.said), JSON.stringify(plainly));
check("it names the observation it made",
  plainly.notice === "reading_without_reviewing", String(plainly.notice));
check("the evidence travels with the sentence",
  plainly.said.includes("6"), plainly.said);
check("plain is the tone nobody has to choose", plainly.tone === "plain", plainly.tone);
console.log(`        plain: ${plainly.said}`);

friend.append(toneChosenOp("op_tone", AFTER, "roast"));
const rudely = JSON.parse(friend.checkIn(AFTER, 30, 0));

check("tone changes the words", rudely.said !== plainly.said, rudely.said);
check("and never the finding", rudely.notice === plainly.notice, String(rudely.notice));
check("the roast still states the evidence", rudely.said.includes("6"), rudely.said);
console.log(`        roast: ${rudely.said}`);

// The plan fits the time. Three minutes buys nothing that takes six.
const cramped = JSON.parse(friend.checkIn(AFTER, 3, 0));
check("nothing that does not fit is offered",
  cramped.plan.every((step) => (step.minutes ?? 0) <= 3),
  JSON.stringify(cramped.plan.map((s) => [s.kind, s.minutes])));

const roomy = JSON.parse(friend.checkIn(AFTER, 60, 0));
check("with room, there is something to do", roomy.plan.length > 0, JSON.stringify(roomy.plan));
check("a plan step carries what it takes to open it",
  roomy.plan.filter((step) => step.kind === "read").every((step) => Boolean(step.url)),
  JSON.stringify(roomy.plan));
check("the saved video is offered by name",
  roomy.plan.some((step) => step.kind === "watch" && step.said.includes("Saved thing 6")),
  JSON.stringify(roomy.plan.map((s) => s.said)));
console.log(`        plan:  ${roomy.plan.map((s) => s.kind).join(" -> ")}`);

friend.append(noticeShownOp("op_heard", AFTER, "reading_without_reviewing"));
const again = JSON.parse(friend.checkIn(AFTER, 30, 0));
check("a line that has been heard does not come back",
  again.notice !== "reading_without_reviewing", String(again.notice));

// Consent. Held permission is not the same as a granted answer, and only one of
// those two things is in the log.
check("watching is off until it is asked for", friend.mayWatch() === false);
friend.append(watchingAllowedOp("op_watch", AFTER, true));
check("and on once it is granted", friend.mayWatch() === true);
friend.append(watchingAllowedOp("op_unwatch", AFTER + 1000, false));
check("and off again the moment it is withdrawn", friend.mayWatch() === false);

// The routine: the whole of the companion's right to speak first.
const before = JSON.parse(friend.routine());
check("no routine means never speak first", before.set === false && before.days.length === 0,
  JSON.stringify(before));

friend.append(routineSetOp("op_routine", AFTER, "mon,wed,fri", 19, 40));
const after = JSON.parse(friend.routine());
check("a routine survives the boundary",
  after.set === true && after.hour === 19 && after.minutes === 40
    && after.days.join(",") === "mon,wed,fri",
  JSON.stringify(after));

try { routineSetOp("op_bad", AFTER, "mon,funday", 19, 40); check("a bad day is refused", false); }
catch (e) { check("a bad day is refused by name", String(e).includes("funday"), String(e)); }

// --- the companion learns ---
//
// The three things that make it get better with use rather than just older:
// what counts as "away" is learned from this person's own rhythm, the plan
// follows what they actually take, and the observations that need history stay
// silent until the history exists.

const learner = new Brain();
let ln = 0;
const act = (day, kind) => learner.append(JSON.stringify({
  id: `op-l${++ln}`, at: day * DAY, kind,
}));

// A daily user: eight straight days of activity.
for (let day = 0; day < 8; day++) {
  act(day, {
    op: "capture_saved", capture: `cap-l${day}`, url: `https://example.test/l${day}`,
    title: `Thing ${day}`, kind: day === 3 ? "video" : "article",
    content_hash: `hash-l${day}`, words: 440,
  });
}

// Nothing gated should fire for someone the app has barely met...
const strangerCheck = JSON.parse(new Brain().checkIn(10 * DAY, 30, 0));
check("a stranger is told nothing that needs history",
  !["best_hour", "known_rhythm", "never_takes_these"].includes(strangerCheck.notice),
  String(strangerCheck.notice));

// ...but after eight days of use the rhythm is real, and once the louder
// observations have been heard it is allowed to say so. Clearing the ones that
// outrank it is what a fortnight of ordinary use would do on its own.
for (const heard of ["reading_without_reviewing", "saved_and_never_opened"]) {
  learner.append(noticeShownOp(`op-heard-${heard}`, 9 * DAY, heard));
}

const rhythmCheck = JSON.parse(learner.checkIn(9 * DAY, 30, 0));
check("eight days in, it has learned the rhythm and says so",
  rhythmCheck.notice === "known_rhythm", String(rhythmCheck.notice));
check("and the rhythm it learned is the one in the log",
  (rhythmCheck.said || "").includes("every day"), rhythmCheck.said);
console.log(`        after 8 days: ${rhythmCheck.said}`);

// The plan follows what gets taken. Before: the oldest thing leads.
const beforeTaste = JSON.parse(learner.checkIn(9 * DAY, 60, 0));
const firstBefore = (beforeTaste.plan[0] || {}).kind;

for (let n = 0; n < 4; n++) act(9, { op: "suggestion_followed", kind: "watch" });

const afterTaste = JSON.parse(learner.checkIn(10 * DAY, 60, 0));
check("the plan follows what is actually taken",
  (afterTaste.plan[0] || {}).kind === "watch",
  `was ${firstBefore}, now ${(afterTaste.plan[0] || {}).kind}`);
console.log(`        plan learned: ${firstBefore} -> ${(afterTaste.plan[0] || {}).kind}`);

// Withdrawing consent, then re-granting, is just more ops - no special path.
check("consent is only ever what the last op said", learner.mayWatch() === false);

// ---- getting the record out, and back ----
//
// The one operation the whole system exists to protect. Everything else here
// can be rebuilt from the log; the log cannot be rebuilt from anything.

const archive = learner.export(10 * DAY);
const asFile = JSON.parse(archive);
check("an archive says what it is without needing us to read it",
  asFile.app === "constellation" && asFile.format === 1 && Array.isArray(asFile.ops),
  JSON.stringify(Object.keys(asFile)));

const restored = new Brain();
const came = JSON.parse(restored.import(archive));
check("every op came back", came.added === learner.opCount(),
  `${came.added} of ${learner.opCount()}`);
check("and the caller is handed exactly what to persist",
  came.ops.length === came.added, `${came.ops.length} vs ${came.added}`);

// The property that makes this a backup rather than a file: not that the ops
// came back, but that everything the app *knew* came back with them.
const wasSaying = JSON.parse(learner.checkIn(10 * DAY, 60, 0));
const nowSaying = JSON.parse(restored.checkIn(10 * DAY, 60, 0));
check("and it knows the person it knew before",
  nowSaying.notice === wasSaying.notice && nowSaying.said === wasSaying.said,
  `${nowSaying.notice} vs ${wasSaying.notice}`);
console.log(`        restored, still saying: ${nowSaying.said}`);

const twice = JSON.parse(restored.import(archive));
check("the same file twice does nothing the second time",
  twice.added === 0 && twice.already_had === came.added,
  `added ${twice.added}, already had ${twice.already_had}`);

// A worker wake, which is what actually happens every thirty seconds. The op
// after it must not reuse a position IndexedDB already has a row for.
const woken = new Brain();
woken.load(Brain.schemaVersion(), JSON.stringify(asFile.ops));
const afterWake = JSON.parse(woken.append(JSON.stringify({
  id: "op-after-wake", at: 11 * DAY, kind: { op: "session_started" },
})));
check("an op recorded after a reload does not reuse a stored position",
  afterWake.seq === asFile.ops.length + 1,
  `seq ${afterWake.seq}, stored log ends at ${asFile.ops.length}`);

let refused = null;
try {
  restored.import('{"app":"notion","format":1,"schema":1,"exported_at":0,"ops":[]}');
} catch (error) {
  refused = String(error);
}
check("someone else's export is refused by name", (refused || "").includes("notion"),
  String(refused));
check("and refusing it changed nothing", restored.opCount() === came.added);

console.log(failures === 0 ? "\nALL PASS" : `\n${failures} FAILURE(S)`);
process.exit(failures === 0 ? 0 : 1);

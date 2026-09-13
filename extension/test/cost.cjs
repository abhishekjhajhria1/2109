// What the core actually costs to run.
//
//   node extension/test/cost.cjs
//
// Measured rather than estimated, because "will this run on a phone" is a
// question the answer to which decides whether half this product is possible,
// and every plausible-sounding guess about WASM performance is wrong by an
// order of magnitude in one direction or the other.
//
// Read the numbers as a *floor* for real devices: this runs on a desktop, and
// a mid-range phone is roughly 2-4x slower per core on the same WASM. Anything
// here in single-digit milliseconds is free everywhere. Anything in hundreds is
// something to schedule rather than something to do on a keystroke.
//
// What this has already caught, none of which was visible in the tests:
//
//   - `Vec::remove(0)` on the fit buffer, once per review, turning replay
//     quadratic. Now a ring.
//   - `migrate` deep-cloning the whole log even when there was nothing to
//     migrate, which is the common path. 36k ops went 1.07s -> 577ms.
//   - `import` shaping its reply through `serde_json::Value`, building a whole
//     intermediate tree per op. 36k ops went 1.93s -> 272ms.
//   - the whole `serde_json::Value` tree a load built before decoding a single
//     op. Gone on the common path: 100k ops went 1103ms -> 675ms, and the
//     decode inside that 543ms -> 149ms. ADR-0063.
//   - `Index::erase` walking the whole vocabulary to find one document, so every
//     re-save of a block paid for the entire library. 100 edits against 20k
//     documents went 418ms -> 0.5ms, and stopped growing. ADR-0064.
//   - the same again on the removal path: `BlockRemoved` names the block and not
//     its note, so the index scanned every document to find one. Deleting a
//     200-block note against 50k documents went 127ms -> 0.7ms. ADR-0065.
//
// **The note that used to sit here was wrong**, and it is worth saying how. It
// blamed WASM linear-memory growth - the tree and the decoded ops alive at once,
// every grow copying everything - and prescribed decoding in chunks. The tree
// half was real and is now fixed. The rest is not memory growth at all: with the
// tree gone, 78% of a cold replay is the fold, and the fold is two projections.
// Measured natively at 100k ops: `search::Index` 219ms, `library::Library`
// 149ms, `readiness` 35ms, the other seven under 14ms together. **The search
// index costs more than decoding the entire log.** See ADR-0063 and
// `cargo run -p brain-wire --release --example replay_cost`.
//
// Still open: 675ms for 100k against ADR-0005's 200ms, and the WASM curve past
// 25k has not been re-measured since 30 Aug, because this needs wasm-pack and
// the checked-in build is three schema versions stale. The memory-growth
// suspicion is neither confirmed nor dropped - it is simply no longer the
// biggest thing in the way.
//
// Needs the nodejs-target build - see smoke.cjs for the command.

const { Brain, captureSavedOp, cardReviewedOp } = require("../../target/wasm-nodetest/brain.js");

const DAY = 86400000;

function ms(work) {
  const started = process.hrtime.bigint();
  const out = work();
  const took = Number(process.hrtime.bigint() - started) / 1e6;
  return [took, out];
}

/** A log with `cards` cards, each reviewed `reviews` times. */
function build(cards, reviews) {
  const brain = new Brain();
  let n = 0;
  const ops = [];

  const push = (at, kind) => {
    const op = JSON.stringify({ id: `op-${++n}`, at, kind });
    ops.push(JSON.parse(brain.append(op)));
  };

  for (let c = 0; c < cards; c++) {
    push(0, {
      op: "card_created", card: `card-${c}`, concept: `concept-${c % 400}`,
      source: null, prompt: "q", answer: "a",
    });
  }

  for (let r = 1; r <= reviews; r++) {
    for (let c = 0; c < cards; c++) {
      push(r * 3 * DAY, {
        op: "card_reviewed", card: `card-${c}`,
        grade: (c + r) % 5 === 0 ? "again" : "good", took_ms: 4000,
      });
    }
  }

  return { brain, ops };
}

console.log("what the core costs\n");

for (const [cards, reviews] of [[50, 20], [200, 40], [600, 60]]) {
  const [buildMs, { ops }] = ms(() => build(cards, reviews));
  const stored = JSON.stringify(ops);
  const label = `${ops.length.toLocaleString()} ops`;

  // Cold start: what every service-worker wake and every app launch pays.
  const [replayMs] = ms(() => {
    const fresh = new Brain();
    fresh.load(Brain.schemaVersion(), stored);
    return fresh;
  });

  const fresh = new Brain();
  fresh.load(Brain.schemaVersion(), stored);
  const now = (reviews + 1) * 3 * DAY;

  const [todayMs] = ms(() => fresh.today(now));
  const [checkInMs] = ms(() => fresh.checkIn(now, 30, 0));
  const [mapMs] = ms(() => fresh.mapNodes(now));
  const [dueMs] = ms(() => fresh.dueCards(now));

  // The only call that is linear in the log AND returns all of it. Everything
  // above is a query against folded state; these two touch every op. Watch the
  // ratio to cold replay rather than the absolute number - export doing much
  // more work than a replay means something is copying the log again.
  const [exportMs, archive] = ms(() => fresh.export(now));
  const [importMs] = ms(() => new Brain().import(archive));

  const progress = JSON.parse(fresh.fitProgress());
  const [refitMs, fitted] = ms(() => JSON.parse(fresh.refit(0)));

  console.log(`${label}  (${cards} cards x ${reviews} reviews)`);
  console.log(`  append + build      ${buildMs.toFixed(1).padStart(8)} ms`);
  console.log(`  cold replay         ${replayMs.toFixed(1).padStart(8)} ms   <- every wake`);
  console.log(`  today()             ${todayMs.toFixed(2).padStart(8)} ms`);
  console.log(`  checkIn()           ${checkInMs.toFixed(2).padStart(8)} ms`);
  console.log(`  mapNodes()          ${mapMs.toFixed(2).padStart(8)} ms`);
  console.log(`  dueCards()          ${dueMs.toFixed(2).padStart(8)} ms`);
  console.log(`  export()            ${exportMs.toFixed(1).padStart(8)} ms   <- ${(archive.length / 1024).toFixed(0)} KB of JSON`);
  console.log(`  import()            ${importMs.toFixed(1).padStart(8)} ms`);
  console.log(`  refit()             ${refitMs.toFixed(1).padStart(8)} ms   <- ${progress.have}/${progress.needed} samples`
    + (fitted ? `, decay ${fitted.decay.toFixed(3)}, ${(fitted.improvement * 100).toFixed(1)}% better` : ", no gain"));
  console.log();
}

// How the fit scales with the budget, which is the knob a slow device turns.
const { ops } = build(300, 40);
const stored = JSON.stringify(ops);
console.log("fit budget (same log, 12,300 ops)");
for (const steps of [16, 64, 128, 512]) {
  const brain = new Brain();
  brain.load(Brain.schemaVersion(), stored);
  const [took, out] = ms(() => JSON.parse(brain.refit(steps)));
  console.log(`  ${String(steps).padStart(4)} steps  ${took.toFixed(1).padStart(7)} ms`
    + (out ? `   decay ${out.decay.toFixed(4)}` : "   no gain"));
}

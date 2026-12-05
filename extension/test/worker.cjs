// The service worker, actually running.
//
//   node extension/test/worker.cjs
//
// Every other test here proves a *piece* works. `smoke.cjs` drives the WASM
// boundary, `wiring.cjs` compares the manifest against the code, the Rust suite
// proves the core. None of them has ever executed `background.js`, and until
// this file existed nothing had: the extension had never run, in any form, at
// all. The README said so and it was true.
//
// That gap is not academic. The one genuinely severe bug found in this project
// so far - a log that overwrote its own oldest op on every worker wake - lived
// exactly here, in the seam between a correct core and a correct store, in the
// sequence only the worker performs. It was invisible to 253 passing tests and
// would have been obvious within one minute of this harness existing.
//
// # What this is and is not
//
// It runs the real `background.js`, unmodified apart from where its WASM import
// points, against a fake `chrome` and a fake IndexedDB. So it proves:
//
//   - the file parses, imports and executes as a module;
//   - listeners register at the top level, on a cold start, before any await;
//   - the message handlers do what they claim, including across a restart;
//   - ops written by one worker generation are found by the next.
//
// It does NOT prove the real Chrome behaves like the fake. The stubs below are
// modelled on the documented behaviour, and where the real thing is stricter
// (an alarm minimum of 30s, a worker killed mid-await) the stub says so rather
// than pretending. **This lowers the odds of a bad first load. It does not
// replace one.**
//
// Needs the nodejs-target build - see smoke.cjs for the command.

const fs = require("fs");
const path = require("path");
const os = require("os");
const { pathToFileURL } = require("url");

const ROOT = path.join(__dirname, "..");
const NODE_BUILD = path.join(__dirname, "..", "..", "target", "wasm-nodetest", "brain.js");

let failures = 0;
function check(label, condition, detail = "") {
  if (condition) {
    console.log(`  ok    ${label}`);
  } else {
    console.log(`  FAIL  ${label} ${detail}`);
    failures++;
  }
}

// ---- a fake IndexedDB ----
//
// Only what `lib/db.js` actually uses. Deliberately not a general
// implementation: a fake that covers more than the code calls is a fake nobody
// can reason about, and the parts it would get wrong are the parts nothing
// depends on.
//
// The one behaviour worth being exact about is writing with a `keyPath`,
// because that is where the data-loss bug did its damage: two ops with the
// same `seq` means `put` silently replaces the first with the second. This fake
// does that too, and counts it (`overwritten`), so a regression shows up here
// as a lost op rather than as nothing at all. `add` refuses a taken key with a
// `ConstraintError`, as the real store does, which is what `putOp` uses since
// two brains could give out one position (N1, 5 Dec 2026).

function makeIndexedDB() {
  const databases = new Map();
  // A row the next write refuses, for a disk that says no (see `failPut`).
  let failing = null;
  // A row whose write lands at once and whose transaction waits (`holdPut`).
  let holding = null;
  // Every keyed row a `put` replaced, as `{ key, was, now }`.
  const overwritten = [];

  function fire(request, prop, value) {
    request[prop === "error" ? "error" : "result"] = value;
    // Real IndexedDB delivers on a later task, and code that accidentally
    // depends on synchronous delivery must fail here too.
    queueMicrotask(() => {
      const handler = prop === "error" ? request.onerror : request.onsuccess;
      if (handler) handler({ target: request });
    });
  }

  // A request's `onsuccess` runs before its transaction's `oncomplete`. Getting
  // that order wrong is not a detail - `db.js` reads its result inside
  // `onsuccess` and resolves the promise from `oncomplete`, so a fake that
  // completes first hands back an empty array for a store that is full. The
  // first run of this harness reported four ops in memory and zero on disk for
  // exactly that reason, and the worker was innocent.
  function deliver(request, value) {
    return () => {
      request.result = value;
      if (request.onsuccess) request.onsuccess({ target: request });
    };
  }

  return {
    /// The next op written that `matches` is refused, and its transaction
    /// fails: a disk that said no, as `db.js` sees one.
    failPut(matches) {
      failing = matches;
    },
    /// The next op written that `matches` lands on disk at once, and its
    /// transaction completes only on `release()`: a write still in flight,
    /// so whoever made it waits between two awaits. Later readers see the
    /// row, as a real store's later transactions see an earlier one's.
    /// `fail()` ends it the other way: the transaction fails as `failPut`'s
    /// does, and the row comes back off the disk, as an aborted
    /// transaction's writes do. `arrived` settles with the op held.
    holdPut(matches) {
      let arrive;
      let settle;
      const arrived = new Promise((resolve) => (arrive = resolve));
      const settled = new Promise((resolve) => (settle = resolve));
      holding = { matches, arrive, settled };
      return { arrived, release: () => settle("kept"), fail: () => settle("failed") };
    },
    /// Every keyed row a `put` replaced. Empty, or an op was lost.
    overwritten: () => overwritten.slice(),
    /// What a store holds now, read past the worker: what is on disk.
    rows(name, which) {
      return [...(databases.get(name)?.stores.get(which)?.rows.values() ?? [])];
    },
    /// One row of a store, read past the worker.
    peek(name, which, key) {
      return databases.get(name)?.stores.get(which)?.rows.get(key);
    },
    /// Writes one row past the worker, as an older build left it.
    poke(name, which, key, value) {
      databases.get(name).stores.get(which).rows.set(key, value);
    },
    open(name) {
      const request = { onsuccess: null, onerror: null, onupgradeneeded: null, onblocked: null };

      queueMicrotask(() => {
        const fresh = !databases.has(name);
        if (fresh) databases.set(name, { stores: new Map() });
        const store = databases.get(name);

        const db = {
          objectStoreNames: {
            contains: (which) => store.stores.has(which),
          },
          createObjectStore(which, options = {}) {
            store.stores.set(which, { rows: new Map(), keyPath: options.keyPath ?? null });
            return {};
          },
          transaction(which) {
            const table = store.stores.get(which);
            const tx = { oncomplete: null, onerror: null, onabort: null };
            const pending = [];
            let failed = null;
            let held = null;

            // Requests deliver first, then the transaction completes. Both are
            // deferred, so code that assigns its handlers after issuing the
            // request - which is the normal way to write IndexedDB - still sees
            // them.
            queueMicrotask(async () => {
              for (const settle of pending) settle();
              if (held && (await held.settled) === "failed") {
                if (held.had) held.table.rows.set(held.at, held.was);
                else held.table.rows.delete(held.at);
                failed = new Error("the disk said no");
              }
              queueMicrotask(() => {
                // A refused write fails its whole transaction, which is how
                // `db.js` hears of it: through `onerror`, never `oncomplete`.
                // A real store's `onerror` carries the failed request as its
                // target, and sets `tx.error` only when it aborts after.
                if (failed) {
                  if (tx.onerror) tx.onerror({ target: { error: failed } });
                  tx.error = failed;
                  if (tx.onabort) tx.onabort();
                  return;
                }
                if (tx.oncomplete) tx.oncomplete();
              });
            });

            /** One keyed write. `add` refuses a taken key; `put` replaces it. */
            const write = (value, key, replace) => {
              if (failing && table.keyPath && failing(value)) {
                failing = null;
                failed = new Error("the disk said no");
                return {};
              }
              const at = table.keyPath ? value[table.keyPath] : key;
              const had = table.rows.has(at);
              const was = table.rows.get(at);
              if (had) {
                if (!replace) {
                  failed = Object.assign(new Error("Key already exists in the object store."), {
                    name: "ConstraintError",
                  });
                  return {};
                }
                if (table.keyPath) overwritten.push({ key: at, was: table.rows.get(at), now: value });
              }
              table.rows.set(at, value);
              if (holding && table.keyPath && holding.matches(value)) {
                held = { settled: holding.settled, table, at, had, was };
                holding.arrive(value);
                holding = null;
              }
              return {};
            };

            tx.objectStore = () => ({
              // Keyed writes overwrite, exactly as the real store does. This
              // is the behaviour that turned a sequence-numbering bug into
              // silent data loss, so the fake must not be gentler about it.
              put: (value, key) => write(value, key, true),
              add: (value, key) => write(value, key, false),
              get(key) {
                const request = {};
                pending.push(deliver(request, table.rows.get(key)));
                return request;
              },
              getAll() {
                const request = {};
                // Sorted by key, which is what a real store keyed by `seq`
                // gives back and what replay order depends on.
                const rows = [...table.rows.entries()]
                  .sort((a, b) => (a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : 0))
                  .map(([, value]) => value);
                pending.push(deliver(request, rows));
                return request;
              },
              count() {
                const request = {};
                pending.push(deliver(request, table.rows.size));
                return request;
              },
              clear() {
                table.rows.clear();
                return {};
              },
            });

            return tx;
          },
        };

        if (fresh && request.onupgradeneeded) {
          request.result = db;
          request.onupgradeneeded({ target: request });
        }
        fire(request, "result", db);
      });

      return request;
    },
  };
}

// ---- a fake chrome ----
//
// Records what the worker asked for rather than doing it, so a test can assert
// on the request. Everything the worker touches is here; anything it reaches
// for that is missing throws a TypeError naming the API, which is the failure
// mode we want - a missing permission in the manifest should be loud.

function makeChrome() {
  const listeners = {};
  const on = (name) => ({
    addListener: (fn) => {
      (listeners[name] ??= []).push(fn);
    },
  });

  const log = { alarms: [], notifications: [], badges: [], menus: [], messages: [], tabs: [] };
  // What is in front, for noticing a drift (ADR-0099): a test moves these and
  // fires the listeners, the way Chrome would.
  const front = { url: "https://example.test/a", focused: true, idle: "active" };

  return {
    listeners,
    log,
    front,
    api: {
      runtime: {
        onMessage: on("message"),
        onInstalled: on("installed"),
        // Fires when the browser starts with the extension already installed,
        // which is the case where alarms exist but a reinstall has not happened.
        onStartup: on("startup"),
        getURL: (rel) => `chrome-extension://fake/${rel}`,
        lastError: null,
      },
      alarms: {
        // Chrome replaces an alarm of the same name rather than adding a second,
        // and the reminder code depends on that being true.
        create: (name, options) => {
          const at = log.alarms.findIndex((a) => a.name === name);
          if (at >= 0) log.alarms.splice(at, 1);
          log.alarms.push({ name, options });
        },
        clear: async (name) => {
          const at = log.alarms.findIndex((a) => a.name === name);
          if (at >= 0) log.alarms.splice(at, 1);
          return at >= 0;
        },
        onAlarm: on("alarm"),
      },
      idle: {
        onStateChanged: on("idle"),
        queryState: async () => front.idle,
      },
      windows: {
        getLastFocused: async () => ({ id: 1, focused: front.focused }),
        onFocusChanged: on("focus"),
      },
      commands: { onCommand: on("command") },
      contextMenus: {
        create: (menu) => log.menus.push(menu),
        onClicked: on("menu"),
      },
      notifications: {
        create: (id, options) => log.notifications.push({ id, options }),
        clear: () => {},
        onClicked: on("notification"),
      },
      action: {
        setBadgeText: async ({ text }) => log.badges.push(text),
        setBadgeBackgroundColor: async () => {},
      },
      tabs: {
        query: async () => [{ id: 1, url: front.url, title: "A" }],
        onActivated: on("tabActivated"),
        onUpdated: on("tabUpdated"),
        sendMessage: async (id, message) => log.messages.push({ id, message }),
        create: ({ url }) => log.tabs.push(url),
      },
      storage: { local: { get: async () => ({}), set: async () => {} } },
    },
  };
}

// ---- the one fetch the worker makes ----
//
// `wake()` reads the bundled syllabus with `fetch(chrome.runtime.getURL(...))`.
// Node's fetch cannot resolve a `chrome-extension://` url, and the worker
// treats that as "no syllabus" and carries on - which is right on a device and
// useless here, because it would let this harness pass while the extension ran
// on an empty graph. Serving the file from disk is what makes the assertion
// below mean anything.
// ---- the phone on the same network (ADR-0069, link v2 since ADR-0190) ----
//
// A second core stands in for the phone: the same WASM the phone runs through
// C, answering the three paths its listener answers. So what is exercised here
// is the real exchange - the worker's pairing, its two cursors, the ticket that
// binds an answer to its call, and sealed ops crossing both ways - rather than
// a mock of it.
//
// Two things a real phone can do to the browser are switches here, so the
// worker's answer to each is tested: `replayNext()` answers the next call with
// the answer the phone gave last time - what somebody on the same Wi-Fi could
// do with a recording - and `beOld()` makes it a phone whose Saekhi predates
// v2 and has no `/link/v2` at all. `holdNext()` keeps the next exchange
// waiting, so the reader can do something while the phone is answering.
//
// It answers as the real listener does (`app/lib/core/link.dart`): its kind
// word as its name, and its own sentences when it says no - which the browser
// must word for itself and never show. `refuseNext(path, status, body)`
// answers the next call to that path with any status and body, for the
// answers the listener gives on its bad days: a Dart exception's text in a
// 400, a 503 while its core is replaced.

/** The listener's refusal for a hello while its code is hidden (a 423). */
const NOT_SHOWING =
  "this device is not showing its code - open Your devices on it and tap Show my code";
/** The listener's refusal for an exchange from a key it has not pinned (a 403). */
const NOT_PAIRED = "this device is not paired with that one";

function makePhone() {
  const wasm = require(NODE_BUILD);
  const brain = new wasm.Brain();
  const secret = "2a".repeat(32);
  const publicKey = JSON.parse(wasm.linkPublic(secret)).public;
  const nonce = "0f".repeat(32);

  // One thing saved on the phone, so ops have to cross in both directions.
  brain.append(
    wasm.captureSavedOp(
      "op-phone-1",
      1_790_000_000_000,
      "cap-phone-1",
      "https://example.test/from-the-phone",
      "Saved on the phone",
      "article",
      "hash-phone-1",
      400,
      undefined
    )
  );

  let pairing = true;
  let asking = null;
  let digits = null;
  let pinned = null;
  let said = null;
  let lastAnswer = null;
  let replay = false;
  let old = false;
  let gate = null;
  let refusing = null;
  let inFlight = 0;
  let mostAtOnce = 0;
  const paths = [];

  const ok = (text) => ({
    ok: true,
    status: 200,
    text: async () => text,
    json: async () => JSON.parse(text),
  });
  const no = (status, text) => ({ ok: false, status, text: async () => text });

  return {
    /// What the phone shows on its own screen, for the test to compare.
    digits: () => digits,
    /// What the browser said it was in its hello: `{name, kind}`.
    said: () => said,
    /// The reader on the phone says the digits match.
    pin: () => {
      pinned = asking;
      pairing = false;
    },
    /// The reader on the phone taps Show my code again.
    showCode: () => {
      pairing = true;
    },
    /// The reader on the phone forgets this browser.
    forgetBrowser: () => {
      pinned = null;
    },
    /// The next exchange waits until the test lets it go: `pass()` answers
    /// it, `fail()` is a phone that dropped off the network. `arrived`
    /// settles once it is waiting.
    holdNext: () => {
      let arrive;
      let release;
      const arrived = new Promise((resolve) => (arrive = resolve));
      const released = new Promise((resolve) => (release = resolve));
      gate = { arrive, released };
      return { arrived, pass: () => release("pass"), fail: () => release("fail") };
    },
    /// The most exchanges the phone was answering at the same moment.
    mostAtOnce: () => mostAtOnce,
    opCount: () => brain.opCount(),
    /// Every path the worker asked for, in order.
    paths: () => paths.slice(),
    /// Something new saved on the phone, so there is a page to send.
    save: (n) =>
      brain.append(
        wasm.captureSavedOp(
          `op-phone-${n}`,
          1_790_000_000_000 + n,
          `cap-phone-${n}`,
          `https://example.test/from-the-phone/${n}`,
          `Saved on the phone, ${n}`,
          "article",
          `hash-phone-${n}`,
          400,
          undefined
        )
      ),
    replayNext: () => {
      replay = true;
    },
    beOld: (yes = true) => {
      old = yes;
    },
    refuseNext: (path, status, body) => {
      refusing = { path, status, body };
    },
    async answer(url, init) {
      const path = new URL(url).pathname;
      const body = init?.body ?? "";
      const from = init?.headers?.["x-link-from"] ?? "";
      paths.push(path);

      if (refusing && refusing.path === path) {
        const { status, body: said } = refusing;
        refusing = null;
        return no(status, said);
      }

      // A phone from before v2 knows none of these paths.
      if (old) return no(404, "no such path");

      // The v2 listener refuses v1 by name rather than trying to open it.
      if (path.startsWith("/link/v1/")) return no(426, "link v1 is gone - update Saekhi");

      if (path === "/link/v2/hello") {
        if (!pairing) return no(423, NOT_SHOWING);
        const hello = JSON.parse(body);
        asking = hello.public;
        said = { name: hello.name, kind: hello.kind };
        const committed = JSON.parse(wasm.linkCommit(secret, hello.public, nonce));
        // The listener's name is its kind word, `kindName(kind)`.
        return ok(JSON.stringify({ ...committed, name: "Phone", kind: "phone" }));
      }

      if (path === "/link/v2/reveal") {
        const revealed = JSON.parse(body);
        if (revealed.public !== asking) return no(403, "say hello first");
        digits = JSON.parse(
          wasm.linkDigits(asking, publicKey, revealed.nonce, nonce)
        ).digits;
        return ok(JSON.stringify({ nonce }));
      }

      if (path === "/link/v2/exchange") {
        if (!pinned || pinned !== from) return no(403, NOT_PAIRED);
        inFlight++;
        mostAtOnce = Math.max(mostAtOnce, inFlight);
        try {
          if (gate) {
            const held = gate;
            gate = null;
            held.arrive();
            if ((await held.released) === "fail") throw new TypeError("Failed to fetch");
          }
          if (replay && lastAnswer) {
            replay = false;
            return ok(lastAnswer);
          }
          // A fresh sealing nonce every answer, as the phone draws one.
          const answered = JSON.parse(
            brain.linkAnswer(secret, from, require("crypto").randomBytes(24).toString("hex"), body, 200)
          );
          lastAnswer = answered.body;
          return ok(answered.body);
        } finally {
          inFlight--;
        }
      }

      return no(404, "no such path");
    },
  };
}

const phone = makePhone();

global.fetch = async (url, init) => {
  // A phone, when the worker dials one. Everything else is a bundled file.
  if (String(url).startsWith("http://")) return phone.answer(String(url), init);

  const rel = String(url).replace("chrome-extension://fake/", "");
  const file = path.join(ROOT, rel);
  if (!fs.existsSync(file)) throw new Error(`no such extension file: ${rel}`);
  const body = fs.readFileSync(file, "utf8");
  return { ok: true, text: async () => body, json: async () => JSON.parse(body) };
};

// ---- booting the real worker ----
//
// `background.js` imports the `--target web` bundle, which uses `fetch` and
// `import.meta.url` and cannot load under Node. Rather than teach the worker
// about tests, one import specifier is rewritten to point at a shim that
// re-exports the nodejs build plus the no-op `init` the web build has and the
// nodejs one does not.
//
// The rewrite is asserted rather than assumed: if the specifier in
// `background.js` ever changes, this fails loudly instead of quietly testing a
// file that imported nothing.

const VENDOR = '"../vendor/brain/brain.js"';

async function boot(scratch) {
  const source = fs.readFileSync(path.join(ROOT, "src", "background.js"), "utf8");
  if (!source.includes(VENDOR)) {
    throw new Error(`background.js no longer imports ${VENDOR} - update worker.cjs`);
  }

  const shim = path.join(scratch, "brain-shim.mjs");
  fs.writeFileSync(
    shim,
    `import { createRequire } from "module";\n` +
      `const require = createRequire(import.meta.url);\n` +
      `const wasm = require(${JSON.stringify(NODE_BUILD)});\n` +
      `export default async function init() {};\n` +
      Object.keys(require(NODE_BUILD))
        .map((name) => `export const ${name} = wasm.${name};`)
        .join("\n")
  );

  // Every generation must be a genuinely cold module graph, the way a killed
  // and restarted worker is. Busting only `background.js` is not enough and
  // fails in a way that looks like a passing test: Node keys the module cache
  // by resolved URL, so `./lib/db.js` resolves identically on every boot and
  // the *same instance* is reused - along with its cached `open()` promise,
  // still pointing at the previous database. The first version of this harness
  // did that, and its "fresh install" was quietly the old install.
  const version = `${Date.now()}${Math.random()}`;
  let patched = source.replace(VENDOR, JSON.stringify(pathToFileURL(shim).href));

  const local = patched.match(/"\.\/lib\/[a-z]+\.js"/g) ?? [];
  if (local.length === 0) {
    throw new Error("background.js imports nothing from ./lib - update worker.cjs");
  }
  for (const specifier of new Set(local)) {
    patched = patched.split(specifier).join(specifier.replace('.js"', `.js?v=${version}"`));
  }

  // `lib/` is imported relatively, so the worker has to live where it can still
  // see it. Written beside the real one and removed after.
  const staged = path.join(ROOT, "src", "__worker_under_test.mjs");
  fs.writeFileSync(staged, patched);

  try {
    return await import(`${pathToFileURL(staged).href}?v=${version}`);
  } finally {
    fs.unlinkSync(staged);
  }
}

/** Sends a message the way the popup does, and waits for the reply. */
function send(chrome, message) {
  return new Promise((resolve, reject) => {
    const [listener] = chrome.listeners.message ?? [];
    if (!listener) return reject(new Error("the worker registered no message listener"));

    const kept = listener(message, {}, resolve);
    if (kept !== true) {
      reject(new Error(`the listener returned ${kept}, so the reply channel closed`));
    }
  });
}

async function main() {
  const scratch = fs.mkdtempSync(path.join(os.tmpdir(), "constellation-worker-"));

  // One database across every generation, because that is the point: the store
  // outlives the worker.
  const db = makeIndexedDB();

  console.log("the service worker, actually running\n");

  // ---- generation one: a cold start ----
  let chrome = makeChrome();
  global.chrome = chrome.api;
  global.indexedDB = db;

  await boot(scratch);

  check("background.js loads and executes as a module", true);
  check("a message listener registered synchronously, before any await",
    (chrome.listeners.message ?? []).length === 1);
  check("the alarm listener registered at the top level too",
    (chrome.listeners.alarm ?? []).length === 1,
    "a listener added after an await misses the event on a cold start");
  check("the idle listener registered at the top level",
    (chrome.listeners.idle ?? []).length === 1);

  const empty = await send(chrome, { cmd: "today" });
  check("today answers on an empty log", empty.inbox_count === 0, JSON.stringify(empty));

  // The extension ran on an empty graph for a long time: it never called
  // `loadContent`, so it had no map, no prerequisites, no deck and no
  // syllabus - and every one of those looked like a bug in the extension
  // rather than a file nobody shipped. The census is the cheapest proof the
  // graph arrived: it counts the untouched remainder, which is zero without
  // one.
  const unlit = (empty.census ?? {}).unlit ?? 0;
  check("the bundled syllabus reached the core on wake", unlit >= 49,
    `census: ${JSON.stringify(empty.census)} - run node app/tool/sync-content.cjs`);

  const saved = await send(chrome, {
    cmd: "save",
    extracted: {
      url: "https://example.test/one", title: "The first thing",
      kind: "article", contentHash: "hash-1", words: 900,
    },
  });
  check("a page saves through the real handler", saved.ok === true, JSON.stringify(saved));
  // The refusal, held: the toolbar icon never carries a count ("a badge count
  // on the icon", refused on every surface). A save clears it rather than
  // setting it, so an install that once showed one stops.
  check("and the toolbar icon carries no count",
    chrome.log.badges.length > 0 && chrome.log.badges.every((text) => text === ""),
    JSON.stringify(chrome.log.badges));

  for (let n = 2; n <= 4; n++) {
    await send(chrome, {
      cmd: "save",
      extracted: {
        url: `https://example.test/${n}`, title: `Thing ${n}`,
        kind: "article", contentHash: `hash-${n}`, words: 600,
      },
    });
  }

  const before = await send(chrome, { cmd: "diagnostics" });
  check("four ops in memory and four on disk",
    before.opsInMemory === 4 && before.opsStored === 4, JSON.stringify(before));

  // ---- generation two: the worker was killed ----
  //
  // This is the whole reason this file exists. Chrome does this every thirty
  // idle seconds, and it is where the data-loss bug lived.

  chrome = makeChrome();
  global.chrome = chrome.api;
  await boot(scratch);

  const woken = await send(chrome, { cmd: "diagnostics" });
  check("a restarted worker replays what the last one stored",
    woken.opsInMemory === 4, JSON.stringify(woken));
  check("and comes back at the position the store actually ends at",
    woken.head === 4, `head ${woken.head}`);

  await send(chrome, {
    cmd: "save",
    extracted: {
      url: "https://example.test/five", title: "Saved after a restart",
      kind: "article", contentHash: "hash-5", words: 300,
    },
  });

  const after = await send(chrome, { cmd: "diagnostics" });
  check("an op saved after a restart is the fifth, not the first again",
    after.opsStored === 5, `${after.opsStored} rows stored`);
  check("so nothing was overwritten",
    after.opsInMemory === 5 && after.head === 5, JSON.stringify(after));

  const inbox = await send(chrome, { cmd: "inbox" });
  check("and every saved thing is still in the inbox", inbox.length === 5,
    `${inbox.length} items`);
  check("including the oldest one, which is what the bug ate",
    inbox.some((item) => item.title === "The first thing"),
    inbox.map((i) => i.title).join(", "));

  // ---- the archive, through the real handlers ----

  const exported = await send(chrome, { cmd: "exportArchive" });
  check("the worker exports an archive", exported.ops === 5, JSON.stringify(exported.ops));

  const asFile = JSON.parse(exported.archive);
  check("which is a file anyone could read",
    asFile.app === "constellation" && asFile.ops.length === 5,
    Object.keys(asFile).join(", "));

  // A brand new install: a fresh worker on a fresh database.
  const secondDevice = makeIndexedDB();
  chrome = makeChrome();
  global.chrome = chrome.api;
  global.indexedDB = secondDevice;
  await boot(scratch);

  const restored = await send(chrome, { cmd: "importArchive", text: exported.archive });
  check("importing on a fresh install brings everything back",
    restored.added === 5 && restored.alreadyHad === 0, JSON.stringify(restored));

  const settled = await send(chrome, { cmd: "diagnostics" });
  check("and the restored ops were persisted, not only replayed",
    settled.opsStored === 5, `${settled.opsStored} rows`);

  const twice = await send(chrome, { cmd: "importArchive", text: exported.archive });
  check("the same file twice changes nothing",
    twice.added === 0 && twice.alreadyHad === 5, JSON.stringify(twice));

  // ---- failures reach the popup as errors, not as silence ----

  const unknown = await send(chrome, { cmd: "noSuchCommand" });
  check("an unknown command comes back named", (unknown.error ?? "").includes("noSuchCommand"),
    JSON.stringify(unknown));

  const refused = await send(chrome, { cmd: "importArchive", text: "not an archive" });
  check("a bad import is reported rather than thrown into the void",
    typeof refused.error === "string" && refused.error.length > 0, JSON.stringify(refused));

  const stillThere = await send(chrome, { cmd: "diagnostics" });
  check("and it changed nothing", stillThere.opsStored === 5);

  // ---- the companion stays quiet until it is invited ----

  const check_in = await send(chrome, { cmd: "checkIn", minutes: 30 });
  check("checkIn answers", typeof check_in === "object" && check_in !== null);
  check("no routine means no unprompted notification",
    chrome.log.notifications.length === 0,
    `${chrome.log.notifications.length} sent`);

  // ---- what is fading, and the page that shows it ----
  //
  // The notification carries one sentence. Clicking it is the only thing that
  // opens the list, and nothing here opens a tab on its own - a notification
  // can be ignored and a tab arriving mid-task cannot (ADR-0035).

  const fading = await send(chrome, { cmd: "fading" });
  check("the worker answers what is fading", Array.isArray(fading),
    JSON.stringify(fading));
  check("and nothing is, on a log with no reviews in it", fading.length === 0,
    `${fading.length} slipping`);

  check("no tab was opened by anything so far", chrome.log.tabs.length === 0,
    chrome.log.tabs.join(", "));

  const [clicked] = chrome.listeners.notification ?? [];
  check("a notification click listener registered at the top level",
    typeof clicked === "function");

  clicked("companion-1");
  check("clicking the companion opens the page", chrome.log.tabs.length === 1,
    chrome.log.tabs.join(", "));
  check("and it is the list of what is waiting, which leads with what is fading",
    String(chrome.log.tabs[0]).endsWith("src/todo.html"),
    String(chrome.log.tabs[0]));

  clicked("something-else");
  check("a notification that is not ours opens nothing",
    chrome.log.tabs.length === 1,
    chrome.log.tabs.join(", "));

  // ---- asking to be brought back to something ----
  //
  // The intent is an op; the alarm is delivery. One alarm per reminder rather
  // than a sweep, because a reminder for three o'clock that arrives at three
  // twenty-nine is a reminder that was wrong. ADR-0066.

  const target = (await send(chrome, { cmd: "inbox" }))[0];
  check("there is something saved to be reminded about", typeof target?.id === "string",
    JSON.stringify(target));
  check("and nothing is asking for it yet", target.remind_at === undefined,
    String(target.remind_at));

  const soon = Date.now() + 3_600_000;
  await send(chrome, { cmd: "setReminder", capture: target.id, atMs: soon });

  const reminded = (await send(chrome, { cmd: "inbox" })).find((i) => i.id === target.id);
  check("setting one reaches the library", reminded.remind_at === soon,
    String(reminded.remind_at));

  const armed = chrome.log.alarms.filter((a) => a.name.startsWith("reminder-"));
  check("and arms exactly one alarm", armed.length === 1,
    chrome.log.alarms.map((a) => a.name).join(", "));
  check("for the moment it was asked for", armed[0].options.when === soon,
    JSON.stringify(armed[0].options));

  // Moving it must not leave the old one behind, or a reader who pushed
  // something to Friday hears about it on Tuesday as well.
  const later = soon + 86_400_000;
  await send(chrome, { cmd: "setReminder", capture: target.id, atMs: later });

  const moved = chrome.log.alarms.filter((a) => a.name.startsWith("reminder-"));
  check("moving it leaves one alarm, not two", moved.length === 1,
    moved.map((a) => JSON.stringify(a.options)).join(", "));
  check("at the new time", moved[0].options.when === later, JSON.stringify(moved[0].options));

  const afterMove = (await send(chrome, { cmd: "inbox" })).find((i) => i.id === target.id);
  check("and the library agrees", afterMove.remind_at === later, String(afterMove.remind_at));

  await send(chrome, { cmd: "clearReminder", capture: target.id });

  const cleared = (await send(chrome, { cmd: "inbox" })).find((i) => i.id === target.id);
  check("clearing it takes it off the item", cleared.remind_at === undefined,
    String(cleared.remind_at));
  check("and disarms the alarm",
    chrome.log.alarms.filter((a) => a.name.startsWith("reminder-")).length === 0,
    chrome.log.alarms.map((a) => a.name).join(", "));

  // The whole point of an append-only log: clearing did not erase the asking.
  const history = await send(chrome, { cmd: "diagnostics" });
  check("and none of it was erased from the log", history.opsStored >= 8,
    `${history.opsStored} ops`);

  // ---- what is waiting on you ----
  //
  // The same list the phone shows, asked of the same core (ADR-0068). A
  // reminder a second in the past has come due, so it is on today's list.

  const nothingYet = await send(chrome, { cmd: "toDo" });
  check("the worker answers what is waiting", Array.isArray(nothingYet.items),
    JSON.stringify(nothingYet));
  check("and nothing asked for is on it before anything was asked for",
    !nothingYet.items.some((item) => item.kind === "asked"), JSON.stringify(nothingYet.items));

  await send(chrome, { cmd: "setReminder", capture: target.id, atMs: Date.now() - 1_000 });

  const listed = await send(chrome, { cmd: "toDo" });
  const row = listed.items.find((item) => item.capture === target.id);
  check("a reminder that has come due is on the list", row?.kind === "asked",
    JSON.stringify(listed.items));
  check("in the core's own words", row?.said === "You asked to come back to this today",
    String(row?.said));
  check("with where to open it", row?.url === target.url, `${row?.url} vs ${target.url}`);
  check("and a key the page hands back", typeof row?.key === "string", String(row?.key));

  const beforeAside = (await send(chrome, { cmd: "diagnostics" })).opsStored;
  await send(chrome, { cmd: "notToday", key: row.key });
  const aside = await send(chrome, { cmd: "toDo" });
  check("setting it aside takes it off today's list",
    !aside.items.some((item) => item.capture === target.id) && aside.hidden === 1,
    JSON.stringify(aside));
  check("and writes nothing to the log, because it decides nothing",
    (await send(chrome, { cmd: "diagnostics" })).opsStored === beforeAside);

  const tabsBefore = chrome.log.tabs.length;
  clicked(`reminder-${target.id}`);
  await new Promise((resolve) => setTimeout(resolve, 50));
  check("clicking a reminder opens the thing it was about",
    chrome.log.tabs.length === tabsBefore + 1 && chrome.log.tabs.at(-1) === target.url,
    chrome.log.tabs.join(", "));

  // ---- what you are preparing for ----
  //
  // The choice is an op, so this is the same act the phone performs and the
  // same act that syncs between them. Neither surface owns it.

  const offered = await send(chrome, { cmd: "exams" });
  check("the popup can list the exams the syllabus knows",
    Array.isArray(offered) && offered.length === 3, JSON.stringify(offered));
  check("and none is chosen before anything is chosen",
    offered.every((exam) => exam.chosen === false), JSON.stringify(offered));

  await send(chrome, { cmd: "chooseExams", wanted: ["cat"] });
  const scoped = await send(chrome, { cmd: "today" });
  check("choosing one puts it in scope", (scoped.exams ?? []).includes("cat"),
    JSON.stringify(scoped.exams));

  // The census denominator is the syllabus once there is one - 48 for CAT
  // against a 49-concept graph. Without this the bar measures a reader who
  // chose GMAT against eight geometry concepts their exam does not test.
  const scopedUnlit = (scoped.census ?? {}).unlit ?? 0;
  check("and the census measures the exam, not the whole graph", scopedUnlit === 48,
    `census: ${JSON.stringify(scoped.census)}`);

  await send(chrome, { cmd: "chooseExams", wanted: [] });
  const dropped = await send(chrome, { cmd: "today" });
  check("and taking it back out narrows the scope again",
    (dropped.exams ?? []).length === 0, JSON.stringify(dropped.exams));

  // ---- the phone on the same network ----
  //
  // Pairing is two round trips with a person in the middle: six digits on both
  // screens, and nothing pinned until they say the two match (ADR-0069).

  const noPhone = await send(chrome, { cmd: "reachPhone" });
  check("with no phone paired, reaching one does nothing and says so",
    noPhone.paired === false, JSON.stringify(noPhone));

  const wasmBuild = require(NODE_BUILD);
  const phoneCode = JSON.parse(wasmBuild.linkWhere("192.168.1.20", 2)).code;

  const asked = await send(chrome, { cmd: "pairPhone", code: phoneCode });
  check("pairing answers with six digits to compare",
    /^\d{3} \d{3}$/.test(asked.digits ?? ""), JSON.stringify(asked));
  check("and the phone worked out the same six",
    asked.digits === phone.digits(), `${asked.digits} vs ${phone.digits()}`);
  check("nothing is paired yet, because nobody has said they match",
    (await send(chrome, { cmd: "phone" })).paired === false);
  check("the hello says this is a browser, and gives it a name",
    phone.said()?.kind === "browser" && typeof phone.said()?.name === "string" && phone.said().name.length > 0,
    JSON.stringify(phone.said()));
  check("and the browser keeps the name the phone sent, and its kind, for the popup to word",
    asked.name === "Phone" && asked.kind === "phone", JSON.stringify(asked));

  phone.pin();
  await send(chrome, { cmd: "confirmPhone" });

  const pinned = await send(chrome, { cmd: "phone" });
  check("saying they match pins the phone", pinned.paired === true, JSON.stringify(pinned));
  check("at the address the code carried",
    pinned.host === "192.168.1.20" && pinned.port === 47312, JSON.stringify(pinned));
  check("and it knows what it paired with",
    pinned.kind === "phone" && pinned.say === null && pinned.why === null, JSON.stringify(pinned));

  const heldBefore = await send(chrome, { cmd: "diagnostics" });
  const met = await send(chrome, { cmd: "reachPhone" });
  check("the exchange sends what this browser has", met.reached && met.sent > 0,
    JSON.stringify(met));
  check("and takes what the phone had", met.took === 1, JSON.stringify(met));

  const inboxNow = await send(chrome, { cmd: "inbox" });
  check("what the phone saved is in the library now",
    inboxNow.some((item) => item.id === "cap-phone-1"), inboxNow.map((i) => i.id).join(", "));

  const heldAfter = await send(chrome, { cmd: "diagnostics" });
  check("the ops it took were persisted, not only merged",
    heldAfter.opsStored === heldBefore.opsStored + 1 && heldAfter.opsStored === heldAfter.opsInMemory,
    `${heldBefore.opsStored} -> ${heldAfter.opsStored}, ${heldAfter.opsInMemory} in memory`);
  check("and the phone holds everything this browser had",
    phone.opCount() === heldAfter.opsInMemory, `${phone.opCount()} vs ${heldAfter.opsInMemory}`);

  const againNothing = await send(chrome, { cmd: "reachPhone" });
  check("a second exchange carries nothing either way",
    againNothing.reached && againNothing.sent === 0 && againNothing.took === 0, JSON.stringify(againNothing));
  check("and with both on the same Saekhi, nothing waits on an update",
    againNothing.say === null && (await send(chrome, { cmd: "phone" })).say === null,
    JSON.stringify(againNothing));

  // **A replayed answer opens nowhere** (link v2). Somebody on the same Wi-Fi
  // with a recording of the phone's last answer plays it back to the next
  // call. Under v1 that answer opened and moved this browser's cursor past
  // whatever it had recorded since - its own ops, never sent. Now it is bound
  // to the call it answered, and no cursor moves.
  await send(chrome, { cmd: "setTone", tone: "warm" });
  phone.save(2);
  const phoneHadBefore = phone.opCount();
  const storedBefore = (await send(chrome, { cmd: "diagnostics" })).opsStored;

  phone.replayNext();
  const replayed = await send(chrome, { cmd: "reachPhone" });
  check("a replayed answer is refused",
    replayed.reached === false && /did not open/.test(replayed.why ?? ""), JSON.stringify(replayed));
  check("as an answer that arrived, not as a phone that is not open",
    replayed.answered === true, JSON.stringify(replayed));
  check("and nothing in it was taken",
    replayed.took === 0 && (await send(chrome, { cmd: "diagnostics" })).opsStored === storedBefore,
    JSON.stringify(replayed));
  check("the reason is kept with the phone, for the popup to show",
    /did not open/.test((await send(chrome, { cmd: "phone" })).why ?? ""));

  // What matters is the cursor: the next honest exchange still starts from
  // where the last good one ended, so the tone recorded here goes and the
  // phone's new op comes, and nothing of this browser's is skipped.
  const honest = await send(chrome, { cmd: "reachPhone" });
  check("the next exchange takes what the replay hid",
    honest.reached === true && honest.took === 1, JSON.stringify(honest));
  check("and sends what this browser recorded before it, which the replay would have skipped",
    honest.sent === 1, JSON.stringify(honest));
  check("and clears the reason",
    (await send(chrome, { cmd: "phone" })).why === null);
  const bothNow = await send(chrome, { cmd: "diagnostics" });
  check("and both hold the same log again",
    phone.opCount() === bothNow.opsInMemory && phone.opCount() === phoneHadBefore + 1,
    `${phone.opCount()} on the phone, ${bothNow.opsInMemory} here, ${phoneHadBefore} before`);
  const inboxAfter = await send(chrome, { cmd: "inbox" });
  check("what the phone saved during the replay is in the library",
    inboxAfter.some((item) => item.id === "cap-phone-2"), inboxAfter.map((i) => i.id).join(", "));

  // **A switch that reads or acts stays where it was turned on.** Watching
  // granted in this browser is the browser's own; the phone never hears it.
  const phoneBeforeSwitch = phone.opCount();
  await send(chrome, { cmd: "setWatching", granted: true });
  const switched = await send(chrome, { cmd: "reachPhone" });
  check("a switch turned on here is not sent to the phone",
    switched.reached === true && switched.sent === 0 && phone.opCount() === phoneBeforeSwitch,
    `${JSON.stringify(switched)}, phone ${phoneBeforeSwitch} -> ${phone.opCount()}`);
  check("though it is kept here, on disk",
    (await send(chrome, { cmd: "diagnostics" })).opsStored === bothNow.opsStored + 1);

  // **A phone whose Saekhi predates v2** has no `/link/v2`: a 404, said as
  // what the reader can do about it.
  phone.beOld();
  const stale = await send(chrome, { cmd: "reachPhone" });
  check("a phone with no /link/v2 asks for Saekhi to be updated on it",
    stale.reached === false && stale.answered === true && /^Update Saekhi on the phone/.test(stale.why ?? ""),
    JSON.stringify(stale));
  const repairing = await send(chrome, { cmd: "pairPhone", code: phoneCode });
  check("and pairing with one says the same",
    /^Update Saekhi on the phone/.test(repairing.error ?? ""), JSON.stringify(repairing));
  phone.beOld(false);
  check("every request the worker made was to /link/v2",
    phone.paths().length > 0 && phone.paths().every((p) => p.startsWith("/link/v2/")),
    phone.paths().filter((p) => !p.startsWith("/link/v2/")).join(", "));

  // **Worded for a browser, never the phone's own body.** The listener's
  // sentences are written for whichever device calls it, so "this device"
  // reads as the browser; and a 400 or a 5xx carries whatever went wrong
  // inside the app, which can be a Dart exception's text.
  const notShowing = await send(chrome, { cmd: "pairPhone", code: phoneCode });
  check("a phone not showing its code says where Show my code is on the phone",
    notShowing.error ===
      "The phone is not showing its code. On it, open You, then Your devices, and tap Show my code.",
    JSON.stringify(notShowing));
  check("and none of the phone's own sentence is shown",
    !String(notShowing.error).includes(NOT_SHOWING) && !/this device/i.test(notShowing.error ?? ""),
    JSON.stringify(notShowing));

  // A reveal refused with "say hello first": another device said hello
  // between this browser's hello and its reveal, and the phone is pairing
  // with that one now.
  phone.showCode();
  phone.refuseNext("/link/v2/reveal", 403, "say hello first");
  const raced = await send(chrome, { cmd: "pairPhone", code: phoneCode });
  check("a reveal that lost a race says another device asked at the same moment, and nothing was paired",
    raced.error ===
      "Another device asked the phone at the same moment. Nothing was paired. Try again.",
    JSON.stringify(raced));
  check("and nothing is waiting to be paired from it",
    (await send(chrome, { cmd: "phone" })).pending === false);

  phone.refuseNext("/link/v2/hello", 400, "FormatException: Unexpected character (at character 1)");
  const malformed = await send(chrome, { cmd: "pairPhone", code: phoneCode });
  check("a 400 to a hello is the bare number, never the phone's exception text",
    malformed.error === "The phone answered 400." && !/Exception/.test(malformed.error ?? ""),
    JSON.stringify(malformed));

  phone.refuseNext("/link/v2/hello", 500, "Bad state: No element");
  const broken = await send(chrome, { cmd: "pairPhone", code: phoneCode });
  check("so is a 500",
    broken.error === "The phone answered 500.", JSON.stringify(broken));

  phone.refuseNext(
    "/link/v2/exchange",
    400,
    "BrainError(link_answer): the log file could not be used: No space left on device (os error 28)"
  );
  const exchange400 = await send(chrome, { cmd: "reachPhone" });
  check("a 400 to an exchange is the bare number too, as an answer and not as a phone that is not open",
    exchange400.reached === false && exchange400.answered === true &&
      exchange400.why === "The phone answered 400.",
    JSON.stringify(exchange400));
  check("and that is what the popup is given to show at rest",
    (await send(chrome, { cmd: "phone" })).why === "The phone answered 400.");

  // A 503: the listener could not take the call just then - Saekhi left the
  // screen, it is taking other calls, it could not save what came, or it is
  // starting its core again after a panic. Its body is for its own screen.
  phone.refuseNext(
    "/link/v2/exchange",
    503,
    "this device is taking other calls - try again in a moment"
  );
  const stopped = await send(chrome, { cmd: "reachPhone" });
  check("a 503 says the phone could not answer just now, and none of its body",
    stopped.answered === true &&
      stopped.why === "The phone could not answer just now. Try again in a moment.",
    JSON.stringify(stopped));

  // The one 503 worded apart: the listener's fixed answer when its disk is
  // full (`LinkListener._full`). Only the reader can fix that, and the
  // phone's own screen says nothing about a call it was not looking at, so
  // the browser says it - in its own words, never the phone's sentence.
  const OUT_OF_SPACE = "The phone is out of space. Free some space on it, then try again.";
  phone.refuseNext(
    "/link/v2/exchange",
    503,
    "this device is out of space - free some space on it, then try again"
  );
  const full = await send(chrome, { cmd: "reachPhone" });
  check("a phone out of space says so, in the browser's words",
    full.reached === false && full.answered === true && full.why === OUT_OF_SPACE &&
      (await send(chrome, { cmd: "phone" })).why === OUT_OF_SPACE,
    JSON.stringify(full));

  // Any other failed write (`LinkListener._unsaved`) - a disk that failed,
  // storage that went read-only - is nothing the reader can free space for,
  // so it is the plain 503 sentence.
  phone.refuseNext(
    "/link/v2/exchange",
    503,
    "this device could not save what came - try again"
  );
  const unsaved = await send(chrome, { cmd: "reachPhone" });
  check("a phone that could not save for another reason is told it could not answer, not to free space",
    unsaved.reached === false && unsaved.answered === true &&
      unsaved.why === "The phone could not answer just now. Try again in a moment.",
    JSON.stringify(unsaved));

  // A 408: the listener gave up waiting for this browser's call to arrive.
  phone.refuseNext("/link/v2/exchange", 408, "that call took too long to arrive - try again");
  const slow = await send(chrome, { cmd: "reachPhone" });
  check("a 408 says the phone gave up waiting for what this browser sent",
    slow.answered === true &&
      slow.why === "The phone gave up waiting for what this browser sent. Try again.",
    JSON.stringify(slow));
  phone.pin();

  // A 403 to an exchange is the same answer for two reasons: the reader has
  // not tapped They match on the phone yet, or the phone forgot this browser.
  // Only the reader knows which, so both remedies are said.
  phone.forgetBrowser();
  const unknownHere = await send(chrome, { cmd: "reachPhone" });
  check("a phone that does not have this browser paired says both remedies",
    unknownHere.reached === false && unknownHere.answered === true &&
      /tapped They match on it/.test(unknownHere.why ?? "") &&
      /tap Forget this phone here and pair again/.test(unknownHere.why ?? ""),
    JSON.stringify(unknownHere));
  phone.pin();

  const keptBeforeForgetting = (await send(chrome, { cmd: "diagnostics" })).opsStored;
  await send(chrome, { cmd: "forgetPhone" });
  check("forgetting it leaves nothing paired",
    (await send(chrome, { cmd: "phone" })).paired === false);
  check("and the ops it brought stay",
    (await send(chrome, { cmd: "diagnostics" })).opsStored === keptBeforeForgetting);

  // ---- forgotten while it is being reached ----
  //
  // A reach can wait on a phone for a long time: a stale address hangs until
  // the system gives up on it. The reader may forget the phone meanwhile. The
  // reach used to save back the state it read when it started, so the phone
  // came back - and was dialled again on the next save, with no alarm.

  const pairAgain = async () => {
    phone.showCode();
    await send(chrome, { cmd: "pairPhone", code: phoneCode });
    phone.pin();
    await send(chrome, { cmd: "confirmPhone" });
  };
  const linkOnDisk = () => secondDevice.peek("constellation", "meta", "link");
  /** Rewrites the stored link state past the worker, as an older build left it. */
  const changeOnDisk = async (change) => {
    const link = linkOnDisk();
    secondDevice.poke("constellation", "meta", "link", change(link));
  };

  await pairAgain();
  const level = await send(chrome, { cmd: "reachPhone" });
  check("paired again, the two catch up", level.reached === true, JSON.stringify(level));

  phone.save(3);
  const dropping = phone.holdNext();
  const reachDropping = send(chrome, { cmd: "reachPhone" });
  await dropping.arrived;
  await send(chrome, { cmd: "forgetPhone" });
  dropping.fail();
  const forgotDuring = await reachDropping;
  const afterDrop = await send(chrome, { cmd: "phone" });
  check("a phone forgotten while a reach waits stays forgotten when that call fails",
    afterDrop.paired === false && linkOnDisk()?.phone === null, JSON.stringify(linkOnDisk()));
  check("and nothing of that reach is written back - no address, no reason",
    afterDrop.host === null && afterDrop.why === null, JSON.stringify(afterDrop));
  check("and the reach says the phone is not paired any more",
    forgotDuring.paired === false && forgotDuring.reached === false &&
      /not paired any more/.test(forgotDuring.why ?? ""),
    JSON.stringify(forgotDuring));
  check("and its alarm does not come back",
    !chrome.log.alarms.some((alarm) => alarm.name === "phone-reach"),
    JSON.stringify(chrome.log.alarms));

  await pairAgain();
  const storedBeforeAnswer = (await send(chrome, { cmd: "diagnostics" })).opsStored;
  const answering = phone.holdNext();
  const reachAnswering = send(chrome, { cmd: "reachPhone" });
  await answering.arrived;
  await send(chrome, { cmd: "forgetPhone" });
  answering.pass();
  const answeredLate = await reachAnswering;
  check("a phone forgotten while a reach waits stays forgotten when that call succeeds",
    (await send(chrome, { cmd: "phone" })).paired === false && linkOnDisk()?.phone === null,
    JSON.stringify(linkOnDisk()));
  check("and nothing the forgotten phone sent is taken",
    answeredLate.paired === false && answeredLate.took === 0 &&
      (await send(chrome, { cmd: "diagnostics" })).opsStored === storedBeforeAnswer &&
      !(await send(chrome, { cmd: "inbox" })).some((item) => item.id === "cap-phone-3"),
    JSON.stringify(answeredLate));

  await pairAgain();
  const caughtUp = await send(chrome, { cmd: "reachPhone" });
  check("paired again, what the forgotten reaches left behind crosses",
    caughtUp.reached === true &&
      (await send(chrome, { cmd: "inbox" })).some((item) => item.id === "cap-phone-3"),
    JSON.stringify(caughtUp));

  // ---- forgotten and paired again while it is being reached ----
  //
  // The reach checked only the key. Forgetting the phone and pairing the same
  // one again while it waited passed that check, and the old run wrote its
  // cursors and its time onto the new pairing, which starts at nothing.

  phone.save(4);
  const heldForRepair = phone.holdNext();
  const reachRepaired = send(chrome, { cmd: "reachPhone" });
  await heldForRepair.arrived;
  await send(chrome, { cmd: "forgetPhone" });
  await pairAgain();
  const pinnedAgain = linkOnDisk().phone;
  heldForRepair.pass();
  const repairedDuring = await reachRepaired;
  const afterRepair = linkOnDisk().phone;
  check("a phone forgotten and paired again while a reach waits keeps the new pairing as it was pinned",
    afterRepair.mineAfter === 0 && afterRepair.theirsAfter === 0 &&
      afterRepair.reachedAt === null && afterRepair.why === null &&
      afterRepair.pairing === pinnedAgain.pairing,
    `${JSON.stringify(pinnedAgain)} -> ${JSON.stringify(afterRepair)}`);
  check("and the reach stops, saying the phone was paired again",
    repairedDuring.paired === false && repairedDuring.reached === false &&
      /paired again/.test(repairedDuring.why ?? ""),
    JSON.stringify(repairedDuring));
  check("and nothing the old pairing's call brought back is taken",
    repairedDuring.took === 0 &&
      !(await send(chrome, { cmd: "inbox" })).some((item) => item.id === "cap-phone-4"),
    JSON.stringify(repairedDuring));
  const fromNothing = await send(chrome, { cmd: "reachPhone" });
  check("the new pairing's first reach starts from nothing and brings what the stopped one did not",
    fromNothing.reached === true &&
      (await send(chrome, { cmd: "inbox" })).some((item) => item.id === "cap-phone-4"),
    JSON.stringify(fromNothing));

  // A phone pinned before pairings had a mark of their own has none, and a
  // reach for it still runs: no mark on either side is one pairing.
  await changeOnDisk((link) => {
    const { pairing, ...unmarked } = link.phone;
    return { ...link, phone: unmarked };
  });
  phone.save(5);
  const unmarked = await send(chrome, { cmd: "reachPhone" });
  check("a phone paired before pairings were marked is still reached, and its cursors kept",
    unmarked.reached === true && unmarked.took === 1 &&
      linkOnDisk().phone.theirsAfter > 0 && linkOnDisk().phone.pairing === undefined,
    `${JSON.stringify(unmarked)} ${JSON.stringify(linkOnDisk().phone)}`);

  // ---- one reach at a time ----
  //
  // A save, a highlight, the alarm and the popup's button all reach the
  // phone, often together. Two reaches at once each saved their own cursors.
  // Now the second caller shares the first, and the reach runs once more
  // after it, for what was saved while it ran.

  const phoneBeforeBoth = phone.opCount();
  const firstReach = phone.holdNext();
  const reachOne = send(chrome, { cmd: "reachPhone" });
  await firstReach.arrived;
  const reachTwo = send(chrome, { cmd: "reachPhone" });
  await send(chrome, { cmd: "setTone", tone: "plain" });
  firstReach.pass();
  const [one, two] = await Promise.all([reachOne, reachTwo]);
  check("two reaches asked for at once are one reach",
    phone.mostAtOnce() === 1 && one === two, `${phone.mostAtOnce()} at once`);
  check("and what was saved while it ran goes out right after it",
    one.reached === true && one.sent === 1 && phone.opCount() === phoneBeforeBoth + 1,
    `${JSON.stringify(one)}, phone ${phoneBeforeBoth} -> ${phone.opCount()}`);

  // ---- a write that fails ----
  //
  // The core merges a page into the brain in memory, then the worker writes
  // each op to disk. A write that failed left the brain holding ops the disk
  // did not, and the next exchange found them already there, took nothing,
  // and moved the cursor past them - lost at the next cold start.

  phone.save(11);
  phone.save(12);
  phone.save(13);
  const cursorsBefore = linkOnDisk().phone;
  secondDevice.failPut((op) => op.id === "op-phone-12");
  const writeRefused = await send(chrome, { cmd: "reachPhone" });
  const cursorsAfter = linkOnDisk().phone;
  check("a reach whose write fails is not reached, and says this browser could not save it",
    writeRefused.reached === false && writeRefused.answered === true &&
      /could not save what the phone sent/.test(writeRefused.why ?? "") &&
      /disk said no/.test(writeRefused.why ?? ""),
    JSON.stringify(writeRefused));
  check("and keeps the old cursors",
    cursorsAfter.mineAfter === cursorsBefore.mineAfter &&
      cursorsAfter.theirsAfter === cursorsBefore.theirsAfter,
    `${JSON.stringify(cursorsBefore)} -> ${JSON.stringify(cursorsAfter)}`);
  const afterRefusal = await send(chrome, { cmd: "diagnostics" });
  check("and lets the brain go, so memory and disk hold the same ops again",
    afterRefusal.opsInMemory === afterRefusal.opsStored, JSON.stringify(afterRefusal));

  const retried = await send(chrome, { cmd: "reachPhone" });
  check("the next reach takes again the op that did not land, and the one after it",
    retried.reached === true && retried.took === 2, JSON.stringify(retried));
  const onDisk = secondDevice.rows("constellation", "ops");
  check("and both are on disk now",
    onDisk.some((op) => op.id === "op-phone-12") && onDisk.some((op) => op.id === "op-phone-13"),
    onDisk.map((op) => op.id).filter((id) => /phone/.test(id)).join(", "));
  const afterRetry = await send(chrome, { cmd: "diagnostics" });
  check("and memory and disk still agree",
    afterRetry.opsInMemory === afterRetry.opsStored, JSON.stringify(afterRetry));

  // ---- a brain let go writes nothing more ----
  //
  // Letting the brain go used to mean only forgetting it. A handler already
  // holding it - a save between two writes - went on writing with it, while
  // the next message woke a second brain from the disk. Both gave out the
  // same positions, the disk is keyed by position, and one op replaced the
  // other there. Now the brain is dead and every write asks first.

  const BRAIN_LOST = "a save just before this one failed, so this was not kept. Try again.";
  phone.save(21);
  phone.save(22);
  phone.save(23);
  const midFlight = secondDevice.holdPut(
    (op) => op.kind?.op === "capture_saved" && op.kind?.content_hash === "hash-mid-flight"
  );
  const warnings = [];
  const quietly = console.warn;
  console.warn = (...said) => warnings.push(said.map((part) => String(part?.message ?? part)).join(" "));
  // A page that names three concepts, so the save has three more writes to
  // make after its capture: the filing (ADR-0090).
  const savingMidFlight = send(chrome, {
    cmd: "save",
    extracted: {
      url: "https://example.test/mid-flight", title: "Prime factorisation and remainders",
      kind: "article", contentHash: "hash-mid-flight", words: 700,
      text: "Primes, prime factorisation and remainders.",
    },
  });
  await midFlight.arrived;
  secondDevice.failPut((op) => op.id === "op-phone-22");
  const lostReach = await send(chrome, { cmd: "reachPhone" });
  // The next message wakes a brain from the disk while the save still holds
  // the old one, as the popup opening at that moment would.
  await send(chrome, { cmd: "diagnostics" });
  midFlight.release();
  const savedMidFlight = await savingMidFlight;
  console.warn = quietly;
  // Ops through the brain that woke, which take the positions the old brain
  // would have given the save's filing.
  for (const tone of ["warm", "plain", "warm", "plain"]) await send(chrome, { cmd: "setTone", tone });
  await send(chrome, { cmd: "reachPhone" });

  const captureMidFlight = savedMidFlight.capture;
  const opsNow = secondDevice.rows("constellation", "ops");
  check("a reach whose write fails while a save is between two writes says what it could not save",
    lostReach.reached === false && /could not save what the phone sent/.test(lostReach.why ?? ""),
    JSON.stringify(lostReach));
  check("the save, between two writes on the brain let go, writes nothing more with it",
    !opsNow.some((op) => op.kind?.op === "concept_touched" && op.kind?.via?.capture === captureMidFlight),
    opsNow.filter((op) => op.kind?.op === "concept_touched").map((op) => op.id).join(", "));
  check("and says so, rather than writing in silence",
    warnings.some((said) => said.includes(BRAIN_LOST)), JSON.stringify(warnings));
  check("what it wrote before the brain was let go is kept",
    savedMidFlight.ok === true &&
      opsNow.some((op) => op.kind?.op === "capture_saved" && op.kind?.capture === captureMidFlight) &&
      (await send(chrome, { cmd: "inbox" })).some((item) => item.id === captureMidFlight),
    JSON.stringify(savedMidFlight));
  check("no op on disk was overwritten",
    secondDevice.overwritten().length === 0,
    JSON.stringify(secondDevice.overwritten().map((row) => [row.key, row.was.id, row.now.id])));
  const idsNow = opsNow.map((op) => op.id);
  const afterLost = await send(chrome, { cmd: "diagnostics" });
  check("every op is on disk once, and memory and disk hold the same",
    new Set(idsNow).size === idsNow.length && afterLost.opsInMemory === afterLost.opsStored,
    JSON.stringify(afterLost));
  check("and what the failed write missed came again",
    ["op-phone-22", "op-phone-23"].every((id) => idsNow.includes(id)),
    idsNow.filter((id) => /phone-2/.test(id)).join(", "));

  // A choice between its two writes when the brain is let go: what the
  // reader asked for is not all kept, and they are told, in words.
  phone.save(24);
  phone.save(25);
  const choosing = secondDevice.holdPut((op) => op.kind?.op === "exam_chosen");
  const choosingTwo = send(chrome, { cmd: "chooseExams", wanted: ["gmat", "gre"] });
  await choosing.arrived;
  secondDevice.failPut((op) => op.id === "op-phone-25");
  await send(chrome, { cmd: "reachPhone" });
  choosing.release();
  const choseTwo = await choosingTwo;
  const chosenOnDisk = secondDevice.rows("constellation", "ops")
    .filter((op) => op.kind?.op === "exam_chosen").map((op) => op.kind.exam);
  check("a choice between two writes on the brain let go says the rest was not kept",
    choseTwo.error === BRAIN_LOST, JSON.stringify(choseTwo));
  check("and only the write made before it was let go is on disk",
    chosenOnDisk.filter((exam) => exam === "gmat").length === 1 && !chosenOnDisk.includes("gre"),
    chosenOnDisk.join(", "));
  await send(chrome, { cmd: "chooseExams", wanted: [] });
  await send(chrome, { cmd: "reachPhone" });
  check("and still no op on disk was overwritten",
    secondDevice.overwritten().length === 0,
    JSON.stringify(secondDevice.overwritten().map((row) => [row.key, row.was.id, row.now.id])));

  // **The backstop, on its own.** Were two brains ever to give out one
  // position again, the second write is refused out loud rather than
  // replacing the first: `putOp` adds, it never puts.
  {
    const lonely = makeIndexedDB();
    const shared = global.indexedDB;
    global.indexedDB = lonely;
    try {
      const store = await import(
        `${pathToFileURL(path.join(ROOT, "src", "lib", "db.js")).href}?v=backstop${Date.now()}`
      );
      await store.putOp({ seq: 1, id: "op-first", at: 1, kind: { op: "tone_chosen" } });
      const second = await store
        .putOp({ seq: 1, id: "op-second", at: 2, kind: { op: "tone_chosen" } })
        .then(() => null, (error) => error);
      check("a second op at a position already on disk is refused, in words",
        second instanceof Error && /already holds place 1/.test(second.message),
        String(second?.message ?? second));
      check("and the first op is still there, untouched",
        lonely.peek("constellation", "ops", 1)?.id === "op-first" && lonely.overwritten().length === 0,
        JSON.stringify(lonely.peek("constellation", "ops", 1)));
    } finally {
      global.indexedDB = shared;
    }
  }

  // ---- a save still being written when the phone answers ----
  //
  // A call seals a page of the ops past the cursor, and a save's op is in the
  // brain the moment the core commits it, before its write reaches the disk.
  // A reach that stored its cursor as soon as the phone answered stored it
  // past a write still running; when that write then failed, the brain was
  // let go, the next brain gave the same position to its next op, and the
  // cursor already past it never sent that op. Now the reach waits for every
  // write running, then asks whether its brain is still alive
  // (`writesSettled`).

  const holdSave = (hash) =>
    secondDevice.holdPut((op) => op.kind?.op === "capture_saved" && op.kind?.content_hash === hash);
  const saveHeld = (hash, title) =>
    send(chrome, {
      cmd: "save",
      extracted: { url: `https://example.test/${hash}`, title, kind: "article", contentHash: hash, words: 500 },
    });
  // Long enough for a reach that did not wait to have stored its cursor.
  const aWhile = () => new Promise((resolve) => setTimeout(resolve, 50));

  // The write fails.
  const cursorBeforeHeld = linkOnDisk().phone.mineAfter;
  const failingWrite = holdSave("hash-held-fails");
  const savingHeld = saveHeld("hash-held-fails", "A page still being written");
  const heldOp = await failingWrite.arrived;
  const answeringHeld = phone.holdNext();
  const reachingPastIt = send(chrome, { cmd: "reachPhone" });
  await answeringHeld.arrived;
  answeringHeld.pass();
  await aWhile();
  const cursorWhileWriting = linkOnDisk().phone.mineAfter;
  failingWrite.fail();
  const savedHeld = await savingHeld;
  const reachedPastIt = await reachingPastIt;
  const cursorAfterFailure = linkOnDisk().phone.mineAfter;
  check("a reach waits for a save still being written, and moves no cursor past it when that write fails",
    cursorBeforeHeld < heldOp.seq &&
      cursorWhileWriting === cursorBeforeHeld && cursorAfterFailure === cursorBeforeHeld &&
      reachedPastIt.reached === false,
    `op at ${heldOp.seq}: cursor ${cursorBeforeHeld} -> ${cursorWhileWriting} while writing -> ` +
      `${cursorAfterFailure}, ${JSON.stringify(reachedPastIt)}`);
  check("and says this browser stopped the try, as an answer and not as a phone that is not open",
    reachedPastIt.answered === true && /a save just before it failed/.test(reachedPastIt.why ?? "") &&
      /a save just before it failed/.test((await send(chrome, { cmd: "phone" })).why ?? ""),
    JSON.stringify(reachedPastIt));
  const afterHeldFailure = await send(chrome, { cmd: "diagnostics" });
  check("the save whose write failed says so, and its brain is let go",
    /disk said no/.test(savedHeld.error ?? "") &&
      afterHeldFailure.opsInMemory === afterHeldFailure.opsStored &&
      !secondDevice.rows("constellation", "ops").some((op) => op.kind?.content_hash === "hash-held-fails"),
    `${JSON.stringify(savedHeld)} ${JSON.stringify(afterHeldFailure)}`);

  // The next brain gives the failed op's place to its next op, and the next
  // reach sends it: the cursor was left before that place.
  await send(chrome, { cmd: "setTone", tone: "warm" });
  const atItsPlace = secondDevice.peek("constellation", "ops", heldOp.seq);
  const phoneBeforeResend = phone.opCount();
  const resent = await send(chrome, { cmd: "reachPhone" });
  check("the next op takes the place the failed write left, and the next reach sends it",
    atItsPlace?.kind?.op === "tone_chosen" &&
      resent.reached === true && resent.sent === 1 && phone.opCount() === phoneBeforeResend + 1 &&
      linkOnDisk().phone.mineAfter >= heldOp.seq,
    `${JSON.stringify(atItsPlace)} ${JSON.stringify(resent)}, ` +
      `phone ${phoneBeforeResend} -> ${phone.opCount()}`);

  // The write is kept: the reach waited for it, and goes on.
  const cursorBeforeKept = linkOnDisk().phone.mineAfter;
  const keptWrite = holdSave("hash-held-kept");
  const savingKept = saveHeld("hash-held-kept", "A page written in the end");
  const keptOp = await keptWrite.arrived;
  const answeringKept = phone.holdNext();
  const reachingKept = send(chrome, { cmd: "reachPhone" });
  await answeringKept.arrived;
  answeringKept.pass();
  await aWhile();
  const cursorWhileKeeping = linkOnDisk().phone.mineAfter;
  keptWrite.release();
  const savedKept = await savingKept;
  const reachedKept = await reachingKept;
  const cursorAfterKept = linkOnDisk().phone.mineAfter;
  check("a reach waiting for a save still being written goes on once it is kept, and moves the cursor past it",
    savedKept.ok === true && reachedKept.reached === true && reachedKept.sent >= 1 &&
      cursorBeforeKept < keptOp.seq && cursorWhileKeeping === cursorBeforeKept &&
      cursorAfterKept >= keptOp.seq,
    `op at ${keptOp.seq}: cursor ${cursorBeforeKept} -> ${cursorWhileKeeping} while writing -> ` +
      `${cursorAfterKept}, ${JSON.stringify(reachedKept)}`);
  const afterKept = await send(chrome, { cmd: "diagnostics" });
  check("and the page is on disk and in the library, with memory and disk agreeing",
    secondDevice.rows("constellation", "ops").some((op) => op.kind?.content_hash === "hash-held-kept") &&
      (await send(chrome, { cmd: "inbox" })).some((item) => item.id === savedKept.capture) &&
      afterKept.opsInMemory === afterKept.opsStored,
    JSON.stringify(afterKept));

  await send(chrome, { cmd: "forgetPhone" });

  // ---- a review of a syllabus card has to count ----
  //
  // A curated question is not in the reader's log until they first answer it,
  // and every projection drops a review of a card it has never heard of. The
  // worker used the bare `cardReviewedOp` until 23 Sep 2026, so every card
  // graded in the popup vanished: the ladder advanced (it counts the op) while
  // no star lit and nothing was scheduled - the exact trap `brain.dart`
  // documents for the phone, which calls `brain_review` for this reason.
  //
  // Since ADR-0158 nothing new is introduced to a reader with no path, and
  // this reader took theirs back out above - so they choose one again first.
  await send(chrome, { cmd: "chooseExams", wanted: ["cat"] });
  const dueBefore = await send(chrome, { cmd: "dueCards" });
  const queue = dueBefore.cards ?? dueBefore;
  const first = queue[0];
  const litBefore = await send(chrome, { cmd: "today" });
  const unlitBefore = (litBefore.census ?? {}).unlit ?? 0;
  const answered = await send(chrome, { cmd: "grade", card: first.card, grade: 3, tookMs: 4200 });
  check("a syllabus card can be graded", answered.ok === true, JSON.stringify(answered));
  const litAfter = await send(chrome, { cmd: "today" });
  check("and grading it lights its concept - the review was not dropped",
    ((litAfter.census ?? {}).unlit ?? 0) === unlitBefore - 1,
    `unlit ${unlitBefore} -> ${(litAfter.census ?? {}).unlit}`);
  const dueAfter = await send(chrome, { cmd: "dueCards" });
  check("and it is scheduled, so it is no longer due today",
    !(dueAfter.cards ?? dueAfter).some((c) => c.card === first.card),
    `${first.card} is still in the queue`);
  await send(chrome, { cmd: "chooseExams", wanted: [] });

  // ---- the popup's parity with the phone (24 Sep 2026) ----
  const sky = await send(chrome, { cmd: "sky" });
  check("the sky is the whole path, not only what was touched",
    Array.isArray(sky) && sky.length >= 49 && sky.some((n) => n.state === "unlit")
      && sky.some((n) => n.state !== "unlit"),
    `${sky.length} nodes`);
  check("and names each concept once",
    new Set(sky.map((n) => n.id)).size === sky.length);

  const named = await send(chrome, { cmd: "titles" });
  check("names come from the core's lexicon, not from ids",
    named["quant/arithmetic/factors-multiples"] === "Factors and multiples",
    named["quant/arithmetic/factors-multiples"]);

  const diagnosed = await send(chrome, { cmd: "diagnose" });
  check("the diagnosis is askable from the popup", Array.isArray(diagnosed), JSON.stringify(diagnosed));

  const measured = await send(chrome, {
    cmd: "save",
    extracted: {
      url: "https://example.test/measured", title: "A measured page",
      kind: "article", contentHash: "hash-measured", words: 1_100,
    },
  });
  check("a save carries the core's reading time back to the page",
    typeof measured.minutes === "number" && measured.minutes > 0, JSON.stringify(measured));

  // ---- a save is filed against the syllabus (ADR-0090) ----
  //
  // The op for "something was saved about this concept" has been in the
  // schema since it was written and nothing wrote it, so a page about
  // integers lit nothing and was found from nothing. The text is read by the
  // core and not kept - only which concepts it named. Permutations, because
  // nothing earlier in this run touched it, and a save never demotes a
  // concept already held deeper than seen.
  const filedBefore = (await send(chrome, { cmd: "diagnostics" })).opsStored;
  const filed = await send(chrome, {
    cmd: "save",
    extracted: {
      url: "https://example.test/permutations", title: "Permutations, slowly",
      kind: "article", contentHash: "hash-permutations", words: 700,
      text: "Permutations count arrangements. Permutations care about order.",
    },
  });
  check("a page naming a concept saves as before", filed.ok === true, JSON.stringify(filed));
  const filedAfter = (await send(chrome, { cmd: "diagnostics" })).opsStored;
  check("and is filed against it - the capture, and one touch for what it names",
    filedAfter >= filedBefore + 2, `${filedBefore} -> ${filedAfter}`);
  const litByReading = await send(chrome, { cmd: "sky" });
  check("so the concept it names is lit as seen",
    litByReading.some((n) => n.id === "quant/stats/permutations" && n.state === "seen"),
    JSON.stringify(litByReading.find((n) => n.id === "quant/stats/permutations")));

  // ---- noticing a drift, only where the reader names (ADR-0099) ----
  //
  // Time is the harness's: `Date.now` is moved by hand, and each look is a
  // tab event fired the way Chrome fires one. Nothing here waits on a clock.
  {
    const realNow = Date.now;
    // **Nine in the morning, today, on this machine's clock** - never the real
    // time. The sittings below add up to most of three hours, and started at
    // half past nine at night they crossed midnight, so "at most three a day"
    // met a new day and counted four. The harness was wrong; the worker was not.
    const morning = new Date(realNow());
    morning.setHours(9, 0, 0, 0);
    let clock = morning.getTime();
    Date.now = () => clock;
    const look = async () => {
      for (const fn of chrome.listeners.tabActivated ?? []) fn({ tabId: 1 });
      // The look is fire-and-forget in the worker; let it land.
      await new Promise((resolve) => setTimeout(resolve, 40));
    };
    const drifts = () => chrome.log.notifications.filter((n) => n.id.startsWith("drift-"));
    const minutesOf = async (n) => {
      for (let minute = 0; minute < n; minute += 1) {
        clock += 60_000;
        await look();
      }
    };
    try {
      check("the tab and focus listeners registered at the top level",
        (chrome.listeners.tabActivated ?? []).length === 1 &&
          (chrome.listeners.tabUpdated ?? []).length === 1 &&
          (chrome.listeners.focus ?? []).length === 1);

      chrome.front.url = "https://www.youtube.com/watch?v=1";
      await minutesOf(40);
      check("with nothing allowed, forty minutes on a feed says nothing", drifts().length === 0);
      check("and no drift alarm is running", !chrome.log.alarms.some((a) => a.name === "drift"));

      const refused = await send(chrome, {
        cmd: "setDrifting", granted: true, places: ["youtube"], minutes: 30,
      });
      check("a place that is not a web address is refused, and says so",
        typeof refused.error === "string", JSON.stringify(refused));

      const set = await send(chrome, {
        cmd: "setDrifting", granted: true,
        places: ["https://www.YouTube.com/feed", "reddit.com"], minutes: 15,
      });
      check("allowing records the places as the core wrote them",
        set.granted === true && set.places.join() === "youtube.com,reddit.com" && set.minutes === 15,
        JSON.stringify(set));
      check("and starts looking every minute",
        chrome.log.alarms.some((a) => a.name === "drift" && a.options.periodInMinutes === 1));

      // Somewhere the reader did not name: timed never, however long.
      chrome.front.url = "https://en.wikipedia.org/wiki/Ratio";
      await minutesOf(40);
      check("a site the reader did not name is never timed", drifts().length === 0);

      // One of theirs: nothing before fifteen minutes, one notice after.
      chrome.front.url = "https://m.youtube.com/shorts/x";
      await look();
      await minutesOf(14);
      check("nothing before the reader's own fifteen minutes", drifts().length === 0);
      await minutesOf(1);
      const said = drifts();
      check("then one notice, in Saekhi's name, naming the place as the reader wrote it",
        said.length === 1 && said[0].options.title === "Saekhi" &&
          said[0].options.message.includes("on youtube.com"),
        JSON.stringify(said.map((n) => n.options.message)));

      await minutesOf(30);
      check("once a sitting: thirty more minutes is not a second notice", drifts().length === 1);

      // A real break, then back: a new sitting, which may be spoken to again.
      chrome.front.focused = false;
      await minutesOf(5);
      chrome.front.focused = true;
      await minutesOf(16);
      check("after a break of more than three minutes, a new sitting", drifts().length === 2);

      // A laptop asleep for an hour is not an hour on a feed.
      chrome.front.focused = false;
      await minutesOf(4);
      chrome.front.focused = true;
      await look();
      clock += 60 * 60_000;
      await look();
      check("an hour asleep between two looks is not an hour on a feed", drifts().length === 2);

      // The third notice today, and then the day is full.
      await minutesOf(16);
      chrome.front.focused = false;
      await minutesOf(5);
      chrome.front.focused = true;
      await minutesOf(20);
      check("at most three a day, whatever the sittings", drifts().length === 3,
        `${drifts().length} notices`);

      // A click goes to what is fading, because that is what the notice led with.
      const [clicked] = chrome.listeners.notification ?? [];
      const opened = chrome.log.tabs.length;
      clicked?.(said[0].id);
      check("clicking it opens what is fading",
        chrome.log.tabs.length === opened + 1 && chrome.log.tabs.at(-1).endsWith("src/fading.html"));

      // Withdrawing: the alarm stops, and nothing is said again.
      const off = await send(chrome, { cmd: "setDrifting", granted: false, places: [], minutes: 15 });
      check("withdrawing is one answer", off.granted === false, JSON.stringify(off));
      check("and the looking stops", !chrome.log.alarms.some((a) => a.name === "drift"));
      clock += 24 * 60 * 60_000;
      const before = drifts().length;
      await minutesOf(60);
      check("the next day, an hour on a feed after withdrawing says nothing",
        drifts().length === before);
    } finally {
      Date.now = realNow;
    }
  }

  fs.rmSync(scratch, { recursive: true, force: true });

  console.log(failures === 0 ? "\nALL PASS" : `\n${failures} FAILURE(S)`);
  process.exit(failures === 0 ? 0 : 1);
}

main().catch((error) => {
  console.error("\nthe worker did not survive being run:\n", error);
  process.exit(1);
});

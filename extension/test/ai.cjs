// The reader's own key, in the browser, actually running (ADR-0070).
//
//   node extension/test/ai.cjs
//
// `your_own_key.rs` proves the core builds the right request. This proves the
// *extension* does the one thing the core deliberately will not: put the key in
// it — and, more importantly, puts it **nowhere else**.
//
// That is the check worth having. A key in the URL ends up in a proxy log; a
// key in the body ends up in a provider's request dump; a key in the wrong
// header is simply sent to somebody who was not supposed to have it. None of
// those would fail a screen, and all three look exactly like a working feature.
//
// # How
//
// The real core, from the nodejs-target build, so the request under test is the
// one the product actually sends:
//
//   wasm-pack build crates/wasm --target nodejs --out-dir ../../target/wasm-nodetest //     --out-name brain --release
//
// Everything below the core is faked at the smallest possible surface: an
// in-memory IndexedDB that satisfies `lib/db.js`, and a `fetch` that records
// what it was handed and answers from a script.

"use strict";

const fs = require("fs");
const path = require("path");
const { pathToFileURL } = require("url");

const ROOT = path.join(__dirname, "..");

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

// ---- the smallest IndexedDB that `lib/db.js` will accept ----
//
// Deliberately not a general implementation: it covers `get`, `put`, `getAll`,
// `count` and `clear` on two stores, which is the whole of what that file uses.
// Requests fire on a microtask so that `run()` has assigned `tx.oncomplete`
// before anything resolves — which is the ordering the real thing has and the
// one a naive fake gets wrong.

function fakeIndexedDb() {
  const stores = new Map();

  const request = (produce) => {
    const req = { result: undefined, onsuccess: null, onerror: null };
    queueMicrotask(() => {
      req.result = produce();
      req.onsuccess?.();
    });
    return req;
  };

  const objectStore = (name) => {
    const map = stores.get(name);
    return {
      get: (key) => request(() => map.get(key)),
      getAll: () => request(() => [...map.values()]),
      count: () => request(() => map.size),
      clear: () => request(() => map.clear()),
      put: (value, key) => request(() => map.set(key ?? value?.seq, value)),
    };
  };

  return {
    open() {
      const req = { result: null, onsuccess: null, onupgradeneeded: null, onerror: null, onblocked: null };
      queueMicrotask(() => {
        const db = {
          objectStoreNames: { contains: (n) => stores.has(n) },
          createObjectStore: (n) => stores.set(n, new Map()),
          transaction(name) {
            const tx = { oncomplete: null, onerror: null, onabort: null, objectStore };
            queueMicrotask(() => queueMicrotask(() => tx.oncomplete?.()));
            return tx;
          },
        };
        req.result = db;
        req.onupgradeneeded?.();
        req.onsuccess?.();
      });
      return req;
    },
    wipe: () => stores.clear(),
  };
}

// ---- a fetch that remembers, and answers from a script ----

const sent = [];
let scripted = [];

globalThis.fetch = async (url, options = {}) => {
  sent.push({ url, headers: { ...(options.headers ?? {}) }, body: options.body, options });
  const next = scripted.shift();
  if (!next) throw new Error("the test script ran out of answers");
  if (next.throws) throw next.throws;
  return { status: next.status, text: async () => next.body };
};

const db = fakeIndexedDb();
globalThis.indexedDB = db;

// ---- the real core ----

const wasm = require("../../target/wasm-nodetest/brain.js");
const { Brain, aiCheck, aiCallMadeOp } = wasm;

const CONCEPT = "quant/arithmetic/integers";
const KEY = "sk-test-0123456789-a-key-nobody-should-see-twice";

function newBrain() {
  const brain = new Brain();
  brain.loadContent(fs.readFileSync(path.join(ROOT, "content/gmat-quant.json"), "utf8"));
  return brain;
}

const anthropic = { provider: "anthropic", dialect: "anthropic", base_url: "https://api.anthropic.com", model: "claude-sonnet-4" };
const openai = { provider: "openai", dialect: "openai", base_url: "https://api.openai.com/v1", model: "gpt-4o-mini" };

const said = (text, inTok = 120, outTok = 30) =>
  JSON.stringify({ content: [{ type: "text", text }], usage: { input_tokens: inTok, output_tokens: outTok } });

async function main() {
  const ai = await import(`${pathToFileURL(path.join(ROOT, "src/lib/ai.js")).href}?v=${Date.now()}`);
  const brain = newBrain();

  const explain = (chosen) =>
    brain.aiExplain(CONCEPT, JSON.stringify({ dialect: chosen.dialect, base_url: chosen.base_url, model: chosen.model }), Date.now());

  // --- nothing is asked without somewhere to ask ---

  let refused = null;
  try {
    await ai.askOnce(brain, { subject: CONCEPT, build: explain });
  } catch (error) {
    refused = error.message;
  }
  check("no provider is a sentence, not a stack trace", refused === "Choose a provider and paste a key first.", refused);
  check("and nothing was sent", sent.length === 0);

  // --- a provider with no key does not open a socket ---

  await ai.use(anthropic, "");
  refused = null;
  try {
    await ai.askOnce(brain, { subject: CONCEPT, build: explain });
  } catch (error) {
    refused = error.message;
  }
  check("a provider with no key is refused here", refused === "There is no key saved. Add one to ask.", refused);
  check("still nothing sent", sent.length === 0);

  // --- the whole point of this file ---

  await ai.use(anthropic, KEY);
  scripted = [{ status: 200, body: said("Integers are whole numbers.") }];

  const spent = [];
  let answer = await ai.askOnce(brain, {
    subject: CONCEPT,
    build: explain,
    spent: async (...args) => spent.push(args),
  });

  check("the words come back", answer.said === "Integers are whole numbers.");
  check("and the tokens with them", answer.tokens_in === 120 && answer.tokens_out === 30);
  check("one call was made", sent.length === 1);

  const call = sent[0];
  check("the key is in the header the core named", call.headers["x-api-key"] === KEY, JSON.stringify(Object.keys(call.headers)));
  check("with no prefix, for this dialect", !call.headers["authorization"]);

  // The three places a key must never be, each checked separately so a failure
  // names which one it was.
  check("the key is not in the url", !String(call.url).includes(KEY), String(call.url));
  check("the key is not in the body", !String(call.body).includes(KEY));
  const elsewhere = Object.entries(call.headers).filter(([name, value]) => name !== "x-api-key" && String(value).includes(KEY));
  check("the key is in no other header", elsewhere.length === 0, JSON.stringify(elsewhere));

  check("the request carries no cookies", call.options.credentials === "omit");
  check("and is not cached by the browser", call.options.cache === "no-store");

  // --- metering happens once, and only when somebody answered ---

  check("one call was metered", spent.length === 1, JSON.stringify(spent));
  check("metered with the purpose and the tokens", spent[0][0] === "explain_deeper" && spent[0][1] === 120 && spent[0][2] === 30);

  const op = JSON.parse(aiCallMadeOp("op-ai-1", Date.now(), spent[0][0], spent[0][1], spent[0][2]));
  const asText = JSON.stringify(op);
  check("the op the core mints carries no words and no key", !asText.includes("Integers are whole") && !asText.includes(KEY), asText);

  // --- an answer already paid for is not paid for twice ---

  const again = await ai.askOnce(brain, { subject: CONCEPT, build: explain, spent: async (...a) => spent.push(a) });
  check("a repeat is served from the cache", again.cached === true && again.said === "Integers are whole numbers.");
  check("no second call was made", sent.length === 1);
  check("and nothing was metered for it", spent.length === 1);
  check("a cached answer costs zero tokens", again.tokens_in === 0 && again.tokens_out === 0);

  // --- asking again on purpose does go out ---

  scripted = [{ status: 200, body: said("Whole numbers, positive or negative.", 90, 20) }];
  const fresher = await ai.askOnce(brain, { subject: CONCEPT, build: explain, spent: async (...a) => spent.push(a), fresh: true });
  check("fresh goes back to the provider", sent.length === 2 && fresher.said === "Whole numbers, positive or negative.");
  check("and is metered", spent.length === 2);

  // --- a question the core will not build is a sentence too ---
  //
  // The refusal here comes from `build`, not from the answer, and it travels a
  // different path out. A mutation check found that path unguarded: the core
  // throws a bare string, so without normalising it the screen would have shown
  // an empty space where the reason should be.

  refused = null;
  const beforeUnknown = sent.length;
  try {
    await ai.askOnce(brain, {
      subject: "quant/arithmetic/nothing-like-this",
      build: () => brain.aiExplain("quant/arithmetic/nothing-like-this", JSON.stringify({ dialect: anthropic.dialect, base_url: anthropic.base_url, model: anthropic.model }), Date.now()),
    });
  } catch (error) {
    refused = error.message;
  }
  check("a question the core cannot build says why", /is not a concept/.test(refused ?? ""), JSON.stringify(refused));
  check("and never reaches a provider", sent.length === beforeUnknown);

  // --- a refused key is a sentence, and costs nothing ---

  scripted = [{ status: 401, body: JSON.stringify({ error: { message: "invalid x-api-key" } }) }];
  refused = null;
  try {
    await ai.askOnce(brain, { subject: "quant/arithmetic/primes", build: () => brain.aiExplain("quant/arithmetic/primes", JSON.stringify(anthropic), Date.now()), spent: async (...a) => spent.push(a), fresh: true });
  } catch (error) {
    refused = error.message;
  }
  check("a refused key says what to do", /refused this key/.test(refused ?? ""), refused);
  check("a refusal is never metered", spent.length === 2);
  check("and never cached", (await ai.remembered("explain_deeper", "quant/arithmetic/primes", anthropic.model)) === null);

  // --- the other dialect puts the key somewhere else entirely ---

  await ai.use(openai, KEY);
  scripted = [{ status: 200, body: JSON.stringify({ choices: [{ message: { content: "Whole numbers." } }], usage: { prompt_tokens: 10, completion_tokens: 4 } }) }];
  await ai.askOnce(brain, { subject: CONCEPT, build: explain, spent: async () => {} });

  const second = sent[sent.length - 1];
  check("openai takes a bearer token", second.headers["authorization"] === `Bearer ${KEY}`, JSON.stringify(Object.keys(second.headers)));
  check("and not an x-api-key", !second.headers["x-api-key"]);
  check("the prefix came from the core, not from here", second.headers["authorization"].startsWith("Bearer "));

  // --- the core refuses an address before a socket can open (I-53) ---

  let stopped = null;
  try {
    aiCheck(JSON.stringify({ dialect: "openai", base_url: "http://api.openai.com/v1", model: "x" }));
  } catch (error) {
    stopped = String(error.message ?? error);
  }
  check("plain http to a public host is refused by the core", /unencrypted/.test(stopped ?? ""), stopped);

  // --- withdrawing the key takes the answers with it ---

  check("there is something to forget", (await ai.remembered("explain_deeper", CONCEPT, openai.model)) !== null);
  await ai.forget();
  check("the choice is gone", (await ai.setup()) === null);
  check("and so is every answer bought with it", (await ai.remembered("explain_deeper", CONCEPT, openai.model)) === null);
  check("ready says no", (await ai.ready()) === false);

  console.log(`\n${failures === 0 ? "ALL PASS" : `${failures} FAILED`}  (${checks} checks)`);
  process.exit(failures === 0 ? 0 : 1);
}

main().catch((error) => {
  console.error("harness failed:", error);
  process.exit(1);
});

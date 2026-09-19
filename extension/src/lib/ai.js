// The reader's own key, in the browser (ADR-0070).
//
// The sibling of `app/lib/core/ai.dart`, and deliberately the same shape: every
// decision about *what is said* is the core's, and this is a socket and a
// keyring. `aiExplain` and `aiCaptureNote` build a complete request except the
// key; `aiAnswer` reads what comes back and refuses anything that is not usable
// words. This adds the one header the core will not hold, opens the connection,
// and remembers the answer.
//
// If you find yourself writing an `if` here about what to *send*, it belongs in
// `crates/wire/src/ai.rs` instead, where both surfaces get it at once.
//
// # Where the key lives, and the part worth saying out loud
//
// In the extension's own IndexedDB, beside the phone-link state — and
// **unencrypted**, because a browser extension has no keystore. Anyone who can
// read the browser profile directory, or open devtools on this extension, can
// read it.
//
// That is not a bug to be hidden; it is a fact to be stated. The phone reports
// `storedSafely` for exactly this reason and says so on the screen that takes
// the key, and this surface owes the reader the same sentence. A provider key
// is revocable, which is what makes bringing one defensible at all.
//
// **Never in the op log**, which is exported and synced to the phone. A secret
// there would be a secret in every backup and on every device.
//
// # Why the service worker and not the popup
//
// Two reasons, and the second is the one that bites. A popup is closed by
// looking away from it, and a call that takes twelve seconds would be abandoned
// half way with the tokens already spent. And an extension's background worker
// has `host_permissions`, so its requests are not subject to a CORS preflight
// the provider may not answer — the same fetch from a content script is.
//
// # Answers are cached, never logged
//
// An explanation is refetchable, so it is not state (ADR-0001's rule for what
// may be an op). It lives in `meta` and can be wiped without losing anything.
// The only op any of this writes is `AiCallMade`, which counts what was spent.

import { getMeta, setMeta } from "./db.js";

/** Where the choice of provider sits. Holds no key. */
const SETUP = "ai.setup";

/** And where the key sits, on its own so that forgetting it is one delete. */
const KEY = "ai.key";

/** Answers already paid for. */
const CACHE = "ai.cache";

/**
 * The most answers kept, oldest dropped first.
 *
 * Two hundred, the same as the phone. A cache that grows forever is a thing
 * somebody eventually has to explain.
 */
const KEEP = 200;

/**
 * How long a call may take before it is given up on.
 *
 * A model that has not answered in a minute is one the reader has stopped
 * waiting for. The tokens are spent either way, which is why nothing retries.
 */
const PATIENCE_MS = 60_000;

/**
 * Calls the core, and turns its refusal into a real `Error`.
 *
 * **wasm-bindgen throws a plain string, not an `Error`.** Every sentence the
 * core writes for a person — *the provider refused this key*, *that address
 * would send your key over the open internet* — arrives here as a bare string,
 * so `error.message` is `undefined` and a caller that reads it renders nothing
 * at all. That is the worst possible fate for a message somebody wrote
 * carefully, and it is invisible: the screen simply shows an empty space where
 * the reason should be.
 */
function fromCore(work) {
  try {
    return work();
  } catch (thrown) {
    throw thrown instanceof Error ? thrown : new Error(String(thrown));
  }
}

/** What the reader chose, or null. Never carries the key. */
export async function setup() {
  return (await getMeta(SETUP)) ?? null;
}

/** Whether there is a provider *and* a key. */
export async function ready() {
  const [chosen, key] = await Promise.all([setup(), getMeta(KEY)]);
  return Boolean(chosen) && typeof key === "string" && key.length > 0;
}

/**
 * Keeps a choice and its key.
 *
 * An empty key leaves whatever is already stored alone, so that changing the
 * model on a provider already set up does not require pasting the key again.
 */
export async function use(chosen, key) {
  await setMeta(SETUP, chosen);
  const trimmed = (key ?? "").trim();
  if (trimmed) await setMeta(KEY, trimmed);
}

/**
 * Forgets the key, the choice, and every answer bought with it.
 *
 * The cache goes too. It holds answers paid for under a key that has just been
 * withdrawn, and keeping them would be keeping something after being told to
 * stop.
 */
export async function forget() {
  await Promise.all([setMeta(SETUP, null), setMeta(KEY, null), setMeta(CACHE, null)]);
}

/** An answer already paid for, if there is one. */
export async function remembered(purpose, subject, model) {
  const held = (await getMeta(CACHE)) ?? {};
  return held[where(purpose, subject, model)] ?? null;
}

const where = (purpose, subject, model) => `${purpose}|${subject}|${model ?? ""}`;

/**
 * Asks, once, and pays for it.
 *
 * `build` is handed the setup and returns the core's call JSON — the caller
 * chooses which of the two questions this is, because that choice belongs to
 * the screen and not to the plumbing. `spent` is handed what the provider
 * charged so the caller can write the `AiCallMade` op; it is **not** called
 * when the call never reached a provider.
 *
 * Throws an `Error` whose message is a sentence written for a person. Every
 * one of them is either the core's or one of the four below, and none is a
 * stack trace.
 */
export async function askOnce(brain, { subject, build, spent, fresh = false }) {
  const chosen = await setup();
  if (!chosen) throw new Error("Choose a provider and paste a key first.");

  // The core refuses an address a key should not go to, and a model that was
  // never named. Both of those come back as sentences already.
  const call = JSON.parse(fromCore(() => build(chosen)));
  const purpose = call.purpose ?? "";

  const already = fresh ? null : await remembered(purpose, subject, chosen.model);
  if (already) return { purpose, said: already, tokens_in: 0, tokens_out: 0, cached: true };

  const key = (await getMeta(KEY)) ?? "";
  if (!key) throw new Error("There is no key saved. Add one to ask.");

  const answer = await post(brain, chosen, call.request, purpose, key);
  if (spent) await spent(purpose, answer.tokens_in ?? 0, answer.tokens_out ?? 0);
  await remember(purpose, subject, chosen.model, answer.said);
  return answer;
}

/** The one place this extension opens a connection to a model. */
async function post(brain, chosen, request, purpose, key) {
  const headers = {};
  for (const pair of request.headers ?? []) {
    if (Array.isArray(pair) && pair.length === 2) headers[pair[0]] = pair[1];
  }
  // The one header the core will not hold. Everything above it came from there.
  headers[request.key.header] = `${request.key.prefix ?? ""}${key}`;

  const giveUp = AbortSignal.timeout(PATIENCE_MS);

  let status;
  let body;
  try {
    const got = await fetch(request.url, {
      method: "POST",
      headers,
      body: request.body,
      signal: giveUp,
      // Nothing about this request should carry the browser's cookies for the
      // provider's domain. The key is the whole of the identity here.
      credentials: "omit",
      cache: "no-store",
    });
    status = got.status;
    body = await got.text();
  } catch (error) {
    if (error?.name === "TimeoutError") throw new Error("The provider did not answer in time.");
    if (error?.name === "AbortError") throw new Error("That call was stopped.");
    // A DNS failure, an offline browser, a refused TLS handshake. `fetch`
    // reports all of them as the same opaque TypeError, so this says the
    // truthful general thing rather than guessing which it was.
    throw new Error("That provider could not be reached. This is the one part that needs a network.");
  }

  // Everything below is the core's judgement, including whether a 200 that
  // contains an apology counts as words.
  return JSON.parse(fromCore(() => brain.aiAnswer(purpose, chosen.dialect, status, body)));
}

async function remember(purpose, subject, model, said) {
  const held = (await getMeta(CACHE)) ?? {};
  held[where(purpose, subject, model)] = said;

  // Oldest first, which insertion order gives us for free on a plain object
  // with string keys that are not array indices.
  const keys = Object.keys(held);
  for (let i = 0; i < keys.length - KEEP; i++) delete held[keys[i]];

  await setMeta(CACHE, held);
}

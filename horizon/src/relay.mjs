// Saekhi Horizon's relay (ADR-0147, plan step M56).
//
// The phone's own-key AI path, with Saekhi holding the key. The core on the
// phone builds a complete Anthropic Messages request - the brief, the job, the
// limits (ADR-0030) - and the phone sends it here instead of to Anthropic,
// with an anonymous install id where a reader's key would go. This:
//
// - checks the request is the shape the core builds, and nothing more;
// - counts it against the install's day and the whole relay's day;
// - calls the model the deployment chooses (Claude, Grok, or an open model
//   Cloudflare runs: ADR-0149, `upstreams.mjs`) with Saekhi's key, if it needs one;
// - hands back the answer's words, in the shape the core's reader expects.
//
// **It stores nothing about what was asked or answered.** The only things it
// writes are two counters (an install's calls today, and everyone's) and, when
// a reader taps *Report this answer*, that report. Nothing here logs a body.
//
// Pure of the platform: `handle` takes the request and its world as
// arguments, so `test/relay.mjs` drives it with a fake model and a fake store.

/** Calls one install may make in a UTC day, unless the deployment says. */
export const DAILY_PER_INSTALL = 30;

/** Calls the whole relay may make in a UTC day, unless the deployment says. */
export const DAILY_TOTAL = 3000;

/** The model Horizon uses when neither the deployment nor its provider names
 * one (the provider's own default comes first: `upstreams.mjs`). */
export const MODEL = "claude-opus-5-5";

/** How hard it thinks, unless the deployment says. Short jobs read well at low. */
export const EFFORT = "low";

/** The most a reply may take, whatever the phone asked. */
export const MOST_TOKENS = 8000;

/** The least: the model thinks before it answers, and that counts too. */
export const LEAST_TOKENS = 2048;

/** The longest brief accepted, in characters. The core's are far shorter. */
export const LONGEST_BRIEF = 60_000;

/** How long a report is kept, in seconds: ninety days. */
export const REPORT_TTL = 90 * 24 * 60 * 60;

const INSTALL = /^hz_[0-9a-f]{32}$/;

const JSON_HEADERS = { "content-type": "application/json; charset=utf-8" };

/** Anthropic's own error shape, so the core's reader words it as it would. */
function error(status, type, message) {
  return new Response(JSON.stringify({ type: "error", error: { type, message } }), {
    status,
    headers: JSON_HEADERS,
  });
}

function ok(value) {
  return new Response(JSON.stringify(value), { status: 200, headers: JSON_HEADERS });
}

/** The UTC day of an instant, as `2026-11-03`. */
export function dayOf(nowMs) {
  return new Date(nowMs).toISOString().slice(0, 10);
}

/** A whole number from the deployment's settings, or the default. */
function setting(env, name, fallback) {
  const raw = env?.[name];
  const n = Number.parseInt(raw ?? "", 10);
  return Number.isFinite(n) && n > 0 ? n : fallback;
}

/**
 * The parts of a request the relay passes on, checked: a system string and
 * one or more user/assistant messages whose content is text. Anything else -
 * tools, images, a model, sampling - is the relay's to decide, and is dropped.
 */
export function brief(body) {
  if (body === null || typeof body !== "object") return null;
  const { system, messages, max_tokens: asked } = body;
  if (system !== undefined && typeof system !== "string") return null;
  if (!Array.isArray(messages) || messages.length === 0 || messages.length > 20) return null;
  let size = (system ?? "").length;
  const kept = [];
  for (const m of messages) {
    if (m === null || typeof m !== "object") return null;
    if (m.role !== "user" && m.role !== "assistant") return null;
    if (typeof m.content !== "string" || m.content.length === 0) return null;
    size += m.content.length;
    kept.push({ role: m.role, content: m.content });
  }
  if (kept[0].role !== "user" || size > LONGEST_BRIEF) return null;
  const tokens = Number.isInteger(asked) && asked > 0 ? asked : 1024;
  return {
    system: system ?? "",
    messages: kept,
    max_tokens: Math.min(MOST_TOKENS, Math.max(LEAST_TOKENS, tokens)),
  };
}

/**
 * Adds one to a day's counter and says whether it is still within `most`.
 *
 * A store that will not answer is a `StoreDown`, never a guess: Cloudflare's
 * free plan allows 1,000 KV writes a day and one write a second to the same
 * key, and past either the store refuses. An answer that cannot be counted
 * is not given (the counters are what hold the bill), and the reader is told
 * plainly instead of being shown a crashed Worker.
 */
async function count(store, key, most) {
  let now;
  try {
    now = Number.parseInt((await store.get(key)) ?? "0", 10) || 0;
  } catch (cause) {
    throw new StoreDown(cause);
  }
  if (now >= most) return false;
  try {
    // Two days, so a counter outlives its day and then goes by itself.
    await store.put(key, String(now + 1), { expirationTtl: 2 * 24 * 60 * 60 });
  } catch (cause) {
    throw new StoreDown(cause);
  }
  return true;
}

/** The store that holds the counters and the reports would not answer. */
class StoreDown extends Error {
  constructor(cause) {
    super("the store would not answer");
    this.cause = cause;
  }
}

/**
 * One request to the relay.
 *
 * `world` is `{ model, store, env, nowMs, errors, defaultModel }`:
 * `model.create(params)` calls the upstream and answers in Anthropic's shape
 * (the SDK's `beta.messages.create`, or an adapter in `upstreams.mjs`), the
 * store is the KV namespace, `errors` holds the upstream's error classes so a
 * rate limit can be told from a refusal of the key, and `defaultModel` is the
 * provider's model when the deployment names none.
 */
export async function handle(request, world) {
  try {
    return await answer(request, world);
  } catch (thrown) {
    if (thrown instanceof StoreDown) {
      return error(
        529,
        "overloaded_error",
        "Saekhi Horizon cannot take more right now. Try again in a little while.",
      );
    }
    throw thrown;
  }
}

async function answer(request, world) {
  const url = new URL(request.url);
  const { store, env } = world;
  const nowMs = world.nowMs ?? Date.now();

  if (request.method === "GET" && url.pathname === "/") {
    return ok({ name: "Saekhi Horizon", ok: true });
  }

  const install = request.headers.get("x-api-key") ?? "";
  if (!INSTALL.test(install)) {
    return error(401, "authentication_error", "This is not a Saekhi install.");
  }

  if (request.method === "POST" && url.pathname === "/v1/report") {
    return report(request, install, store, nowMs);
  }
  if (request.method !== "POST" || url.pathname !== "/v1/messages") {
    return error(404, "not_found_error", "Nothing here.");
  }

  let body;
  try {
    body = await request.json();
  } catch {
    return error(400, "invalid_request_error", "The request is not JSON.");
  }
  const asked = brief(body);
  if (asked === null) {
    return error(400, "invalid_request_error", "That is not a request Saekhi makes.");
  }

  const day = dayOf(nowMs);
  const perInstall = setting(env, "DAILY_PER_INSTALL", DAILY_PER_INSTALL);
  const total = setting(env, "DAILY_TOTAL", DAILY_TOTAL);
  if (!(await count(store, `all:${day}`, total))) {
    return error(529, "overloaded_error", "Saekhi Horizon is full for today. It is back tomorrow.");
  }
  if (!(await count(store, `day:${install}:${day}`, perInstall))) {
    return error(
      429,
      "rate_limit_error",
      `That is today's ${perInstall} answers from Horizon. More tomorrow.`,
    );
  }

  if (!world.model) {
    return error(503, "api_error", "Horizon is not set up yet: its model has no key.");
  }

  let reply;
  try {
    reply = await world.model.create({
      model: env?.HORIZON_MODEL || world.defaultModel || MODEL,
      max_tokens: asked.max_tokens,
      system: asked.system,
      messages: asked.messages,
      output_config: { effort: env?.HORIZON_EFFORT || EFFORT },
      // A request a safety classifier declines is re-run on the model
      // Anthropic recommends for that kind of decline, inside the same call.
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default",
    });
  } catch (e) {
    const { RateLimitError, AuthenticationError, APIConnectionError, SpentError, APIError } =
      world.errors ?? {};
    if (SpentError && e instanceof SpentError) {
      return error(529, "overloaded_error", "Saekhi Horizon is full for today. It is back tomorrow.");
    }
    if (RateLimitError && e instanceof RateLimitError) {
      return error(503, "overloaded_error", "Horizon is busy. Try again in a minute.");
    }
    if (AuthenticationError && e instanceof AuthenticationError) {
      return error(503, "api_error", "Horizon is not set up yet: its key was refused.");
    }
    if (APIConnectionError && e instanceof APIConnectionError) {
      return error(503, "api_error", "Horizon could not reach its model. Try again soon.");
    }
    if (APIError && e instanceof APIError) {
      return error(502, "api_error", "Horizon's model answered with an error.");
    }
    return error(500, "api_error", "Horizon failed. Nothing was kept.");
  }

  if (reply?.stop_reason === "refusal") {
    return error(422, "invalid_request_error", "Horizon will not answer that one.");
  }
  // Only words go back: thinking, fallback markers and anything else a newer
  // model adds are the relay's to read, not the phone's.
  const text = (reply?.content ?? [])
    .filter((block) => block?.type === "text" && typeof block.text === "string")
    .map((block) => block.text)
    .join("");
  if (text.trim().length === 0) {
    return error(502, "api_error", "Horizon's model said nothing.");
  }
  return ok({
    type: "message",
    role: "assistant",
    model: "saekhi-horizon",
    content: [{ type: "text", text }],
    stop_reason: reply.stop_reason ?? "end_turn",
    usage: {
      input_tokens: reply.usage?.input_tokens ?? 0,
      output_tokens: reply.usage?.output_tokens ?? 0,
    },
  });
}

/** Reasons a reader may give, as the phone sends them. */
const REASONS = new Set(["wrong", "harmful", "offensive", "other"]);

/**
 * *Report this answer* (plan step M06; Play's rule for generative AI): the
 * answer the reader saw, why they reported it, and what it was for. Kept for
 * ninety days for Saekhi to read, then gone. No install id is kept with it.
 */
async function report(request, install, store, nowMs) {
  let body;
  try {
    body = await request.json();
  } catch {
    return error(400, "invalid_request_error", "The report is not JSON.");
  }
  const reason = typeof body?.reason === "string" ? body.reason : "";
  const answer = typeof body?.answer === "string" ? body.answer : "";
  if (!REASONS.has(reason) || answer.length === 0 || answer.length > 8000) {
    return error(400, "invalid_request_error", "That is not a report Saekhi sends.");
  }
  // A reader cannot flood the store: a few reports a day is plenty.
  if (!(await count(store, `reports:${install}:${dayOf(nowMs)}`, 20))) {
    return error(429, "rate_limit_error", "That is enough reports for today. Thank you.");
  }
  const kept = {
    at: new Date(nowMs).toISOString(),
    reason,
    purpose: typeof body.purpose === "string" ? body.purpose.slice(0, 40) : "",
    note: typeof body.note === "string" ? body.note.slice(0, 1000) : "",
    answer,
    provider: typeof body.provider === "string" ? body.provider.slice(0, 40) : "",
  };
  const id = `${nowMs.toString(36)}-${Math.random().toString(36).slice(2, 10)}`;
  try {
    await store.put(`report:${id}`, JSON.stringify(kept), { expirationTtl: REPORT_TTL });
  } catch (cause) {
    // Never "kept" for a report that was not: the reader can send it again.
    throw new StoreDown(cause);
  }
  return ok({ kept: true });
}

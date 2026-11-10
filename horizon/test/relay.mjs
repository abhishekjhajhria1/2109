// Saekhi Horizon's relay, end to end with a fake model and a fake store
// (ADR-0147). No key and no network: what is checked is what the relay
// decides - what it passes on, what it counts, what it hands back, and what
// it never keeps.
//
//   node horizon/test/relay.mjs

import assert from "node:assert/strict";
import { DAILY_PER_INSTALL, LEAST_TOKENS, MODEL, brief, handle } from "../src/relay.mjs";
import { DEFAULT_MODEL, ERRORS, upstream, wordsOf } from "../src/upstreams.mjs";

class FakeRateLimit extends Error {}
class FakeAuth extends Error {}

function store() {
  const map = new Map();
  return {
    map,
    async get(key) {
      return map.has(key) ? map.get(key).value : null;
    },
    async put(key, value, options) {
      map.set(key, { value, options });
    },
  };
}

function model(reply) {
  const calls = [];
  return {
    calls,
    async create(params) {
      calls.push(params);
      if (reply instanceof Error) throw reply;
      return typeof reply === "function" ? reply(params) : reply;
    },
  };
}

const INSTALL = `hz_${"a1".repeat(16)}`;
const NOW = Date.UTC(2026, 10, 3, 9, 0, 0);

function call(body, { install = INSTALL, path = "/v1/messages", method = "POST" } = {}) {
  return new Request(`https://horizon.example${path}`, {
    method,
    headers: { "content-type": "application/json", "x-api-key": install },
    body: method === "GET" ? undefined : JSON.stringify(body),
  });
}

const ASKED = {
  model: "whatever-the-phone-said",
  max_tokens: 700,
  system: "You explain concepts to one learner.",
  messages: [{ role: "user", content: "Explain ratios." }],
  temperature: 0.9,
  tools: [{ name: "rm" }],
};

const SAID = {
  stop_reason: "end_turn",
  content: [
    { type: "thinking", thinking: "" },
    { type: "text", text: "A ratio compares " },
    { type: "text", text: "two amounts." },
  ],
  usage: { input_tokens: 120, output_tokens: 40 },
};

let checks = 0;
async function check(name, fn) {
  await fn();
  checks += 1;
  console.log(`ok ${checks} - ${name}`);
}

await check("a call is passed on with the relay's model, and only its words come back", async () => {
  const m = model(SAID);
  const s = store();
  const res = await handle(call(ASKED), { model: m, store: s, env: {}, nowMs: NOW });
  assert.equal(res.status, 200);
  const got = await res.json();
  assert.deepEqual(got.content, [{ type: "text", text: "A ratio compares two amounts." }]);
  assert.deepEqual(got.usage, { input_tokens: 120, output_tokens: 40 });
  assert.equal(got.model, "saekhi-horizon");

  const sent = m.calls[0];
  assert.equal(sent.model, MODEL, "the phone does not choose the model");
  assert.equal(sent.temperature, undefined, "sampling is the relay's, and it sends none");
  assert.equal(sent.tools, undefined, "no tools pass through");
  assert.equal(sent.max_tokens, LEAST_TOKENS, "room for thinking as well as the answer");
  assert.equal(sent.fallbacks, "default");
  assert.deepEqual(sent.betas, ["server-side-fallback-2026-07-01"]);
  assert.equal(sent.output_config.effort, "low");
});

await check("the deployment may choose another model and effort", async () => {
  const m = model(SAID);
  await handle(call(ASKED), {
    model: m,
    store: store(),
    env: { HORIZON_MODEL: "claude-haiku-5-5", HORIZON_EFFORT: "medium" },
    nowMs: NOW,
  });
  assert.equal(m.calls[0].model, "claude-haiku-5-5");
  assert.equal(m.calls[0].output_config.effort, "medium");
});

await check("nothing asked or answered is kept: only the two day counters", async () => {
  const s = store();
  await handle(call(ASKED), { model: model(SAID), store: s, env: {}, nowMs: NOW });
  assert.deepEqual([...s.map.keys()].sort(), [`all:2026-11-03`, `day:${INSTALL}:2026-11-03`]);
  for (const { value } of s.map.values()) assert.equal(value, "1");
});

await check("an install gets its day's answers and then a plain no", async () => {
  const s = store();
  const m = model(SAID);
  for (let i = 0; i < DAILY_PER_INSTALL; i += 1) {
    const res = await handle(call(ASKED), { model: m, store: s, env: {}, nowMs: NOW });
    assert.equal(res.status, 200);
  }
  const res = await handle(call(ASKED), { model: m, store: s, env: {}, nowMs: NOW });
  assert.equal(res.status, 429);
  assert.match((await res.json()).error.message, /today's 30 answers/);
  assert.equal(m.calls.length, DAILY_PER_INSTALL, "the refused call never reached the model");
  // Tomorrow it starts again.
  const next = await handle(call(ASKED), {
    model: m,
    store: s,
    env: {},
    nowMs: NOW + 24 * 3600 * 1000,
  });
  assert.equal(next.status, 200);
});

await check("the whole relay has a day's ceiling too", async () => {
  const s = store();
  const env = { DAILY_TOTAL: "2" };
  const other = `hz_${"b2".repeat(16)}`;
  assert.equal((await handle(call(ASKED), { model: model(SAID), store: s, env, nowMs: NOW })).status, 200);
  assert.equal(
    (await handle(call(ASKED, { install: other }), { model: model(SAID), store: s, env, nowMs: NOW })).status,
    200,
  );
  const full = await handle(call(ASKED), { model: model(SAID), store: s, env, nowMs: NOW });
  assert.equal(full.status, 529);
});

await check("a store that will not answer is said plainly, and nothing is asked of the model", async () => {
  // Cloudflare's free plan: 1,000 KV writes a day, one a second to one key.
  const full = store();
  full.put = async () => {
    throw new Error("KV PUT failed: 429 Too Many Requests");
  };
  const m = model(SAID);
  const refused = await handle(call(ASKED), { model: m, store: full, env: {}, nowMs: NOW });
  assert.equal(refused.status, 529);
  const body = await refused.json();
  assert.equal(body.error.type, "overloaded_error");
  assert.match(body.error.message, /Try again/);
  assert.equal(m.calls.length, 0, "an answer that cannot be counted is not given");

  const blind = store();
  blind.get = async () => {
    throw new Error("KV GET failed: 500");
  };
  assert.equal((await handle(call(ASKED), { model: m, store: blind, env: {}, nowMs: NOW })).status, 529);

  // A report that could not be kept is not called kept.
  const report = { reason: "wrong", answer: "A ratio compares two amounts.", purpose: "explain_deeper" };
  const lost = await handle(call(report, { path: "/v1/report" }), { store: full, env: {}, nowMs: NOW });
  assert.equal(lost.status, 529);
});

await check("only a Saekhi install may ask, and only the shape the core builds", async () => {
  const world = () => ({ model: model(SAID), store: store(), env: {}, nowMs: NOW });
  assert.equal((await handle(call(ASKED, { install: "sk-ant-real-key" }), world())).status, 401);
  assert.equal((await handle(call(ASKED, { install: "" }), world())).status, 401);
  for (const bad of [
    { messages: [] },
    { messages: [{ role: "assistant", content: "hi" }] },
    { messages: [{ role: "user", content: [{ type: "image" }] }] },
    { system: 3, messages: [{ role: "user", content: "x" }] },
    { messages: [{ role: "user", content: "x".repeat(70_000) }] },
  ]) {
    assert.equal((await handle(call(bad), world())).status, 400, JSON.stringify(bad).slice(0, 60));
  }
  assert.equal((await handle(call(ASKED, { path: "/v1/other" }), world())).status, 404);
});

await check("a refusal, a busy model and a refused key are each said plainly", async () => {
  const errors = { RateLimitError: FakeRateLimit, AuthenticationError: FakeAuth };
  const refused = await handle(call(ASKED), {
    model: model({ stop_reason: "refusal", content: [] }),
    store: store(),
    env: {},
    nowMs: NOW,
    errors,
  });
  assert.equal(refused.status, 422);
  const busy = await handle(call(ASKED), {
    model: model(new FakeRateLimit("429")),
    store: store(),
    env: {},
    nowMs: NOW,
    errors,
  });
  assert.equal(busy.status, 503);
  const key = await handle(call(ASKED), {
    model: model(new FakeAuth("401")),
    store: store(),
    env: {},
    nowMs: NOW,
    errors,
  });
  assert.match((await key.json()).error.message, /key was refused/);
});

await check("a relay with no key says so", async () => {
  const res = await handle(call(ASKED), { model: null, store: store(), env: {}, nowMs: NOW });
  assert.equal(res.status, 503);
  assert.match((await res.json()).error.message, /has no key/);
});

await check("a report is kept for ninety days, without the install id", async () => {
  const s = store();
  const res = await handle(
    call(
      { reason: "wrong", answer: "Ratios are fractions of pizza.", purpose: "explain_deeper", note: "not true" },
      { path: "/v1/report" },
    ),
    { model: model(SAID), store: s, env: {}, nowMs: NOW },
  );
  assert.equal(res.status, 200);
  const [key] = [...s.map.keys()].filter((k) => k.startsWith("report:"));
  const kept = s.map.get(key);
  assert.equal(kept.options.expirationTtl, 90 * 24 * 3600);
  assert.ok(!kept.value.includes(INSTALL), "the report does not say who sent it");
  assert.equal(JSON.parse(kept.value).reason, "wrong");
  const bad = await handle(call({ reason: "meh", answer: "x" }, { path: "/v1/report" }), {
    model: model(SAID),
    store: s,
    env: {},
    nowMs: NOW,
  });
  assert.equal(bad.status, 400);
});

await check("the front door says what it is and needs no install", async () => {
  const res = await handle(new Request("https://horizon.example/"), {
    model: model(SAID),
    store: store(),
    env: {},
    nowMs: NOW,
  });
  assert.deepEqual(await res.json(), { name: "Saekhi Horizon", ok: true });
});

await check("brief keeps a short ask's room and caps a long one", async () => {
  assert.equal(brief({ max_tokens: 50_000, messages: [{ role: "user", content: "x" }] }).max_tokens, 8000);
  assert.equal(brief({ messages: [{ role: "user", content: "x" }] }).system, "");
});

// ---- the upstreams (ADR-0149) ---------------------------------------------

/** A fake `fetch` that answers with `status` and `body`, and remembers. */
function server(status, body) {
  const calls = [];
  const send = async (url, init) => {
    calls.push({ url, init, body: JSON.parse(init.body) });
    if (status instanceof Error) throw status;
    return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
  };
  return { calls, send };
}

const COMPLETION = {
  choices: [{ message: { role: "assistant", content: "A ratio compares two amounts." }, finish_reason: "stop" }],
  usage: { prompt_tokens: 40, completion_tokens: 9 },
};

function viaUpstream(env, send) {
  const provider = env.HORIZON_PROVIDER;
  return {
    model: upstream(env, { fetch: send }),
    store: store(),
    env,
    nowMs: NOW,
    defaultModel: DEFAULT_MODEL[provider],
    errors: ERRORS,
  };
}

await check("Grok gets the brief as OpenAI's chat, with the key, and its words come back", async () => {
  const xai = server(200, COMPLETION);
  const res = await handle(call(ASKED), viaUpstream({ HORIZON_PROVIDER: "xai", XAI_API_KEY: "xai-test" }, xai.send));
  assert.equal(res.status, 200);
  const out = await res.json();
  assert.deepEqual(out.content, [{ type: "text", text: "A ratio compares two amounts." }]);
  assert.deepEqual(out.usage, { input_tokens: 40, output_tokens: 9 });
  const sent = xai.calls[0];
  assert.equal(sent.url, "https://api.x.ai/v1/chat/completions");
  assert.equal(sent.init.headers.authorization, "Bearer xai-test");
  assert.equal(sent.body.model, "grok-4.20-0309-non-reasoning");
  assert.deepEqual(sent.body.messages, [
    { role: "system", content: ASKED.system },
    { role: "user", content: "Explain ratios." },
  ]);
  // Only what the relay decided crosses: no tools, no temperature, no
  // Anthropic-only settings.
  assert.deepEqual(Object.keys(sent.body).sort(), ["max_tokens", "messages", "model"]);
});

await check("Grok without its key says Horizon is not set up", async () => {
  const res = await handle(call(ASKED), viaUpstream({ HORIZON_PROVIDER: "xai" }, server(200, COMPLETION).send));
  assert.equal(res.status, 503);
  assert.match((await res.json()).error.message, /not set up/);
});

await check("a server of Saekhi's own (mistral.rs, vLLM) is any OpenAI-style address", async () => {
  const own = server(200, COMPLETION);
  const env = { HORIZON_PROVIDER: "openai", HORIZON_BASE_URL: "https://llm.saekhi.example/v1/", HORIZON_MODEL: "mistral-small" };
  const res = await handle(call(ASKED), viaUpstream(env, own.send));
  assert.equal(res.status, 200);
  assert.equal(own.calls[0].url, "https://llm.saekhi.example/v1/chat/completions");
  assert.equal(own.calls[0].init.headers.authorization, undefined);
  assert.equal(own.calls[0].body.model, "mistral-small");
  assert.equal(upstream({ HORIZON_PROVIDER: "openai" }), null);
});

await check("an OpenAI-style upstream's refusals are each said plainly", async () => {
  const env = { HORIZON_PROVIDER: "xai", XAI_API_KEY: "k" };
  const said = async (status, body = {}) => {
    const res = await handle(call(ASKED), viaUpstream(env, server(status, body).send));
    return { status: res.status, message: (await res.json()).error?.message ?? "" };
  };
  assert.deepEqual(await said(429), { status: 503, message: "Horizon is busy. Try again in a minute." });
  assert.match((await said(401)).message, /key was refused/);
  assert.match((await said(402)).message, /full for today/);
  assert.match((await said(500)).message, /answered with an error/);
  assert.match((await said(new TypeError("fetch failed"))).message, /could not reach/);
  const filtered = await said(200, { choices: [{ message: { content: "" }, finish_reason: "content_filter" }] });
  assert.deepEqual(filtered, { status: 422, message: "Horizon will not answer that one." });
});

await check("Cloudflare's open models need no key, and get the provider's model by default", async () => {
  const runs = [];
  const ai = {
    async run(model, input) {
      runs.push({ model, input });
      return { response: "Two amounts, side by side.", usage: { prompt_tokens: 30, completion_tokens: 6 } };
    },
  };
  const env = { HORIZON_PROVIDER: "workers-ai", AI: ai };
  const res = await handle(call(ASKED), viaUpstream(env));
  assert.equal(res.status, 200);
  assert.equal((await res.json()).content[0].text, "Two amounts, side by side.");
  assert.equal(runs[0].model, "@cf/mistralai/mistral-small-3.1-24b-instruct");
  assert.equal(runs[0].input.messages[0].role, "system");
  assert.equal(runs[0].input.max_tokens, LEAST_TOKENS);
});

await check("Cloudflare's day spent reads as Horizon full for today; no binding as not set up", async () => {
  const ai = { async run() { throw new Error("4006: you have used up your daily free allocation of 10,000 neurons"); } };
  const spent = await handle(call(ASKED), viaUpstream({ HORIZON_PROVIDER: "workers-ai", AI: ai }));
  assert.equal(spent.status, 529);
  const none = await handle(call(ASKED), viaUpstream({ HORIZON_PROVIDER: "workers-ai" }));
  assert.equal(none.status, 503);
});

await check("words are read from every answer shape the upstreams use", async () => {
  assert.equal(wordsOf(COMPLETION).text, "A ratio compares two amounts.");
  assert.equal(wordsOf({ response: "plain" }).text, "plain");
  assert.equal(wordsOf({ output_text: "responses" }).text, "responses");
  const gptOss = {
    output: [
      { type: "reasoning", content: [{ type: "reasoning_text", text: "thinking, not for the phone" }] },
      { type: "message", content: [{ type: "output_text", text: "Only this." }] },
    ],
  };
  assert.equal(wordsOf(gptOss).text, "Only this.");
  assert.equal(wordsOf({ choices: [{ message: { content: [{ type: "text", text: "parts" }] } }] }).text, "parts");
  assert.equal(wordsOf(null).text, "");
});

console.log(`\n${checks} checks passed`);

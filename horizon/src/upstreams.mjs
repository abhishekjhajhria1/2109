// Where Horizon's answers come from (ADR-0149): one of four upstreams, chosen
// by the deployment's `HORIZON_PROVIDER`, never by the phone.
//
// | Provider     | What                                         | Key                    |
// |--------------|----------------------------------------------|------------------------|
// | `workers-ai` | Open models Cloudflare runs (Mistral, Gemma, | none: the Worker's own |
// |              | gpt-oss, Qwen, Llama), through the AI binding| `AI` binding           |
// | `xai`        | Grok, at api.x.ai                            | secret `XAI_API_KEY`   |
// | `openai`     | Anything that speaks OpenAI's chat           | secret `HORIZON_API_KEY` |
// |              | completions at `HORIZON_BASE_URL`: DeepInfra,| (optional for a server |
// |              | Together, or Saekhi's own mistral.rs or vLLM | of Saekhi's own)       |
// | `anthropic`  | Claude, through the Anthropic SDK (worker.mjs)| secret `ANTHROPIC_API_KEY` |
//
// Each adapter takes the relay's Anthropic-shaped call and returns an
// Anthropic-shaped reply - `{ content: [{type: "text", text}], stop_reason,
// usage }` - so `relay.mjs` stays one shape whatever answers. The phone never
// changes: it always speaks to the relay, and the relay always speaks back the
// same way. Pure of the platform: `fetch` and the AI binding are arguments, so
// `test/relay.mjs` drives every adapter without a network.

/** The upstream refused for load: try again soon. */
export class Busy extends Error {}
/** The upstream refused the key, or there is none where one is needed. */
export class Refused extends Error {}
/** The upstream could not be reached. */
export class Unreachable extends Error {}
/** The upstream's day is spent (Workers AI's free allowance, a spend cap). */
export class Spent extends Error {}
/** Anything else the upstream said was wrong. */
export class Failed extends Error {}

/** The error classes `relay.mjs` tells apart, under the names it reads. */
export const ERRORS = {
  RateLimitError: Busy,
  AuthenticationError: Refused,
  APIConnectionError: Unreachable,
  SpentError: Spent,
  APIError: Failed,
};

/** The model each provider uses when the deployment names none. */
export const DEFAULT_MODEL = {
  "workers-ai": "@cf/mistralai/mistral-small-3.1-24b-instruct",
  xai: "grok-4.20-0309-non-reasoning",
  openai: "",
  anthropic: "claude-opus-5-5",
};

const XAI_BASE = "https://api.x.ai/v1";

/** The relay's system text and messages as one OpenAI-style list. */
function chat(params) {
  const messages = [];
  if (params.system) messages.push({ role: "system", content: params.system });
  for (const m of params.messages) messages.push({ role: m.role, content: m.content });
  return messages;
}

/** An OpenAI-style finish reason in Anthropic's words. */
function stopOf(finish) {
  if (finish === "length") return "max_tokens";
  if (finish === "content_filter") return "refusal";
  return "end_turn";
}

function reply(text, stop, inTokens, outTokens) {
  return {
    content: [{ type: "text", text }],
    stop_reason: stop,
    usage: { input_tokens: inTokens ?? 0, output_tokens: outTokens ?? 0 },
  };
}

/** The words of an OpenAI-style answer, in any of the shapes upstreams use:
 * chat completions (`choices`), Workers AI's own (`response`), or the
 * Responses API that gpt-oss speaks (`output_text`, `output`). */
export function wordsOf(answer) {
  if (answer === null || typeof answer !== "object") return { text: "", finish: undefined };
  const choice = Array.isArray(answer.choices) ? answer.choices[0] : undefined;
  if (choice) {
    const content = choice.message?.content;
    const text = typeof content === "string"
      ? content
      : Array.isArray(content)
        ? content.map((part) => (typeof part?.text === "string" ? part.text : "")).join("")
        : "";
    return { text, finish: choice.finish_reason };
  }
  if (typeof answer.response === "string") return { text: answer.response, finish: undefined };
  if (typeof answer.output_text === "string") return { text: answer.output_text, finish: undefined };
  if (Array.isArray(answer.output)) {
    const text = answer.output
      .filter((item) => item?.type === "message")
      .flatMap((item) => (Array.isArray(item.content) ? item.content : []))
      .map((part) => (part?.type === "output_text" && typeof part.text === "string" ? part.text : ""))
      .join("");
    return { text, finish: undefined };
  }
  return { text: "", finish: undefined };
}

/** Any server that speaks OpenAI's chat completions: xAI, a host of open
 * models, or Saekhi's own mistral.rs or vLLM. */
export function openAiCompatible({ baseUrl, apiKey, fetch: send = fetch }) {
  return {
    async create(params) {
      if (!baseUrl) throw new Refused("no HORIZON_BASE_URL");
      const headers = { "content-type": "application/json" };
      if (apiKey) headers.authorization = `Bearer ${apiKey}`;
      let response;
      try {
        response = await send(`${baseUrl.replace(/\/+$/, "")}/chat/completions`, {
          method: "POST",
          headers,
          body: JSON.stringify({
            model: params.model,
            messages: chat(params),
            max_tokens: params.max_tokens,
          }),
        });
      } catch (e) {
        throw new Unreachable(String(e?.message ?? e));
      }
      if (response.status === 429) throw new Busy("429");
      if (response.status === 401 || response.status === 403) throw new Refused(String(response.status));
      if (response.status === 402) throw new Spent("402");
      if (!response.ok) throw new Failed(String(response.status));
      const answer = await response.json().catch(() => null);
      const { text, finish } = wordsOf(answer);
      return reply(text, stopOf(finish), answer?.usage?.prompt_tokens, answer?.usage?.completion_tokens);
    },
  };
}

/** Grok: OpenAI's shape at xAI's address. */
export function xai({ apiKey, fetch: send = fetch }) {
  if (!apiKey) return null;
  return openAiCompatible({ baseUrl: XAI_BASE, apiKey, fetch: send });
}

/** Cloudflare's own open models, through the Worker's `AI` binding: no key,
 * no server, billed to the account by the token. */
export function workersAi({ ai }) {
  if (!ai || typeof ai.run !== "function") return null;
  return {
    async create(params) {
      let answer;
      try {
        answer = await ai.run(params.model, { messages: chat(params), max_tokens: params.max_tokens });
      } catch (e) {
        const said = String(e?.message ?? e);
        // Cloudflare's words for these change; the numbers are its error codes.
        if (/neuron|allocation|4006|quota/i.test(said)) throw new Spent(said);
        if (/429|rate|capacity|too many|3040/i.test(said)) throw new Busy(said);
        if (/401|403|auth|10000/i.test(said)) throw new Refused(said);
        throw new Failed(said);
      }
      const { text, finish } = wordsOf(answer);
      return reply(text, stopOf(finish), answer?.usage?.prompt_tokens, answer?.usage?.completion_tokens);
    },
  };
}

/** The upstream a deployment names, or null when it lacks what it needs
 * (the relay then says Horizon is not set up yet). Anthropic is built in
 * worker.mjs, which holds the SDK. */
export function upstream(env, { fetch: send = fetch, anthropic = null } = {}) {
  const provider = env?.HORIZON_PROVIDER || "anthropic";
  if (provider === "workers-ai") return workersAi({ ai: env.AI });
  if (provider === "xai") return xai({ apiKey: env.XAI_API_KEY, fetch: send });
  if (provider === "openai") {
    return env.HORIZON_BASE_URL
      ? openAiCompatible({ baseUrl: env.HORIZON_BASE_URL, apiKey: env.HORIZON_API_KEY, fetch: send })
      : null;
  }
  return anthropic;
}

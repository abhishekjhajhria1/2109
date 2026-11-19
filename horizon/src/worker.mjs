// The Worker around `relay.mjs` (ADR-0147, ADR-0149): the upstream the
// deployment names (`HORIZON_PROVIDER`, see `upstreams.mjs`) as the model, and
// the KV namespace as the store. Everything the relay decides is in
// `relay.mjs`; everything about each upstream is in `upstreams.mjs`.

import Anthropic, {
  APIConnectionError,
  APIError,
  AuthenticationError,
  RateLimitError,
} from "@anthropic-ai/sdk";
import { handle } from "./relay.mjs";
import { DEFAULT_MODEL, ERRORS, upstream } from "./upstreams.mjs";

export default {
  async fetch(request, env) {
    const provider = env.HORIZON_PROVIDER || "anthropic";
    if (provider === "anthropic") {
      // No key yet is said as that, not as a failure deep in the SDK.
      const client = env.ANTHROPIC_API_KEY
        ? new Anthropic({ apiKey: env.ANTHROPIC_API_KEY, maxRetries: 1 })
        : null;
      return handle(request, {
        model: client ? { create: (params) => client.beta.messages.create(params) } : null,
        store: env.HORIZON,
        env,
        defaultModel: DEFAULT_MODEL.anthropic,
        errors: { RateLimitError, AuthenticationError, APIConnectionError, APIError },
      });
    }
    return handle(request, {
      model: upstream(env),
      store: env.HORIZON,
      env,
      defaultModel: DEFAULT_MODEL[provider] ?? "",
      errors: ERRORS,
    });
  },
};

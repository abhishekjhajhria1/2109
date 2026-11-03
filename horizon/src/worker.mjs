// The Worker around `relay.mjs` (ADR-0147): Saekhi's key from the
// deployment's secret, the Anthropic SDK as the model, and the KV namespace
// as the store. Everything the relay decides is in `relay.mjs`.

import Anthropic, {
  APIConnectionError,
  APIError,
  AuthenticationError,
  RateLimitError,
} from "@anthropic-ai/sdk";
import { handle } from "./relay.mjs";

export default {
  async fetch(request, env) {
    // No key yet is said as that, not as a failure deep in the SDK.
    const client = env.ANTHROPIC_API_KEY
      ? new Anthropic({ apiKey: env.ANTHROPIC_API_KEY, maxRetries: 1 })
      : null;
    return handle(request, {
      model: client ? { create: (params) => client.beta.messages.create(params) } : null,
      store: env.HORIZON,
      env,
      errors: { RateLimitError, AuthenticationError, APIConnectionError, APIError },
    });
  },
};

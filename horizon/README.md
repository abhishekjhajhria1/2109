# horizon

Saekhi Horizon's relay (ADR-0147): the server the phone sends an AI request
to when the reader chose Saekhi Horizon instead of a key of their own.

## What it owns

- **`POST /v1/messages`**: the Anthropic request the core builds, with an
  install id (`hz_` + 32 hex) where a key would go. It keeps the system text
  and plain-text messages, counts the call (per install per UTC day, and for
  the whole relay), calls the model the deployment names (ADR-0149: Mistral
  on Cloudflare by default; Grok, Claude or any OpenAI-style server), and
  returns only the answer's words.
- **`POST /v1/report`**: *Report this answer* (plan M06), kept 90 days,
  without the install id.
- **`GET /`**: `{"name":"Saekhi Horizon","ok":true}`.

## What it never holds

- A question, a brief or an answer, except one a reader reported.
- A key in any file: a provider's key is a Worker secret (`XAI_API_KEY`,
  `ANTHROPIC_API_KEY`, `HORIZON_API_KEY`); Cloudflare's own models need none.

## Files

| File | What |
|---|---|
| `src/relay.mjs` | Everything it decides. Takes the model and the store as arguments, so Node can test it |
| `src/upstreams.mjs` | The four providers, each answering in the Anthropic shape the relay reads |
| `src/worker.mjs` | The Worker: picks the provider, holds the Anthropic SDK, the KV namespace |
| `wrangler.jsonc` | The Worker's config, including the model, effort and ceilings |
| `test/relay.mjs` | 19 checks with a fake model, fake upstreams and a fake store |

## What stops it, on Cloudflare's free plan

- **Workers AI: 10,000 neurons a day**, roughly 150 to 250 answers. Past
  it the model refuses and the reader is told Horizon is full for today.
- **KV: 1,000 writes a day, and one a second to the same key.** Each answer
  writes two counters, so about 500 answers a day; the whole-relay counter
  (`all:<day>`) is one key, so two answers in the same second can collide.
  Either way the store refuses, and the relay answers *"Saekhi Horizon
  cannot take more right now"* (529) and asks nothing of the model: an
  answer that cannot be counted is not given.
- Workers Paid (from US$5 a month) lifts both. Past a few thousand answers
  a day the whole-relay counter should move off KV (a Durable Object or
  the rate-limiting binding); not built, because nothing is near it.

Figures: `docs/plans/2026-11-10-building-without-funds.md` section 10.

## Checks

```bash
npm ci --prefix horizon && node horizon/test/relay.mjs
```

Deploying: GitHub does it (ADR-0148, `docs/runbooks/switch-on-the-servers.md`);
from a computer, `docs/runbooks/set-up-horizon.md`.

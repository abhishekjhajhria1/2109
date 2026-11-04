# ADR-0149: Horizon answers from any model, and open models on Cloudflare first

- **Status:** Accepted - 4 Nov 2026. Built the same day (`horizon/src/upstreams.mjs`,
  18 relay checks). Supersedes [ADR-0147](0147-saekhi-horizon-the-relay-that-holds-the-key.md) §1
  in part: Claude is one provider of four, no longer the default. Not yet run
  against a real model: the relay is not deployed.
- **Date:** 2026-11-04
- **Deciders:** the owner (*"for saekhi horizon id like to self host mistral ai
  or some other ai that will server our users at low costs with no compromise
  with performance ... until then we can use grok api keys"*, 4 Nov 2026), with
  Claude
- **Builds on:** ADR-0147 (the relay), ADR-0070 (the core builds the request),
  [ADR-0148](0148-github-deploys-the-servers.md) (GitHub deploys it)

## Context

The owner wants Horizon to run on a model Saekhi controls, self-hosted Mistral
or similar, cheap, without giving up quality, and Grok until then. ADR-0147
hard-wired Claude through the Anthropic SDK.

Prices on 4 Nov 2026, from the providers' own pages, for one Horizon answer
of about 1,500 tokens in and 400 out:

| Model | Where | Per million in / out | Per 1,000 answers |
|---|---|---|---|
| Gemma 4 26B A4B | Cloudflare Workers AI | $0.10 / $0.30 | about $0.27 |
| Mistral Small 3.1 24B (Apache 2.0) | Cloudflare Workers AI | $0.351 / $0.555 | about $0.75 |
| gpt-oss-120b (Apache 2.0) | Cloudflare Workers AI | $0.35 / $0.75 | about $0.83, plus its reasoning |
| grok-4.20-0309-non-reasoning | xAI | $1.25 / $2.50 | about $2.90 |
| grok-4.7 | xAI | $2.00 / $6.00 | about $5.40, plus reasoning (default effort high) |
| Claude Opus | Anthropic | ADR-0147's estimate | a cent or two each: $10-20 |
| Any model on a rented L40S, all month | RunPod and others, about $0.79-0.99 an hour | - | about $575-720 a month, used or not |

Workers AI gives 10,000 neurons a day free (about 150 Mistral Small answers),
then $0.011 per 1,000 neurons on the Workers Paid plan. A rented GPU only
beats Mistral Small on Workers AI past roughly 25,000 answers a day. Saekhi
has 15 daily users.

Grok also carries a risk for a student app: Common Sense Media rated Grok
"not safe for teens" in January 2026, after its image tool made sexualised
images of real people, minors included. Horizon sends Grok text only, and the
core decides every suggestion (`dec-core-decides-ai-words`), but "powered by
Grok" is a sentence a parent or an investor may read.

## Options considered

| Option | For | Against |
|---|---|---|
| Keep Claude only | Best answers; built | The most expensive per answer; one supplier |
| Grok only, as the owner proposed for now | One key; strong models | 4x to 20x the open models' price; the teen-safety record |
| Self-host Mistral on a rented GPU now | Saekhi's own; data stays on Saekhi's machine | $575+ a month before the first answer; someone has to keep it up; at 15 users nearly every hour idle |
| **The upstream as configuration, open models on Workers AI by default** | Mistral today, at about a quarter of Grok's cost; no key, no server; Grok, Claude or Saekhi's own server is one line; never a new APK | Mistral Small 3.1 is weaker than Claude or Grok 4.7 on hard reasoning, and that is unmeasured on Saekhi's own questions |

## Decision

1. **Four providers, chosen by `HORIZON_PROVIDER`** in `horizon/wrangler.jsonc`:
   `workers-ai` (Cloudflare's open models through the Worker's `AI` binding,
   no key), `xai` (Grok; secret `XAI_API_KEY`), `openai` (any server speaking
   OpenAI's chat completions at `HORIZON_BASE_URL`: DeepInfra, Together, or
   Saekhi's own mistral.rs or vLLM; optional `HORIZON_API_KEY`), and
   `anthropic` (Claude, as ADR-0147 built it).
2. **Every adapter answers in the Anthropic shape the relay already reads.**
   The phone is unchanged and needs no new APK for any switch. Only the system
   text, the messages, the model and the token cap cross; tools, sampling and
   anything else the phone sent are still dropped.
3. **The default is Mistral Small 3.1 24B on Workers AI**: the owner's Mistral,
   at about $0.75 per 1,000 answers, with no key to manage. For Grok the
   change is `HORIZON_PROVIDER: "xai"` plus the secret; its default is
   `grok-4.20-0309-non-reasoning`, which does not spend hidden reasoning tokens.
4. **A spent day reads as Horizon full for today** (Workers AI's free
   allowance, an upstream's spend cap), as the relay's own ceiling does.
5. **Self-hosting waits for the numbers to justify it.** The path is written
   down in `docs/plans/2026-11-04-horizon-models.md`, and when a server of
   Saekhi's own exists it is `HORIZON_PROVIDER: "openai"` and its address.

## Consequences

- Horizon can go live with no Anthropic key at all: the GitHub deploy and the
  token's Workers AI permission are enough.
- Past about 150 answers a day, Workers AI needs the Workers Paid plan.
- Answers are worded by a smaller model than ADR-0147 assumed. Whether that is
  good enough is a measurement, not a belief: compare the three cheapest
  choices on 30 real briefs before students rely on it (the plan's first
  step).
- *Report this answer* still says only `horizon`. Which model answered is in
  the deployment's config for that day, not in the report.
- Tests: 7 new relay checks over every adapter with a fake `fetch` and a fake
  AI binding. No call has reached Workers AI, xAI or a self-hosted server.

## Revisit when

- The 30-brief comparison says Mistral Small is not good enough (try gpt-oss-120b
  or Gemma 4 first, then Grok or Claude).
- Horizon passes about 25,000 answers a day, or a school needs answers that
  never leave a server Saekhi runs: self-host.
- The owner answers `q-horizon-model`.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

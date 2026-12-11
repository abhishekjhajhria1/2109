# Horizon's models: from rented to Saekhi's own

> **11 Dec 2026: four facts below have changed.** See
> `docs/memory/research/2026-12-11-own-server-and-more.md` §6.
> (1) Gemma 4 26B on Workers AI costs about $0.27 per 1,000 answers against
> Mistral Small 3.1's $0.75, so if it passes step 2 the self-host trigger moves
> from about 25,000 to about 70,000 answers a day.
> (2) Mistral Small 4 is about 119 GB at 8-bit and needs two H100s or one H200,
> not one H100.
> (3) Ministral 3 lists no Hindi; add Sarvam-30B (Apache-2.0, 22 Indian
> languages) to step 2.
> (4) RunPod's Secure L40S is $1.09 an hour; $0.79 is the Community price.
> When a school needs data kept in India, rent from E2E Networks (L4 ₹49, L40S
> ₹102 an hour before GST) and keep Workers AI behind it as the relay's
> fallback.

Written 4 Nov 2026, after the owner asked for Horizon on a self-hosted Mistral
or similar, "at low costs with no compromise with performance", Grok until
then, and a way to Saekhi's own AI (ADR-0149). Prices are from the providers'
pages that day; check them again before each step.

## The rule that decides each step

**Pay per answer until a server of our own is cheaper, and only switch model
when a measurement says the new one is at least as good on Saekhi's own
questions.** "No compromise with performance" is a test, not a belief.

## Step 1 - now: open models on Cloudflare (built, ADR-0149)

- Horizon answers from **Mistral Small 3.1 24B** on Workers AI: about $0.75 per
  1,000 answers, no key, no server, 10,000 neurons a day free (about 150
  answers), then the Workers Paid plan.
- Switching model or provider is one line in `horizon/wrangler.jsonc` and a
  push; the APK never changes.

## Step 2 - before students rely on it: measure (not built)

- Save 30 real Horizon briefs from our own test phones (never a student's
  without asking: AGENTS.md rule 4), covering explanations, *another way*,
  rewording the day, and a question asked badly.
- Run each through Mistral Small 3.1, gpt-oss-120b and Gemma 4 26B on
  Workers AI, and one reference (Claude or Grok 4.7).
- The owner reads the answers blind and marks each right / clear / kind.
  The cheapest model within a point or two of the reference wins.
- About an hour of the owner's time and well under a dollar of answers.

## Step 3 - when the bill or a school asks: self-host

Only when one of these is true:

- Horizon passes roughly **25,000 answers a day**. Below that, a rented GPU
  (an L40S at about $0.79-0.99 an hour, so $575-720 a month) costs more than
  paying per answer; or
- a school or a parent needs answers that never leave a server Saekhi runs.

Then:

| Choice | Our pick | Why |
|---|---|---|
| Model | **Ministral 3 14B** (Apache 2.0) on one L40S; **Mistral Small 4** (Apache 2.0, about 119B with about 6B active) on one H100 when quality needs it | Open licences that allow commercial use; Mistral's own; step 2's measurement decides |
| Server | **vLLM** first; **mistral.rs** when it proves itself under our load | vLLM is what most production serving runs on. mistral.rs is Rust (our language), has continuous batching and PagedAttention on CUDA, and speaks both OpenAI's API and Anthropic's Messages API, but nobody has published a many-user load test of its server yet |
| Where | RunPod or Lambda (Secure Cloud), one GPU, in a region near India | Prices above; Vast.ai is cheaper but its machines can be taken back |
| How Horizon reaches it | `HORIZON_PROVIDER: "openai"`, `HORIZON_BASE_URL` set to the server's address, a key as `HORIZON_API_KEY` | Built now; no relay or app change |

mistral.rs is a project by Eric Buehler, not by Mistral AI; it runs Mistral's
models and many others.

## Step 4 - Saekhi's own model: fine-tune, never train from nothing

- **Training a model from nothing is out of reach and unnecessary.** Even the
  cheapest well-known frontier-class training run (DeepSeek-V3, December
  2024) reported millions of dollars of compute for its final run alone, on top of
  a research team.
- **What "our own AI" realistically means:** an open model (Ministral 3 or
  Mistral Small) fine-tuned with a LoRA adapter on Saekhi's own jobs, in
  Saekhi's voice. A LoRA run on a few thousand examples takes hours on one
  rented GPU, so tens of dollars. vLLM, mistral.rs and Workers AI can all serve
  LoRA adapters.
- **The examples are the hard part, and they need consent.** Nothing a reader
  writes may be used without an explicit yes (AGENTS.md rule 4): training
  data needs its own consent op and its own ADR before one example is kept.
  Until then, examples come from the team, from synthetic briefs the core
  generates, and from reports readers chose to send.
- The core still decides every suggestion (`dec-core-decides-ai-words`); a
  model of our own words them better and cheaper, it does not decide more.

## Step 5 - on the phone (decided earlier, `dec-on-device-model`)

A small model on the phone itself (Ministral 3 3B or a Gemma of that size)
for the quick jobs, with Horizon for the deep ones. Not before a real-device
pass on the mid-range phones students carry; mistral.rs does not run on
Android, so this would be llama.cpp, MLC or Google's on-device runtime.

## Sources (4 Nov 2026)

- xAI models and prices: https://docs.x.ai/docs/models
- Workers AI prices: https://developers.cloudflare.com/workers-ai/platform/pricing/
- Mistral 3 (Large 3, Ministral 3): https://mistral.ai/news/mistral-3/
- mistral.rs: https://github.com/EricLBuehler/mistral.rs
- GPU rental, compared: https://www.hostinger.com/tutorials/?p=158956
- Grok and teens: https://www.commonsensemedia.org/press-releases/grok-ai-chatbot-not-safe-for-teens-common-sense-media-report-finds

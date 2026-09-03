# ADR-0004: Use hosted LLM API, not self-hosted models

- **Status:** Accepted
- **Date:** 2026-08-28

## Context

The freemium model gives every user some AI for free and charges to go deeper.
The initial intuition was that self-hosting an open model would be the cheap path
"once we have enough resources". The arithmetic says the opposite at our scale.

## Options considered

| Option | Cost at 100 free users x 30 interactions/mo | Note |
|---|---|---|
| Self-hosted open model, one cloud GPU | **~400-900 USD/mo, fixed**, used or not | Plus devops time; noticeably weaker explanations |
| Hosted API, Haiku 4.5 (~0.008 USD/interaction) | **~24 USD/mo**, scales to zero | Also unlocks prompt caching and 50%-off batch |
| Hosted API, Sonnet 5 | ~48 USD/mo | Better quality where it matters |

Self-hosting does not break even until roughly **20,000 interactions/month**, and
that ignores engineering time and the quality gap.

## Decision

Hosted API. Specifically:

- **Haiku 4.5** for per-user interactive work (explain deeper, answer a question).
- **Opus 5** for one-time content generation (building the Concept DAG, writing
  explanations). This is a fixed content cost, not a per-user cost.
- **Prompt caching** for syllabus and concept context, which is identical across
  users and requests - the ideal caching shape.
- **Batch API (50% off)** for everything non-interactive: flashcard generation,
  capture summarisation, auto-tagging.

Usage metering rides on the op log (ADR-0001), so the free/paid boundary needs no
separate accounting system.

## Consequences

**Easy:** near-zero fixed cost, scales to zero, better output than a self-hostable
model, no GPU ops.

**Hard:** per-token cost grows linearly with usage, so the free tier must be
metered from day one rather than retrofitted. Requires network; AI features
degrade offline.

**Forecloses:** a fully offline AI experience, and a "your data never leaves the
device" claim for AI features specifically. Non-AI features remain fully local.

## Revisit when

We exceed roughly 20,000 AI interactions/month, or a data-residency requirement
appears that hosted inference cannot satisfy.

# ADR-0187: AI decided cost-first while the owner studies

- **Status:** Accepted - 22 Nov 2026. Decides `q-horizon-model`,
  `q-horizon-shape`, `q-horizon-exam`, `q-gmail-route`, `q-ai-report-host`
  and the cost side of `q-mcp-both-ways` and `q-voice-everything`. Lowers
  Horizon's daily ceiling from 3,000 to 1,000 answers. Any of these can be
  reopened by the owner at any time with a new ADR.
- **Date:** 2026-11-22
- **Deciders:** Claude, at the owner's word. On 22 Nov 2026 the owner said:
  *"I need to know more and study more about ai and ml things to decide
  better until then you make decisions that are cost friendly and yet serves
  all the things we do"*.

## Context

Seven questions about AI were waiting on the owner, some since 2 Nov. The
owner has handed them over until they have studied enough to decide, with
two conditions: **cost-friendly**, and **everything Saekhi does keeps
working**.

What Saekhi does with AI today, and what each part costs:

| Layer | What it does | Cost |
|---|---|---|
| The Rust core | Plans the day, reads sentences into actions (deeds, jobs, rules, what-if), finds dates, answers about the day | Free, on the phone |
| Android's recogniser | Speech to words (ADR-0186) | Free, on the phone |
| ML Kit text recognition | Words in screenshots and PDFs | Free, on the phone |
| Saekhi's small model (ADR-0180) | Loose English and Hinglish into the core's actions | Free to run; a 290 MB download; a free place to keep it |
| Gemini Nano, where the phone has it | Rewording and summaries | Free, on the phone |
| Saekhi Horizon (ADR-0147, 0149) | Deep answers, the road reshaped | **Money, per answer**: Mistral Small 3.1 on Workers AI, about 150 answers a day free, then about $0.75 per 1,000 |
| The reader's own key (ADR-0090) | Their AI, their bill | Free to Saekhi |

Only one layer costs Saekhi money. The rule is to keep it that way, and to
keep that one cheap.

## Decision

### The ladder: each request goes to the first rung that can answer it

1. **The core**: free, exact, the same on every phone.
2. **On the phone**: Android's recogniser, ML Kit, Saekhi's small model,
   and Gemini Nano where the phone has it.
3. **Horizon in the cloud**: only when the reader asks for it and the phone
   cannot answer, and always within a ceiling (below).
4. **The reader's own key**: whatever they choose, at their cost.

No feature may skip a rung. If a lower rung can answer, the higher one is not
called.

### The seven questions

| Question | Decided | Why it's the cheapest that still works |
|---|---|---|
| `q-horizon-model` | **Mistral Small 3.1 on Workers AI**, as built. Not Grok | Its free daily allowance covers testing, and after that it's about $0.75 per 1,000 answers. xAI lists no free tier, and its old credits required data sharing for training, which is not acceptable for students' data. Switching is one line (ADR-0149). |
| `q-horizon-shape` | **One brief per question first** (ADR-0030, built). The tools loop only for jobs that need several steps (ordering), and only once the exam shows a brief can't do it | One model call per answer instead of several. A loop multiplies the bill. |
| `q-horizon-exam` | **Yes, the exam first**: 30 to 100 briefs from the made-up year, half checked by a machine | It is what tells us when a cheaper model, or no fine-tune at all, is good enough. It costs nothing to build and no student data is needed. |
| `q-gmail-route` | **Wait.** Shared emails now, the notification catch (M30) next, the Gmail API later | Google's yearly CASA audit is reported at $540 to $4,500 or more, before a single reader pays. |
| `q-ai-report-host` | **As built**: reports to Horizon's relay, kept 90 days, no install id | Cloudflare's free tier. |
| `q-mcp-both-ways` (cost side) | **Read-only from the phone first** (Notion, then Google Calendar and Classroom). Horizon's agent loops only for ordering, Gmail and Slack, later | A read from the phone costs nothing and passes through no server of ours. |
| `q-voice-everything` (cost side) | **Speech stays on the phone, in the phone's own language, Hindi included where the phone has it.** No paid speech API | Free, private, and already built. Hinglish text is understood by the small model. |

### The ceiling

Horizon's relay already stops at `DAILY_PER_INSTALL` (30) and `DAILY_TOTAL`.
The total drops from **3,000 to 1,000** answers a day. At about 2,000 tokens
an answer, the worst case is about **$0.80 a day, roughly $25 a month**, with
the first ~150 a day free. It goes up only when readers are hitting it and the
exam says the money buys good answers.

### Training

**No paid training runs.** A retrain of the small model happens on free
notebooks (Colab or Kaggle), and only when the exam or the held-out
sentences (ADR-0180) show it is needed. Hosting a model of our own
(`docs/plans/2026-11-04-horizon-models.md`) waits until Horizon's answers
cost more than a server would.

## Consequences

- **Saekhi's AI bill is zero until Horizon is switched on, and capped near
  $25 a month after.** Every feature built so far keeps working, because
  each one runs on rungs 1 and 2.
- Horizon's answers are capped at 1,000 a day across everyone. When the
  ceiling is reached, the reader is told it is used up for the day (built,
  `relay.mjs`).
- A feature that needs several model calls (ordering food, triaging Gmail)
  is not built until it earns its cost. That keeps Saekhi from sounding like
  Raven before it can pay for it.
- The owner can overturn any row with one sentence. This ADR was made in
  their place, not in place of their judgment.

## Revisit when

- The owner has studied and wants to decide any of this themselves.
- Horizon hits its 1,000-a-day ceiling on more than three days in a week.
- The exam shows a cheaper model passes, or that Mistral fails.
- Saekhi has revenue, or a grant, that changes what "cost-friendly" means.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

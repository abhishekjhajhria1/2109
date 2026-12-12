# A small model on AWS for the first ~100 users (12 Dec 2026)

**The owner, 12 Dec 2026:** *"Well build the core but we will soon be using
AWS to host a small model the one they provide to startup for first 100 or
so users so our main key features doesn't get copied..."* (`q-aws-model`)

Read from AWS's own pages on 12 Dec 2026: the Activate pages, the FAQ and
terms, Bedrock pricing, and the Bedrock FAQ on data. Prices are on-demand,
in US dollars. Anything not confirmed on a page is marked so.

## The credits

| Offer | What | What it asks |
|---|---|---|
| **Activate Founders** | *"Up to $5,000"*, and the page says *"Start with $1,000"* | Self-funded, founded in the last 10 years, a *"fully functioning company website"* (the FAQ also takes a public profile), and the AWS account on the Paid Tier. Whether a registered company is needed: **not confirmed** |
| **Activate Portfolio** | Up to $200,000 | An Org ID from an accelerator or VC in AWS's network |
| **Startup India** (DPIIT) | $5,000 for DPIIT-recognised startups | DPIIT recognition, which needs a Pvt Ltd, an LLP or a registered partnership |

Credits run out in 1 to 2 years and cover Bedrock.

## What 100 users would cost

The assumption is 100 users asking 15 answers a day. That is about 67.5M
tokens in and 18M out a month.

| Option | $ per 1M in / out | A month |
|---|---|---|
| **Gemma 3 4B on Bedrock, Mumbai, in-Region** | $0.05 / $0.09 | **about $5** |
| Nova Micro | $0.041 / $0.164 | $5.72 |
| Nova Lite | $0.071 / $0.284 | $9.90 |
| Ministral 3 8B, Mumbai | $0.18 / $0.18 | $15.39 |
| Llama 3.1 8B (us-east-1 only) | $0.22 / $0.22 | $18.81 |
| Custom Model Import (your own weights) | | about $3,300 to $4,940 |
| A GPU server, EC2 g4dn / g6 / g5 in Mumbai | | $423 / $705 / $882 |
| SageMaker endpoint | | $592 to $1,234 |

Nova Micro and Lite are routed within Asia-Pacific, not kept in India.

On-demand Bedrock is the cheap row by a factor of about a hundred. The
$1,000 starting credit would cover years of it at this size.

## Data

- The Bedrock FAQ says inputs and outputs are not used to train models.
- It says they are stored in the Region the call is made in.
- Hindi: Nova lists Hindi among its 15 optimised languages. For Gemma 3 and
  Ministral it is **not confirmed** on an AWS page.

## What "not copied" means for where the logic lives

The core's logic is compiled Rust, shipped as `libbrain.so`. Copying a
feature from it means reverse-engineering machine code, which is already
hard. A hosted model protects something different. It can:

- word what the core decided;
- understand what rules read as nothing (`catch.rs` misses; Ask's
  open questions);

as Horizon does today (ADR-0149).

Moving the core's logic itself to a server would cost three things:

- Saekhi would stop working offline;
- *stays on your phone* would stop being true;
- every answer would cost money.

## Recommendation

Bedrock on-demand, Gemma 3 4B in Mumbai, behind Horizon's existing
upstream switch. Test Nova Micro side by side for Hindi. Apply to Activate
Founders once the website and the Paid Tier account are in place.

The open question for the owner is what "not copied" should cover. The
answer decides what goes to the model and what stays in the core.

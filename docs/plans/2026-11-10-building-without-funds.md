# Building and delivering Saekhi with no funds

Written 10 Nov 2026, for Abhishek, who asked: *"create an guide so at this
stage when we don't have enough funds we can still develop and deliver at
best with using all the resources, rust, goverment schemes and all other
things dive into it too"*.

**Added later the same day** (sections 9 to 11), when Abhishek asked to
*"update the guide and add tips about hosting training and making it all the
things that saekhi horizon must do and build everything smartly"*: what
Saekhi Horizon has to do, how to host it for nothing and then for little,
and how to get to a model of Saekhi's own without paying to find out it was
not needed.

Every figure below was looked up on 10 Nov 2026 and has its source at the
end. Programmes change their terms often; **check the official page before
you apply or plan around a number.** Where I could not confirm something, it
says so.

## The short version: what I'd do, in this order

1. **Keep the cost of running Saekhi at zero.** It already nearly is, and
   that is the design, not luck (section 1). Do not add anything that costs
   money per user.
2. **Apply for the two grants that fit a solo founder with no company:**
   Emergent Ventures India (open all year) and WTFund (if you are 25 or
   under). Both are grants - no equity, no company needed (section 3).
3. **Take one cloud credit, not four:** Cloudflare for Startups, because
   everything Saekhi runs is already on Cloudflare (section 4).
4. **Get the app onto real phones.** Play's rule for a new personal account
   is 12 testers for 14 days before anything can be published. That clock is
   the longest thing on the path and costs nothing to start (section 6).
5. **Read your employment contract before any of the money arrives**
   (section 5). This is the one thing here that can undo the rest.

6. **For Horizon: write the exam before choosing or training a model**
   (section 11). Thirty to a hundred real questions with the answers you
   would accept. It costs an evening and decides everything after it -
   which model, whether a fine-tune is needed at all, and when a cheaper
   model is good enough.

What I would **not** spend time on now: the Startup India Seed Fund (closed),
NIDHI-PRAYAS (hardware only), NIDHI-EIR (needs you full time), and IndiaAI
compute (for training models, which Saekhi does not do).

## 1. Why Saekhi can run for free: the phone does the work

The most useful "resource" is a decision already made: **everything Saekhi
works out, it works out on the phone, in the Rust core** (ADR-0160 section 7).

- **No server cost per user.** Planning the day, re-planning, reminders,
  dates and fees read out of screenshots and PDFs, attendance, practice,
  review scheduling, search: all on the phone, offline, with no account. A
  thousand users cost the same as ten.
- **Rust is why that works on a cheap phone.** One core, compiled once, runs
  on Android, iOS and in the browser extension. On 10 Nov a refresh on a
  heavy year of use was cut from 347 ms to 57 ms on the development machine;
  *Speed on this phone* in Settings now shows the real number on any phone.
- **The cloud is used only for words a model must write** (Saekhi Horizon),
  and it has three free routes before it costs anything:
  1. The phone's own model where it exists (Gemini Nano): free, on device.
     Decided (`dec-ai-layers`), **not built yet**.
  2. Cloudflare Workers AI: 10,000 "neurons" a day free; past that, requests
     fail rather than bill on the free plan. Horizon already counts answers
     per install per day, so the cap can be set to fit inside it.
  3. The reader's own key (*Your own AI* in Settings): costs Saekhi nothing.
- **Hosting:** the three servers (Horizon, the connector host, the party
  host) and the two sites run on Cloudflare's free plan.

**The rule to keep:** a new feature starts in the core. It goes to Horizon
only if it cannot be done without a model.

## 2. What it costs today

| Thing | Cost | Note |
|---|---|---|
| Google Play developer account | US$25, once | Reported by guides; confirm on Google's registration page |
| Apple developer account | US$99 a year | Not needed until there is an iPhone build to ship. Wait |
| Cloudflare (servers, sites, database, AI) | Free plan | See limits in section 1 |
| Domain (saekhi.com) | Already paid | Renewal yearly |
| GitHub | Free | |
| AI coding tools | **The real monthly cost** | The one line worth protecting in any budget |

So the cash needed to *ship* is about US$25. The cash that matters is your
time and the coding tools.

## 3. Money that takes no equity

| Programme | What it gives | Fits you? | Status on 10 Nov 2026 |
|---|---|---|---|
| **Emergent Ventures India** | An equity-free grant to an individual. No company needed, no fee, applications all year | **Yes.** Open to individuals including students; its 20th India cohort was announced in October 2026 | Open. Apply through the Emergent Ventures form and choose India. I could not confirm the grant size |
| **WTFund** (Nikhil Kamath) | ₹20 lakh, non-dilutive | **Only if you are 25 or under** | Runs in cohorts; I could not confirm the dates of the next one. Check the official site |
| **MeitY GENESIS EIR** | Reported as about ₹10 lakh of support for early tech founders; one guide says no registered company is needed | Possibly. It is meant for founders outside the big metros, through partner incubators | Cohort 3.0's window was about 4 Aug to 3 Sep 2026 - **closed**. Watch the MeitY Startup Hub portal for the next |
| **Startup India Seed Fund** | About ₹20 lakh grant for a prototype, through an incubator | Not now | **Closed 31 May 2026**; no new cycle confirmed. One site reports an extension to 2028 - unverified. Needs DPIIT recognition, so a company |
| **NIDHI-EIR** (DST) | ₹10,000 to ₹30,000 a month for 12 months | **No, while you have a job** - it must be full time | Through host incubators; no confirmed open window found |
| **NIDHI-PRAYAS** (DST) | Up to about ₹10 lakh for a prototype | **No** - physical products only; app-only projects are not supported | - |
| **Your state's startup policy** | Varies by state | Unknown - I do not know your state | Tell me the state and I will look it up properly |

**My advice:** write the Emergent Ventures application first. It is short,
it asks for a person and an idea rather than a company and a deck, and it is
open today. Use the same words for WTFund if your age fits.

## 4. Credits (not cash)

| Programme | For a founder with no funding | Needs |
|---|---|---|
| **Cloudflare for Startups** | US$10,000 in credits on the self-funded tier; valid one year | A live website (you have one) and a first-time application. AI Gateway is not covered at the moment. **Since 1 Dec 2026, Workers AI is not covered for new applicants** (checked 11 Dec 2026), so Horizon's answers are paid in cash |
| Google for Startups Cloud, *Start* tier | US$2,000 over a year | Founded in the past two years, a working MVP, plans to raise |
| Microsoft for Startups | About US$1,000, rising to US$5,000 after business verification | Verification needs a business |
| AWS Activate, *Founders* | US$1,000 | Self-funded, a working website, new to Activate |
| IndiaAI compute | Subsidised GPU hours | DPIIT recognition. For training models - not needed |

**My advice:** take Cloudflare's and stop. Credits on a cloud you do not use
are worth nothing, and moving servers to chase them costs weeks. The larger
tiers on every programme (US$100,000 and up) need an investor or partner to
vouch for you, so they come *with* a raise, not instead of one.

## 5. Before any money arrives: two things to check

These are not legal advice; they are the questions to take to someone who
can give it.

- **Your employment contract.** Look for two clauses: who owns what you
  build outside work hours, and whether outside work or a second income
  needs your employer's permission. A grant or an investment in something
  your employer could claim is a problem for everyone. Do this first.
- **When to form a company.** DPIIT recognition, the Seed Fund, the bigger
  credit tiers and any equity investment all need a registered entity. The
  two grants in section 3 do not. So: apply for the grants as a person now,
  and form the company when money that requires one is actually on the
  table. I have not checked what a private limited company costs to form
  and keep each year - ask a chartered accountant before deciding.

## 6. Delivering with no budget

- **Play's testing rule** (new personal accounts): 12 testers, opted in for
  14 days in a row, on a *closed* test, before an app can go to production.
  Internal testing does not count. Budget about three weeks. Organisation
  accounts are exempt. Reports say Google began rejecting tests in 2026
  where testers did not really use the app - so the 12 need to be people who
  will open it.
- **So the cheapest fast path is:** pay the US$25, upload the closed test,
  and give it to 12 to 30 students who will use it (plan step M08 and the
  open question of which campus). Their two weeks of use is also the
  evidence every grant and investor asks for.
- **Ship less, sooner.** The app has more features than a first tester
  needs. Day one, Today, reminders, Ask and keeping things are the test.

## 7. Money that does take equity (for when you want it)

- **gradCapital** backs student and recent-graduate founders in India.
  Reported terms were US$40,000 for 4% (2023 reports; may be dated).
- **Antler India** takes solo founders, including before the idea is fixed.
  Its last residency closed in February 2026 and the next is not announced;
  the last listed investment was up to ₹4 crore.
- Your own plan is the US$125,000 pre-seed (`dec-raise-125k`) and the note
  at investors.saekhi.com. A grant and twelve real users make that note
  stronger than any rewrite of it.

## 8. The next 30 days

| Week | Do |
|---|---|
| 1 | Read the employment contract. Install the new build; send a screenshot of *Speed on this phone*. Apply to Cloudflare for Startups |
| 1-2 | Write and send the Emergent Ventures India application. WTFund too if your age fits |
| 2 | Open the Play developer account; upload the closed test (M08) |
| 2-4 | 12+ students using it for 14 days. Fix what they hit; nothing else |
| 3-4 | Write Horizon's exam (section 11, step 1): 30 questions and the answers you would accept. I build the checker; you read the blind half |
| 4 | Put the tester numbers into the investor note. Decide on the company only if money that needs one is on the table |

## 9. Saekhi Horizon: what it must do, and what it must never do

Horizon is the part that needs a model (`dec-horizon`). The rule that keeps
it cheap and keeps it honest is already the project's rule: **the core
decides, the model words** (`dec-core-decides-ai-words`). A job goes to
Horizon only when it needs words a rule cannot write.

| Job | Who decides | Who words it | Where it stands |
|---|---|---|---|
| Explain a concept more deeply, or *another way* | The core picks the concept and what the reader already knows | Horizon | Built, behind the reader's own key or Horizon |
| Answer a question from the reader's own things | The core's search picks the passages and cites them | Horizon, from those passages only | Built (ADR-0129, ADR-0143) |
| Say the core's notice in the reader's chosen voice | The core wrote the sentence and it is true without Horizon | Horizon | The core has the job; **the app does not ask for it yet**. The cheapest job there is |
| Draft review cards from a note | The reader keeps or drops each one | Horizon | Built; nothing is written without a tap |
| Mark a free-recall attempt | The core schedules from the mark | Horizon | The core has the job; **the app does not ask for it yet**. Needs the exam in section 11 before students rely on it |
| Turn a kept page into a short note | The reader keeps or edits the note | Horizon | Built |
| Ask for what it needs (today's plan, the week, what is due, a search) and get only that | The core answers each request and shows a receipt | Horizon | **Not built** - plan step M57, waiting on your answer to `q-horizon-shape` |
| Draft a plan or rules the core then runs for weeks | The core checks it; the reader installs it with a tap | Horizon | **Not built** - plan step M58 |

**What Horizon must never do**, whatever model is behind it:

- **Decide a time, a date, a grade or what is due.** Those come from the
  log through the core, and are the same on every phone and offline.
- **Write anything by itself.** What it returns is a proposal; the reader's
  tap writes it (ADR-0030).
- **Be needed.** With Horizon off, or down, or past its daily limit, the
  day still gets planned and every reminder still rings. That is also what
  makes it safe to run on a free tier that can simply stop.
- **Keep what was asked.** The relay holds two counters per phone per day
  and the reports readers chose to send. No questions, no answers, no logs.

**The exam it has to pass** is short enough to say: stays inside what it
was given (no date, number or name that is not in the brief); says so when
it does not know; reads like the voice the reader chose; and fits a phone
screen. Section 11 turns that into a test a machine can run.

## 10. Hosting: free, then five dollars, then a server of your own

### What is free today, and where it stops

Everything Saekhi runs is on Cloudflare's free plan. The limits that
matter, from Cloudflare's own pages:

| Thing | Free plan | What hits it first |
|---|---|---|
| Worker requests (all three servers together, and the sites' functions) | 100,000 a day | Nothing soon |
| Requests for the sites' and the content's static files | Free and unlimited | Nothing |
| Workers AI | 10,000 neurons a day | **Horizon, at roughly 150 to 250 answers a day.** Past it requests fail; they do not bill |
| KV writes (Horizon's counters) | **1,000 a day**, and one a second to the same key | **Horizon, at about 500 answers a day** - it writes two counters per answer |
| D1 (the waitlist) | 5 million rows read, 100,000 written a day | Nothing soon. Since 1 Sep 2026 queries fail past the limit instead of slowing |

So on the free plan Horizon serves a closed test of a few dozen students
comfortably and stops, safely, around 150 to 250 answers a day. I found the
KV limit while writing this and fixed what it would have done: the relay
used to crash when the store refused a write; it now answers *"Saekhi
Horizon cannot take more right now"* and asks nothing of the model
(`horizon/src/relay.mjs`, check 6 in `horizon/test/relay.mjs`).

### The first money to spend: US$5 a month

**Workers Paid, a minimum of US$5 a month**, when the test passes about 150
answers a day - not before. It lifts all three limits at once: 10 million
requests a month, 1 million KV writes a month, and Workers AI past the free
neurons at US$0.011 per 1,000.

What an answer then costs on the built default, Mistral Small 3.1 (US$0.351
per million tokens in, US$0.555 out): a brief of about 800 tokens and an
answer of about 300 is roughly **US$0.45 per 1,000 answers**. A student
asking five things a day costs about seven US cents a month. ~~Cloudflare for
Startups' credits (section 4) would cover that for a long time.~~ **Since 1 Dec
2026 they do not:** "Workers AI is not covered by credits" for new applicants
(checked 11 Dec 2026). With a fuller brief (1,500 tokens in, 400 out), an
answer costs $0.75 per 1,000 on Mistral Small 3.1 and $0.27 on Gemma 4 26B,
which is about ₹4 a month for a student asking five things a day on Gemma 4
(`docs/memory/research/2026-12-11-own-server-and-more.md`).

### Tips that keep the bill small without making Horizon worse

- **Keep the two ceilings.** Thirty answers per phone per day and a ceiling
  for the whole relay are built (`DAILY_PER_INSTALL`, `DAILY_TOTAL`). They
  are what stands between a bug, or one abusive phone, and a bill.
- **Short briefs.** Tokens in are most of the cost. The core builds the
  brief, so it sends only what the question needs - never the whole day.
- **Remember answers on the phone, not on a server.** The app already keeps
  an answer it was given and does not ask twice. Cloudflare's AI Gateway
  offers caching for free too, but **I would not use it**: a cache on a
  server is a store of what students asked, and Horizon's promise is that
  there is none. The same goes for the gateway's request logs.
- **One model per kind of job, later.** Saying a sentence in a warmer voice
  does not need the model that explains calculus. A small model for the
  cosmetic jobs and the larger one for explaining would cut the bill
  further. Not built: the relay uses one model for everything today.
- **Do not chase free API tiers for students' questions.** Free tiers
  change, rate-limit, and some keep or train on what is sent. xAI's free
  credits needed exactly that (`q-horizon-model`). If a free tier is used
  at all, read its data terms first, and use it for our own tests only.
- **Do not self-host yet.** A rented GPU is about US$575 to 720 a month
  whether or not anyone asks anything; per-answer pricing beats it until
  about 25,000 answers a day (`docs/plans/2026-11-04-horizon-models.md`,
  step 3). When that day comes it is one line of configuration.

### One legal thing to know before students' data touches a server

India's Digital Personal Data Protection Rules were notified on 14 Nov
2025, with the main duties taking effect 18 months later (about May 2027).
Reported from a news summary, not the Rules' text, which I could not open:
**anyone under 18 counts as a child**; processing a child's data needs a
parent's verifiable consent; and tracking or behavioural monitoring of
children is barred outside narrow exemptions. Most college students are 18
or over, but a first-year can be 17.

Saekhi starts well here by design - no account, everything on the phone,
Horizon off until chosen and keeping nothing. But **sign-in, sync and
Horizon are exactly where this law applies**, so before any of the three
goes to real students, ask a lawyer one question: *what must we do for a
17-year-old?* This is not legal advice; it is the question to bring.

## 11. Training: the cheapest road to a model of Saekhi's own

"Our own AI" does not start with training. It starts with a test, and most
of the gain comes before any GPU is rented. In this order, each step only
if the one before was not enough:

**1. Write the exam first (free, one evening).** Thirty to a hundred briefs
exactly as the core sends them, each with the answer you would accept. The
core can generate the briefs: `crates/ffi/examples/year.rs` already writes
a heavy student's year, so no real student's data is needed. Half of the
marking can be done by a machine, with no model at all:

- every date, time and number in the answer appears in the brief;
- the answer is under the length a phone shows;
- it never promises what the app cannot do (*"I'll remind you"*);
- asked something outside the brief, it says it does not know.

The other half - is it right, is it clear, is it kind - you read blind.
**This is the next thing I would build for Horizon**, before the tools
loop: without it, every choice of model is a belief.

**2. Fix the brief before the model (free).** Most wrong answers from a
good open model are a brief that left something out or asked loosely. Two
or three worked examples inside the brief often do what people fine-tune
for.

**3. Pick the smallest model that passes (cents).** Run the exam through
three or four models on Workers AI. The cheapest one within a point or two
of the best wins, and switching is one line.

**4. Fine-tune only for what the exam shows a brief cannot fix.** In
practice that means *voice* (the formal butler, the warm sibling, the firm
coach of `dec-voice-choice`), *staying inside the brief*, and *Hinglish*.
Never for facts or decisions - those arrive in the brief from the core.

- **How:** a LoRA adapter on a small open model. An adapter is a small file
  that changes how a model speaks without retraining it.
- **Where, for free:** Kaggle's notebooks (commonly reported as about 30
  GPU-hours a week; Kaggle does not publish the number) or Colab's free
  tier, with Unsloth's free notebooks. Unsloth's guide puts a LoRA on the
  smallest Gemma 4 at 8 to 10 GB of GPU memory, which fits both.
- **Where to serve it, for free:** Cloudflare Workers AI takes an adapter
  you trained elsewhere (`npx wrangler ai finetune create`). It is in open
  beta and free during the beta. Limits: rank 8 (up to 32), a file under
  300 MB, 100 adapters per account, and only on the base models Cloudflare
  lists for it. **Choose the base model from that list before training** -
  an adapter only fits the exact model it was trained on, and Cloudflare
  does the serving, not the training. Its changelog warns the feature may
  change, so keep the training notebook; it is what makes the adapter
  reproducible anywhere else.
- **How many examples:** I could not find a number from a primary source.
  My judgement, not a fact: start with a few hundred good ones per job,
  hold back a tenth to test with, and add more only where the exam still
  fails. A few hundred careful examples beat ten thousand careless ones.

**5. Where the examples come from - and the one place they must not.**

| Source | Allowed? |
|---|---|
| Briefs the core generates from a made-up student's year | Yes, unlimited, free |
| Our own phones | Yes |
| Answers from a stronger open model, used to teach a smaller one | Yes, with an open-licence teacher (Apache 2.0 or similar). Many paid APIs' terms restrict training on their answers - read them before using one as the teacher |
| Reports readers chose to send | Only if the report screen says so first, in words. Today it does not, so today: no |
| A student's notes, questions or day | **No**, until there is a consent of its own in the log and an ADR (AGENTS.md rule 4) - and, under the law above, a stated purpose |

**6. On the phone, later.** The phone's own model where it has one (Gemini
Nano) is a layer you decided on (`dec-ai-layers`) and is **not built yet**.
A model Saekhi ships itself is
a large download - Google's smallest Gemma 4 is listed at about 2.6 GB -
so it is a choice a reader makes on Wi-Fi, never the default, and not
before it has been tried on the phones students carry.

**What not to do:** train a model from nothing (millions of dollars and a
research team), or fine-tune before the exam exists (you would not know if
it helped).

## What I could not confirm

- Emergent Ventures India's grant size.
- WTFund's next cohort dates and current terms.
- Whether the Seed Fund was extended to 2028 (one low-authority source).
- Exact dates of MeitY's next GENESIS call.
- Play's US$25 fee (from guides, not Google's page) and the Workers free
  plan's request and database limits (the search returned only third-party
  pages for those).
- Antler's current stipend; gradCapital's current cheque size.
- Anything about your state's schemes, because I do not know your state.
- The DPDP Rules' own text: the government pages refused the request, so
  the dates and the under-18 rule above are from one news report.
- Kaggle's weekly GPU hours (not in Kaggle's documentation) and Colab's
  current free limits.
- Which base models Workers AI serves adapters for today: the page links to
  a filtered catalogue and names only older models in its examples.
- How much memory Gemma 4 needs on a phone (no official figure found).
- Whether any free API tier's terms are safe for students' questions - I
  did not find one I could confirm, which is why the advice is not to.
- How many examples a fine-tune needs (no primary source; my judgement is
  marked as such).

## Sources

Government: [Startup India Seed Fund portal](https://seedfund.startupindia.gov.in/) ·
[SISFS status, Oct 2026](https://growthora.co.in/blog/sisfs-seed-fund-scheme-2026) ·
[DPIIT recognition page](https://www.startupindia.gov.in/content/sih/en/startupgov/startup_recognition_page.html) ·
[GENESIS EIR 3.0 guide](https://entrepreneurloop.com/genesis-eir-program-cohort-3-apply/) ·
[GENESIS EIR 3.0 listing](https://www.startupgrantsindia.com/genesis-eir-3-0-msh) ·
[NIDHI-EIR eligibility, IIT Kanpur](https://iitk.ac.in/invent/NIDHI-EIR-Eligibility.html) ·
[NIDHI-PRAYAS guide](https://casrai.org/guides/nidhi-prayas-prototype-grant-eligibility-application) ·
[IndiaAI compute guide](https://www.careerindia.com/news/indiaai-compute-gpu-slots-2026-apply-subsidised-access-pricing-guide-011-64797.html)

Grants and investors: [Emergent Ventures India, 20th cohort](https://marginalrevolution.com/marginalrevolution/2026/10/emergent-ventures-india-20th-cohort.html) ·
[WTFund launch, Business Standard](https://www.business-standard.com/finance/personal-finance/wtfund-nikhil-kamath-launches-rs-20-lakh-grant-for-young-entrepreneurs-124041500338_1.html) ·
[WTFund third cohort](https://www.bwdisrupt.com/article/nikhil-kamaths-wtfund-opens-application-for-third-cohort-to-back-founders-under-2-558200) ·
[gradCapital fund, Business Standard](https://www.business-standard.com/amp/finance/investment/vc-firm-gradcapital-launches-6-million-fund-for-students-startups-123090100253_1.html) ·
[Antler India](https://www.antler.co/india)

Credits and platforms: [AWS Activate, applying](https://aws.amazon.com/aws-startups/learn/applying-for-aws-activate-credits-a-step-by-step-guide/) ·
[Google for Startups Cloud, pre-funded](https://cloud.google.com/startup/pre-funded?hl=en) ·
[Google for Startups Cloud FAQ](https://cloud.google.com/startup/faq) ·
[Microsoft for Startups guide](https://guptadeepak.com/startup-offers/guides/microsoft-for-startups) ·
[Cloudflare for Startups tiers](https://creditforstartups.com/resources/cloudflare-startup-credits) ·
[Workers AI pricing](https://developers.cloudflare.com/workers-ai/platform/pricing/) ·
[Play's 12-tester rule explained](https://ontest.app/blog/google-play-12-testers-14-days-requirement-explained)

Hosting and training (sections 9 to 11): [Workers limits](https://developers.cloudflare.com/workers/platform/limits/) ·
[Workers pricing](https://developers.cloudflare.com/workers/platform/pricing/) ·
[KV limits](https://developers.cloudflare.com/kv/platform/limits/) ·
[D1 limits](https://developers.cloudflare.com/d1/platform/limits/) ·
[D1 free-tier enforcement, 1 Sep 2026](https://developers.cloudflare.com/changelog/post/2026-09-01-d1-free-tier-limit-enforcement/) ·
[Mistral Small 3.1 on Workers AI](https://developers.cloudflare.com/workers-ai/models/mistral-small-3.1-24b-instruct/) ·
[LoRA adapters on Workers AI](https://developers.cloudflare.com/workers-ai/features/fine-tunes/loras/) ·
[AI Gateway pricing](https://developers.cloudflare.com/ai-gateway/reference/pricing/) ·
[Unsloth: Gemma 4 fine-tuning](https://unsloth.ai/docs/models/gemma-4/train) ·
[Unsloth notebooks](https://unsloth.ai/docs/get-started/unsloth-notebooks) ·
[Free cloud GPUs in 2026](https://gpuperhour.com/blog/free-cloud-gpus-and-credits) ·
[LiteRT-LM overview](https://ai.google.dev/edge/litert-lm/overview) ·
[DPDP Rules notified, Biometric Update, 17 Nov 2025](https://www.biometricupdate.com/202511/india-notifies-its-sweeping-digital-personal-data-protection-rules)

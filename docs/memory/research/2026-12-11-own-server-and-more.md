# When Saekhi needs a server of its own, which one, and what else to take from other apps (researched 11 Dec 2026)

The owner asked on 11 Dec 2026: *"Well what else from duet can be added or
other apps and when we will be able to host an small model that can server any
student...and what type of server we'd need for that .... Guide me through each
and everything"*.

Two research passes, run the same day. Each number below comes from a page that
was opened, with its date. The four numbers the advice rests on were checked a
second time by hand that day: the Workers AI prices for Mistral Small 3.1 and
Gemma 4 26B, Cloudflare for Startups' Workers AI line, Red Hat's L40S and H100
throughput, and IndiaAI's eligibility rules. Anything marked UNCONFIRMED was
not found on a primary page.

An **answer** here means about 1,500 tokens in (the brief) and 400 out. The 4
Nov plan used 800 in and 300 out, so its per-answer costs were lower.

## 1. The answer in one paragraph

Three different things are called "a small model that serves any student":

- **On the phone.** FunctionGemma 270M is built. It is 289 MB and turns a
  sentence into Saekhi's own calls (ADR-0180). It serves every student free,
  offline, with no server. It is waiting on one thing: its file on Cloudflare
  R2, which needs the owner's Cloudflare account (`q-hosts-live`).
- **For explanations.** Horizon is built and runs on Workers AI. It needs no
  server of Saekhi's own; we pay per answer. It is waiting on the same token.
- **Saekhi's own GPU.** One rented GPU becomes cheaper than paying per answer
  only at about **25,000 answers a day** (on Mistral Small 3.1). If the blind
  test picks Gemma 4 26B, that point moves to about **70,000 a day**. At five
  answers per student per day, that is roughly 5,000 to 14,000 students asking
  every day. The one reason to rent sooner is a school or a parent who needs
  answers that never leave Saekhi's server.

## 2. Workers AI today

Source: [CF-P], page dated 9 Dec 2026, checked by hand on 11 Dec.

The free allowance is 10,000 neurons a day, on both the Free and the Paid
plan. Past that, it costs $0.011 per 1,000 neurons, and only on Workers Paid
($5 a month minimum).

| Model | $ per million tokens, in / out | $ per 1,000 answers | Answers a day, free |
|---|---|---|---|
| Mistral Small 3.1 24B (the built default, ADR-0149) | 0.351 / 0.555 | **0.75** | about 147 |
| Gemma 4 26B A4B (Apache-2.0) | 0.100 / 0.300 | **0.27** | about 407 |
| gpt-oss-20b | 0.20 / 0.30 | 0.42, plus its reasoning tokens | about 262 |
| Llama 3.1 8B fp8-fast | 0.045 / 0.384 | 0.22 | about 497 |

- **Function calling** is marked on the Mistral, Gemma 4 and gpt-oss pages
  [CF-M].
- **Cloudflare retires models.** Gemma 3 12B went on 30 May 2026, and
  Qwen3-30B-A3B and Llama 3.2 1B/3B on 20 Nov 2026 [CF-C]. Mistral Small 3.1
  and Gemma 4 26B are still served. The relay switches model with one line, so
  a retirement costs a push, not a rebuild.
- **Serving our own adapter (LoRA) is still free in beta** [CF-L]. But of the
  base models it accepts, only `mistral-7b-instruct-v0.2-lora` is left after
  the 20 Nov retirements. A fine-tune of a good base model would need our own
  GPU, or another host.
- **The KV free limit** (1,000 writes a day, two per answer) stops Horizon at
  about 500 answers a day on the Free plan
  (`2026-11-10-building-without-funds.md` §10). Below Gemma 4's free neurons,
  that limit binds first.

**Per student:** five answers a day for a month is 150 answers, about $0.11 on
Mistral Small 3.1 and about $0.04 (about ₹4) on Gemma 4 26B. At Horizon's
ceiling of 1,000 answers a day (ADR-0187), the worst month is about $19 plus $5
on Mistral, or about $5 plus $5 on Gemma 4.

## 3. Renting a GPU: dollars per hour, on demand

| Provider | L4 24 GB | L40S 48 GB | A100 80 GB | H100 80 GB |
|---|---|---|---|---|
| RunPod Community [RP] | 0.44 | 0.79 | 1.19 | 1.99 PCIe |
| RunPod Secure [RP] | 0.69 | 1.09 | 2.09 | 2.89 PCIe |
| RunPod Serverless, billed by the second [RP] | 0.75 | 1.89 | 2.99 | 5.89 |
| Modal, billed by the second [MO] | 0.74 | 1.99 | 2.69 | 4.29 |
| E2E Networks, India, before GST [E2E] | ₹49 (0.53) | ₹102 (1.10) | ₹189 (2.05) | ₹379 (4.10) |
| Yotta Shakti, India [YO] | not listed | ₹302 (3.27) | not listed | ₹596 (6.45) |
| AWS Mumbai [AWS] | 0.97 (g6) | 2.24 (g6e) | not listed | about 8.26 (p5 ÷ 8) |
| IndiaAI portal, before subsidy [IAI] | ₹44.86 | ₹67.5 | ₹135.9 | ₹153 |

- RunPod has an India region, AP-IN-1, with Secure-Cloud H100s [RPIN]. Its
  prices there are UNCONFIRMED.
- **IndiaAI subsidises up to 40%, but Saekhi does not qualify yet.** Startups
  need DPIIT recognition, AI/ML experience, and annual revenue of ₹50 lakh or
  funding of ₹1 crore (checked by hand on 11 Dec on compute.indiaai.gov.in).
- RunPod Community machines belong to third parties. A school that needs its
  data kept in India means E2E, or RunPod's India region once its prices are
  known.

## 4. How many students one GPU serves

- **Measured** [RH], dated 31 Oct 2025, checked by hand on 11 Dec. vLLM
  0.10.0, Llama 3.1 8B at FP8, MLPerf v5.1 server mode:
  - **L40S: 1,207 output tokens a second.**
  - **H100 SXM: 5,103.**
- **The L4 is ESTIMATED** at about 420 tokens a second, the L40S figure scaled
  by memory bandwidth (300 against 864 GB/s [NV]).
- **The 14B row is ESTIMATED** at about half the 8B throughput.
- **The 3× evening peak is an assumption.**

| GPU | 8B model, answers a day at a 3× peak | Students at 5 a day | 14B model, answers a day (estimate) | Students |
|---|---|---|---|---|
| L4 | about 30,000 | about 6,000 | about 17,000 | about 3,400 |
| L40S | about 87,000 | about 17,000 | about 50,000 | about 10,000 |
| H100 | about 370,000 | about 74,000 | not estimated | |

**Break-even** (answers a day) = the GPU's cost per day ÷ the Workers AI cost
per answer, plus the free answers. The first two rows are 24/7 rentals.

| GPU, 24/7 | $ a day | Break-even against Mistral Small 3.1 | Break-even against Gemma 4 26B |
|---|---|---|---|
| RunPod L4 Community | 10.56 | about 14,300 | about 39,500 |
| RunPod L40S Community | 18.96 | **about 25,500** | **about 70,600** |
| E2E L40S (India) | 26.50 | about 35,600 | about 98,600 |
| RunPod H100 PCIe Community | 47.76 | about 64,000 | about 177,000 |

Against Mistral Small 3.1, the L4 and the L40S both carry their break-even
load at the evening peak. Against Gemma 4 26B, only the L40S running an 8B
model does (87,000 a day against 70,600); a 14B model on it does not (about
50,000). The L4's estimated peak (about 17,000 to 30,000) is below its
break-even against Gemma 4, so if Gemma 4 passes the blind test, an L4 never
pays for itself on cost alone. It is the school server, not the cost-saving
one.

**A server kept only so data stays with us:** about ₹35,000 a month for an
E2E L4, or about ₹73,000 for an E2E L40S, before GST.

## 5. On the phone

Sources: [MLK], [LRT], [FG].

- **Gemini Nano is open to other apps** through ML Kit's Prompt API, but:
  - only while the app is on screen, under a battery quota per app;
  - function calling is marked experimental;
  - the phones listed are mostly flagships and gaming phones (POCO X7/X8 Pro,
    vivo T4 Ultra, realme GT 7), with no Galaxy A or M phone;
  - Hindi is not mentioned.
  - So it is not a model "for any student".
- **FunctionGemma 270M:**
  - 289 MB, 154 tokens a second on LiteRT-LM;
  - still the December 2025 release;
  - under the **Gemma terms**, not Apache-2.0, so hosting our fine-tune means
    passing Google's terms on with it.
- **Gemma 4 E2B** is 2.6 GB, with peak memory of 0.6 to 3.5 GB depending on the
  phone. That is too big to download for every student.
- **Indian phones:** no source gives the share that can run a 1-4B model.
  Proxies: 22% of 2025 shipments cost ₹30,000 or more [CP], and about 14.6% of
  Q3 2026 shipments cost over $600 [IDC].

## 6. What changed since 4 Nov 2026

The plans were updated in the same commit as this note.

1. **Cloudflare for Startups no longer covers Workers AI for new applicants.**
   The page says: "Effective Dec 1 and for all incoming startups: Workers AI is
   not covered by credits" (checked by hand on 11 Dec). Horizon's answers are
   paid in cash, not credits. The credits still cover Workers, R2 and the rest.
2. **Gemma 4 26B costs 36% of Mistral Small 3.1 per answer** on Workers AI. It
   was already named in the 4 Nov plan's blind test (step 2). If it passes,
   it becomes the default by one line in `horizon/wrangler.jsonc` and a new
   ADR.
3. **Mistral Small 4 does not fit one 80 GB H100 at 8-bit.** Its weights are
   about 119 GB [MS4]; it needs two H100s or one H200. The 4 Nov plan said one
   H100.
4. **Ministral 3 14B lists no Hindi** among its languages [M14]. **Sarvam-30B**
   (Apache-2.0, 22 Indian languages, 2.4B active [SV]) is the Hindi-first
   candidate for the blind test. It is not on Workers AI, so testing it means
   Sarvam's own API or a few hours on a rented GPU.
5. **RunPod's Secure L40S is $1.09 an hour**, above the $0.79-0.99 the 4 Nov
   plan quoted. The $0.79 figure is the Community price.
6. **Several Apache-2.0 models were released after June 2026**, by the
   researcher's reading of their model cards [GR][Q38][Q4][MG]. None is on
   Workers AI's list and none was tested. They matter only when self-hosting,
   and the blind test decides then.

## 7. Features from Claude Duet and other apps

What was already taken from Duet is in `2026-12-11-claude-duet.md`. Duet also:

- **Catches clashes.** It moved a call that sat right before a flight.
- Gives each work stream its own channel.
- Runs scheduled tasks without asking.
- Buys through Link (US only).

Only the clash is worth taking. The rest is either one Ask chat (decided),
asks-before-acting (ADR-0184), or out of reach (`dec-out-of-reach`).

### Not built or decided in Saekhi, ranked

None of the first nine needs a model or a server.

| # | Feature | Where it comes from | What it is | Size |
|---|---|---|---|---|
| 1 | **Repeating tasks and reminders** | Google Tasks, Todoist ("every 2, 15"; "every! 28 days" counts from when it was done) | Rent, mess fee, a 28-day recharge, EMIs, birthdays. `TaskSet` has no repeat field (checked in `crates/core/src/op.rs`), so this needs an ADR and a schema change | M |
| 2 | **A mistakes log tied to concepts** | Duolingo's "Mistakes" practice; the error log every GMAT/CAT/GRE student keeps | A wrong mock question (shared or typed) gets a reason (concept, careless, time). Its concept is marked blocked and comes back in review. Never a score trend (the plan refuses predicted scores) | M |
| 3 | **A clash caught** | Claude Duet | A busy calendar hour over a class, lab or exam becomes one *Needs you* line with the attendance standing ("1 miss to spare"). Start and end only, no titles | S |
| 4 | **Easy days for reviews** | Anki 24.11 (Easy Days, load balancing) | Reviews avoid the days the reader keeps free and spread over a small range. Seeded by card id so replay stays deterministic. FSRS here has no fuzz today | S |
| 5 | **Send my free times** | Notion Calendar, Reclaim scheduling links | The week's free stretches as text, sent with the share sheet. Group projects, viva slots, 1:1s. No booking server | S |
| 6 | **Breathing room after a long stretch** | Reclaim Buffers | 10-15 minutes kept after back-to-back classes before study is placed | S |
| 7 | **Steps inside a task** | Google Tasks subtasks, Tiimo, goblin.tools | The reader types 3-5 steps; Today shows the next one. A model drafting the steps comes later | M |
| 8 | **Answers on a schedule** | Gemini scheduled actions, ChatGPT Tasks | "Every Friday 6 pm: what's due next week?", answered by the core. Build with `dec-duet-four` item 4 | M |
| 9 | **Picture cards with parts hidden** | Anki image occlusion | Boxes over a diagram become cards: anatomy, circuits, maps, data-interpretation charts. Needs an ADR | M |
| 10 | **"Ask me, don't tell me"** | ChatGPT study mode, NotebookLM, Khanmigo (US only) | Hints and questions before the answer. **Needs a model** (Horizon); the core decides, the model only words | M |
| 11 | **Snap a problem, get the steps** | Photomath, Lens | **Needs a model.** Better handed to Lens, keeping the problem in #2 | L |

### Catching from every notification (corrected 11 Dec, the same day)

**Ranked or summarised notifications from every app** (Apple) was first listed
here as refused because it reaches past ADR-0182, which reads only messages and
only during busy stretches. That was wrong:

- **It is already plan step M30**, the opt-in notification catch. Its ADR,
  ADR-0134, has not been written.
- **The owner said the same day:** "Well we can change consent anyday so don't
  worry about that we are in developing phase we better serve the best"
  (`dec-consent-not-walls`).

So it is a candidate, recommended first: catch dates, changes and notices from
every app's notifications after one yes.

- **It runs on the phone.** The core's rules find the dates and the words
  "cancelled", "postponed" and "submit by". Hundreds of notifications a day
  per student would use up Horizon's 1,000-a-day cap in minutes.
- **A message never makes Saekhi send anything to anyone.**

### Refused

- **Guilt mechanics**: Opal's "no way out" and Forest's dying tree. They break
  the taste rule.

### Overlap: what those apps have that Saekhi has or has decided

- Morning brief: feat-ward.
- Flexible habits and auto-scheduling: m50, adr-0172.
- Deadline risk: m52, m36.
- Workload and shutdown: m36, dec-evening.
- Focus blocks: m24.
- Shared text to reminders: adr-0151.
- Memory you can see and remove: dec-duet-four.
- Brain dump to tasks: adr-0116.
- Flashcards from your own notes: m14.
- FSRS: adr-0008.
- Attendance and bunks: m51.
- Place reminders: dec-place-reminders.
- Groups: dec-groups-three-uses.
- Widgets: dec-widgets-all-eight.
- Asks before acting: adr-0184.
- Semester revision: feat-course-revision.

### UNCONFIRMED

- Gemini's spoken daily brief (teardowns only).
- Bunk Manager's Play page.
- Structured's energy monitor.
- Opal's pause screen.
- Lens homework help (the 2023 post was not opened).
- Lambda's L4, L40S and A100 prices.
- RunPod's India prices.
- Google Cloud's L4 price in Mumbai.
- Hindi quality of every model.

## Sources

- [CF-P] developers.cloudflare.com/workers-ai/platform/pricing/ (9 Dec 2026)
- [CF-C] developers.cloudflare.com/changelog/product/workers-ai/ (to 9 Dec 2026)
- [CF-M] developers.cloudflare.com/workers-ai/models/ (undated)
- [CF-L] developers.cloudflare.com/workers-ai/features/fine-tunes/loras/ (8 Dec 2026)
- [CF-S] cloudflare.com/forstartups/ (undated; read 11 Dec 2026)
- [RP] runpod.io/pricing (3 Dec 2026)
- [RPIN] runpod.io/blog/new-runpod-datacenter-now-live-ap-in-1 (20 Apr 2026)
- [MO] modal.com/pricing
- [E2E] e2enetworks.com/pricing
- [YO] shakticloud.ai/pricing
- [AWS] the AWS price list for ap-south-1 (effective 1 Dec 2026)
- [IAI] compute.indiaai.gov.in and its price calculator (14 Nov 2026)
- [RH] redhat.com/en/blog/efficient-and-reproducible-llm-inference-red-hat-mlperf-inference-v51-results (31 Oct 2025)
- [NV] nvidia.com/en-us/data-center/l4/ and nvidia.com/en-us/data-center/l40s/
- Hugging Face model cards:
  - [MS4] mistralai/Mistral-Small-4-119B-2603
  - [M14] mistralai/Ministral-3-14B-Instruct-2512
  - [SV] sarvamai/sarvam-30b
  - [FG] google/functiongemma-270m-it
  - [Q38] Qwen/Qwen3.8-27B
  - [Q4] Qwen/Qwen4-35B-A3B
- [GR] gemma.ai/models/releases/
- [MG] Meta's Muse Glimmer post (10 Aug 2026)
- [MLK] developers.google.com/ml-kit/genai
- [LRT] developers.google.com/edge/litert-lm/overview
- [CP] gsmarena.com, Counterpoint on India's 2025 premium share (2 Feb 2026)
- [IDC] idc.com, India smartphone shipments Q3 2026 (17 Nov 2026)
- Features, all read 11 Dec 2026:
  - claude.com/product/claude-duet
  - support.google.com/tasks/answer/12132599
  - todoist.com/help/articles/introduction-to-recurring-dates
  - blog.duolingo.com/guide-to-duolingo-practice-hub
  - docs.ankiweb.net/deck-options.html
  - docs.ankiweb.net/editing.html
  - notion.com/product/calendar
  - help.reclaim.ai/en/articles/12304529
  - support.google.com/gemini/answer/16316416
  - help.openai.com/en/articles/10291617
  - openai.com/index/chatgpt-study-mode
  - developer.android.com/develop/ui/views/notifications/live-update

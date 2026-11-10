# Building and delivering Saekhi with no funds

Written 10 Nov 2026, for Abhishek, who asked: *"create an guide so at this
stage when we don't have enough funds we can still develop and deliver at
best with using all the resources, rust, goverment schemes and all other
things dive into it too"*.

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
| **Cloudflare for Startups** | US$10,000 in credits on the self-funded tier; valid one year | A live website (you have one) and a first-time application. AI Gateway is not covered at the moment |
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
| 4 | Put the tester numbers into the investor note. Decide on the company only if money that needs one is on the table |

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

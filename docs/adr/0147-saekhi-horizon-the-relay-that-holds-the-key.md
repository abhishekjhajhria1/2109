# ADR-0147: Saekhi Horizon, first: the relay that holds the key

- **Status:** Accepted - 3 Nov 2026. Built the same day: the relay
  (`horizon/`), Horizon as a choice on the phone, and *Report this answer*.
  Not deployed: the owner's Cloudflare login and Anthropic key are needed.
  **§1 superseded in part by [ADR-0149](0149-horizon-answers-from-any-model-open-models-first.md)**
  (4 Nov 2026): Claude is one provider of four, and the default is Mistral
  on Cloudflare.
- **Date:** 2026-11-03
- **Deciders:** the owner (*"once the apk side is done guide me setting up
  saekhi horizon and testing it"*, 3 Nov 2026; the name and its rules in
  `dec-horizon`), with Claude
- **Builds on:** [ADR-0070](0070-your-own-key-and-the-core-never-holds-it.md) (the reader's own
  key: the core builds the request, the phone adds one header),
  [ADR-0030](0030-the-rails-a-brief-out-and-a-proposal-back.md) (a brief out,
  never the notes), [ADR-0143](0143-the-owners-answers-ask-scan-week.md)
  (Ask, worded by an AI from cited passages)

## Context

Until now every AI answer in Saekhi came from a key the reader brought.
Horizon is Saekhi's own (`dec-horizon`), off until the reader turns it on,
and the owner wants to set it up and test it. Two of its questions are still
the owner's: how Horizon gets what it needs (`q-horizon-shape`: tools the
phone answers, or the fixed brief) and where a report of an answer goes
(`q-ai-report-host`). Google Play also requires an in-app way to report
AI-generated content for apps that generate it.

## Options considered

| Option | For | Against |
|---|---|---|
| Ship Saekhi's key in the APK | Nothing to deploy | Anyone can unzip an APK; the key would be everyone's |
| **A relay on Cloudflare that holds the key** | The key never leaves the server; the relay counts use and can stop it | One more Worker to deploy, and it costs money per answer |
| Google sign-in before the first answer (M56 as planned) | Abuse is tied to an account | Needs sign-in built (M43) and the owner's OAuth setup; nothing to test this week |
| **An anonymous install id per phone, with a daily ceiling per id and for the whole relay** | Testable now; caps the bill; no account and nothing personal | A determined person can mint ids; the whole-relay ceiling is what holds the bill until sign-in |
| Build the tools loop now (`q-horizon-shape`) | The richer Horizon | The owner has not chosen it; the fixed brief is what the core already builds |

## Decision

1. **The relay** (`horizon/`, a Cloudflare Worker) takes the Anthropic
   request the core already builds for the own-key path, keeps only its system
   text and plain-text messages, and calls Claude with Saekhi's key through the
   Anthropic SDK: the model and effort are the deployment's (`claude-opus-5-5`
   at `low` by default, changeable without a new APK), `fallbacks: "default"`
   re-runs a safety decline on Anthropic's recommended model, and only the
   answer's text goes back, in the shape the core's reader expects.
2. **What stands in for a key is an install id** (`hz_` + 128 random bits,
   minted on the phone and kept in its keyring). The relay counts answers per
   id per UTC day (30 by default) and for the whole relay (3,000), and says
   so plainly when either is reached.
3. **It stores nothing it was asked or answered.** Its KV holds day counters
   and reports, and Worker logs are off.
4. **On the phone, Horizon is a choice beside "your own key"**, offered only
   when the build names a relay (`BRAIN_HORIZON_URL`). Choosing it is one tap;
   every AI answer then says it came from Saekhi Horizon.
5. **Report this answer** (M06) sits under every AI answer when the build has
   a relay: a reason (wrong, harmful, offensive, something else) and the
   answer go to the relay, kept 90 days, **without the install id**. This is a
   recommended answer to `q-ai-report-host`, not the owner's decision; it
   moves with one line if they choose another place.
6. **The fixed brief, not the tools loop.** Horizon answers exactly what the
   own-key path asks today. `q-horizon-shape` stays open, and M57 waits on it.

## Consequences

- The owner deploys it once (`docs/runbooks/set-up-horizon.md`): a KV
  namespace, the Anthropic key as a secret, `npx wrangler deploy`. Until then
  an APK built with the default address offers Horizon and says it could not
  be reached; everything else works.
- Answers cost Saekhi money. At `claude-opus-5-5` an explanation is roughly
  1-2k tokens in and a few hundred out, a cent or two each; the ceilings bound
  a day. `HORIZON_MODEL=claude-haiku-5-5` is a large saving the owner can
  choose.
- No sign-in, so the per-install ceiling can be dodged by reinstalling; the
  whole-relay ceiling is the real guard until M43.
- `tools/build-apk.cjs` now builds the release APK with the content and
  Horizon addresses every time: an APK built without `BRAIN_CONTENT_URL`
  showed one roadmap of 83 (found 3 Nov 2026).
- Tests: `horizon/test/relay.mjs` (11 checks, in CI), run once in Wrangler's
  local runtime against the real Worker; no call has reached Claude yet.

## Revisit when

- The owner answers `q-horizon-shape` (M57) or `q-ai-report-host`.
- Sign-in exists (M43): tie the ceiling to the account.
- The bill or the reports say the model, effort or ceilings are wrong.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

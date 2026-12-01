# Set up Saekhi Horizon

> **Since ADR-0148 the easy way is [`switch-on-the-servers.md`](switch-on-the-servers.md)**:
> GitHub deploys the relay, and you add the key in Cloudflare's dashboard.
> Steps 1-4 below are the same thing from a computer. Steps 5 and 6 are the
> checks either way.

Saekhi Horizon's relay (ADR-0147) is a Cloudflare Worker that holds
Saekhi's Anthropic key, counts answers, and stores nothing anyone asked. This
puts it on the internet, once. About 20 minutes, on the owner's own computer.

## What you need

- The Cloudflare account the other Workers are on (`jhajhria2112`).
- An Anthropic API key for Saekhi: <https://platform.claude.com/settings/keys>.
  Set a monthly spend limit on that account first (Settings, Limits): the
  relay's ceilings bound a day, and the spend limit bounds a month.
- Node 22 and this repository checked out.

## 1. Install and log in

```bash
cd horizon
```

```bash
npm ci
```

```bash
npx wrangler login
```

A browser opens; allow it.

## 2. Make the counter store

```bash
npx wrangler kv namespace create HORIZON
```

It prints an `id`. Paste it into `horizon/wrangler.jsonc` in place of
`PASTE-THE-ID-FROM-wrangler-kv-namespace-create-HERE`, and commit that one
line. The id is not a secret.

## 3. Give it the key

```bash
npx wrangler secret put ANTHROPIC_API_KEY
```

Paste the key when it asks. It is stored by Cloudflare, encrypted, and is in
no file anywhere.

## 4. Deploy

```bash
npx wrangler deploy
```

It prints the address, `https://saekhi-horizon.jhajhria2112.workers.dev`. That
is the address `tools/build-apk.cjs` already builds the app against, so the
APK you have works the moment this finishes.

## 5. Check it from the computer

```bash
curl -sS https://saekhi-horizon.jhajhria2112.workers.dev/
```

Expected: `{"name":"Saekhi Horizon","ok":true}`.

```bash
curl -sS https://saekhi-horizon.jhajhria2112.workers.dev/v1/messages -H 'x-api-key: hz_00000000000000000000000000000001' -H 'content-type: application/json' -d '{"max_tokens":300,"system":"Answer in one sentence.","messages":[{"role":"user","content":"What is a ratio?"}]}'
```

Expected: a JSON message whose `content` holds one sentence. If it says the
key was refused, redo step 3. If it says `has no key`, the secret is missing.

## 6. Test it on the phone

1. Install the APK built by `node tools/build-apk.cjs`.
2. Open any concept, or ask a question on the Desk, and tap the AI row. With
   no AI chosen yet it opens the choice: tap **Saekhi Horizon**.
3. Ask. The answer says **Saekhi Horizon** under it.
4. Tap **Report this answer** and pick a reason. It says *Reported*.
5. See the report arrive:

```bash
npx wrangler kv key list --binding HORIZON --remote --prefix report:
```

```bash
npx wrangler kv key get --binding HORIZON --remote "report:<one of the names above>"
```

## Changing it later, without a new APK

All in `horizon/wrangler.jsonc`, then `npx wrangler deploy`:

| Setting | Default | What it does |
|---|---|---|
| `HORIZON_PROVIDER` | `workers-ai` | Where answers come from: `workers-ai`, `xai`, `openai` (with `HORIZON_BASE_URL`), `anthropic` (ADR-0149) |
| `HORIZON_MODEL` | `@cf/mistralai/mistral-small-3.1-24b-instruct` | That provider's model |
| `HORIZON_EFFORT` | `low` | How hard Claude thinks: `low`, `medium`, `high`; others ignore it |
| `DAILY_PER_INSTALL` | `30` | Answers one phone gets in a UTC day |
| `DAILY_TOTAL` | `1000` | Answers everyone gets in a UTC day: the bill's ceiling (3,000 until ADR-0187: about $25 a month at worst) |

## Turning it off

```bash
npx wrangler delete saekhi-horizon
```

Phones then say Horizon could not be reached; nothing else changes.

## What it keeps

Two day counters per install, everyone's day counter, and reports for 90
days. Never a question, a brief or an answer, except the answer a reader
chose to report. Worker logs are off (`observability` in `wrangler.jsonc`).

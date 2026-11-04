# horizon

Saekhi Horizon's relay (ADR-0147): the server the phone sends an AI request
to when the reader chose Saekhi Horizon instead of a key of their own.

## What it owns

- **`POST /v1/messages`**: the Anthropic request the core builds, with an
  install id (`hz_` + 32 hex) where a key would go. It keeps the system text
  and plain-text messages, counts the call (per install per UTC day, and for
  the whole relay), calls Claude with Saekhi's key, and returns only the
  answer's words.
- **`POST /v1/report`**: *Report this answer* (plan M06), kept 90 days,
  without the install id.
- **`GET /`**: `{"name":"Saekhi Horizon","ok":true}`.

## What it never holds

- A question, a brief or an answer, except one a reader reported.
- The key in any file: it is the Worker secret `ANTHROPIC_API_KEY`.

## Files

| File | What |
|---|---|
| `src/relay.mjs` | Everything it decides. Takes the model and the store as arguments, so Node can test it |
| `src/worker.mjs` | The Worker: the Anthropic SDK, the secret, the KV namespace |
| `wrangler.jsonc` | The Worker's config, including the model, effort and ceilings |
| `test/relay.mjs` | 11 checks with a fake model and store |

## Checks

```bash
npm ci --prefix horizon && node horizon/test/relay.mjs
```

Deploying: GitHub does it (ADR-0148, `docs/runbooks/switch-on-the-servers.md`);
from a computer, `docs/runbooks/set-up-horizon.md`.

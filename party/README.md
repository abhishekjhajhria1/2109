# party

The party host (ADR-0096): how the people a reader studies with find each
other, and how what each lets the others see gets from one phone to another.

## What it owns

- **Sign-in**, `POST /v1/sign-in` and `/v1/sign-in/verify`: a six-digit code
  mailed to the reader (Brevo by default), ten minutes, five guesses.
- **Codes**, `POST /v1/invites`, `GET` and `POST .../accept`: for one person, a
  guardian, or a group. Minted by the core (`partyCodeMint`), so the phone and
  the host read a code the same way.
- **The party**, `GET /v1/party`: everybody a reader is linked with,
  alphabetically, with their public key, who shares with whom, and the day
  each was last here.
- **Boxes**, `PUT`, `GET` and `DELETE /v1/boxes`: what each reader shares,
  sealed on their phone once per partner.
- **Letting go**: `DELETE /v1/people/<id>`, `/v1/circles/<id>/me`, `/v1/me`.
- **The page a QR opens**, `GET /j/<code>`: the code, and a button that opens
  Saekhi on it.

## What it never holds

- **What anybody studies.** Boxes are sealed for one recipient
  (`crates/link/src/party.rs`); this host cannot open one.
- **Anybody's email, shown.** An email signs a reader in and is never sent to
  anyone else or searchable.
- **A directory.** No search, no suggestion, no list of readers.
- **Anything countable about a person**, or any time finer than a day.

## Files

| File | What |
|---|---|
| `src/handler.mjs` | Everything: routing, sign-in, codes, links, boxes. Takes the core, the database, the mailer and the clock as arguments, so Node can test it |
| `src/worker.mjs` | The Worker: hands `handler.mjs` the extension's WASM core, D1 and a mailer (`brevo`, `resend`, or `log` with `DEV=1` only) |
| `schema.sql` | The seven tables, and what is stored about a person in full |
| `wrangler.jsonc` | The Worker's config. The database id and sender are filled in by `stand-up.cjs` |
| `stand-up.cjs` | Logs in, makes the database and tables, stores the mail key as a secret, deploys, checks. Run once |
| `test/host.cjs` | Five readers on five phones, with the real core and SQLite: 47 checks |

## Checks

```bash
node party/test/host.cjs    # needs target/wasm-nodetest (extension/test/smoke.cjs has the command)
```

Locally, in Cloudflare's own runtime, with mail printed instead of sent:

```bash
cd party
npx wrangler d1 execute 11x-party --local --file schema.sql
npx wrangler dev --local --ip 0.0.0.0 --port 8787 --var DEV:1 --var MAIL:log
# the codes it "sent": curl http://127.0.0.1:8787/dev/outbox
```

An emulator reaches it at `http://10.0.2.2:8787` from a debug build
(`--dart-define=BRAIN_PARTY_URL=http://10.0.2.2:8787`); debug builds allow
plain HTTP to that address and nothing else.

## Traps

- **Plain `?` placeholders only.** D1 accepts `?1`, `?2`; `node:sqlite` rejects
  them ("column index out of range"), so the tests would stop testing. Repeat
  the argument instead.
- **Observability stays off** (`wrangler.jsonc`): requests carry sign-in tokens.
- **The extension's WASM must be fresh** before a deploy, because this Worker
  runs it. `node tools/core-freshness.cjs` says so.
- Runbook: `docs/runbooks/study-with-someone.md`. GitHub deploys it with the
  WASM it builds (ADR-0148, `docs/runbooks/switch-on-the-servers.md`).
- **Brevo's IP blocking must be off**, or every code is refused
  (`brevo 401 unauthorized` in the 502's `mail` field): `docs/known-traps.md`.

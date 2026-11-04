# Switch on studying with someone

> **Since ADR-0148, GitHub deploys the party host and codes come from
> codes@saekhi.com**: parts 1 and 4 of
> [`switch-on-the-servers.md`](switch-on-the-servers.md), which also has the
> two Brevo settings this page lacks (IP blocking off, saekhi.com
> authenticated). The steps below are the same thing from a computer.

The party host (ADR-0096) is written, tested and run locally. It is **not
deployed** until somebody with the Cloudflare account does this once. About ten
minutes.

**You need:** Node 18+, the Cloudflare account the other two hosts are on (free
plan), and a free **Brevo** account (brevo.com) - it sends the six-digit
sign-in codes, 300 a day free, from one address you verify, with no domain.

## 1. In Brevo, once

1. Sign up at brevo.com (free plan).
2. **Senders, domains and IPs → Senders → Add a sender**: the address codes
   should come from (a gmail address works). Click the link Brevo mails you.
3. **SMTP and API → API keys → Generate a new API key**. Copy it; you paste it
   in step 2 and nowhere else.

## 2. Stand the host up

```bash
node party/stand-up.cjs
```

It logs in to Cloudflare if needed (a browser opens), makes the `11x-party`
database and its tables, asks for the Brevo key and the sender address, stores
the key as a Worker secret (never in a file), deploys, and checks the address
answers. It prints the address, like `https://11x-party.<you>.workers.dev`.

Commit the change it makes to `party/wrangler.jsonc` (the database id and the
sender address - neither is a secret).

## 3. Build the app with it

```bash
cd app
flutter build apk --release --target-platform android-arm64 \
  --dart-define=BRAIN_CONTENT_URL=https://11x.jhajhria2112.workers.dev/content \
  --dart-define=BRAIN_CONNECT_URL=https://11x-connect.jhajhria2112.workers.dev \
  --dart-define=BRAIN_PARTY_URL=https://11x-party.<you>.workers.dev
```

Without `BRAIN_PARTY_URL` the *Studying with you* block on You is absent - a
build with no host shows nothing that cannot work.

## Verify

On two phones: **You → Study with someone**, sign in on each with a real email
(check spam the first time - a gmail sender is often filtered until there is a
domain). On one, type a name and tap **For one person**; point the other
phone's camera at the QR and open the link, or type the code under *Enter
their code*. On both, choose **Your shape** under *What they see of you*. Close
and reopen Saekhi on each: the other appears under *Studying with you* as *Here
today*, and tapping them draws their landscape.

## If it goes wrong

- **"The server could not be reached"** - the address in `BRAIN_PARTY_URL` is
  wrong, or the Worker's `workers.dev` route is off (Dashboard → the Worker →
  Domains).
- **No code arrives** - the sender is not verified in Brevo, or the key was
  pasted wrong: `npx wrangler secret put MAIL_KEY` in `party/` sets it again.
  Brevo's *Transactional → Logs* shows every attempt.
- **"Too many codes for this address"** - five an hour, on purpose. Wait.
- A partner never appears - they have not opened Saekhi since entering the code,
  or they share *Nothing*. Their row reads *Shares nothing with you* when that
  is why.

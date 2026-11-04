# Switch on the servers

Three features need a server on the internet: **Saekhi Horizon** (an AI
answer with Saekhi's key, ADR-0147), **connectors** (Claude or ChatGPT reading
what you studied, ADR-0089) and **studying with someone** (study groups,
ADR-0096). They are three Cloudflare Workers on the free plan, and since
ADR-0148 **GitHub deploys all three**: nothing to install, no terminal.

**Time:** about 40 minutes of clicking, then a wait of minutes to a few hours
while Brevo checks saekhi.com's records (part 4 only).

**Cost:** Cloudflare and Brevo, nothing (free plans). Horizon answers are paid
to Anthropic, per answer, under the spend limit you set.

| Part | What it switches on | Where you click |
|---|---|---|
| 1. Let GitHub deploy | All three servers on the internet | Cloudflare, GitHub |
| 2. Horizon's key | Saekhi Horizon's answers | Anthropic, Cloudflare |
| 3. Connectors | Nothing to do: part 1 did it | - |
| 4. Study-group email | The six-digit sign-in codes | Brevo, Cloudflare |
| 5. Check and test | - | A browser, two phones |

---

## 1. Let GitHub deploy (once, 10 minutes)

**a. A Cloudflare token that can deploy.**

1. <https://dash.cloudflare.com/profile/api-tokens>, **Create Token**.
2. Next to **Edit Cloudflare Workers**, **Use template**.
3. Under **Permissions**, check the list has **Workers Scripts: Edit** and
   **Workers KV Storage: Edit**. Then **+ Add more**: Account, **D1**,
   **Edit**. (The template has no D1; the study-group server keeps its
   database in D1.)
4. **Account Resources**: Include, your account. **Zone Resources**: leave it
   as the template set it.
5. **Continue to summary**, **Create Token**, and **copy** the token. Cloudflare
   shows it once.

**b. Give it to GitHub.** The repository on github.com, **Settings**,
**Secrets and variables**, **Actions**, **New repository secret**:

- Name `CLOUDFLARE_API_TOKEN`, the token as the value. **Add secret**.

(Only if your Cloudflare login has more than one account: a second secret,
`CLOUDFLARE_ACCOUNT_ID`, the 32 letters and digits in the dashboard's address
after `dash.cloudflare.com/`.)

**c. Deploy.** On GitHub, **Actions**, **Deploy the servers** in the list on
the left, **Run workflow**, **Run workflow**. About five minutes.

Open the run when it is green: its summary lists each server's address and
what is still to do (the two keys below). After this it runs by itself
whenever a change to the core or a server reaches `master`, so the servers
never run an old core.

## 2. Horizon's key (5 minutes)

1. <https://platform.claude.com>: **Settings**, **Limits**, set a monthly spend
   limit first. The relay caps a day (3,000 answers); this caps the month.
2. **Settings**, **API keys**, **Create key**, name it `saekhi-horizon`, copy it.
3. Cloudflare dashboard, **Workers & Pages**, **saekhi-horizon**, **Settings**,
   **Variables and Secrets**, **+ Add**: type **Secret**, name
   `ANTHROPIC_API_KEY`, the key as the value, **Deploy**.

The key is now in Cloudflare and nowhere else. Later deploys keep it.

## 3. Connectors

Nothing: part 1 deployed `11x-connect`, and it keeps no keys. Turning a
connector on is a switch on the reader's own phone (part 5).

## 4. Study-group email (20 minutes, then a wait)

Signing in to study with someone mails a six-digit code. **Brevo** sends it:
free, 300 emails a day. Codes come from **codes@saekhi.com**, not a gmail
address: Brevo rewrites a gmail sender to one of its own and mail providers
file that as spam, and saekhi.com's own DMARC record quarantines anything
not signed for saekhi.com. So Brevo signs for saekhi.com.

**a. Brevo account.** Sign up at <https://www.brevo.com> (free plan).

**b. Let Brevo sign for saekhi.com.** **Senders, Domains & Dedicated IPs**,
**Domains**, **Add a domain**: `saekhi.com`.

- Choose to **authenticate it yourself (manually)**, not automatically:
  saekhi.com already has a DMARC record, and the automatic way can replace it.
- Brevo shows a **Brevo code** (TXT) and **DKIM** records (usually two CNAMEs).
  It may show a DMARC record too: **skip that one**, saekhi.com has one.
- In another tab: Cloudflare, **saekhi.com**, **DNS**, **Records**, **Add
  record**, once for each record Brevo showed, copying the type, name and
  value. For each CNAME set **Proxy status** to **DNS only** (the grey
  cloud). An orange cloud is the most common reason Brevo cannot find them.
- Back in Brevo: **Verify** / **Authenticate this domain**. It can take from a
  few minutes to 48 hours; come back to it.

**c. The sender.** **Senders**, **Add a sender**: name `Saekhi`, email
`codes@saekhi.com`. If Brevo mails a confirmation to that address, let it
reach you first: Cloudflare, **saekhi.com**, **Email**, **Email Routing**,
**Routing rules**, **Create address**, `codes` to your own gmail (Email Routing
is already on for saekhi.com). Then click Brevo's link.

**d. Turn off Brevo's IP blocking.** **Settings** (your name, top right),
**Security**, **Authorised IPs**, **Deactivate blocking**. Cloudflare sends
from addresses that change all the time, so with blocking on Brevo refuses
every code and the phone says *Saekhi could not send the code*. Brevo warns
this lowers the key's protection: the key lives only in Cloudflare's secrets,
which is the protection here.

**e. The key.** **SMTP & API**, **API keys**, **Generate a new API key**, name it
`saekhi-party`, copy it. Cloudflare dashboard, **Workers & Pages**,
**11x-party**, **Settings**, **Variables and Secrets**, **+ Add**: type
**Secret**, name `MAIL_KEY`, the key as the value, **Deploy**.

To send from another address instead, add it as a repository **variable**
(not a secret) named `PARTY_MAIL_FROM` on GitHub (**Settings**, **Secrets and
variables**, **Actions**, **Variables**) and run the workflow again. It has to
be an address Brevo has verified.

## 5. Check and test

**In a browser**, each should answer with a line, not an error:

- <https://saekhi-horizon.jhajhria2112.workers.dev> - `{"name":"Saekhi Horizon","ok":true}`
- <https://11x-connect.jhajhria2112.workers.dev> - `Saekhi connector host. ...`
- <https://11x-party.jhajhria2112.workers.dev> - `{"host":"Saekhi party","ok":true}`

**The APK** built by `node tools/build-apk.cjs` already knows all three
addresses.

**Horizon:** open a concept or ask on the Desk, tap the AI row, choose
**Saekhi Horizon**, ask. The answer says **Saekhi Horizon** under it. Tap
**Report this answer** to check reports arrive (`set-up-horizon.md` step 6).

**A connector:** **You**, **In your AI app**, **What you studied**, **Turn on**,
**Copy the address**. In Claude: **Settings**, **Connectors**, **Add custom
connector**, paste, save. Ask it *what should I revise tonight?*
(`connect-an-ai-app.md` has ChatGPT and the others.)

**A study group, on two phones:** **You**, **Study with someone**, sign in on
each with a real email (look in spam the first time). On one, type a name and
tap **For one person**; on the other, scan the QR or type the code under
**Enter their code**. On both choose what the other sees. Close and reopen
Saekhi on each: the other appears under **Studying with you**.

## If it goes wrong

- **The workflow says no `CLOUDFLARE_API_TOKEN`.** Part 1b: the name must be
  exactly that, as a *secret*, not a variable.
- **The workflow says Cloudflare refused, and names a permission.** Edit the
  token (part 1a, step 3) and run the workflow again; nothing was half-made.
- **The phone says *Saekhi could not send the code*.** Ask the server why, from
  any computer:

  ```bash
  curl -sS https://11x-party.jhajhria2112.workers.dev/v1/sign-in -H 'content-type: application/json' -d '{"email":"you@gmail.com"}'
  ```

  The `mail` part of the answer is Brevo's own word:

  | `mail` says | Means | Fix |
  |---|---|---|
  | `brevo 401 unauthorized` | Brevo blocked Cloudflare's address, or the key is wrong | Part 4d; else part 4e again |
  | `brevo 400 ...` | The sender is not verified, or saekhi.com is not authenticated yet | Part 4b and 4c; Brevo's **Transactional**, **Logs** says which |
  | `brevo 403 ...` | The account is not activated for sending | Brevo's dashboard says what it wants (often a completed profile) |
  | `unreachable` | Brevo did not answer | Try again in a few minutes |

  Failed codes do not count against the five-an-hour limit.
- **A code arrives in spam.** Until saekhi.com shows *Authenticated* in Brevo,
  some will. Part 4b.
- **Horizon says it could not be reached, but the address answers.** The key:
  part 2 step 3, then look at `set-up-horizon.md` step 5.

## The other way: from a computer

The older scripts still work (`node connect/stand-up.cjs`,
`node party/stand-up.cjs`, `set-up-horizon.md`), but the connector and party
hosts need the core's WASM build first, which needs Rust and wasm-pack
(`extension/README.md`). `node tools/deploy-hosts.cjs` with
`CLOUDFLARE_API_TOKEN` set does what the workflow does, from a computer that
has built it.

# Connect Saekhi to an AI app

> **Since ADR-0148, GitHub deploys the connector host**: part 1 of
> [`switch-on-the-servers.md`](switch-on-the-servers.md). Step 1 below is the
> same thing from a computer, and needs the core's WASM built first.

**When:** once, to stand the connector host up. After that it is a switch on the
reader's own phone.

**Time:** about ten minutes the first time.

**You need:** the Cloudflare account the content host is on (free is enough),
Node 18+, and the repository.

**What it is:** ADR-0089, and ADR-0175 for the day. A reader turns on *Your
day*, *What you studied* or *Your notes* on You, copies the address the phone
makes, and pastes it into Claude (or any app that takes an MCP connector).
Their assistant can then read what that connector lends - today, the week and
what is due for the day, never a calendar event's name or the exam's date; by
name and standing for studies, never the course text; by title and address for
saved pages, never the pages.

---

## 1. Stand the host up (once)

```bash
node connect/stand-up.cjs
```

It logs in to Cloudflare if this machine is not (a browser opens), makes the KV
namespace the sealed copies live in and writes its id into
`connect/wrangler.jsonc`, deploys the Worker `11x-connect`, and asks the
deployed address whether it answers. It prints the address at the end - on this
account, `https://11x-connect.jhajhria2112.workers.dev`.

**Commit the id it wrote** into `connect/wrangler.jsonc`. It is not a secret;
without it the next deploy has nowhere to put anything.

## 2. Build the app with it

The connector rows on You only exist in a build that knows the host:

```bash
cd app
flutter build apk --release --target-platform android-arm64 \
  --dart-define=BRAIN_CONTENT_URL=https://11x.jhajhria2112.workers.dev/content \
  --dart-define=BRAIN_CONNECT_URL=https://11x-connect.jhajhria2112.workers.dev
```

**No trailing slash**, as for the content address. A build without the define
has no rows and sends nothing, which is the honest default.

## 3. Connect Claude (and then anything else)

On the phone: **You → In your AI app → What you studied → Turn on → Copy the
address.**

In Claude: **Settings → Connectors → Add custom connector**, paste the address,
save. Then ask it: *what should I revise tonight?* It calls `what_i_studied`.

The same address works, unchanged, in:

- **ChatGPT** - developer mode, then add a connector by address;
- **Gemini's command line** - as a remote MCP server in its settings;
- **Grok, through xAI's API** - as a remote MCP tool;
- anything else that takes an MCP address.

*Your notes* and *Your day* are separate addresses, each with its own switch.
With *Your day* on, ask: *what's left today?* (`my_day`), *how does my week
look?* (`my_week`), *what's due?* (`whats_due`).

## Checking it by hand

```bash
curl -sS https://11x-connect.jhajhria2112.workers.dev/
# Saekhi connector host. ...

curl -sS -X POST https://11x-connect.jhajhria2112.workers.dev/mcp/studied/<the 64 hex from the address> \
  -H 'content-type: application/json' \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"what_i_studied","arguments":{}}}'
```

The second answers with the reader's standing, **as of** the last time they
opened Saekhi - or says plainly that nothing is shared at that address.

## If it goes wrong

- **Turn on says the server could not be reached.** Nothing was turned on. The
  build's `BRAIN_CONNECT_URL` is wrong, the host is not deployed, or the phone
  is offline.
- **The app says nothing is shared at this address.** The connector was turned
  off, or the phone has not opened Saekhi since it was turned on. Opening it
  publishes a copy.
- **The answer is old.** It is a copy, refreshed each time Saekhi opens. The first
  line says how old.
- **A reader wants their data gone.** Turning the connector off deletes the
  copy and the address stops working. Nothing else about them is on the host.

## What checks this

| | |
|---|---|
| `crates/wire/tests/what_leaves_through_a_connector.rs` | Nothing opens without its own grant; no syllabus prose leaves, over every shipped bundle; a sealed copy shows the host nothing |
| `crates/link/src/lend.rs` (tests) | Sealing: the right secret opens, any other refuses, a touched copy refuses, the slot and proof reveal nothing |
| `connect/test/host.cjs` | The host, end to end with the real core: publishing, MCP as Claude sends it, all three connectors, strangers, turning off. 40 checks |
| `app/test/lending_test.dart` | The phone's half over real HTTP: what is sent, that the address never is, what is kept and forgotten |
| `app/test/connect_test.dart` | The sheet: what it says before anything is on, a host that cannot be reached, copying the address |

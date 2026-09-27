# ADR-0096: Studying with someone - codes, sealed boxes, and a host on Cloudflare's free tier

- **Status:** Accepted — **built 26 Sep 2026**: the box, the code and the QR in
  `crates/link`, a partner's landscape in the core, both boundaries, the party
  host (`party/`, 44 checks against the real core and SQLite), the phone's
  client and three sheets, and run on the emulator against the host in
  Cloudflare's own local runtime: signed in by a mailed code, a code entered,
  a partner pinned in the log, a sealed box opened and drawn. **Not yet
  deployed** - that needs the owner's Cloudflare login and a free Brevo key
  (`node party/stand-up.cjs`)
- **Date:** 2026-09-26
- **Deciders:** the owner (*"for friends we can use cloudflare if that's free
  otherwise supabase"*; 17 and 19 Sep: *"nothing beyond QR and codes, group is
  multiway, people can sign in using emails"*), with Claude
- **Builds on:** [ADR-0077](0077-what-a-guardian-sees-and-how-they-get-there.md)
  (what a guardian sees - this is the "relay and identity ADR" it asked for),
  [ADR-0069](0069-the-phone-is-the-hub-and-the-browser-calls-it-by-code.md)
  (the crypto this reuses), [ADR-0089](0089-connectors-lend-what-you-studied-to-your-own-ai.md)
  (the host pattern this copies), [ADR-0095](0095-the-landscape-is-painted-in-the-hours-light.md)
  (the picture a partner's shape is drawn as)

## Context

The core has held, since ADR-0077, exactly what a partner may see - concept ids,
edges between met concepts, and at `warmth` the five words - and the consent
ops for it. Nothing could carry it to another phone, because a partner is
typically not on the same network and there was no server.

The owner chose the substrate: Cloudflare if it is free, Supabase otherwise.
One fact decided the rest: **sign-in by email needs somebody to send email, and
neither is free for that.** Cloudflare's own sending (Email Service) needs the
$5 Workers Paid plan; Supabase's built-in mail only reaches the project's own
team and allows two an hour, so it needs an outside mail service too. Both
therefore need a mail service; with one, Cloudflare's free Workers and D1 carry
everything else.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Supabase: auth, Postgres, row-level security | Auth built in | Still needs outside mail for real users; a second vendor beside the Cloudflare the content and connector hosts already run on; `db/` targeted a project that was deleted and whose key is burned |
| Cloudflare Workers + D1, Cloudflare Email Service | One vendor | $5 a month |
| **Cloudflare Workers + D1 (free) + Brevo's free mail API** (chosen) | Free: 100k requests and 100k database writes a day, 300 mails a day; Brevo sends from one verified address, so **no domain is needed**; same vendor and pattern as the two hosts already in the repo | A second account (Brevo) for the owner to make; mail from a gmail sender may land in spam until a domain is set up |
| Resend instead of Brevo | Cleaner API | Free tier sends only from a domain the owner holds, which they do not have |
| No accounts: codes alone, device keys as identity | Nothing to sign in to | Refused on record: the owner chose email sign-in, and a lost phone would lose every partner |

## Decision

### 1. The host carries sealed boxes, and cannot open one

Each phone makes one X25519 key pair and keeps the secret in the keyring beside
the AI key - never in the log. The host keeps each reader's public key. What a
reader shares (`brain_shared`) is **sealed on their phone once per partner**:
HKDF-SHA256 over the X25519 agreement, with sender and recipient public keys in
that order, into XChaCha20-Poly1305 with both keys as associated data
(`crates/link/src/party.rs`). So only the recipient opens it, a box from A to B
is not a box from B to A, and the host holds ciphertext. What the host does
learn is **who studies with whom** - it must, to hand boxes out - and the day
each box was sealed.

### 2. People meet by a code, typed or scanned, and nothing else

A code is eight characters of Crockford base 32 (no I, L, O or U), seven random
and one check character, so a typo is caught on the phone before the host is
asked. The phone shows it as a **QR the core encodes** (`crates/link/src/qr.rs`,
byte mode, level M, versions 1-10, every version decoded by OpenCV before it
was committed) holding the host's `/j/<code>` link. The other phone's own camera
opens that page, whose button opens `elevenx://join/<code>` in 11x. **No camera
code in the app and no new dependency.** There is no directory, search or
suggestion anywhere.

Three kinds of code: **one person** (both share, each at their own grain), **a
guardian** (the one who asked shares; the guardian shares nothing back), **a
group** (multi-way: every member linked with every other, and with everyone who
joins; a week long, for anyone shown it). Leaving a group leaves the links it
brought.

### 3. Sign-in is a six-digit code mailed to the reader

Ten minutes, five guesses, five codes an hour per address, stored as hashes.
The email is how the host knows a reader on a new phone; **it is never shown to
anybody and nobody can be found by it.** Deleting the account deletes every row
about the reader in one batch.

### 4. The roster is the log's; what partners share is the host's

Who the host links a reader with is written to their log as `PartnerPinned`
(under the name the other offered) and `PartnerReleased` when the link is gone
- consent to both was showing or entering a code. What partners share and the
day they were last here are **cached in memory and never on disk**, as the
party projection has always said liveness must be. A partner's day reads *here
today*, *here yesterday*, *last here Tuesday*, *not here this week*.

### 5. A partner's shape is drawn as their landscape

`brain_partner_scene` draws what a partner shared as a landscape under the
reader's own light: a tree for each concept they met, at its temperature only
at `warmth`, and **in ink with no colour at `shape`** (a null stage on the
wire, so a surface cannot draw a guess); no lanterns, no clouds, no moon, and
mountains that claim nothing. It is drawn only on the partner's sheet, a place
the reader goes to (I-40), and nothing on it is counted.

### 6. Where it lives

`party/` - a third Worker, beside the content host and the connector host, so
none can take down another. The core it runs is the extension's WASM, imported
in place. Everything that decides anything is in `handler.mjs`, tested in Node
over `node:sqlite` with the real core; `stand-up.cjs` makes the database,
applies `schema.sql`, stores the Brevo key as a secret and deploys.

## Consequences

**Easy:** two people, anywhere, study "together" in the only sense this product
allows - each can see the other's shape, a day and nothing finer, and either can
stop. A parent can be a guardian. A coaching batch can be one group code.

**Hard:**

- **A host that lies about a public key** could read what a reader shares from
  then on. The fingerprint is shown in *This phone* for two people to compare;
  the QR does not yet carry it, which would close this for codes scanned in
  person.
- Mail from a gmail sender through Brevo may be filtered as spam until the
  owner has a domain.
- The phone is the only surface: the extension neither signs in nor draws
  partners.
- Sync is when the app opens and when the sheet does - never on a timer, so a
  partner's day is as fresh as the reader's last visit.

**Forecloses:** a directory, search by name or number, any count or ranking of
partners, the log or anything unsealed passing through the host, and liveness
finer than a day.

## Revisit when

- The owner has run `node party/stand-up.cjs` and two real phones have met.
- The owner has a domain: move sending to it (Brevo or Resend), and put the key
  fingerprint in the QR.
- A group grows past what a list of names can hold: that is when a group's own
  page is worth designing, and not before.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

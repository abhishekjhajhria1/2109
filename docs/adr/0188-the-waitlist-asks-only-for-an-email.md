# ADR-0188: The waitlist asks only for an email

- **Status:** Accepted
- **Date:** 2026-12-02
- **Deciders:** the owner (Abhishek Jhajhria)

## Context

The waitlist on saekhi.com (website/waitlist.js, built 1 Nov 2026) asked for
three things: an email, which phone (Android or iPhone, required), and, on
Android, whether the person wanted the beta now. The D1 table enforced the
phone: `platform TEXT NOT NULL CHECK (platform IN ('android', 'iphone'))`.

On 2 Dec 2026 the owner asked whether the waitlist gives us the user's email,
and said: "don't ask user for there device they have just ask for email".
Every question on a sign-up form costs sign-ups, and the phone was only used
to say which store to name in the launch email.

The table already exists in production and may hold rows. SQLite cannot drop
`NOT NULL` or a `CHECK` from a column in place.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **Make `platform` optional and rebuild the table once, keeping every row** (chosen) | The form asks one thing; old rows keep what people told us; one code path | A table rebuild on the first request after deploy (copy, drop, rename, in one D1 batch) |
| Store a placeholder phone ("android") for email-only joins | No schema change | Writes data nobody gave us; the export would lie |
| A new table for email-only joins | No rebuild | Two lists to count, export and de-duplicate |
| Drop the `platform` and `beta` columns | The simplest table | Throws away what earlier people told us, including who asked for the beta |

## Decision

The form on every page asks for an email and nothing else. The server keeps
`platform` and `beta` as optional columns: a page cached from before may still
send them and they are kept if valid, but nothing requires them. A table made
before this change is rebuilt once, on its first request, inside one D1 batch
(a single transaction): create `waitlist_v2` with the looser column, copy
every row with its id, drop the old table, rename. The privacy page says what
is kept now (the address and when) and what was kept for people who joined
before (the phone and the beta wish).

## Consequences

- One field to fill in; the form posts and works without scripts as before.
- The launch email can no longer say "on the Play Store" or "on the App
  Store" per person for new sign-ups; it names both.
- Nobody asks for the Android beta from the form any more. The beta is asked
  for by email (the contact page and the guide say so).
- The rebuild runs once per database. If it fails, the batch rolls back, the
  request fails, and the next request tries again; no row is lost.
- Tested in `website/scripts/worker-test.mjs` against node:sqlite standing in
  for D1, including a table made the old way with rows in it (48/48).

## Revisit when

The launch email needs to differ by store (for example, the Play Store and
the App Store open on different dates), or the beta needs its own sign-up.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

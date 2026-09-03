# ADR-0011: The server, and what we keep

**Status:** accepted
**Date:** 2026-08-29
**Builds on:** [ADR-0001](0001-append-only-op-log.md) (append-only log),
[ADR-0002](0002-rust-core-three-surfaces.md) (core compiled to surfaces)

## Context

Three things were blocked on there being no server at all: sync, the assistant,
and any answer to "what happens when I lose my phone". The decision was to build
it now rather than after mobile — the argument being that a second brain with no
copy anywhere is a second brain you cannot trust with anything that matters.

The protocol was already written. `brain_core::sync` is a cursor and two verbs,
with no merge algorithm, no vector clocks and no CRDT, because the log is
append-only and sequenced. So this was never a question of *designing* a server;
it was a question of what wraps that protocol and what the bytes live in.

## Decision

### 1. Ops and blobs are two stores, not one

The op log has never carried bytes — `CaptureSaved` holds a url, a title, a
`content_hash` and a word count, not the article. That stays true, and the
missing half gets built alongside it:

| | Ops | Blobs |
|---|---|---|
| Size | ~200 bytes | 50 KB – 64 MB |
| Ordering | absolute | irrelevant |
| Addressed by | `(user, seq)` | SHA-256 of the content |
| Scoped to | one user | nobody — shared by content |
| Store | Postgres | object storage |

Putting them in one store would make the cheap thing expensive. A user's entire
year of ops is about 3 MB; one saved past paper outweighs it.

**Blobs are not user-scoped.** Two users who save the same PDF store it once.
Knowing a hash means having seen an op that names it, and ops are scoped.

### 2. Content addressing is the security model for bytes

A blob is named by the SHA-256 of itself, and the op referring to it already
carries that hash. A recipient hashes what arrives: if it matches, they are the
right bytes **regardless of who sent them or whether the transport was
tampered with**.

The store enforces the same rule on the way in — an upload whose bytes do not
hash to the name it was given is refused — so the store cannot be poisoned even
by an authenticated client. This is what makes the peer-to-peer transfer in
ADR-0012 safe without pairing.

### 3. Postgres for ops, object storage for blobs

```sql
create table ops (
  user_id uuid   not null,
  seq     bigint not null,
  op_id   text   not null,
  at      timestamptz not null,
  kind    jsonb  not null,
  primary key (user_id, seq),
  unique (user_id, op_id)
);
```

- Pull is `where user_id = $1 and seq > $2 order by seq limit 500`.
- Push is `insert … on conflict (user_id, op_id) do nothing`, and rows-affected
  *is* `PushResult.accepted`/`duplicates`. The protocol wanted this without
  knowing it.
- Sequence is **per user**, so there is no global counter to contend on and
  sharding by `user_id` is trivial.
- Insert-only. No updates, no deletes, no migration of user rows — the migration
  chain runs on read, inside the core.

Object storage is R2 or equivalent, chosen for zero egress: a blob store is
read-heavy by definition and egress is the line item that kills this elsewhere.

**Not built yet.** Logs are `MemoryLog`s behind the `OpLog` trait, so a restart
loses everything. Postgres is one implementation of a four-method trait, and
`brain_core::log::conformance` is how it will be *proved* equivalent rather than
assumed to be. Shipping the shape first was deliberate: it is now possible to
point a real client at a real socket and find out what the protocol got wrong,
which is worth more than durability nobody is using yet.

### 4. We can read your data, and we say so

This is the one that was reframed rather than answered, and the reframing was
right: **the app has a second life after the exam**. When someone stops
preparing and keeps using the second brain, the value moves to what an assistant
can say across everything they have collected — and an assistant that cannot
read the corpus cannot do that.

So:

- **Default: encrypted in transit and at rest, with keys we hold.** Not
  end-to-end. This is what makes corpus-wide assistance, search, and the
  explainers possible at all.
- **Private mode, later: opt-in, client-held keys, blobs unreadable to us** —
  and the features that read your material turn off, with the reason stated
  plainly rather than degraded silently. Not built now, but §1 exists partly so
  it stays cheap: blobs are already a separate store addressed by hash, so
  per-blob encryption is a wrapper rather than a redesign.
- **Never**, in either mode: training on user content, or selling it. Written
  here so that changing it requires superseding an ADR.

### 5. `tiny_http`, not `axum`

Two reasons, and only one of them is about taste.

**It does not build.** axum drags in tokio and mio, which resolve to
`windows-sys` 0.61, which generates its import libraries with `raw-dylib` — and
the GNU toolchain this repo pins ships `dlltool.exe` but not the assembler that
`dlltool` shells out to. That toolchain was chosen precisely so nobody needs the
~3–7 GB of Visual Studio to run the tests. The boundary is a *version*, not the
crate: `windows-sys` 0.52 builds here fine. `docs/known-traps.md` has the
measurements and a one-minute repro.

**It is disproportionate**, though less dramatically than this section first
claimed. Measured with `cargo generate-lockfile`, not estimated:

| | Crates in the lock |
|---|---|
| the whole workspace today, `tiny_http` included | **37** |
| `axum` 0.8 + `tokio` (full features), alone | **62** |

The real number is 62, not the "roughly two hundred" that stood here before. It
is still disproportionate — 62 crates and an async runtime for a protocol that
is two verbs over a cursor, with two-hundred-byte payloads and one thread per
request — but the honest version of this argument is weaker, and on its own it
would not have decided anything. The build failure decided it.

Nothing about this is load-bearing. Routing lives in `handle(&App, &Req) ->
Reply`, which never touches a socket — every test runs without opening one, and
swapping the transport rewrites `serve` alone.

## Alternatives

**A document store (DynamoDB, Firestore).** The access pattern is so simple that
anything works, which is exactly why it should be the option that is cheapest to
operate and easiest to debug at 3am. `jsonb` is greppable; a proprietary console
is not.

**SQLite per user, with Litestream.** Genuinely attractive: perfect isolation,
per-user backup and restore, trivially cheap, and it makes "export my whole
account as one file" a headline feature rather than a project. Rejected for now
because a million files needs a router in front and complicates multi-region.
Worth revisiting if per-user export becomes a selling point.

**Full end-to-end encryption.** Rejected on §4's reasoning, not on difficulty.
It forecloses the product's second life, and it turns account recovery into a
recovery phrase people will lose.

**Wait for mobile before building any of this.** Rejected by the same argument
that made it urgent: the review flow is local and works offline, but the moment
someone has a month of work in the app, having no copy of it anywhere is the
failure that ends the relationship.

## Consequences

- **A restart loses every op.** Loudly printed at startup. Nothing may be pointed
  at this that a user would be upset to lose.
- **Auth is a stub**: the bearer token *is* the user id. Also printed at startup.
  Every route is already user-scoped, so the real thing replaces one function —
  which is the only reason writing a stub was acceptable rather than lazy.
- **No TLS.** Terminate it in front.
- The blob store gives `CaptureSaved.content_hash` a job it never had: today
  nothing stores the content it hashes. The extension throws the article text
  away. That is now a gap with a shape.
- 17 tests, none of which open a socket, plus a live `curl` pass over a real one.

## Revisit when

- Anyone would be upset to lose what is in it. That is the deadline for
  Postgres, not a date.
- Concurrency stops being trivially handled by a thread per request — at which
  point `serve` is rewritten and `handle` is not.
- Someone asks for private mode. §4 says how, and §1 says why it is cheap.

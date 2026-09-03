# brain-server

Accounts, content, sequence numbers and bytes. Holds no learning logic.

The sync protocol is `brain_core::sync` — a cursor and two verbs. This crate is
the transport around it, plus the three things a log alone cannot provide:
somebody to belong to, a syllabus to draw, and a record of who has paid. See
[ADR-0011](../../docs/adr/0011-the-server-and-what-we-keep.md) and
[ADR-0022](../../docs/adr/0022-accounts-content-and-entitlement.md).

## Run it

```bash
cargo run -p brain-server
# BRAIN_ADDR=0.0.0.0:8080  BRAIN_ROOT=./var  BRAIN_CONTENT=./content
# BRAIN_THREADS=16         BRAIN_ADMIN_TOKEN=<at least 16 characters>
```

`BRAIN_ROOT` holds `logs/`, `blobs/` and `accounts.jsonl`. `BRAIN_CONTENT`
points at the repo's `content/` — the same files the app bundles, so there is
one source of truth for the syllabus.

It prints what it lacks on every start, and all of it is true:

```
NO TLS           terminate it in front
NO RATE LIMIT    put something in front of /v1/login too
ONE PROCESS      no file locking; two servers over one root corrupt it
```

## The endpoints

| | | token |
|---|---|---|
| `GET /v1/health` | schema version and page size | — |
| `GET /v1/content` | bundles and their versions | — |
| `GET /v1/content/<name>` | the syllabus, or 304 | — |
| `POST /v1/signup` | `{email, password}` → `{user, token}` | — |
| `POST /v1/login` | `{email, password}` → `{user, token}` | — |
| `GET /v1/me` | user, tier, and how far the log has got | yours |
| `GET /v1/ops?since=N&schema=V` | everything after `N`, up to one page | yours |
| `POST /v1/ops` | `{ops: [PendingOp], schema: V}` → sequence numbers | yours |
| `GET /v1/blobs/<sha256>` | the bytes | yours |
| `PUT /v1/blobs/<sha256>` | store bytes, verified against the name | yours |
| `PUT /v1/admin/tier` | `{user, tier}` → grant or revoke Pro | operator's |

**Health and content take no token.** Content belongs to nobody, ships inside
the app anyway, and putting it behind a login would mean a first-run download
that cannot happen until after signup.

```bash
curl -s localhost:8787/v1/health

TOKEN=$(curl -s -X POST localhost:8787/v1/signup \
  -d '{"email":"reader@example.test","password":"correct horse battery"}' \
  | python -c 'import json,sys; print(json.load(sys.stdin)["token"])')

curl -s localhost:8787/v1/me -H "Authorization: Bearer $TOKEN"

# The syllabus, then the same request with the version it just returned.
curl -sD - -o /dev/null localhost:8787/v1/content/gmat-quant.json | grep -i etag
curl -s -o /dev/null -w '%{http_code}\n' \
  -H 'If-None-Match: <the etag>' localhost:8787/v1/content/gmat-quant.json   # 304
```

## Five things worth knowing before you change anything

**Only the server assigns sequence numbers.** Nothing else may, ever. That one
rule removes every sync conflict, and it is why peer-to-peer exchange (ADR-0012)
trades outboxes and never sequence numbers.

**A repeated push is a normal outcome, not an error.** `duplicates` is what a
retry after a timeout is supposed to return. Make it an error and every flaky
connection becomes either data loss or a duplicate, depending on which way the
client guesses.

**Blobs are verified, not trusted.** An upload whose bytes do not hash to the
name it was given is refused. That is the entire security model for file
transfer between devices — break it here and you break it everywhere.

**Entitlement is never an op.** The op log is client-writable by design, so a
`TierChanged` op would be a free upgrade for anybody who reads the schema. A
tier lives in the account store and changes only through the operator route,
which is **off** unless `BRAIN_ADMIN_TOKEN` is set to something at least 16
characters long. An admin route guarded by an unset variable that compares equal
to an empty header is not a guard.

**One wrong-credentials error.** `/v1/login` answers identically for an unknown
email and a wrong password. Anything else is an oracle for who uses this
product — a privacy leak before it is a security one.

## Layout

| | |
|---|---|
| `lib.rs` | `handle(&App, &Req) -> Reply` — routing, no socket |
| `accounts.rs` | Argon2id passwords, hashed session tokens, tiers |
| `content.rs` | syllabus bundles, versioned by the sha256 of their bytes |
| `blobs.rs` | content-addressed store on disk |
| `wire.rs` | the JSON contract, kept out of the core deliberately |
| `main.rs` | env vars, the banner, `serve` |

`handle` never touches a socket, so all 53 tests run without opening one.
Replacing `tiny_http` rewrites `serve` and nothing else.

## Not here

TLS, rate limiting, password reset, email verification, session expiry, logout,
billing, and content updates without a restart. Each is in `DECISIONS.md`.

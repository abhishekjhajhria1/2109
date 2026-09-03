# ADR-0022: Accounts, served content, and entitlement

- **Status:** Accepted
- **Date:** 2026-08-30
- **Builds on:** [ADR-0011](0011-the-server-and-what-we-keep.md) (the server),
  [ADR-0020](0020-a-file-not-a-database.md) (a file, not a database),
  [ADR-0021](0021-content-is-loaded-not-logged.md) (content is loaded)

## Context

Three things were missing and each blocked something that mattered.

**There was no authentication.** The bearer token *was* the user id. Anyone who
guessed another user's id read their whole log. Every route was already
user-scoped, which is the only reason this was survivable, but it meant sync
could not be turned on for a real person.

**Content could not be updated after release.** ADR-0021 got a syllabus into the
app, bundled as an asset. That copy is frozen at whichever release shipped it,
so a wrong prerequisite - the most likely error in the product and the cheapest
to fix - would wait for an app store review.

**There was no way for anybody to pay.** A Pro tier had been discussed at length
and had no mechanism at all behind it.

## Decision

### 1. Accounts: Argon2id, opaque tokens, one append-only file

`POST /v1/signup`, `POST /v1/login`, and a token in `Authorization: Bearer`.

- **The user id is not the email.** A random `u_…` minted at signup. The log
  file on disk is named after it, so a directory listing leaks no addresses and
  changing an email orphans nothing.
- **Tokens are stored hashed** (sha256), like passwords. A leaked accounts file
  hands over no live sessions.
- **Argon2id for passwords.** sha2 was already a dependency and is exactly the
  wrong tool: it is fast on purpose, and fast is what makes a stolen password
  file worth stealing.
- **One wrong-credentials error.** A login that distinguishes "no such account"
  from "wrong password" is an oracle for who uses this product. That is a
  privacy leak before it is a security one.
- **A file, not a table.** Same shape and same reason as everything else here
  (ADR-0020).

Signing up logs you in. Making somebody log in again immediately after proving
they own the password they just chose is a step that exists only because it was
easier to build.

### 2. Content is served, unauthenticated, and cached by its own hash

`GET /v1/content` lists bundles with versions; `GET /v1/content/<name>` returns
one, or **304** when `If-None-Match` matches.

**No token.** Content belongs to nobody, ships inside the app anyway, and
putting it behind a login would mean a first-run download that cannot happen
until after signup.

**The version is the sha256 of the bytes**, so nobody has to remember to bump
it. A hand-incremented version is eventually wrong, and wrong here means clients
caching a syllabus that changed underneath them.

The app keeps its bundled copy as the offline floor. The server is how a
correction arrives without a release.

### 3. Entitlement is server-side and is **not** an op

Earlier notes sketched a `TierChanged` op. That would have been a serious
mistake: **the op log is client-writable by design**, so anybody could have
granted themselves Pro by appending one line and pushing it.

So a tier is a record in the account store, changed only through
`PUT /v1/admin/tier` behind an operator token that is off unless configured.
An unset admin token disables the route rather than comparing equal to an empty
header.

The app may cache a tier locally to draw an offline screen. Nothing that costs
money may believe it.

## Consequences

**Sync can be turned on for real people.** That was the blocker, and it is gone.

**A syllabus fix ships in minutes.** Restart the server; clients pick it up on
their next cold start, and pay one round trip rather than a download when
nothing changed.

**Billing has somewhere to land.** There is no payment processor. When there is,
its webhook calls `set_tier` and nothing else in the system moves - which is the
reason to build the mechanism before the billing rather than after.

**The server has two new dependencies**, `argon2` and `getrandom`. Both are pure
Rust and build under the GNU toolchain this repo pins. Rolling either by hand
was not a real option.

**Still missing, and each is real work:** TLS (terminate in front), rate
limiting on `/v1/login`, password reset, email verification, session expiry and
logout, and content updates without a restart. The startup banner prints the
ones an operator can do something about, because a server that is quiet about
what it lacks is how a gap reaches production.

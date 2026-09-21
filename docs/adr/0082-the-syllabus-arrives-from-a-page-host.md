# ADR-0082: The syllabus arrives from a page host, and the APK carries a seed

- **Status:** Accepted
- **Date:** 2026-09-21
- **Deciders:** the owner, with Claude

## Context

ADR-0055 built content delivery: three calls, no account, nothing sent but the
name of what is wanted, and every failure keeping what the reader already had.
It was aimed at Supabase, and `app/lib/core/updates.dart` spoke PostgREST —
four views, a publishable key in two headers, and a `[{"body": {…}}]` wrapper
around every bundle because a view returns rows.

Two things about that arrangement had not been examined since:

**The APK shipped all eight bundles.** That is a syllabus frozen at build time.
A reversed prerequisite — the defect ADR-0055 exists to fix cheaply — still
waited for a store review for anybody who had already installed, because the
bundled copy was the one they read. Every roadmap authored after a reader's
install was invisible to them. The 700 KB is not the problem and was never the
reason to move: **the update cadence is.**

**Nothing in those four questions is about the reader.** Every answer changes
only when `content/` changes. A database was answering, per request, a question
whose answer is a constant between publishes — and charging for the privilege
of an account, a region that cannot be changed, a key to rotate and row level
security to reason about, all to serve bytes that are identical for everybody.

The repository already publishes a page to GitHub Pages (ADR-0079, and the
workflow that followed it). It was already free and already deploys on push.

**And then it turned out it cannot.** This repository is private, and GitHub
Pages from a private repository needs a paid plan — Pro, Team or Enterprise.
On the free plan Pages only publishes from a public repository. That was found
on 22 Sep 2026, after the generator and the client were already built, which is
why the workflow in `pages.yml` exists and is switched off.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **Keep Supabase, unbundle content** | No client change at all; the database can serve per-reader content later | An account, a region chosen once and forever, a public key in every build, RLS to keep right — all to serve identical bytes. Free tier pauses a project after a week idle, which is a dead syllabus for every phone |
| **Static files on a static host** (chosen) | No account to administer, no key, no server, no idle pause. The generator refuses bad content at publish rather than on a phone | Cannot ever vary by reader. A publish is a git push, so a correction is a commit rather than a row edit |
| ↳ served by **GitHub Pages** | Already wired, no third party | **Needs a paid plan for a private repository.** Ruled out without either paying or making the whole repository public |
| ↳ served by **a second, public repository** | Free, and this repository stays private | Two repositories, and a deploy key or PAT held as a secret. Tokens expire, and the failure is silent: content simply stops publishing and nobody learns for weeks |
| ↳ served by **Cloudflare**, as a Worker with static assets (chosen) | Free, builds from a private repository, runs the generator itself, no secret stored anywhere in this repository, and its whole deployment config is a file in the repository | A second service to hold an account with |
| ↳ served by **Cloudflare Pages** | The same, and a simpler first-run wizard | Build settings live in a dashboard nobody can diff or review, which is the class of problem that made `site/README.md` wrong for weeks |
| **Both, behind a transport interface** | Either host works | Two code paths, two sets of failure modes, one of them always less exercised. AGENTS.md: *do not introduce a second way to do something that already has a way* |
| **Strip content entirely, download everything** | Smallest APK | A first launch with no network has no syllabus at all. The product's whole claim is that the core is local; an app that opens empty until it reaches a host does not make that claim |
| **Keep shipping all eight** | Nothing to do | The thing being fixed |

## Decision

**Content is four static files on a static host, and the APK carries one seed
bundle.**

The host is **Cloudflare**, as a Worker serving static assets, building from
this repository: free from a private repository, and it runs
`tools/build-content-site.cjs` itself, so a publish is a push and nothing
else. `site/` is the assets directory, so one deploy serves both the landing
page and the syllabus under `/content`.

**A Worker rather than a Pages project**, and the reason is `wrangler.jsonc`
at the repository root. Pages keeps what it uploads in a dashboard; a Worker
keeps it in a file that is reviewed, diffed and version-controlled with the
thing it publishes. This repository has already been bitten once by a
deployment instruction that lived somewhere nobody could check — `site/README`
told people to point Pages at a folder the settings screen does not offer, and
it said so for weeks. There is no Worker *script*: an assets-only Worker
serves a matching file and answers 404 for everything else, which is exactly
the file host this client was written against.

**Nothing in the app knows which host it is.** `BRAIN_CONTENT_URL` is an
origin; moving to GitHub Pages later, if this repository ever goes public, is
a rebuild with a different define and no code change.
`.github/workflows/pages.yml` is kept for exactly that, switched to manual
so it cannot fail on every push.

`tools/build-content-site.cjs` reads `content/` and computes, at publish, the
four answers the client used to ask a database for:

```text
  index.json            [{name, version, bytes}]
  catalog.json          [{id, name, blurb, group, bundle, concepts}]
  paths/<id>.json       [{bundle, version}]
  bundles/<name>.json   the bundle, verbatim
```

The first three are the `bundle_index`, `roadmap_catalog` and `path_bundles`
views of `db/schema.sql`, computed in Node instead of Postgres — including the
transitive prerequisite walk, so a path still gets its own bundle and every
bundle its prerequisites live in, and never half a graph. The fourth is the
one that got *simpler*: a file server serves the file.

`version` stays the sha256 of the exact bytes, so the phone still downloads
only what differs.

**The seed is `gmat-quant.json`**, and the choice is not arbitrary: it is the
audience this product was built for, and — checked, not assumed — it is
self-contained, so the core can validate it as a whole graph with nothing else
present. A seed that leaned on an absent bundle would be refused by the core
and the app would open on the failure screen with no network to fix itself
with.

`site/content/` is generated at build time and **not committed**. A
generated copy of the syllabus in git is a third copy kept in step by hand,
which is exactly the failure `tools/core-freshness.cjs` exists to catch for
the compiled cores.

## Consequences

**Easier.** A syllabus correction is a commit: push, the host rebuilds, every
phone has it on its next launch. No account, no key, no region, no RLS, no
project that pauses when idle. One less public secret in every build. The
generator refuses content that would break a phone — invalid JSON, a concept
in two bundles, a path id that is not a safe file name — at publish time,
where a person is watching, rather than on a device.

**Harder.** Content can never vary by reader, which is correct today and
forecloses a per-reader syllabus without another ADR. A correction needs push
access to the repository rather than a database row edit, so a non-technical
curator now needs a workflow they did not need before. A static host has no
per-file access control, which is fine for a syllabus and would not be for
anything else.

**A new failure mode, and it is quiet by design.** A phone whose host is
unreachable keeps the seed. Somebody who installs offline, follows a
non-GMAT path, and never connects sees that path's row say it has no content
yet — where before the bundle was simply there. That is the trade the update
cadence was bought with, and it is why the seed is not nothing.

**What did not change.** The three rules of `updates.dart` are untouched:
nothing is sent but the name of what is wanted, it never blocks a screen, and
every failure keeps what we have. A path id is now a *path segment* rather
than a query-string value, so it is validated at both ends against the same
rule — the generator refuses to publish an id the client would refuse to ask
for.

**Supabase is no longer a client transport.** `db/schema.sql`, `db/setup.py`
and `crates/server` still exist and still work; they are the authoring and
self-hosting halves, and `docs/runbooks/free-stack.md` and
`content-database.md` describe a path the shipping app no longer takes. Those
runbooks are marked accordingly rather than deleted — a self-hosted server is
still the answer for anybody who wants content that a page host cannot serve.

**I-41 changed shape.** It asserted the two content directories were
identical; it now asserts the shipped one is a byte-identical *subset*, plus
that it is not empty. The bundles that are no longer shipped are covered by
`node tools/build-content-site.cjs --check`.

## Revisit when

- **A reader needs content nobody else gets** — a private syllabus, a paid
  roadmap, anything per-account. A page host cannot do it and this becomes a
  server question again.
- **`content/` outgrows a publish.** The whole syllabus is 700 KB across eight
  bundles today. A few hundred bundles would make the per-publish rebuild and
  the single `index.json` worth reconsidering.
- **A curator who does not use git needs to fix a prerequisite.** That is the
  cost this ADR accepted, and the first time it actually bites is the signal.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

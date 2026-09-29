# Publish the syllabus, and correct it afterwards

**When:** once, to stand the content host up. Then every time you change
anything in `content/`.

**Time:** fifteen minutes the first time, about ninety seconds every time after.

**You need:** a Cloudflare account (free, no card) and push access to this
repository. Nothing else — no server, no database, no API key in the app.

**What is already standing, as of 22 Sep 2026:** a Worker called `11x` at
`https://11x.jhajhria2112.workers.dev`, connected to this repository, with the
build command set — **serving both halves**. Measured against the live URLs on
22 Sep 2026: `index.json` lists 8 bundles, `catalog.json` 51 roadmaps,
`paths/gmat.json` names `gmat-quant.json` and nothing else, `gmat-quant.json`
carries 49 concepts and 80 edges, and a bundle name that does not exist answers
a real 404 rather than a 200 with a web page in it.

**The one thing standing between that and a reader's phone is step 1f**, the
`--dart-define`. An APK built without it makes zero network requests and runs
on the seed bundle, whatever the host is serving.

This paragraph said the opposite for a day — that `/content` was not served and
the build command was the missing setting. It was missing, and then it was set,
and the note was not updated. **Ask the URLs (step 1e), not this paragraph.**

---

## Why Cloudflare, and why a Worker rather than Pages

This repository is **private**, and GitHub Pages from a private repository needs
a paid plan (Pro, Team or Enterprise). On the free plan Pages publishes only
from public repositories. Cloudflare builds from a private repository on its
free tier and needs **no secret stored in this repository** — which is the part
that matters, because a deploy token is a thing that expires quietly and takes
the syllabus offline weeks later with nobody watching.

Within Cloudflare it is a **Worker serving static assets**, not a Pages
project. Workers is where Cloudflare is putting its work, and the practical
difference is `wrangler.jsonc` at the repository root: a Pages project keeps
its build settings in a dashboard nobody can diff, and this repository's habit
is that a decision lives in a file beside the code it governs. There is no
Worker *script* — an assets-only Worker serves a matching file and 404s
otherwise, which is exactly the file host `updates.dart` expects.

`.github/workflows/pages.yml` is kept and is manual-only. If this repository
ever goes public, put its `push:` block back and you can switch hosts by
rebuilding the app with a different `BRAIN_CONTENT_URL`. Nothing in the app
knows which host it is talking to.

---

## 1. Stand it up (once)

### a. Connect the repository

1. [dash.cloudflare.com](https://dash.cloudflare.com) → **Workers & Pages** →
   **Create** → **Import a repository**.
2. Authorise GitHub and **grant access to this repository specifically** — it
   is private, so the default "public repositories only" grant will not show it.
3. Name the Worker `11x`, to match the `name` in `wrangler.jsonc`. A
   different name there deploys a **second** Worker and leaves the first one
   serving the old bytes forever.

### b. The two commands that matter

Dashboard → the Worker → **Settings** → **Build**:

| Field | Value |
|---|---|
| Git branch | `master` |
| Root directory | *(empty)* |
| Build command | `node tools/build-content-site.cjs` |
| Deploy command | `npx wrangler deploy` |

**The build command is the one thing everything else depends on.**
`site/content/` is git-ignored, so it does not exist in a fresh checkout.
Without that command Cloudflare uploads `site/index.html` and nothing else,
the landing page works perfectly, and every `/content/…` URL 404s — which is
a site that looks deployed and serves no syllabus at all. That is exactly the
state this Worker was in on 22 Sep 2026.

There is no `npm install` step and no `package.json` in this repository: the
generator uses only `fs`, `path` and `crypto`, and `npx` fetches wrangler
itself. Nothing here is a dependency that can go stale.

Everything else — what to upload, and from where — is `wrangler.jsonc` at the
repository root. Do not set an assets directory in the dashboard as well; the
file is the answer.

### c. Turn the URL on

Dashboard → the Worker → **Domains** → enable the **Production**
`workers.dev` route. A Worker with every route switched off deploys green
and answers nothing.

### d. What it serves

The Worker serves everything under `site/`, so one deploy is both halves:

```text
https://11x.jhajhria2112.workers.dev/                    the landing page
https://11x.jhajhria2112.workers.dev/content/index.json  the syllabus index
https://11x.jhajhria2112.workers.dev/content/catalog.json
https://11x.jhajhria2112.workers.dev/content/paths/gmat.json
https://11x.jhajhria2112.workers.dev/content/bundles/gmat-quant.json
```

### e. Check it with the URLs, not with the dashboard

A green deployment and a serving site are different claims — the landing page
served correctly for a day while every content URL 404ed. Ask the host:

```bash
curl -sS https://11x.jhajhria2112.workers.dev/content/index.json | head -5
curl -sS https://11x.jhajhria2112.workers.dev/content/catalog.json | head -5
curl -sS https://11x.jhajhria2112.workers.dev/content/paths/gmat.json
```

`index.json` must list **16 bundles**, `catalog.json` **72 roadmaps** (8 and 51
until the 28 Sep 2026 bundles), and
`paths/gmat.json` must name `gmat-quant.json` and nothing else.

If the landing page loads and these 404, the **build command** is not set —
not the assets directory. `site/index.html` is committed and uploads either
way; `site/content/` only exists if the generator ran.

### f. Build the app against it

```bash
cd app
flutter build apk --release --target-platform android-arm64 \
  --dart-define=BRAIN_CONTENT_URL=https://11x.jhajhria2112.workers.dev/content
```

**No trailing slash.** Every path the client builds starts with one, so a
trailing slash produces `//index.json`, which some hosts answer and this one
does not.

Built **without** the define, the app makes zero network requests and runs on
the seed bundle alone. That is the honest default and what the store's
data-safety answer claims.

---

## 2. Correct or add content (every time after)

This is the whole loop:

```bash
# 1. Edit or add a bundle.
$EDITOR content/gmat-quant.json

# 2. Check it before anybody's phone sees it. Both - they catch different things.
node tools/build-content-site.cjs
cargo test -p brain-wire

# 3. Ship it.
git add content/
git commit -m "A prerequisite was the wrong way round"
git push origin master
```

Cloudflare rebuilds on the push and the syllabus is live in about a minute.
**Every phone picks it up on its next launch** — no store review, no app update.

### What step 2 is actually for

**Cloudflare deploys on the push whether or not CI is green**, so these two
commands are the only gate between an edit and every phone.

The generator refuses:

- a bundle that is not valid JSON
- a concept id that lives in **two** bundles — which would make what a phone
  downloads ambiguous
- a path id that is not a safe file name, since a path id becomes a URL segment
- an edge or a path naming a concept no bundle declares — the core would quietly
  invent a nameless concept for it
- an edge from a concept to itself, and a loop of `requires` edges (I-6)

It also recomputes what each path downloads: the path's own bundle, the homes
of the concepts it names, and of everything those stand on through `requires`
edges. `part_of`, `example_of` and `contradicts` never pull a bundle, so linking
related ideas across files is free.

`cargo test -p brain-wire` loads every bundle through the real core, which the
generator does not: it refuses a misspelled weight or format (which the phone
would refuse too, whole), a blank explanation, two concepts with one title,
two cards with one id, emphasis markup in prose, and a seed that no longer
matches `app/content/`.

**Editing `gmat-quant.json`, the seed the APK carries?** Copy it over
`app/content/gmat-quant.json` as well; the Rust suite fails until they match
byte for byte.

A guide with a checker you can paste a bundle into, built from this runbook on
24 Sep 2026, is at https://claude.ai/artifact/2UA6S591QykovNRRc8Y4it.

### If you add a whole new bundle

Nothing else to do. `content/` is read as a directory, so a new file is picked
up by the generator, the Rust suite and the catalogue automatically. It does
**not** need adding to `view.dart` — that list is the APK's seed, and the seed
is deliberately one bundle (ADR-0082).

### What a reader actually sees

- A roadmap they already follow: corrected bundle arrives in the background,
  used on the **next** launch. Never mid-session — a syllabus that reshuffled
  itself under somebody part-way through a review would be worse than a stale
  one.
- A roadmap they have never followed: appears in the picker as soon as the
  catalogue refreshes, and its bundles download when they tap *follow*.
- No network: they keep exactly what they had, and nothing is said to them
  about it.

---

## 3. Doing this from a phone

The loop above is three commands and no credentials beyond git, so it works
anywhere you can reach the repository — including driving an agent from a
phone. The thing worth saying out loud:

**Ask for the generator to be run before the commit, and ask for its output.**
`node tools/build-content-site.cjs` prints how many files it wrote from how
many bundles. That line is the difference between "the content was edited" and
"the content is publishable", and it is the one check that cannot be recovered
after a bad publish has already reached phones.

---

## If it goes wrong

- **The build fails with `content is not publishable: …`.** Good — that is the
  generator refusing. The message names the bundle and the reason. Fix it and
  push again; nothing was published.
- **The deploy is green, the landing page works and `/content` 404s.** The
  build command is not set. `site/content/` is git-ignored and only exists if
  `node tools/build-content-site.cjs` ran.
- **Everything 404s, including the landing page.** The `workers.dev` route is
  switched off under **Domains**, or the Worker deployed under a different
  name than the one in `wrangler.jsonc`.
- **The repository does not appear in Cloudflare's list.** The GitHub app was
  granted "public repositories only". Re-authorise and select this repository
  by name.
- **The app makes no requests at all.** It was built without
  `BRAIN_CONTENT_URL`. Check with `flutter build … --dart-define=…` and look
  for the catalogue request; there is no runtime setting for this by design.
- **The phone keeps old content.** That is the design: what arrives is used on
  the next launch. Close and reopen it.
- **`paths/<id>.json` 404s for a roadmap in the catalogue.** The catalogue on
  the phone is older than the publish and names a path that has since been
  renamed. The fetch answers zero, the cache is left alone, and the next
  catalogue refresh fixes it. Covered by
  `app/test/content_site_test.dart`.

## What checks this

| | |
|---|---|
| `node tools/build-content-site.cjs` | Refuses unpublishable content: bad JSON, a concept in two bundles, an unsafe path id, a dangling edge, a self-edge, a `requires` loop. In the sweep and in CI |
| `cargo test -p brain-wire` | Every bundle through the real core: weights, formats, titles, card ids, blank explanations, emphasis markup, the seed |
| `app/test/content_site_test.dart` | The **real** generated files, over real HTTP, through the real client. The only test that joins the two halves |
| `crates/wire/tests/bundles.rs` | I-41: the shipped seed is a byte-identical subset of `content/`, and never empty |
| `app/test/updates_test.dart` | The client's paths, refusals and failure handling |

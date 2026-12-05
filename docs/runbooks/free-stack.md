# Serve real people for nothing

**When:** you want strangers using this, and you do not want to pay for
infrastructure to find out whether they will.

**Time:** about half an hour, most of it a person clicking, then one command.

**You need:** a Supabase account. Nothing else — no VPS, no domain, no card.

> ## Out of date since ADR-0082 (21 Sep 2026)
>
> **The shipping app no longer speaks to Supabase.** `updates.dart` reads four
> static files from the GitHub Pages site instead — no account, no key, no
> region, no project that pauses when idle. The hosting runbook is now:
> push to `master`, and the `pages` workflow publishes `site/` and the
> generated `site/content/`. Build the app with one define:
>
> ```bash
> flutter build apk --release \
>   --dart-define=BRAIN_CONTENT_URL=https://<user>.github.io/<repo>/content
> ```
>
> What is below still works and is still the answer for anything a page host
> cannot serve — content that varies by reader, or accounts and sync. It is
> kept for that, and because `db/schema.sql` is where the four shapes the
> generator computes were first written down.

> This is the *hosting* runbook. [`content-database.md`](content-database.md)
> is the detail of the database half, [`ship-it.md`](ship-it.md) the detail of
> getting an APK to somebody. This one says what the whole free path is, what it
> costs when it stops being free, and **what it deliberately does not include**.

---

## What is actually free, and what is not

| Piece | How it is served | Cost |
|---|---|---|
| **The app itself** | An APK you send. It ships with all 8 content bundles and works with no network at all. | **$0** |
| **The syllabus, correctable without an app update** | Supabase free tier — Postgres, PostgREST, row level security | **$0** |
| **The extension** | Loaded unpacked from a folder, or on the Chrome Web Store | $0, or **$5 once** to publish |
| **Two of one reader's devices agreeing** | The phone link (ADR-0069) — they talk on the wifi, no server involved | **$0** |
| Play Store listing | Google Play Console | **$25 once** |
| Accounts + sync across devices that are not on one wifi | **Not built, and not free** — see the last section | — |

The first four rows are the product. **Somebody can use this seriously without
any of the rest**, because the core is local: scheduling, the map, the roadmap,
review, notes and capture never ask anybody's server for permission.

---

## 1. The project (a person, ten minutes)

At [supabase.com](https://supabase.com) → **New project**. Pick the region
nearest your readers — for India, Mumbai (`ap-south-1`). **This is the one
setting that cannot be changed later** without recreating the project.

From **Project Settings → API**, collect two keys. They are not the same kind
of thing:

| Key | What it is | Where it may go |
|---|---|---|
| `anon` / publishable | Designed to be public. Every request with it is still filtered by row level security. | The app, a build flag, this repo, a chat |
| `service_role` / secret | **Bypasses row level security entirely.** | One `.env` on your machine. Never in a commit, never in a chat — including to me |

## 2. The tables (a person, two minutes)

PostgREST cannot run DDL, by design, so this step cannot be automated from here:

**SQL Editor** → paste [`db/schema.sql`](../../db/schema.sql) → Run. Then the
same with [`db/accounts.sql`](../../db/accounts.sql). Both are safe to run twice.

`schema.sql` is the syllabus — bundles, concepts, edges, cards, roadmaps, and
the views that assemble and hash a bundle. `accounts.sql` is readers — tier,
which roadmaps they hold, and a day counter. **Content works without accounts**,
so stop after the first file if that is all you want today.

## 3. Everything else (one command)

```bash
export SUPABASE_URL=https://<ref>.supabase.co
export SUPABASE_SECRET_KEY=sb_secret_...
export SUPABASE_ANON_KEY=eyJ...
python db/setup.py
```

It pushes all 8 bundles, reads them back through the same view the app reads,
compares every count against the files on disk, and checks the shelves are not
blank. Then it prints the build command with your project already in it.

**It also tries to write using the publishable key and expects to be refused.**
That key is compiled into every APK you ever send, so "it can only read" is not
something to believe — it is something to test once, here, before a build goes
out. If that write succeeds, `setup.py` removes the row and exits non-zero.

## 4. Get it to a person

```bash
cd app
flutter build apk --split-per-abi --release \
  --dart-define=BRAIN_SUPABASE_URL=https://<ref>.supabase.co \
  --dart-define=BRAIN_SUPABASE_KEY=<the publishable key>
```

Send `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`. Read
[`ship-it.md`](ship-it.md) first for the one irreversible step in it — **an APK
signed with the debug key cannot be upgraded into a Play-signed build later**,
so it is fine for testing and not for anybody who will put real study history
into it.

The extension needs no hosting at all: `chrome://extensions` → Developer mode →
**Load unpacked** → `extension/`. See
[`build-and-load-the-extension.md`](build-and-load-the-extension.md).

---

## Verify

- `python db/setup.py` ends with **"Everything agrees with the files."**
- 8 bundles assembled, `460 concepts · 701 edges · 920 cards · 51 roadmaps`,
  across seven shelves — Exams, Languages and platforms, Systems, Hardware and
  electronics, Data and AI, Craft, Product and life.
- Install the flagged APK on a phone that has never had it. It opens on the
  picker with **51 roadmaps on their shelves**. All 51 under a single "More"
  means the `group` column is empty.
- **Change something and watch it travel.** Rename a roadmap in the table
  editor, force-stop the app, open it twice — once to fetch, once to load — and
  the new name is on the picker. No app update, no review, no release.
- **Turn airplane mode on and open it.** Everything still works, on the content
  it last fetched. If that is not true, the caching path is broken, and it is
  the whole reason this is safe to depend on.

## The limits that will actually bite

Supabase's free plan, as of 17 September 2026:

| | |
|---|---|
| Database | 500 MB |
| Egress | 5 GB/month (plus 5 GB cached) |
| Monthly active users | 50,000 |
| File storage | 1 GB |
| **Projects paused** | **after one week with no traffic**, and 2 active projects per account |
| Next tier | Pro, from $25/month |

Two of those matter here and the rest do not:

**Egress is the real ceiling, and it is further away than it looks.** The whole
syllabus is about 692 KB of JSON, so 5 GB is roughly **7,500 complete
catalogue downloads a month** — and a reader following one path fetches only
the bundles that path needs, not all eight. The database is 500 MB against a
syllabus measured in hundreds of kilobytes.

**The pause is the one to design around, and this already is.** A free project
sleeps after a week of no traffic. For a content backend that is harmless by
construction: every failure path in `app/lib/core/updates.dart` keeps the
content the reader already had and says nothing to them. A paused project means
*no corrections arrive*, not *the app is broken*. Opening the dashboard wakes it.

## What this deliberately does not include

**Accounts and cross-device sync.** `crates/server` is built and tested — 53
tests, accounts, `GET`/`POST /v1/ops`, blobs, tiers — and it is **not** part of
this stack, for two honest reasons:

1. **Nothing calls it.** No surface has ever made an HTTP request to it. A
   deployed server would serve `curl` and nothing else.
2. **It is not free.** It is one process writing append-only files to local
   disk: it wants a small box (~$6–12/month), TLS in front, and a backed-up
   disk. See [`deploy-server.md`](deploy-server.md).

And it is **not the missing piece it looks like**, because two things already
cover most of what people want sync for:

- One device is the whole product. The log is local and complete.
- Two of one reader's devices on one wifi can trade ops with no server at
  all — one shows a code and the other calls it: the phone and the browser,
  and since ADR-0190 two of the reader's phones
  ([`pair-the-phone-and-the-browser.md`](pair-the-phone-and-the-browser.md)).
  Built, and not yet run on a real phone: the browser has paired only with a
  stand-in phone in a real Chrome, and two phones only in host tests.

What is genuinely missing is a reader with a phone *and* a laptop that are not
on the same network. That is a real gap and a real decision, not an afternoon:
either host `crates/server` on a box, or make Postgres the sequencer — an `ops`
table with a `bigserial` and a policy scoping rows to `auth.uid()`, which is the
server's one irreplaceable job (ADR-0011, `crates/core/src/sync.rs`) and the one
thing Postgres is unarguably good at. `db/accounts.sql` already keys readers on
`auth.users(id)`, so the accounts half of that choice is written. **Neither is
decided, and the decision needs an ADR before code.**

## If it goes wrong

- **`Could not find the table 'public.bundle_index'`.** Step 2 has not been run.
  Note this means the key *worked* — it got past authentication and failed on
  schema, which is a useful thing to be able to tell apart from a 401.
- **`setup.py` says the publishable key could write.** Stop; do not ship a
  build. Re-run `db/schema.sql` whole — the policies are at the bottom of it and
  a partial run leaves the grants without them.
- **`permission denied for table concept`.** Same cause: `schema.sql` did not
  finish.
- **Could not reach the project at all.** It is probably paused. Open the
  dashboard once.
- **The app shows old content forever.** It loads the cache at *launch* and
  fetches after the screen is up, so a change needs two launches. That is
  deliberate: content changing under a reader mid-session is worse.
- **All 51 roadmaps under "More".** The `group` column is empty — the seed
  predates it. Re-run `python db/setup.py`, which now fails on this rather than
  letting it through.

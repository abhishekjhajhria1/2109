# Put the roadmaps in a database

**When:** you want to add or correct a roadmap without shipping an app update,
and you do not want a server to run.

**Time:** about twenty minutes, most of it waiting for a project to provision.

**You need:** a Supabase account. Steps 1, 2 and 6 are a person clicking things;
the rest is one command each.

**In a hurry?** [`free-stack.md`](free-stack.md) is the same thing in three
steps, with `python db/setup.py` doing the pushing and the checking in one
command. Come back here when something disagrees and you want to know why.

---

## Read this before you paste anything

A Supabase project gives you **two keys, and they are not the same kind of
thing.**

| Key | What it is | Where it may go |
|---|---|---|
| **`anon` / publishable** | Designed to be public. Every request with it is still filtered by row level security, so it can read exactly what the policies allow and nothing else. | The app, the build flag, this repo, a chat. Fine. |
| **`service_role` / secret** | **Bypasses row level security completely.** It is full read and write on every table, as if there were no policies at all. | A `.env` on your machine, a CI secret. **Never** in the app, never in a commit, never pasted into a chat — including to me. |

If a `service_role` key is ever exposed, rotate it in the dashboard
immediately; anything that had it could read and rewrite every row.

**You do not need to give me the secret key for any of this.** The two commands
that need it (steps 3 and 4) run on your machine, reading it from a file that
`.gitignore` covers. The only thing I need is the publishable key and the
project URL, both of which are safe.

---

## 1. Create the project

At [supabase.com](https://supabase.com) → **New project**. Pick a region near
your users — for India, Mumbai (`ap-south-1`) — because this is the one setting
that cannot be changed later without recreating the project.

Save the database password it gives you. It is shown once.

## 2. Collect three things

**Project Settings → API**, and **Settings → Database → Connection string
(URI)**:

- Project URL — `https://<ref>.supabase.co`
- `anon` publishable key — a long token starting `eyJ…`
- Connection string — `postgresql://postgres:…@…pooler.supabase.com:5432/postgres`

Put the last one where it is not committed:

```bash
cp db/.env.example db/.env      # then edit it
```

`.gitignore` covers `db/.env`. Check that it still does before your next commit.

## 3. Create the tables

```bash
psql "$(grep DATABASE_URL db/.env | cut -d= -f2-)" -f db/schema.sql
psql "$(grep DATABASE_URL db/.env | cut -d= -f2-)" -f db/accounts.sql
```

No `psql`? The Supabase dashboard has an **SQL Editor** — paste each file in and
run it. Both are safe to run twice.

`schema.sql` is content: bundles, concepts, edges, cards, roadmaps, and the two
views that assemble a bundle and hash it. `accounts.sql` is readers: entitlement,
scope and daily counts. Content works without accounts, so stop after the first
file if that is all you want today.

## 4. Load the content

With psql:

```bash
python db/seed.py                                    # regenerates db/seed.sql
psql "$(grep DATABASE_URL db/.env | cut -d= -f2-)" -f db/seed.sql
```

Without it — no Postgres client, no 500KB file to paste into a browser:

```bash
export SUPABASE_URL=https://<ref>.supabase.co
export SUPABASE_SECRET_KEY=sb_secret_...
python db/push.py
```

`push.py` writes over PostgREST instead. It needs the **secret** key, because
row level security allows `select` and nothing else — which is exactly why the
publishable key is safe to ship. It reads the key from the environment rather
than an argument so it does not land in a shell history file.

It prints the counts at the end. As of 8 Sep 2026 that is **8 bundles, 460
concepts, 701 edges, 920 cards, 51 roadmaps**. Anything less means a file did
not load.

The script is idempotent and deletes each bundle's own rows before writing them,
so a concept removed from a file is removed from the database. It never touches
a bundle it was not given.

## 5. Check the bundle the app will actually get

```sql
select name, version, bytes from bundle_index order by name;
```

Then compare one against its file — they should carry the same counts:

```sql
select jsonb_array_length(body->'concepts') as concepts,
       jsonb_array_length(body->'cards')    as cards
from bundle_json where name = 'study.json';
```

`86` and `178`. If the version changes when nothing changed, something is
writing to a row on read and the cache will thrash.

## 6. Point the app at it

```bash
cd app
flutter build apk --split-per-abi --release \
  --dart-define=BRAIN_SUPABASE_URL=https://<ref>.supabase.co \
  --dart-define=BRAIN_SUPABASE_KEY=<the anon key>
# ^ Neither define exists any more. Since ADR-0082 the app reads static
#   files from the page host and takes one:
#     --dart-define=BRAIN_CONTENT_URL=https://<user>.github.io/<repo>/content
#   This runbook describes the database half, which is still how the
#   syllabus is authored and is still the answer for a self-hosted server.
```

**A build without those flags makes zero network requests** and runs on the
content it ships with. That is the default, it is what the store's data-safety
answer currently claims, and it is why an APK you hand somebody tonight does not
depend on any of this working.

---

## Prove the database and the files agree

The database now assembles the bundle a reader receives, and nothing in the
repository would notice if that view started producing something subtly
different — a dropped alias, a weight arriving null, an exam whose concepts
vanished because a join changed.

```bash
mkdir dump
# Every bundle, named by the directory rather than by a list somebody has to
# remember to extend — the list here used to omit `skills` and the test happily
# passed on the five it was given.
for f in content/*.json; do
  n=$(basename "$f")
  psql "$DATABASE_URL" -At     -c "select body from bundle_json where name = '$n'" > "dump/$n"
done
BRAIN_BUNDLE_DIR=dump cargo test -p brain-wire --test dumped_bundles -- --nocapture
```

Four checks: the core loads what the view assembled, the graph still has a
learning order, the database holds exactly the concepts, cards and edges the
files do, and — separately, and **not** through the core — each roadmap's `name`,
`blurb` and `group` still match the files.

The first three compare by **what the core ends up holding**, never by bytes:
the two are meant to differ as text, since the view sorts where a curator did
not and emits no indentation, so a byte comparison would fail on formatting
forever while missing a dropped card.

The fourth exists because that is a blind spot. The core *drops* an exam's name,
blurb and shelf at load — it renders nothing, so carrying a display string would
be a second source of truth — and anything compared through the core therefore
cannot see them. `group` was missing from the `exam` table until 6 Sep 2026 for
exactly that reason: the seed wrote it nowhere, the view emitted it never, the
first three checks stayed green, and a database-fed build would have filed all
38 roadmaps under "More".

Without `BRAIN_BUNDLE_DIR` the test prints why it did nothing and passes. A test
that silently passes because it ran no checks is worse than no test.

## Verify

- `select count(*) from bundle_index;` → 8.
- `select "group", count(*) from exam group by 1 order by 1;` → seven shelves,
  none of them blank. A blank one means the seed predates the `group` column.
- Install the flagged APK on a phone that has never had it. It opens on the exam
  picker with 51 roadmaps, **on their shelves** — Exams, Languages and
  platforms, Systems, Hardware and electronics, Data and AI, Craft, Product and
  life. All 51 under a single "More" heading is the `group` column being empty.
- **Now change something and watch it travel.** Rename a roadmap in the table
  editor, force-stop the app, open it twice — once to fetch, once to load — and
  the new name is on the picker. No app update.
- Turn airplane mode on and open it. Everything still works, on the last content
  it fetched.

## If it goes wrong

- **`Could not find the table 'public.bundle_index' in the schema cache`.**
  `schema.sql` has not been run. Note that this error means the *key worked* —
  it got past authentication and failed on a missing table, which is a useful
  thing to be able to tell apart from a 401.
- **`permission denied for table concept`.** `schema.sql` did not finish, or the
  grants at the bottom of it did not run. Re-run the whole file.
- **The app shows old content forever.** It loads the cache at *launch* and
  fetches after the screen is up, so a change needs two launches. That is
  deliberate — a syllabus that reshuffled itself mid-session would be worse than
  a stale one.
- **`roadmap_allowance_reached`.** The limit working. A free reader holds 3
  roadmaps, or 9 in their first week; dropping one gives the slot back at once
  and loses no history.
- **Nothing arrives and nothing is logged.** Every failure path keeps the
  content already held, on purpose. Check the URL has no trailing slash, and
  that the key is the `anon` one rather than the secret.
- **A bad bundle and every launch fails.** It cannot: one failed load clears the
  cache and the app comes up on what it shipped with. If you have somehow
  poisoned the cache anyway, clearing the app's storage is the reset.

## What this does not do yet

- **No op sync.** Nobody's study history leaves their phone. `reader_day` holds
  minutes and counts, not what they know — see the note at the top of
  `accounts.sql` for what is deliberately absent and why.
- **No payment.** `tier` is set by hand through the service role until a webhook
  sets it.
- **The files are still the source of truth.** `content/*.json` is what the Rust
  suite validates and what the app ships. The database is a copy that can be
  edited faster. The day somebody edits a roadmap in the table editor and not in
  the file, that stops being true — and the first thing to build then is the
  export that writes the files back, so the tests still have something to check.

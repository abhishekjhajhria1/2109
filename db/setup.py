"""Points a free Supabase project at this repo's content, and proves it.

    export SUPABASE_URL=https://<ref>.supabase.co
    export SUPABASE_SECRET_KEY=sb_secret_...
    export SUPABASE_ANON_KEY=eyJ...          # optional, but see below
    python db/setup.py

One command for what `content-database.md` walks through by hand: check the
tables are there, push every bundle, then read the whole thing back and compare
it against the files on disk. `push.py` does the writing - this adds the half
that says whether it worked, because a push that writes rows nobody can assemble
into a bundle fails on a phone rather than here.

# The check that matters most

**With `SUPABASE_ANON_KEY` set, this tries to write with it and expects to be
refused.** That key is compiled into every APK, so "it can only read" is not a
thing to believe - it is a thing to test, once, before the build goes out. If
the write succeeds, the probe row is removed and this exits non-zero: row level
security is not on, and the key in the app can rewrite the syllabus.

Nothing here is destructive on its own. `push.py` deletes each bundle's own rows
before rewriting them, which is what makes a rerun a no-op, and the probe row
below is deleted whether it was accepted or refused.

Safe to run twice. Run it again after editing anything under `content/`.
"""

import glob
import io
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
CONTENT = os.path.join(HERE, "..", "content")

# The name the row level security probe writes under. Nothing else may be
# called this, and it is deleted on the way out either way.
PROBE = "__rls_probe.json"


def env(name, required=True):
    value = os.environ.get(name, "").strip()
    if not value and required:
        sys.exit("%s is not set. See the docstring at the top of this file." % name)
    return value


BASE = env("SUPABASE_URL").rstrip("/")
SECRET = env("SUPABASE_SECRET_KEY")
ANON = env("SUPABASE_ANON_KEY", required=False)


def request(method, path, key, body=None, prefer=None, extra=None):
    """One PostgREST call, returning (status, parsed body, headers).

    Unlike `push.py`'s helper this hands back failures instead of exiting on
    them: half of what this file does is expect a particular failure.
    """
    url = "%s/rest/v1/%s" % (BASE, path)
    data = json.dumps(body).encode("utf-8") if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("apikey", key)
    req.add_header("Authorization", "Bearer " + key)
    req.add_header("Content-Type", "application/json")
    if prefer:
        req.add_header("Prefer", prefer)
    for name, value in (extra or {}).items():
        req.add_header(name, value)

    try:
        with urllib.request.urlopen(req, timeout=60) as res:
            raw = res.read().decode("utf-8")
            parsed = json.loads(raw) if raw.strip() else None
            return res.status, parsed, dict(res.headers)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode("utf-8", "replace"), dict(e.headers or {})
    except urllib.error.URLError as e:
        # Worth telling these apart, because the fixes are nothing alike. A
        # name that does not resolve is a typo in SUPABASE_URL: a paused
        # project still resolves and still answers, it just answers with an
        # error, which lands in HTTPError above rather than here.
        sys.exit("could not reach %s: %s\n%s" % (
            BASE, e.reason,
            "That host does not resolve - check SUPABASE_URL against "
            "Project Settings -> API."
            if "getaddrinfo" in str(e.reason)
            else "The project may be paused: a free project sleeps after a "
                 "week with no traffic, and opening the dashboard wakes it."))


def count(table, key):
    """How many rows, without transferring them.

    `count=exact` puts the total in Content-Range as `0-0/460`, so this costs
    one row on the wire no matter how large the table is.
    """
    status, body, headers = request(
        "GET", "%s?select=*" % table, key,
        prefer="count=exact", extra={"Range": "0-0"})
    if status not in (200, 206):
        sys.exit("could not count %s: %s %s" % (table, status, body))
    span = headers.get("Content-Range", "")
    if "/" not in span:
        sys.exit("no count came back for %s (Content-Range: %r)" % (table, span))
    return int(span.rsplit("/", 1)[1])


def from_the_files():
    """What the files on disk hold, which is the only truth to compare against."""
    totals = {"concept": 0, "edge": 0, "card": 0, "exam": 0}
    bundles = []
    for path in sorted(glob.glob(os.path.join(CONTENT, "*.json"))):
        bundle = json.load(io.open(path, encoding="utf-8"))
        bundles.append(os.path.basename(path))
        totals["concept"] += len(bundle.get("concepts", []))
        totals["edge"] += len(bundle.get("edges", []))
        totals["card"] += len(bundle.get("cards", []))
        totals["exam"] += len(bundle.get("exams", []))
    return bundles, totals


# ------------------------------------------------------------------- steps --

def tables_exist():
    """The one failure worth telling apart from every other.

    A missing table means the key *worked* - it got past authentication and
    failed on schema - so this is a different instruction from a 401.
    """
    status, body, _ = request("GET", "bundle_index?select=name&limit=1", SECRET)
    if status == 200:
        return
    if status in (401, 403):
        sys.exit("the secret key was refused (%s). Settings -> API -> "
                 "service_role / secret.\n%s" % (status, body))
    sys.exit(
        "the tables are not there yet (%s).\n\n"
        "PostgREST cannot run DDL, by design, so this one step is a person "
        "clicking:\n"
        "  Supabase dashboard -> SQL Editor -> paste db/schema.sql -> Run\n"
        "  then the same with db/accounts.sql\n"
        "Both are safe to run twice. Then run this again.\n\n%s" % (status, body))


def verify(bundles, totals):
    """Read back through the same view the app reads, and compare."""
    wrong = []

    for table, expected in sorted(totals.items()):
        got = count(table, SECRET)
        mark = "ok " if got == expected else "NO "
        print("  %s %-8s %4d  (files: %d)" % (mark, table, got, expected))
        if got != expected:
            wrong.append("%s: %d in the project, %d in the files" % (table, got, expected))

    # The view, not the tables. Rows that cannot be assembled into a bundle are
    # invisible to the counts above and fatal on a phone.
    status, index, _ = request("GET", "bundle_index?select=name,bytes&order=name", SECRET)
    if status != 200:
        sys.exit("bundle_index did not answer: %s %s" % (status, index))
    names = [row["name"] for row in index or []]
    print("\n  assembled bundles: %d" % len(names))
    for row in index or []:
        print("    %-18s %7d bytes" % (row["name"], row["bytes"]))
    missing = [name for name in bundles if name not in names]
    if missing:
        wrong.append("no bundle assembled for: %s" % ", ".join(missing))

    # A blank shelf files every roadmap under "More" on the picker, silently.
    # It was blank for two days once, and nothing but the picker showed it.
    status, shelves, _ = request("GET", 'exam?select=id,"group"', SECRET)
    if status != 200:
        sys.exit("could not read the shelves: %s %s" % (status, shelves))
    blank = [row["id"] for row in shelves or [] if not (row.get("group") or "").strip()]
    if blank:
        wrong.append("%d roadmaps have no shelf (they would all file under "
                     "'More'): %s" % (len(blank), ", ".join(sorted(blank)[:5])))
    else:
        groups = sorted({row["group"] for row in shelves or []})
        print("\n  shelves: %s" % ", ".join(groups))

    return wrong


def probe_the_publishable_key():
    """Prove the key that ships inside the app can read and cannot write.

    Returns a list of problems, empty when the key behaved.
    """
    problems = []

    status, body, _ = request("GET", "bundle_index?select=name&limit=1", ANON)
    if status == 200:
        print("  ok  the publishable key can read the bundles")
    else:
        problems.append("the publishable key cannot read (%s): %s - the app "
                        "would fetch nothing. Check the grants at the bottom of "
                        "schema.sql." % (status, body))

    status, body, _ = request(
        "POST", "bundle", ANON,
        body=[{"name": PROBE, "about": "row level security probe", "format": 1}],
        prefer="return=minimal")

    if status in (401, 403) or (status == 400 and "42501" in str(body)):
        print("  ok  and is refused when it tries to write (%s)" % status)
    else:
        problems.append(
            "THE PUBLISHABLE KEY COULD WRITE (%s). It is compiled into every "
            "APK, so anybody with the app can rewrite the syllabus. Row level "
            "security is off, or a policy grants insert. Re-run db/schema.sql "
            "and check the policies at the bottom of it." % status)

    # Whether it was written or not, it does not stay. Deleting with the secret
    # key so this cleans up after the case that matters.
    request("DELETE", "bundle?name=eq.%s" % urllib.parse.quote(PROBE), SECRET)
    return problems


def main():
    print("free stack: %s\n" % BASE)

    tables_exist()

    # Same source, same writes as the documented path. Imported rather than
    # copied so there is one place that knows the shape of a bundle.
    print("---- pushing the content ----")
    sys.path.insert(0, HERE)
    import push  # noqa: E402  (after the env check above, which it also makes)
    push.main()

    bundles, totals = from_the_files()
    print("\n---- reading it back ----")
    wrong = verify(bundles, totals)

    print("\n---- the key that ships in the app ----")
    if ANON:
        wrong += probe_the_publishable_key()
    else:
        print("  -   SUPABASE_ANON_KEY is not set, so nothing checked whether "
              "the key\n      shipped in the app can write. Set it and run "
              "again before a build.")

    if wrong:
        print("\n%d problem%s:" % (len(wrong), "" if len(wrong) == 1 else "s"))
        for problem in wrong:
            print("  - %s" % problem)
        sys.exit(1)

    print("\nEverything agrees with the files.\n")
    print("Point a build at it:\n")
    print("  cd app")
    print("  flutter build apk --split-per-abi --release \\")
    print("    --dart-define=BRAIN_SUPABASE_URL=%s \\" % BASE)
    print("    --dart-define=BRAIN_SUPABASE_KEY=<the publishable key>")
    print("\nA build without those two flags makes no network requests at all "
          "and runs\non the content it ships with. That is the default.")


if __name__ == "__main__":
    main()

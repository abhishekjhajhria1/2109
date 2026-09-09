"""Pushes the content files into a Supabase project over PostgREST.

The alternative to `psql -f db/seed.sql`, for when there is no Postgres client
on the machine — which on Windows is most of the time. Same source, same result,
no 500KB file to paste into a browser.

    export SUPABASE_URL=https://<ref>.supabase.co
    export SUPABASE_SECRET_KEY=sb_secret_...
    python db/push.py

**The secret key is required and is the point.** Row level security allows
`select` and nothing else, so the publishable key cannot write content — which
is the whole reason it is safe to ship. Writing needs the key that bypasses
those policies, and that key belongs in an environment variable on one machine
and nowhere else. It is read from the environment rather than an argument so it
does not land in a shell history file.

Tables must exist first: `db/schema.sql`, once, in the SQL editor or through
psql. PostgREST cannot run DDL, by design.

Idempotent. Each bundle's rows are deleted before its own are written, so a
concept removed from a file is removed from the project, and running it twice
leaves the same rows.
"""

import glob
import io
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request

CONTENT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "content")

# PostgREST accepts an array per request. Large enough that the whole syllabus
# is a handful of round trips, small enough to stay well inside any body limit.
CHUNK = 200


def env(name):
    value = os.environ.get(name, "").strip()
    if not value:
        sys.exit("%s is not set. See the docstring at the top of this file." % name)
    return value


BASE = env("SUPABASE_URL").rstrip("/")
KEY = env("SUPABASE_SECRET_KEY")


def call(method, path, body=None, prefer=None):
    """One PostgREST request. Raises with the server's own message, which is
    always more useful than anything this could say instead."""
    url = "%s/rest/v1/%s" % (BASE, path)
    data = json.dumps(body).encode("utf-8") if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("apikey", KEY)
    req.add_header("Authorization", "Bearer " + KEY)
    req.add_header("Content-Type", "application/json")
    if prefer:
        req.add_header("Prefer", prefer)
    try:
        with urllib.request.urlopen(req, timeout=60) as res:
            raw = res.read().decode("utf-8")
            return json.loads(raw) if raw.strip() else None
    except urllib.error.HTTPError as e:
        detail = e.read().decode("utf-8", "replace")
        sys.exit("%s %s -> %s\n%s" % (method, path, e.code, detail))


def insert(table, rows):
    """Upserts rows, in chunks. `merge-duplicates` makes a rerun a no-op rather
    than a conflict."""
    for at in range(0, len(rows), CHUNK):
        call("POST", table, rows[at:at + CHUNK],
             prefer="resolution=merge-duplicates,return=minimal")


def main():
    print("pushing to %s" % BASE)
    totals = {}

    for path in sorted(glob.glob(os.path.join(CONTENT, "*.json"))):
        name = os.path.basename(path)
        bundle = json.load(io.open(path, encoding="utf-8"))

        call("POST", "bundle", [{
            "name": name,
            "about": bundle.get("about", ""),
            "format": bundle.get("format", 1),
        }], prefer="resolution=merge-duplicates,return=minimal")

        # Everything this bundle owns, before writing its own. Order matters:
        # edges and cards point at concepts, and exam_concept rows go with the
        # exam that cascades them.
        q = urllib.parse.quote(name)
        for table in ("edge", "card", "exam", "concept"):
            call("DELETE", "%s?bundle=eq.%s" % (table, q))

        concepts = [{
            "id": c["id"],
            "bundle": name,
            "title": c.get("title", ""),
            "aliases": c.get("aliases", []),
            "explanation": c.get("explanation"),
        } for c in bundle.get("concepts", [])]

        edges = [{
            "bundle": name,
            "from_id": e["from"],
            "to_id": e["to"],
            "kind": e["kind"],
        } for e in bundle.get("edges", [])]

        cards = [{
            "id": c["id"],
            "bundle": name,
            "concept": c["concept"],
            "prompt": c["prompt"],
            "answer": c["answer"],
        } for c in bundle.get("cards", [])]

        exams = [{
            "id": x["id"],
            "bundle": name,
            "name": x.get("name", x["id"]),
            "blurb": x.get("blurb", ""),
            # The shelf the picker files it under. No quoting needed here the
            # way there is in SQL - PostgREST takes it as a JSON key.
            "group": x.get("group", ""),
        } for x in bundle.get("exams", [])]

        scope = [{
            "exam": x["id"],
            "concept": s["concept"],
            "weight": s["weight"],
            "papers_in_ten": s.get("papers_in_ten", 0),
            "formats": s.get("formats", []),
        } for x in bundle.get("exams", []) for s in x.get("concepts", [])]

        # Concepts first: everything else references them.
        insert("concept", concepts)
        insert("edge", edges)
        insert("card", cards)
        insert("exam", exams)
        insert("exam_concept", scope)

        for key, rows in (("concepts", concepts), ("edges", edges),
                          ("cards", cards), ("roadmaps", exams)):
            totals[key] = totals.get(key, 0) + len(rows)
        print("  %-18s %3d concepts  %3d edges  %3d cards  %2d roadmaps"
              % (name, len(concepts), len(edges), len(cards), len(exams)))

    print("\ntotal: %s" % ", ".join("%d %s" % (v, k) for k, v in sorted(totals.items())))

    # Read it back through the same view the app reads, so a push that wrote
    # rows nobody can assemble into a bundle is visible here rather than on a
    # phone.
    index = call("GET", "bundle_index?select=name,bytes&order=name")
    print("\nbundle_index:")
    for row in index or []:
        print("  %-18s %7d bytes" % (row["name"], row["bytes"]))


if __name__ == "__main__":
    main()

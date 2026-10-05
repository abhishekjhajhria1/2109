# Update the roadmaps, so the Atlas grows and two roadmaps link

**When:** you add a roadmap, add concepts to one, or want two roadmaps that
care about the same things to be joined.

**You need:** this repository, Node and push access. **Nothing on Cloudflare
is edited by hand**: the Worker `11x` rebuilds the whole syllabus from
`master` on every push (`publish-the-content.md` says how it is wired).

**The deeper references:** the format in full is `content/README.md`; the
prompt to give an AI or a person who writes a bundle is
`docs/content-worker-prompt.md`; the host is `publish-the-content.md`. This page
is the order to use them in, and the rules that decide how the Atlas and the
links come out.

---

## The loop

```bash
# 1. Edit a bundle, or write a new one to docs/content-worker-prompt.md.
$EDITOR content/gmat-quant.json

# 2. Check it while you write - about a second, nothing built.
node tools/check-content.cjs gmat-quant

# 3. See what is unlinked, across everything or between two roadmaps.
node tools/links.cjs
node tools/links.cjs gmat statistics

# 4. Only if a UPSC roadmap changed: rebuild Domain Expansion.
node tools/overlays.cjs

# 5. The whole library together, then the core's own tests.
node tools/build-content-site.cjs
cargo test -p brain-wire

# 6. Ship: commit, and get it onto master.
git add content/
git commit -m "Statistics and GMAT quant share their averages"
git push origin master
```

Cloudflare builds on the push and the syllabus is live in about a minute.
Check the host, not the dashboard:

```bash
curl -sS https://11x.jhajhria2112.workers.dev/content/index.json | head -5
curl -sS https://11x.jhajhria2112.workers.dev/content/catalog.json | head -5
```

**Every phone fetches it after its first frame and switches on its next
launch** - no app update and no store review. A bundle's `version` is the
sha256 of its bytes, so any change at all is seen.

**Cloudflare deploys whatever reaches `master`**, green or not, so steps 2 and
5 are the only gate between an edit and every phone. And a branch is not
`master`: on 5 Oct 2026 `richer-map` held six changed content files - the
examples, hooks and diagrams for the older bundles - that no phone had yet.

---

## The keys

### A bundle - one file in `content/`

```json
{ "format": 1, "about": "...", "concepts": [], "edges": [], "cards": [], "exams": [] }
```

UTF-8, two-space indent. **`format` stays 1**: it is raised only when an old
app reading the file would be *wrong*, not merely poorer, and a higher number
makes every older app refuse the file whole.

### A concept - one idea, five to fifteen minutes, testable by one card

| Key | Required | Rule |
|---|---|---|
| `id` | yes | `prefix/district/concept`, lowercase, hyphens inside a segment. **Permanent**, and unique across `content/` |
| `title` | yes | What a textbook calls it, at most 40 characters. **Unique across `content/`**, ignoring case |
| `aliases` | write them | Two to five other names a student types or says |
| `explanation` | write it | Two or three paragraphs split by a blank line, 80 to 200 words, plain prose - no markdown, lists or links |
| `example` | write it | 40 to 80 words from daily life, the situation first |
| `hook` | write it | At most 25 words that make it stick |
| `diagram` | for about four in ten | `flow`, `cycle`, `tree` or `compare`; the shape rules are in `docs/content-worker-prompt.md` |

### An edge - `{ "from": "...", "kind": "...", "to": "..." }`

| `kind` | Reads as | What it does | What it costs |
|---|---|---|---|
| `requires` | `from` must be understood before `to` | Orders the Path; builds the tree inside a district | If `from` lives in another bundle, every path holding `to` downloads that bundle too |
| `part_of` | `from` is a component of `to` | *Made of* on the concept page | Nothing: across bundles it travels as a border |
| `example_of` | `from` illustrates `to` | *Shown by* on the concept page | Nothing |
| `contradicts` | the two conflict | Nothing drawn yet | Nothing |

`requires` must never loop, anywhere in `content/`: a loop is refused at load,
because there is no order to learn it in.

### A card

```json
{ "id": "gq-averages-4", "concept": "quant/arithmetic/averages",
  "prompt": "...", "answer": "..." }
```

Three per concept, two at least. Prompt at most 30 words, answer at most 45,
and **the answer gives the reason**. Card ids are unique across `content/`.

### When, who, what led to what, and district names (ADR-0107)

Keys today's loader ignores and `check-content.cjs` checks, so an older app
reads the bundle unchanged and is merely poorer:

| Key | Where | Rule |
|---|---|---|
| `when` | a concept | `{ "from": year, "to": year, "approx": true }`; negative years are BCE; `to` never before `from` |
| `sources` | a concept | `[{ "title", "by", "year", "kind" }]`; `kind` is `book`, `paper`, `law`, `standard`, `talk` or `site` |
| `facet` | a concept | `idea`, `theorem`, `problem`, `work`, `discovery`, `event`, `practice` or `place` |
| `lineage` | the bundle | `[{ "from", "to", "why" }]`: *from led to to*, an influence in time, never a prerequisite. `why` is one sentence and required; one end lives in this bundle; never backwards in time; never a loop. It orders nothing and pulls no download: across bundles it travels in `borders.json` as `led_to` |
| `districts` | the bundle | `[{ "prefix", "title", "curious", "order" }]`: a district's name, and for How things work its area and place on the Curious screen. A prefix is named once across `content/` |

**Never put a fifth kind in `edges`**: the loader refuses a whole bundle with
an unknown edge kind, which is why what-led-to-what lives in `lineage`.

### A roadmap - one entry in `exams`

| Key | Rule |
|---|---|
| `id` | Lowercase with hyphens, permanent - it becomes `paths/<id>.json` |
| `name` | At most 36 characters; what the picker shows |
| `blurb` | At most 60 characters |
| `group` | The shelf: `Exams`, `UPSC`, `Polymath`, `Medicine (MBBS)`, `Engineering`, `Careers and roles`, `Languages and platforms`, `Systems`, `Hardware and electronics`, `Data and AI`, `Craft`, `Product and life`. A new name is drawn after these, never dropped |
| `concepts[]` | `{ "concept": id, "weight": "core" \| "common" \| "occasional" \| "rare", "papers_in_ten": n }` - `papers_in_ten` only when you really know it; leave `formats` out |

**A roadmap may weight any bundle's concepts.** That one rule is most of
what the next two sections are about.

---

## The pattern that makes the Atlas grow as expected

The Atlas is a pure function of the content (ADR-0091). Write the content
this way and it draws itself:

1. **A district is the first two segments of an id** - every concept under
   `upsc/constitution/` is one district, drawn as one circle. **Keep a
   district to twenty concepts**; past that it draws as a knot. Plan the
   districts before the prose, named for what a textbook calls the parts:
   `upsc/ancient-india/`, `upsc/medieval-india/`, not eighty `upsc/history/`.
2. **Inside a district, `requires` makes a tree.** Foundations sit in the
   middle and what stands on them one ring further out, so distance from the
   middle is depth. A district with no `requires` inside it falls back to a
   plain spiral. Every concept joins at least one other.
3. **Districts sit beside the districts they link to.** The most-linked goes
   first, and each next one beside what it links to most. **A district with
   no link out floats as an island**, so the edges between districts are
   what put related subjects next to each other.
4. **An associative edge to another bundle is drawn as a road off the edge
   of the sheet** (`borders.json`): the far concept's name and where it
   lives, offered to the reader. It costs no download.
5. **A reader's map holds only the bundles their roadmaps need.** Choosing a
   roadmap adds its districts, and they settle beside whatever they link to.
6. **An id never changes.** Renaming one unlights a star for everybody who
   learned it and moves the map under them. Add the new id and leave the
   old one.

---

## Linking two roadmaps that care about the same things

From strongest to lightest:

1. **The same idea is one concept, and both roadmaps weight it.** Never write
   a second concept for an idea that exists. The star lights once for both
   roadmaps, and when a reader adds the second, the picker tells them how
   much of it is *already done*. The checker refuses a second *title*; a
   shared *alias* is how a duplicate slips through, and `links.cjs` lists
   every one.
2. **Your idea stands on theirs: `requires`, from their concept to yours.**
   Never the other way. A `requires` whose `to` is somebody else's concept
   makes their roadmap download your bundle; `check-content.cjs` lists any.
3. **Related but different: `part_of` or `example_of` across bundles.** Free
   to download, drawn as a road toward the other roadmap, and a real link
   once a reader holds both.
4. **A master roadmap is an overlay.** It declares no concepts and weights
   other bundles' - Domain Expansion over the five UPSC roadmaps is the
   pattern, and `node tools/overlays.cjs` rebuilds it. **Polymath** declares
   its own recipe under `overlay` in `polymath.json` (`of`, `spine`,
   `doors`): spine concepts core or common, the rest occasional or rare,
   every How things work page rare.

### What to do with each thing `links.cjs` finds

| It says | Do this |
|---|---|
| **Same name, two concepts** in two bundles | If it is one idea at one size, weight the older concept in the newer roadmap and join the two with `part_of`, so history on either still counts. **Delete neither**: readers have history on both. If one is a part of the other, `part_of` from the part. If one shows the other at work, `example_of`. If the shared word is a coincidence (*parity* in arithmetic and in error checking), leave it |
| **A roadmap shares nothing** | Find what it really stands on elsewhere and weight it: `node tools/links.cjs <it> <a neighbour>` |
| **A district over twenty** | Put new concepts in a new district beside it. The ones already there stay, because ids are permanent |
| **A district with no link out** | Give it one honest edge to the district it belongs next to |

### What `links.cjs` said on 5 Oct 2026

- **9 of 72 roadmaps share no concept with any other:** `embedded`, `rust`,
  `go`, `fitness`, `android-ship`, `js-ts`, `android`, `ios` and `money`.
- **59 pairs of concepts in different bundles answer to one name, and 48 of
  them are joined by no edge.** GMAT and Statistics share no concept at all,
  yet each has its own averages, median and standard deviation.
- **One district is over twenty:** `quant/arithmetic`, with 23.
- **Four districts link nowhere:** `quant/reasoning`, `life/interview`,
  `life/fitness` and `tech/andship`.

Run it again rather than trusting these numbers.

---

## Never

- Rename or delete a concept id, or a roadmap id.
- Write a second concept for an idea that exists.
- Point a `requires` edge at another bundle's concept as its `to`.
- Loop `requires`, anywhere.
- Raise `format`.
- Put markdown, lists or links in prose; invent a number, a date, an
  article, a dose or a quotation.
- Edit anything on Cloudflare by hand, or push to `master` without steps 2
  and 5.

---

## A new roadmap, from nothing

The smallest bundle that loads, joins and shows on the picker:

```json
{
  "format": 1,
  "about": "Borrowing for students: what a loan costs, month by month.",
  "concepts": [
    { "id": "life/loans/emi", "title": "Loan EMIs",
      "aliases": ["equated monthly instalment", "EMI"], "explanation": "...", "example": "...", "hook": "..." }
  ],
  "edges": [
    { "from": "life/money/compound", "kind": "requires", "to": "life/loans/emi" }
  ],
  "cards": [
    { "id": "lloan-001", "concept": "life/loans/emi", "prompt": "...", "answer": "..." }
  ],
  "exams": [
    { "id": "borrowing", "name": "Borrowing", "blurb": "What a loan costs, month by month",
      "group": "Product and life", "concepts": [
        { "concept": "life/loans/emi", "weight": "core" },
        { "concept": "life/money/compound", "weight": "common" } ] }
  ]
}
```

It weights an existing concept from another bundle (`life/money/compound`, in
`study.json`) and stands on it, because an EMI is compound interest paid
back in equal parts, rather than writing compound interest a second time.

## Handing it to a writer

Give an AI agent or a person `docs/content-worker-prompt.md` with one
assignment block - the prefix, the card prefix, what it covers and the
roadmaps - and ask for `node tools/check-content.cjs <bundle>` clean and
`node tools/links.cjs` run before they report back. Then you run step 5 and
ship.

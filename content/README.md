# content

The syllabus. **Content, not user data** — it ships with the app, never through
the op log, and every reader on a release has the same one.

That distinction is the whole reason this directory exists rather than the
concepts arriving as ops. A concept graph is a fact about a subject; a
temperature is a fact about a person. Putting the first in the second's log
would mean every reader carrying a copy of the syllabus in their own history,
re-synced on every device, and un-updatable without rewriting the past.

## The format

One JSON file, read by two different things for two different reasons:

| Reader | Takes | Why |
|---|---|---|
| `brain-core`, via `brain_load_content` | everything except `exams[].name`, `exams[].blurb` and `exams[].group` | The graph, the deck, each exam's weighting, what every concept is **called** (ADR-0026, because the core has to match prose against names) and what each one **is** (ADR-0034). It stores and returns those strings; it renders nothing. |
| The surface (`app/lib/core/view.dart`) | `exams[].id`, `exams[].name`, `exams[].blurb`, `exams[].group` | The picker's display names and the shelf each one sits on — the things the core drops. Everything else it needs, it asks the core for. |

One file, two readers, and no second source of truth about which concepts
exist. A title present here for an id the core rejects is caught by
`cargo test -p brain-wire`.

```json
{
  "format": 1,
  "concepts": [
    {
      "id": "quant/arithmetic/fractions",
      "title": "Fractions",
      "aliases": ["fraction", "vulgar fraction"],
      "explanation": "A fraction is a division that has not been carried out yet..."
    }
  ],
  "edges": [
    { "from": "quant/arithmetic/fractions", "kind": "requires", "to": "quant/arithmetic/ratio-proportion" }
  ],
  "cards": [
    {
      "id": "gq-fractions-1",
      "concept": "quant/arithmetic/fractions",
      "prompt": "What is 3/4 of 60?",
      "answer": "45"
    }
  ],
  "exams": [
    {
      "id": "cat",
      "name": "CAT Quant",
      "blurb": "arithmetic-heavy, no data sufficiency",
      "group": "Exams",
      "concepts": [
        {
          "concept": "quant/arithmetic/fractions",
          "weight": "core",
          "papers_in_ten": 9,
          "formats": ["problem_solving"]
        }
      ]
    }
  ]
}
```

### A page that teaches (ADR-0097)

A concept may also carry `example` (a daily-life example, plain prose, 40 to
80 words), `hook` (one line to remember it by) and `diagram` - a `flow`,
`cycle`, `tree` or `compare` table - which the core checks at load and lays
out, so a surface only draws boxes where it is told:

```json
"diagram": { "kind": "flow", "caption": "From bill to Act",
  "nodes": [{"id": "intro", "label": "Introduced"}, {"id": "assent", "label": "President's assent"}],
  "edges": [{"from": "intro", "to": "assent", "label": "both houses"}] }
```

The shape rules (box counts, label lengths, one root for a tree, no loop in a
flow, no arrows in a cycle, rows as long as columns) are in
`crates/core/src/diagram.rs` and `tools/check-content.cjs`. **Write new
bundles to `docs/content-worker-prompt.md`**, link them to the others by
`docs/runbooks/update-the-roadmaps.md`, and run
`node tools/check-content.cjs <bundle>` while you write - it checks all of
`content/` in about a second with nothing built.

`cards`, `exams`, `aliases`, `explanation` and `group` are all optional. A bundle
published before any of them existed still loads — a reader on one simply has no
deck, no exam to pick, or no paragraph under a name, which is exactly where they
already were. That is why none of them bumped `format`.

**The rule, from [ADR-0034](../docs/adr/0034-prose-in-the-content-bundle.md):
bump `format` only when an old build reading the new bundle would be *wrong*,
not merely *poorer*.** The number is not a changelog, it is a refusal — a
build rejects any bundle numbered above it, whole. Spend that only when the
alternative is a build that reads the file and gets it wrong: the meaning of an
existing field changing, or a new field that constrains something an old build
would otherwise do incorrectly.

## Explanations

`concepts[].explanation` is what the idea **is**, in a paragraph a curator
wrote. Plain prose, blank lines between paragraphs, no markup of any kind —
the moment prose needs structure it needs a format decision rather than a
convention.

It reaches every surface on `brain_concept`, so no screen ships prose of its
own. `null` is the ordinary answer and means nobody has written one; a **blank**
one is refused at load, naming the concept, so that absent and blank cannot
arrive as the same thing. `load_content` reports `explained` beside `named`, so
a typo'd key shows up as a number that did not move rather than as a blank page
weeks later.

## The four edge kinds

Only `requires` constrains learning order. The other three exist so an explainer
page has something to say.

| Kind | `from` → `to` reads as | Shows up as |
|---|---|---|
| `requires` | **from** must be understood before **to** | "Rests on", and the whole roadmap ordering |
| `part_of` | **from** is a component of **to** | "Made of" — the cutaway |
| `example_of` | **from** illustrates **to** | "Shown by" |
| `contradicts` | the two conflict | nothing yet |

`requires` edges must form a DAG. A cycle is **refused at load**, not repaired:
a loop means there is no order to learn them in, and silently dropping one edge
to break it would teach the wrong thing forever.

## The `exams` block, and what it is for

One shared concept graph, several exams' opinions about it — ADR-0003, and the
reason GMAT, GRE and CAT cost roughly 1.3x one exam rather than 3x. The
concepts and edges are exam-agnostic; `exams` is the only place they differ.

| Field | Read by | Meaning |
|---|---|---|
| `id` | the core | What an `ExamChosen` op names. Permanent, like a concept id. |
| `name`, `blurb` | the surface | What the picker shows. The core drops both. |
| `group` | the surface | Which shelf the picker files it under. **Authored, never derived** — see below. Absent means the shelf called *More*. |
| `concepts[].weight` | the core | `rare`, `occasional`, `common` or `core`. Four coarse bands, deliberately: weighting is a judgement from past papers, and false precision here would invite false precision downstream. |
| `concepts[].papers_in_ten` | the core | Roughly how many of the last ten papers contained it. `0` means nobody counted. Shown because "appears in 8 of the last 10" persuades where a weight label does not. |
| `concepts[].formats` | the core | `problem_solving`, `data_sufficiency`, `data_interpretation`, `quant_comparison`, `reading_comprehension`, `critical_reasoning`, `sentence_correction`, `text_completion`, `logical_reasoning`. |

A misspelled weight or format is **refused at load**, not defaulted. A typo
landing silently on `rare` would put a core concept at the bottom of every
roadmap, and nothing downstream could tell that from a curator's judgement.

A concept weighted here but absent from `concepts` is caught by
`cargo test -p brain-wire --test exam_scope`. That failure is otherwise silent:
the syllabus loads, the roadmap ranks a concept no edge mentions, and it sits at
the top of Path forever with nothing behind it.

**Nothing weights a concept for an exam that does not test it.** GMAT Focus has
no geometry, so `gmat` simply omits those eight ids — that is what makes the
census honest for a GMAT reader, and it is why the three exams here have
different lengths.

### An overlay may weight a concept another bundle declared

`exams[].concepts[].concept` is an id, and an id is global (ADR-0003). It does
not have to be an id *this file* declares. `lld` and `hld` have weighted
`tech/dsa/complexity` from `tech-roles.json` since they were written, and
`information` in `hard-won.json` is built mostly this way: four of its eight
concepts are the `world/signal/…` set in `curious.json`.

**This is the only legal way for two roadmaps to want the same idea**, and it is
not a preference — `no_two_concepts_are_called_the_same_thing` in
`crates/wire/tests/bundles.rs` refuses the alternative outright. A second
concept called Compression would split one reader's history across two stars.

It also means a bundle can be given an overlay by a file it has never heard of.
`curious.json` still ships no `exams` block of its own, which is what makes it
the curious half; `hard-won.json` is what put four of its concepts into a
syllabus, and the comment in `_bundledContent` says so rather than letting the
older claim stand.

## Shelves, and why the group is authored

Three roadmaps are a list. Fifty-one are a wall — DevOps lands between
Databases and Frontend, and somebody who came to learn Python reads twenty names
to find out that it is there. So the picker files them on shelves, and `group`
is the shelf.

**It is a field on the exam, beside `name`, and not something derived from the
id.** A prefix cannot know that Statistics belongs next to machine learning
rather than next to GMAT quant; a curator decides that, and deriving it would
leave nobody able to move it. It is a display fact, like `name`, so the core
drops it and renders nothing.

The eleven shelves in use, and every exam is on one of them:

| Shelf | Holds |
|---|---|
| `Exams` | `gmat`, `gre`, `cat` |
| `UPSC` | `upsc-domain-expansion` (the whole syllabus, an overlay in `upsc.json`), `upsc-history`, `upsc-geography`, `upsc-polity`, `upsc-economy`, `upsc-ethics` |
| `Medicine (MBBS)` | one roadmap per subject, from `mbbs-*.json` |
| `Engineering` | `engg-maths`, `engg-mech`, `engg-civil`, `engg-chem`, `cse-core` |
| `Careers and roles` | `role-sde1`, `role-sde2`, `role-fde`, `role-data-analyst`, `role-ml-engineer`, `role-devops-sre`, `role-product-manager`, `role-ui-ux` |
| `Languages and platforms` | `frontend`, `backend`, `python`, `js-ts`, `android`, `ios`, `rust`, `go`, `android-ship` |
| `Systems` | `devops`, `cs`, `security`, `net`, `linux`, `cloud`, `dsa`, `lld`, `hld`, `diagnosis`, `information` |
| `Hardware and electronics` | `circuits`, `analog`, `digital`, `signals`, `dsp`, `control`, `power`, `rf`, `pcb`, `embedded` |
| `Data and AI` | `databases`, `ml`, `data`, `data-eng`, `llm`, `statistics` |
| `Craft` | `git`, `testing`, `ux`, `writing`, `speaking`, `sharp-edges` |
| `Product and life` | `pm`, `money`, `gtm`, `interview`, `econ`, `fitness` |
| `Polymath` | `polymath` (an overlay in `polymath.json`, built from its own `overlay` recipe), `math-everywhere`, `patterns`, and the rest of ADR-0106's twelve as they land |

`UPSC`, `Medicine (MBBS)`, `Engineering` and `Careers and roles` arrived on
27-28 Sep 2026 (ADR-0097) and are drawn straight after `Exams`: each of the
first three is a whole syllabus somebody arrives to finish, and a role is the
reason somebody opens the skill shelves at all. **Domain Expansion** - the
owner's name for the UPSC master path - is an overlay: `upsc.json` declares no
concepts and weights every concept the five UPSC roadmaps weight, at the
heaviest weight any of them gives. `node tools/overlays.cjs` rebuilds it, and
must be run whenever a UPSC bundle's roadmap changes; `--check` says whether
it is current.

`Hardware and electronics` is drawn below `Systems` rather than at the end:
somebody who came for software should not scroll past ten roadmaps about
circuits, and somebody who came for circuits is looking for a heading rather
than scanning for a name.

The order they are drawn in is a judgement and lives in the surface
(`_shelfOrder` in `app/lib/screens/arrival.dart`), not here: exams first,
because somebody preparing for one arrived for exactly that. **A shelf named in
a bundle that the surface has not heard of is drawn after the ones it knows,
never dropped** — a new group must appear as a heading rather than swallow the
roadmaps under it.

## When, who and what led to what

Since ADR-0107 a bundle may also carry `districts` (each district's name, and
for How things work its area on the Curious screen), and a concept `when`,
`sources` and `facet`; a bundle may carry `lineage`, what led to what with a
sentence saying why. Today's loader ignores all of them, so no format was
bumped. The rules are in `docs/runbooks/update-the-roadmaps.md` and
`tools/check-content.cjs` enforces them.

## Ids are paths, and they are permanent

`section/topic/concept`, lowercase, hyphens inside a segment. They are the join
key between the syllabus, every user's log, and every archive ever exported.

**Renaming an id orphans every op that mentions it** — the concept goes unlit
and the person's history silently detaches from it. There is no migration for
content because content is not versioned per user. Add a new id and leave the
old one; do not rename.

## What is here, and what is not

`gmat-quant.json` is a **starter graph, not the syllabus.** It covers the
arithmetic and algebra spine of GMAT Quant — the part where prerequisite order
is uncontroversial and can be written down correctly without a curriculum
specialist. It is deliberately small and deliberately correct rather than large
and plausible.

Not here, and each one is real work:

- **The rest of quant**, and all of verbal and data insights.
- **GRE and CAT beyond quant.** All three exams are weighted over the same
  quant spine, which is real and shippable. Verbal, DILR and data insights are
  not here for any of them.
- **Curated weighting.** The three overlays were written against how these
  exams are generally understood, not against a paper-by-paper count. They are
  honest bands, not measurements; `papers_in_ten` is banded from the weight
  rather than counted, and says so.
- **Nothing, on prose.** This was the largest gap in the project and it is
  closed: all 460 concepts across all eight bundles carry an `explanation`, so
  no concept sheet opens blank. No test can see a *missing* one — absent is
  legal and only blank is refused — so the way this stays true is that a new
  bundle is written with prose rather than having it added later.

`DECISIONS.md` says the syllabus is the moat, not the code. This is the first
few metres of it.

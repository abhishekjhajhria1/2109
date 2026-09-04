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
| `brain-core`, via `brain_load_content` | everything except `exams[].name` and `exams[].blurb` | The graph, the deck, each exam's weighting, what every concept is **called** (ADR-0026, because the core has to match prose against names) and what each one **is** (ADR-0034). It stores and returns those strings; it renders nothing. |
| The surface (`app/lib/core/view.dart`) | `exams[].id`, `exams[].name`, `exams[].blurb` | The picker's display names, which are the one thing the core drops. Everything else it needs, it asks the core for. |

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

`cards`, `exams`, `aliases` and `explanation` are all optional. A bundle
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
- **Explainer prose for the syllabus.** The format has a place for it now and
  `curious.json` uses it for all thirty-three of its concepts, but not one
  concept in `gmat-quant.json`, `roadmaps.json`, `tech-roles.json` or
  `study.json` is explained — 33 of 280. A workings page for those still draws structure and temperature
  around a name with no paragraph under it.

`DECISIONS.md` says the syllabus is the moat, not the code. This is the first
few metres of it.

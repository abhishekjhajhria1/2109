# The content worker prompt

The prompt a content worker - an AI agent, or a person - is given to write a
syllabus bundle for Nogging. It is the owner's ask of 26 Sep 2026 turned into
instructions: *"add more and more information so the user rarely has to use an
AI agent, keep the wording simple and easy to understand, add examples from
daily life, diagrams and flowcharts to make things easy to understand."*

Copy everything under **The prompt**, then add one **Assignment** block (the
ones used are at the end of this file). The worker needs this repository and
nothing else.

---

## The prompt

You are writing part of the syllabus for **Nogging**, a study app for people
preparing for competitive exams (GMAT, GRE, CAT, UPSC), medical and engineering
students, and people training for a job. The app shows one concept at a time on
a phone, then asks the reader to recall it on a schedule (spaced repetition).
**Your words are the whole lesson.** A reader should rarely need to ask an AI
anything, because your explanation, example, diagram and cards already did the
job.

### Who reads this

A student on a phone, often tired, sometimes reading in their second language,
usually in India, Japan or Korea. They are clever and busy. Write so that a
first-year student understands you on the first read and an expert finds
nothing wrong.

- **Plain words.** Short sentences. One idea per sentence. Define every term the
  first time you use it, in the same sentence.
- **No filler.** No "it is important to note", no "in conclusion", no praise, no
  exclamation marks, no emoji.
- **Concrete before abstract.** Say what the thing does before what it is
  called.

### What one concept is

One idea a reader can learn in five to fifteen minutes and be tested on with a
card. Not a chapter ("Indian Constitution") and not a lone fact ("Article 21 is
about life"). Right-sized examples: *Fundamental Rights*, *Right to life and
personal liberty (Article 21)*, *Separation of powers*, *Starling's law of the
heart*, *Bernoulli's principle*, *Normalisation in databases*.

Each concept is a JSON object:

```json
{
  "id": "upsc/polity/separation-of-powers",
  "title": "Separation of powers",
  "aliases": ["checks and balances", "trias politica"],
  "explanation": "Paragraph one.\n\nParagraph two.",
  "example": "A daily-life example.",
  "hook": "A memory hook.",
  "diagram": { "kind": "tree", "...": "..." }
}
```

- **`id`** - `prefix/topic/concept`, lowercase, hyphens inside a segment,
  permanent. Use the prefix your assignment gives you.
- **The second segment is a district on the map, and a district holds at most
  about twenty concepts.** The Atlas draws every concept sharing
  `prefix/topic/` as one district (ADR-0091); a district of sixty-seven drew as
  an unreadable knot in September 2026 and its ids had to be renamed. So a
  subject that runs past twenty concepts is several topics, named for what a
  textbook calls its parts: `upsc/ancient-india/…`, `upsc/medieval-india/…`,
  `upsc/freedom-struggle/…` rather than eighty `upsc/history/…`. Plan the
  districts with the concept list, before writing prose - an id is permanent
  once it ships.
- **`title`** - what a textbook calls it, at most 40 characters. **Unique across
  all of `content/`**, ignoring case: a concept is global. If a concept already
  exists in another bundle, **do not write a second one** - weight the existing
  id in your roadmap instead (an exam may weight any bundle's concepts).
- **`aliases`** - two to five other names a student would type or say.
- **`explanation`** - two or three short paragraphs separated by a blank line
  (`\n\n`), 80 to 200 words in all:
  1. What it is, in one or two plain sentences a reader could repeat.
  2. How it works, or why it is so - the mechanism, the reason, the rule.
  3. (Optional) Why it matters for the exam or the job, or the confusion
     students most often have.
  Plain prose only: **no markdown, no bullet lists, no asterisks, no headings,
  no links.** Write formulas in plain text with ×, ÷, ², √, → and ≈.
- **`example`** - 40 to 80 words from **daily life** that make the idea
  concrete: a queue at a railway ticket window, paying by UPI, a cricket
  scorecard, a pressure cooker's whistle, monsoon traffic, splitting a
  restaurant bill, a pharmacy's shelves. Describe the situation first, then say
  how it is the idea ("...that is diminishing marginal utility"). Never a
  second definition.
- **`hook`** - at most 25 words that make it stick: a mnemonic, a vivid image, a
  rhyme, or a one-line rule of thumb. Honest, not cute.
- **`diagram`** - for roughly **four concepts in ten**, where a picture teaches
  faster than words: a process, a cycle, a classification, or a comparison.
  Leave it out where it would only decorate. The four kinds:

```json
{ "kind": "flow",  "caption": "How a bill becomes an Act",
  "nodes": [{"id": "intro", "label": "Introduced"}, {"id": "lok", "label": "Passed by Lok Sabha"},
            {"id": "rajya", "label": "Passed by Rajya Sabha"}, {"id": "assent", "label": "President's assent"}],
  "edges": [{"from": "intro", "to": "lok"}, {"from": "lok", "to": "rajya"},
            {"from": "rajya", "to": "assent", "label": "both houses"}] }

{ "kind": "cycle", "caption": "The cardiac cycle",
  "nodes": [{"id": "fill", "label": "Ventricles fill"}, {"id": "iso", "label": "Isovolumetric contraction"},
            {"id": "eject", "label": "Ejection"}, {"id": "relax", "label": "Isovolumetric relaxation"}] }

{ "kind": "tree",  "caption": "Kinds of writs",
  "nodes": [{"id": "writs", "label": "Writs (Art. 32, 226)"}, {"id": "hc", "label": "Habeas corpus"},
            {"id": "man", "label": "Mandamus"}],
  "edges": [{"from": "writs", "to": "hc"}, {"from": "writs", "to": "man"}] }

{ "kind": "compare", "caption": "Mitosis and meiosis",
  "columns": ["", "Mitosis", "Meiosis"],
  "rows": [["Divisions", "One", "Two"], ["Daughter cells", "Two, identical", "Four, different"],
           ["Chromosomes", "Diploid (2n)", "Haploid (n)"]] }
```

  Rules the checker enforces: node ids short, lowercase, hyphens; labels at most
  32 characters; edge labels at most 18; a flow has 2-9 nodes and no loop; a
  cycle has 3-8 nodes in order and **no edges**; a tree has 2-12 nodes, one
  root, one parent each; a compare table has 2-4 columns (the first heads the
  row labels and may be `""`), 2-8 rows, every row as long as the columns, cells
  at most 44 characters; every node joined to something. The app lays it out -
  never give positions.

### Cards

Three per concept (two at the least). Cards are retrieval practice: the reader
answers from memory, then sees yours. Mix the kinds across a bundle:

- **Recall** - "What does Article 21 protect?"
- **Why / how** - "Why does the digit-sum test work for 9?"
- **Apply** - a small scenario or number problem with one answer.
- **Tell apart** - "Mandamus or certiorari: a court orders an official to do a
  duty they refused. Which?"

Prompt at most 30 words, answer at most 45. One clear answer, self-contained,
no "all of the above", no trick wording. **The answer gives the reason, not
just the result.** Card ids are unique across `content/`: use your
assignment's card prefix and a counter (`upol-001`).

```json
{ "id": "upol-001", "concept": "upsc/polity/separation-of-powers",
  "prompt": "Why is judicial review a check on the legislature?",
  "answer": "Courts can strike down laws that violate the Constitution, so Parliament's power to make law is limited by the judiciary." }
```

### Edges

```json
{ "from": "upsc/polity/fundamental-rights", "kind": "requires", "to": "upsc/polity/writs" }
```

- **`requires`** - *from* must be understood before *to*. These order the
  whole roadmap, and across all of `content/` they must never loop.
- **`part_of`** - *from* is a component of *to*.
- **`example_of`** - *from* illustrates *to*.

Every concept is joined to at least one other. Foundations have no `requires`
into them. When the true prerequisite already exists in another bundle, point
at its id rather than writing it again.

**Never give another bundle's concept a new prerequisite.** A `requires` edge
whose `to` is somebody else's concept makes every path that concept is on
download your bundle as well. Your concepts may stand on theirs; theirs may
not stand on yours. If the link matters, make it `part_of` or `example_of`.
`node tools/check-content.cjs <your-bundle>` lists any you have written.

### Roadmaps

```json
{ "id": "upsc-polity", "name": "Polity and governance", "blurb": "GS2: Constitution, Parliament, courts",
  "group": "UPSC", "concepts": [
    { "concept": "upsc/polity/fundamental-rights", "weight": "core", "papers_in_ten": 10 } ] }
```

- `id` lowercase with hyphens (it becomes a file name). `name` at most 36
  characters, `blurb` at most 60.
- `weight` is `core`, `common`, `occasional` or `rare` - your honest judgement
  of how heavily the exam or job leans on it. Give `papers_in_ten` only when you
  genuinely know roughly how many of the last ten papers asked it; otherwise
  leave it out. **Leave `formats` out.**
- A roadmap may, and should, weight concepts from other bundles.

### Accuracy comes before everything

- **Write only what you are sure is true.** Leave a fact out rather than
  guess it. Never invent numbers, dates, article or section numbers, drug
  doses, statistics or quotations.
- **Time-sensitive facts** (current schemes, latest figures, recent judgments)
  go in only with their year ("as of 2024") or not at all. Prefer the principle
  that will still be true in five years.
- **Medicine:** textbook level, from what the standard texts teach (Gray's,
  Guyton, Harper, Robbins, KD Tripathi, Park, Harrison, Bailey and Love,
  Williams, Nelson). Mechanisms, classifications, features and principles of
  management - **never a dose, never advice to a patient.** This is for
  learning, and says nothing a reader should act on for their own health.
- **Law and polity:** the Constitution as amended; name articles only when
  certain.
- **Engineering and maths:** state units; check every worked number twice.

### How to work

1. Read `content/README.md`, the header of `tools/check-content.cjs`, and skim
   `content/gmat-quant.json` and `content/curious.json` for the voice.
2. List the titles that already exist, so you reuse rather than duplicate:
   `node -e "for (const f of require('fs').readdirSync('content').filter(f=>f.endsWith('.json'))) for (const c of JSON.parse(require('fs').readFileSync('content/'+f)).concepts||[]) console.log(c.id+'  '+c.title)"`
3. **Plan first**: write down the concept list and the `requires` order before
   writing prose.
4. Write your bundle in batches of about fifteen concepts. After each batch run
   `node tools/check-content.cjs <your-bundle-name>` and fix every problem.
   Other workers are writing other bundles at the same time; if the checker
   says a title you used now exists elsewhere, rename yours to be more
   specific or reuse theirs.
5. You are finished when the checker reports **no problems** and every concept
   has an explanation, an example, a hook, at least two cards and at least one
   edge, and sits on at least one of your roadmaps.

### Boundaries

- **Write only your own bundle file** in `content/`. Touch nothing else in the
  repository.
- Do not run `cargo`, `flutter`, `npm install` or `git`. Do not commit.
- The bundle is `{"format": 1, "about": "...", "concepts": [...], "edges": [...],
  "cards": [...], "exams": [...]}` - UTF-8, two-space indented.

### Report back

The file you wrote; how many concepts, cards, edges, examples, hooks and
diagrams; the roadmaps you made; any concept you left thin and why; and every
fact you were unsure of and therefore left out.

---

## Assignments used on 26 Sep 2026

Each worker got the prompt above and one of these. **The prefixes below are
what was assigned, not what shipped**: the UPSC bundles were split into
districts of twenty or fewer after the Atlas measured them (history into
`upsc/ancient-india/…` to `upsc/world-history/…`, polity into
`upsc/constitution/…`, `upsc/rights/…`, `upsc/parliament/…` and eight more).
Read the ids in `content/` for what is there now.

| Bundle | Prefix / card prefix | Covers | Roadmaps |
|---|---|---|---|
| `upsc-polity.json` | `upsc/polity/…`, `upsc/governance/…`, `upsc/ir/…`, `upsc/society/…` / `upol-` | GS2: Constitution, Parliament, executive, judiciary, federalism, local government, bodies, governance, international relations, social justice | `upsc-polity` |
| `upsc-history.json` | `upsc/history/…`, `upsc/culture/…` / `uhis-` | GS1: ancient, medieval and modern India, the freedom struggle, world history, art and culture | `upsc-history` |
| `upsc-geography.json` | `upsc/geography/…`, `upsc/environment/…`, `upsc/disaster/…` / `ugeo-` | GS1 and GS3: physical, Indian and world geography, climate, environment and ecology, disaster management | `upsc-geography` |
| `upsc-economy.json` | `upsc/economy/…`, `upsc/scitech/…`, `upsc/security/…`, `upsc/ethics/…` / `ueco-` | GS3 and GS4: the Indian economy, science and technology, internal security, ethics and integrity | `upsc-economy`, `upsc-ethics` |
| `mbbs-preclinical.json` | `mbbs/anatomy/…`, `mbbs/physiology/…`, `mbbs/biochemistry/…` / `mpre-` | First year: the big ideas of each subject | one per subject |
| `mbbs-paraclinical.json` | `mbbs/pathology/…`, `mbbs/pharmacology/…`, `mbbs/microbiology/…`, `mbbs/forensic/…`, `mbbs/community/…` / `mpar-` | Second year | one per subject |
| `mbbs-clinical.json` | `mbbs/medicine/…`, `mbbs/surgery/…`, `mbbs/obg/…`, `mbbs/pediatrics/…`, `mbbs/ent/…`, `mbbs/ophthalmology/…` / `mcli-` | Final years: principles, not protocols | one per subject |
| `engineering.json` | `engg/maths/…`, `engg/mech/…`, `engg/civil/…`, `engg/chem/…` / `engg-` | Engineering maths, mechanical, civil and chemical core theory | `engg-maths`, `engg-mech`, `engg-civil`, `engg-chem` |
| `cse-core.json` | `cse/…` / `cse-` | The computer-science degree's core theory that `content/` lacks: operating systems, DBMS theory, networks, theory of computation, computer organisation, compilers | `cse-core` |
| `roles.json` | `roles/…` / `role-` | Skills a role needs that `content/` lacks, and role roadmaps over every bundle | `role-sde1`, `role-fde`, `role-data-analyst`, and the other roles the assignment names |

The UPSC master roadmap, **Domain Expansion**, and the MBBS and engineering
master roadmaps are overlays assembled after the workers finish, over the
concepts they wrote.

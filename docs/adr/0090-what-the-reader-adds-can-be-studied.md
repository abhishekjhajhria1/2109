# ADR-0090: What the reader adds can be studied - topics of their own, cards they write, and saves filed against the syllabus

- **Status:** Accepted — **built 26 Sep 2026** through the core, both
  boundaries, the phone and the extension's save path; checked on the
  emulator on 26 Sep 2026 (a topic declared, a card written and kept, and the
  review asking it first). Built on the owner's go-ahead the same morning -
  *"lets do other things"*, after the research report that proposed each part
  below. **The one part that cannot be taken back is the schema change** (§1):
  once a real reader's log holds a `ConceptDeclared`, it holds it for ever
- **Date:** 2026-09-26
- **Deciders:** the owner (*"improve the study flow of topics that users have
  added"*), with Claude
- **Builds on:** [ADR-0021](0021-content-is-loaded-not-logged.md) (content is
  loaded, never logged), [ADR-0070](0070-your-own-key-and-the-core-never-holds-it.md)
  (your own key), [ADR-0031](0031-near-misses-are-suggestions-not-matches.md)
  (exact names only), [ADR-0083](0083-a-screenshot-arrives-by-share-like-a-message.md)
  (a screenshot arrives by share)

## Context

The owner asked why the topics a reader adds cannot be studied. The research
round on 26 Sep 2026 found that **nothing a reader adds could be**:

- **The only cards anybody was asked were the 920 a curator wrote.** The core
  had exported `card_created_op` since the schema was first written, and no
  screen called it. Worse, a card nobody had answered had no memory state, so
  `Knowledge::due` could not see it and the intake drew only from the curated
  deck: **a card a reader wrote would have been written and never asked**, with
  every test green.
- **A card needs a concept, and every concept came from a bundle.** A reader
  preparing for CAT with a coaching class's chapter on three-set Venn diagrams
  had nowhere to put a card about it.
- **A saved page was never linked to a concept.** `ConceptTouched { via:
  Capture }` has meant "something was saved about it" since the schema was
  written, and nothing wrote it. The extension threw a page's text away after
  saving it.
- **A shared screenshot was read and then gone.** The sheet named what it was
  about and what was missing under it, and had no Keep.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Cards only on curated concepts | No schema change | The coaching-class chapter still has nowhere to go - the case the owner described |
| A free-text "topic" field on each card | No new op | Two cards about one topic are two topics; nothing on the map, nothing to trace, no temperature |
| **A `ConceptDeclared` op under a reserved prefix** (chosen) | A reader's topic is a concept like any other: cards, temperature, the map, edges, all through the ops that already carry them | A schema change, permanent once in a real log |
| AI-generated cards written straight to the log | One tap | A model deciding what to ask somebody is not them deciding (rule 4); every "generate flashcards" button that has shipped has produced a deck nobody recognises as theirs |
| **Drafts the reader keeps one at a time** (chosen) | The reader writes the card, with help | A tap per card |
| File a save against every concept its text names | Complete | One long article lights forty stars: a map that says you met forty ideas because you kept a link is a map that lies |
| **File against at most six, strongest first** (chosen) | A chapter's handful of ideas, never a constellation from one save | A page about seven things is filed against six |

## Decision

### 1. A topic of the reader's own is a concept (schema 11 → 12)

`OpKind::ConceptDeclared { concept, title }`, a widening (`migrate.rs` step
11 → 12). **Only ids under `yours/` are folded** (`op::OWN_CONCEPTS`); a
declaration of any other id is ignored by the fold, because a reader renaming
*Bayes' theorem* in their own log would be editing content through it
(ADR-0021). Declaring again renames; the first date is kept. The surface mints
`yours/topics/<slug>-<ulid>`, so two topics with one name are still two.

The session merges declared concepts into its graph and lexicon
(`Session::merge_own`), rebuilt whole from the curated copies whenever either
changes, so a content reload cannot drop them and a rename leaves no trace of
the old title. **No special case downstream**: titles, the card check, the
lexicon scan and the Atlas all see a concept.

### 2. A card the reader wrote is asked, and asked first

`Knowledge::unasked` lists cards with no answer yet; the intake takes them
**before** anything curated, oldest id first, and does not hold them back for
weekly pacing - they are the one new material somebody chose. The backlog
ration still applies: a card you wrote does not jump a queue of things you are
about to lose.

### 3. Drafts, never cards

With a key of their own (ADR-0070), the card sheet offers *Draft some with your
AI*: at most **four** `{prompt, answer}` pairs about one concept, from one of
the reader's notes when opened from a note and from the syllabus's explanation
otherwise. Every pair goes through `Proposed::check`; a reply with no usable
pair is a sentence, not an empty list. **A draft fills the two fields and
writes nothing** - the reader keeps it with the same row as a card they typed.

### 4. A save is filed against the syllabus

`Session::spoken_of` reads a save's title and text against every concept's
name - exact names only (ADR-0031) - and answers at most **six**, strongest by
matched words, then earliest named, then id. `capture_touched_ops` writes one
`ConceptTouched { depth: Seen, via: Capture }` per concept, ids
`{op}~about~{n}` so a repeated call writes nothing new. **The text is read and
not kept.** The extension files every page it saves. The phone writes no
`CaptureSaved` today - everything it keeps is a note - so `Brain.fileCapture`
waits for its first caller.

**Notes are read now, not filed.** A note's text is in the log, so
`sources_of` reads it against today's names: a note written before a bundle
named a concept is found the day the bundle arrives, and nothing had to be
written to make that true.

### 5. Where it shows

- **A concept's page** lists what the reader saved and wrote about it, and
  opens the card sheet on it.
- **A note** lists the concepts it names, each opening its page, and *Make
  cards from this note*.
- **A shared screenshot** can be kept - as a note holding its text, each
  paragraph quoted because the words were read, not written. The image is not
  kept, and the row says so.
- **Today** says *"2 of yours on it"* on a next step the reader has material
  for.
- **You** has *A topic of your own*, then *Your own topics* once there is one.
- **The Atlas** files every own topic in one district, `yours/topics`, and
  puts a small ink mark beside any place with something of the reader's
  behind it - ink, because every hue on that map is a temperature.

## Consequences

**Easy:** everything a reader brings can become something they are asked, and
the syllabus finds what they kept. A concept of their own has a temperature,
decays, sits on the map and can be traced, with no second code path.

**Hard:**

- **The schema change is permanent** once in a real log. A `ConceptDeclared`
  cannot be deleted, only renamed by a later one, and every future surface must
  fold it.
- A save marks up to six concepts `Seen`. `Seen` is exposure, and two places
  counted exposure as recall: `Knowledge::recall` answers 1.0 for a concept
  with nothing answered, which the exam outlook read as *held*. **Found and
  fixed with the moon, ADR-0092** - before this, the only such touch was opening
  Workings, and it did not matter.
- Declared concepts have no prerequisites until the reader asserts some
  (`EdgeAsserted`), so they stand alone on the map and in the roadmap.

**What it forecloses:** a card with no concept, a free-text topic, and a model
writing to the log.

## Revisit when

- A reader's own topics outgrow one district - dozens of them - and need their
  own regions or the reader's own grouping.
- The phone gains a save path that writes `CaptureSaved` (a shared link). Then
  it must call `fileCapture`, or its saves are the only ones the syllabus cannot
  find.
- Six turns out wrong in either direction, measured on real saves.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

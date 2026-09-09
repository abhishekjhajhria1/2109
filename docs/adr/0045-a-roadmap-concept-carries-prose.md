# ADR-0045: Eight more roadmaps, and a concept that explains itself

- **Status:** Accepted
- **Date:** 2026-09-06
- **Deciders:** the user, asking for more roadmaps with more information in them
- **Builds on:** [ADR-0034](0034-prose-in-the-content-bundle.md),
  [ADR-0041](0041-the-picker-says-what-a-roadmap-is.md)

## Context

Two things were true and only one of them was obvious.

**There were 29 roadmaps**, and the shelves were lopsided: nine on Languages and
Systems, nothing at all outside tech except money and writing.

**And every roadmap concept opened blank.** ADR-0034 put an `explanation` on the
concept in the content bundle, the core answers it on `brain_concept`, and the
sheet draws it. `curious.json` uses it on all 33 of its concepts. The four
*roadmap* bundles — 244 concepts across GMAT quant, tech roles, roadmaps and
study — carry **none**. So tapping *Hashing* in the DSA roadmap opened a sheet
with a title, a temperature and nothing to read.

The machinery had been built, tested and shipped, and no roadmap used it. That
is the same shape as the three faults before it (ADR-0038, 0039, 0041): the
content and the core know more than the surfaces are asking for — except here it
is the content that was not written rather than the surface that was not asking.

## Decision

**`content/skills.json`: eight roadmaps, 61 concepts, 122 cards, 49 edges — and
every single concept carries an explanation.**

| | |
|---|---|
| **Networking**, **Linux and the shell** | Systems. Both foundational, both missing |
| **Rust**, **Go** | Languages. The two most-asked-for languages absent from the shelf |
| **Interviewing** | The skill the exam audience needs immediately after the exam |
| **Economics**, **Speaking to a room**, **Training and eating** | The product is for people preparing for something, and most of them are also people |

The last three matter beyond their content: they are the first roadmaps that are
not about a computer, which is what makes the shelf look like a place to learn
things rather than a developer tool.

### Every concept explains itself

Two to four sentences saying what the thing is and *why it is worth knowing* —
not a definition. The bar is that a reader who taps a concept they have never
met should come away able to say something true about it.

This bundle is the standard. The other 244 concepts are the backlog, recorded
below rather than quietly left.

### Authored through a generator, checked before writing

The prose lives in plain Python tuples and a script derives every id, card id
and edge. It **refuses to write** if anything collides with the 277 existing
concepts — the core enforces unique titles and unique card ids, and it caught a
real one: `Channels` was already taken by go-to-market's marketing channels, so
Go's is `Channels between goroutines`, which is clearer anyway.

It also walks the graph for cycles before writing, so the failure names the edge
rather than arriving as a refused bundle at launch.

## Consequences

- **37 roadmaps**, verified on the emulator: the picker says *Search 37
  roadmaps*, Go's Path reads *Toward Go · 0 of 8 held* with three ready and five
  waiting on named prerequisites, and the Goroutines sheet opens with prose.
- `content/skills.json` is registered in `_bundledContent`. The bundle test
  `every_bundle_in_the_directory_is_one_the_app_actually_loads` requires this —
  a file nobody loads is a file that silently does nothing.
- `db/seed.sql` regenerated: 8,345 lines, and `db/push.py` picks the new bundle
  up from its glob with no change. **Neither was run** — this machine has no
  Supabase credentials.
- Every weight is `core` and every `papers_in_ten` is 8. Honest for a short
  syllabus where everything really is essential, and **dishonest the moment one
  of these grows** — the first time a roadmap here has genuinely optional
  material, it needs real weights rather than a copied constant.

## What is still owed

**244 concepts in the other four roadmap bundles have no explanation**, and
their sheets open blank. That is now the largest content gap in the project and
it is a writing job, not an engineering one — roughly 12,000 words. Nothing
enforces it either: `a_blank_explanation_is_refused` catches a *blank* one, and
a *missing* one is legal by design so that older bundles still load (ADR-0034).

If explanations are ever to be universal, that permissiveness has to become a
per-bundle opt-in rather than a global allowance — otherwise the gap is
invisible to every test in the repository.

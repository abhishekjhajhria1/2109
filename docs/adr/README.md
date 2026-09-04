# Architecture Decision Records

Numbered, immutable records of decisions where real alternatives existed.

**Why these exist:** code tells you *what*. Git tells you *when*. Neither tells
you *why*, or what was rejected and for what reason. That is the context a new
developer or agent cannot reconstruct, and it is the context that stops them
from re-making a mistake you already made.

## Rules

1. **Immutable.** Never edit the body of an accepted ADR. Supersede it with a new one.
2. **Numbered sequentially**, zero-padded to four digits.
3. **A schema change requires an ADR.** Enforced in CI.
4. **Record the rejected options and why.** An ADR listing only the winner is half useless.
5. **Every ADR names a revisit condition.**

## Seven ADRs are not in this directory

The app and design ADRs — 0009, 0010, 0024, 0025, 0028, 0032, 0033 — were
removed on 2 Sep 2026 with the Flutter app they described. **This breaks rule 1
above and it was a deliberate exception, not an oversight.** They are in
`../../constellation-surfaces-removed-2026-09-02.zip` under `docs/adr/`, and
their substance is summarised in
[`../../WHAT-WE-ARE-BUILDING.md`](../../WHAT-WE-ARE-BUILDING.md) — Parts 9, 10
and 11.

Surviving ADRs still link to them. Those links are dead and the numbers are
**not** to be reused: 0036 is the next free number.

## Index

| # | Title | Status |
|---|---|---|
| [0001](0001-append-only-op-log.md) | Append-only op log as single source of truth | Accepted |
| [0002](0002-rust-core-three-surfaces.md) | Rust core compiled to three surfaces | Accepted |
| [0003](0003-shared-concept-dag-exam-overlays.md) | Shared concept DAG with per-exam overlays | Accepted |
| [0004](0004-api-inference-not-self-hosted.md) | Use hosted LLM API, not self-hosted models | Accepted |
| [0005](0005-op-schema.md) | The op schema | Accepted |
| [0006](0006-capture-carries-its-length.md) | CaptureSaved carries the content's length | Accepted |
| [0007](0007-extension-seams.md) | Four seams that make this extensible | Accepted |
| [0008](0008-fsrs-6.md) | FSRS-6 as the memory model | Accepted |
| 0009 | Design both surfaces before building either | **REMOVED 2 Sep 2026** — in the zip |
| 0010 | Grade buttons show intervals, not temperatures | **REMOVED 2 Sep 2026** — in the zip |
| [0011](0011-the-server-and-what-we-keep.md) | The server, and what we keep | Accepted |
| [0012](0012-peer-to-peer-and-file-sharing.md) | Devices on the same network, and sending things to people | Accepted, not built |
| [0013](0013-how-things-work.md) | How Things Work | Accepted, built |
| [0014](0014-widening-the-schema.md) | Widening the schema without rewriting it | Accepted |
| [0015](0015-the-companion.md) | The companion | Accepted |
| [0016](0016-character-and-self-learning.md) | Character, and what self-learning is allowed to mean | Accepted |
| [0017](0017-the-fitted-model-and-where-it-runs.md) | The fitted model, and where it runs | Accepted |
| [0018](0018-the-archive.md) | The archive, and what a backup has to survive | Accepted |
| [0019](0019-one-wire-format-two-boundaries.md) | One wire format, two boundaries | Accepted |
| [0020](0020-a-file-not-a-database.md) | A file, not a database | Accepted |
| [0021](0021-content-is-loaded-not-logged.md) | Content is loaded, not logged | Accepted |
| [0022](0022-accounts-content-and-entitlement.md) | Accounts, served content, and entitlement | Accepted |
| [0023](0023-choosing-an-exam.md) | Choosing an exam, and taking one back | Accepted |
| 0024 | One scroll feel on every platform, and it is Apple's | **REMOVED 2 Sep 2026** — in the zip |
| 0025 | Mastered is teal, and the sequence stops citing astronomy | **REMOVED 2 Sep 2026** — in the zip |
| [0026](0026-names-and-matching-live-in-the-core.md) | Names, and matching prose against them, live in the core | Accepted |
| [0027](0027-perception-at-the-edge-meaning-in-the-core.md) | Perception at the edge, meaning in the core | Accepted |
| 0028 | A receipt of what arrived, instead of a catalogue of what has not | **REMOVED 2 Sep 2026** — in the zip |
| [0029](0029-the-four-calibrations-and-the-exam-floor.md) | The four calibrations, and an exam floor rather than a forecast | Accepted |
| [0030](0030-the-rails-a-brief-out-and-a-proposal-back.md) | The rails — a brief out, a proposal back, and nothing else | Accepted, transport not built |
| [0031](0031-near-misses-are-suggestions-not-matches.md) | A near miss is a suggestion for the bundle, never a match | Accepted, no consumer yet |
| 0032 | The window decides the layout, and a column has a maximum | **REMOVED 2 Sep 2026** — in the zip |
| 0033 | The party, and what a friend may see | **REMOVED 2 Sep 2026** — in the zip |
| [0034](0034-prose-in-the-content-bundle.md) | An explanation is a field on the concept, and does not bump the format | Accepted |
| [0035](0035-the-promise-and-the-refusal-of-the-streak.md) | A promise is measured as a distribution, never as a chain | Accepted |

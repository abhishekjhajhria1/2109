# ADR-0003: Shared concept DAG with per-exam overlays

- **Status:** Accepted
- **Date:** 2026-08-28

## Context

Target exams are GMAT, GRE, and CAT now, with UPSC later. GMAT/GRE/CAT overlap
heavily (quant, verbal, logical reasoning, data interpretation). Modelling each
exam as its own content tree would triplicate the same material and triplicate
the maintenance of every correction.

## Options considered

| Option | Pro | Con |
|---|---|---|
| One content tree per exam | Simple; each exam independent | 3x content, 3x maintenance; corrections applied N times |
| Single merged syllabus | No duplication | Cannot express per-exam scope or weighting; wrong for the user |
| **Global Concept DAG + per-exam Syllabus Node overlays** | One canonical Concept; per-exam scope, weight, format | Extra indirection; the Concept / Syllabus Node distinction must be respected everywhere |

## Decision

A **Concept** is global and exam-agnostic. A **Syllabus Node** is a thin per-exam
overlay onto a Concept carrying scope, weight, question formats, and PYQ
frequency. Three exams cost roughly 1.3x the content work of one.

See `docs/glossary.md`. Conflating Concept with Syllabus Node breaks this
entirely, and it is an easy mistake to make.

## Consequences

**Easy:** adding a fourth exam is a new overlay over existing Concepts, not new
content. A correction to a Concept propagates to every exam at once. A user
preparing for two exams gets a merged roadmap for free.

**Hard:** UPSC's current-affairs component does not fit this model at all - it
needs a separate, continuously updated pipeline. That is a known gap, not an
oversight.

**Forecloses:** nothing significant. Exam-specific content with no shared Concept
can still exist as a Concept used by exactly one overlay.

## Revisit when

We add an exam sharing less than roughly 20% of the existing DAG.

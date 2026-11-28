---
name: impeccable
description: "Design audit, critique and polish checklists from Impeccable (Paul Bakaus), trimmed to the parts that apply to a native Flutter app. Use to audit a screen for accessibility, theming and platform fit (audit.native), to adapt a layout to a tablet or foldable (adapt.native), or to polish, typeset, colorize or re-lay-out a surface that already exists - and read reference/craft-floor.md before any UI edit for the quality floor and the defaults to refuse."
license: Apache 2.0 (see LICENSE)
---

> **Modified copy.** This is a trimmed and edited copy of the `impeccable`
> skill from github.com/pbakaus/impeccable (v4.11.1, Apache-2.0, copyright
> Paul Bakaus). Changed on 28 Nov 2026 for Saekhi: this SKILL.md is rewritten;
> the launcher binary (`scripts/impeccable`), its hooks, live mode and the
> web-only references are left out; eight reference files are copied
> unchanged. Where a reference says to run `.claude/skills/impeccable/scripts/impeccable
> <verb>`, that script is not installed here - do the step by hand instead
> (see "This project" below).

Make design that earns the name craft: production-grade, with a clear point of
view, and finished.

## This project

- **The project's own skills win where they disagree.** `taste` decides
  whether a thing should exist; `mobile-ux` decides the flow; `motion` owns the
  duration table and curves; `glass-and-depth` owns blur and shadow;
  `flutter-craft` owns how it is built. Impeccable adds the audit rubric, the
  quality floor and the list of defaults to refuse.
- **The visual truth is the camera**, not a browser screenshot:
  `flutter test test/shots/shots.dart` shoots every screen at two widths, both
  themes and three type sizes (see `ship-check`). Where a reference says
  `impeccable shot`, look at those goldens; where it says `impeccable detect`,
  read the Dart by hand against `craft-floor.md`.
- **Mode.** The app is *Operate* (the reader is doing a task): precision and
  restraint, familiar patterns, brand in the details. The website and the Play
  listing are *Persuade*. Pick the mode from the surface, not the product.
- **Owner rules that override any reference here** (from `docs/memory`):
  no purple, violet or indigo anywhere (`rule-no-purple`); research before
  proposing any look, and draw it for the owner's approval before building it
  in Flutter.

## Which reference

| You are about to | Read |
|---|---|
| Edit any UI at all | `reference/craft-floor.md` - immediately before, every time |
| Score a screen or the whole app (accessibility, performance, theming, platform fit, adaptivity, out of 20) | `reference/audit.native.md` |
| Make a phone layout work on a tablet, a foldable or landscape | `reference/adapt.native.md` |
| Finish a surface before it ships | `reference/polish.md` |
| Fix hierarchy, type roles, measure | `reference/typeset.md` |
| Give colour a job (action, state, time of day) | `reference/colorize.md` |
| Fix grouping, rhythm, density, reading order | `reference/layout.md` |
| Understand what an *Operate* surface may and may not do | `reference/operate.md` |

## How to design

- **The brief wins.** Honour pinned aesthetics, fonts and palettes even when
  they conflict with a warning here. Redirecting a clear brief toward your own
  taste is failure.
- **Refinement preserves; redesign replaces.** A refinement keeps the
  incumbent identity, behaviour, copy and everything outside scope; ask before
  replacing factual copy. A redesign keeps product truth, content, function and
  native affordances, but treats the old look as evidence, not as something to
  polish. Never split the difference.
- **Loaded symbols stay out of decoration.** No emblems tied to militarism,
  supremacy or hate movements as motifs or ornament.
- **Verify by looking.** Batch the checks: fix what one look shows before
  looking again.

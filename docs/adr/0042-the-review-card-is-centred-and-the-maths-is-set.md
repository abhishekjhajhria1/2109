# ADR-0042: The review card is centred, and the maths is set as maths

- **Status:** Accepted
- **Date:** 2026-09-06
- **Deciders:** the user, continuing the screen-by-screen pass
- **Builds on:** [ADR-0041](0041-the-picker-says-what-a-roadmap-is.md)

## Context

Review is not a destination, it is *the mode* — and it is the screen a reader
spends more minutes in than every other screen combined. It had two faults, one
of layout and one of content, and the second is the more embarrassing.

**The card was pinned to the top of a scroll view.** A card is usually one line
of question and two of answer, on a phone with the grades at the far bottom. So
better than half the screen was empty between the answer and the buttons, and
the composition read as top-heavy rather than as focused.

**The maths was written in programmer notation.** `Expand (a + b)^2.` /
`a^2 + 2ab + b^2.` / `What is 2^-3?` — twenty-one card fields across the GMAT
bundle. That is what a keyboard produces, and it is what somebody preparing for
a *quantitative exam* should never be shown, in a display serif, as the single
largest thing on the screen. Several cards also used `x` for multiplication
(`2^3 x 5^1`), which is ambiguous in a bundle where `x` is also the variable —
`(x^3)^4 and x^3 x x^4?` being the worst of it.

## Decision

### The card is centred in what is left

`minHeight: room.maxHeight - 36` plus `MainAxisAlignment.center`. Short content
sits in the optical centre; long content simply outgrows the minimum and scrolls
from the top, with no branch and no special case.

**The answer grows rather than appears.** Centring alone would jerk the question
upward the instant the answer entered the tree. Wrapping the answer in an
`Align` whose `heightFactor` follows the reveal makes the column's height follow
the same 180ms curve as the fade, so the settle reads as *the card opening*
rather than as a jump. Under Reduce Motion the controller completes instantly
and the card is simply open, which is the rule: keep the state change, drop the
travel.

### The notation is set as maths

Twenty-one fields in `content/gmat-quant.json`:

- `^` followed by an optional minus and digits becomes a Unicode superscript —
  `2^2` → `2²`, `7^100` → `7¹⁰⁰`, `2^-3` → `2⁻³`.
- `x` meaning *multiply* becomes `×`; `pi` becomes `π`.

**The second is not a regex, and that is the whole point of recording this.**
`If -1 < x < 0, how do x, x^2 and x^3 compare?` contains ` x ` and it is a
**variable**. A blind ` x ` → ` × ` corrupts a card into nonsense that would
have shipped, because nothing in the test suite reads card prose for sense. So
every multiplication site is named explicitly in the conversion script, and the
script **refuses to write** if a named site has moved.

Unicode rather than markup: it renders correctly in the app, in the extension
and in any future surface, needs no parser, and cannot be half-implemented.

Card **ids are untouched**, which is the only part that matters for anybody's
history — a `CardId` is minted from the id the first time somebody answers it,
and changing prompt text is exactly what a content update is for.

## Consequences

- The screen with the most minutes in it is composed rather than top-heavy, and
  its maths looks like maths.
- `app/content/gmat-quant.json` was re-synced and re-verified byte-identical
  (I-41), and `wire/tests/bundles.rs` passes — the content still loads as one
  graph with no duplicate titles.
- **`test/fixtures/week-in.json` was converted too.** It is a snapshot of real
  card text, and a fixture keeping the old notation would mean every golden
  photographs a screen the app no longer draws.
- The rest of the content is unaffected: all twenty-one sites were in the GMAT
  quant bundle, which is the only one with algebra in it. **The other twenty-six
  roadmaps are prose and have no notation to fix** — but the next bundle with
  maths in it will arrive with carets unless somebody says so, and nothing
  checks for them. A lint over the content is the obvious next guard and does
  not exist.

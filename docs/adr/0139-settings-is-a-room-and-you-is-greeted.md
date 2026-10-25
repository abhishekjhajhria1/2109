# ADR-0139: Settings is a room with a search, and You opens on a greeting

- **Status:** Accepted - 25 Oct 2026
- **Date:** 2026-10-25
- **Deciders:** the owner, with Claude. The owner's words:
  - 20 Oct 2026: *"we also have to improve the top part of you section ...the
    way it shows sky and setting gear ... (complete redo this)"*; and asked
    for Settings as its own screen with a search and groups.
  - 21 Oct 2026, shown three designs for the top of You: Design A, the
    greeting (`docs/memory/research/you-header-settings.md` §3).
- **Supersedes in part:** ADR-0117 §2 (the short sky, the census ruler and the
  `held` caption on You; You's question "...and where do I stand?") and §3
  ("Settings is a full-height sheet... a sheet, not a destination", the jump
  row). ADR-0117 §1 (four tabs) and the Desk stand.
- **Retires:** ADR-0040's portrait on You.
- **Numbering:** 0119-0137 are held by the plan's steps.

## Context

The owner's screenshot showed what ADR-0117's *Revisit when* had predicted: on
a new reader's phone the short sky was grey wire, the ruler said
`237 UNLIT  ONE TICK = 2`, the caption said `0 of 237 held`, and the gear sat
on the picture. Settings had grown to nine groups in one sheet - thirty-odd
controls in a single scroll with no way to find one.

`mobile-ux` allowed three kinds of place: destination, mode, sheet. A full
screen with a back arrow inside a destination is a fourth.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **A: a greeting, the date, one core line; Settings a room** (chosen) | Calmest; deletes the ruler, the legend and the zero; what the owner chose | You loses the sky; "where do I stand" leaves You for Path |
| B: a status card of counts | Keeps "where do I stand" | A progress meter by another name; repeats Path |
| C: the sky, lit stars only | Least change | Day one is an empty gradient; the tester found this visual language hard |
| Settings stays a sheet, with a jump row | No new kind of place | Thirty controls in one scroll; no search; the owner asked otherwise |
| Settings search over everything, kept things included | One box | A second way to the Desk's search (AGENTS.md: one way to each thing) |

## Decision

1. **You opens on a greeting**: *Good evening*, the date in words, and one
   line from the core (`you_brief`, ADR-0138) naming the soonest dated thing
   and what waits to be read and done, in counts that are never zero - and
   **absent on day one**, when the Desk says what gathers there. Every word is
   the core's. No name: there is no account to take one from (the owner chose
   the name from Google sign-in, which is not built), and a name typed into
   one phone would be a second, unsynced record of who somebody is.
2. **The sky leaves You.** It stays on Today and the Atlas. Where the reader
   stands is Path's to say (ADR-0039).
3. **A room** is the fourth kind of place (`app/lib/shell/room.dart`): a full
   screen inside a destination, pushed from a row, with its own ground, a bar
   holding a back arrow and the title, one scroll. It slides in from the
   trailing edge in 340 ms on the one curve (`D.room`) and leaves the same
   way; Reduce Motion cross-fades in 140 ms. It leaves by the arrow, system
   back, or a swipe from the leading 20 pt that tracks the finger (iOS has no
   back button). It keeps no state.
4. **Settings is a room**: one line, a search, and ten groups, each its own
   room - *Your butler* (called by its name), *Your path*, *Your rhythm*,
   *Signals and privacy*, *How it learns*, *Look and voice*, *Ways in*,
   *Connectors*, *Your own AI*, *Your data*. Each row says what is inside.
   Every control moved unchanged, caption and note included.
5. **The search finds switches, never what was kept**: a table of control
   names and the words a reader might type for them (*dark* finds Theme),
   every word required, filtering as you type. It is the surface's own
   vocabulary for its own controls, so it lives in Dart.
6. **A door opens only its group** (`showSettings(context, at: group)`): a
   reader sent from a prompt came for one switch, and back returns them.

## Consequences

- `mobile-ux` gains a fourth row (Room); `motion` gains `D.room`.
- Plan steps M10's sky framing and `desk_today_ticks`, and M11's jump row
  and collapsing glass header, are no longer needed and are not built.
- Back order: a sheet over a room closes first; a group room returns to the
  index (or to the door's origin); the index returns to You.
- The camera's You and Settings frames all change; they are re-shot with the
  screen steps.
- **It forecloses**: a score, a ring or a percentage at the top of You; a
  countdown; Settings search reaching notes or pages.
- **Not done here**: Android predictive back tracking the finger (commit
  already closes the room), the two-pane Settings at 840 pt, an *About* room
  (the privacy policy needs its hosted address first, `q-privacy-contact`).

## Revisit when

- Readers on a device cannot find a switch: the summaries or the search words
  are wrong, not the structure.
- Sign-in lands: the greeting may carry the reader's name from Google.
- A tester misses where they stand on You: put Design B's words, not a bar,
  under the greeting.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

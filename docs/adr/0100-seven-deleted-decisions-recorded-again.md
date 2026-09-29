# ADR-0100: Seven deleted decisions, recorded again as they stand

- **Status:** Accepted — 29 Sep 2026. Re-records ADR-0009, 0010, 0024, 0025,
  0028, 0032 and 0033, whose files were removed on 2 Sep 2026 with the first app
- **Date:** 2026-09-29
- **Deciders:** Claude, closing a gap the owner's *"complete all the tasks"*
  covered; every decision below was the owner's at the time it was made
- **Supersedes:** nothing that exists. The seven numbers stay retired
  (`docs/adr/README.md`); their index rows now point here

## Context

On 2 Sep 2026 seven ADRs were deleted with the Flutter app they described, as a
deliberate exception to "ADRs are immutable". The app was rebuilt on 2-3 Sep,
and the code went on citing them: **about forty comments** across `crates/`,
`app/lib/` and `extension/src/` say *ADR-0033*, *ADR-0010*, *ADR-0028* and the
rest, and not one of those citations resolved. `AGENTS.md` named three of them
and told the next person to write a new ADR rather than reinstate a number.

The originals are in `../constellation-surfaces-removed-2026-09-02.zip` under
`docs/adr/`. Each was read again for this record, and each was checked against
the code as it is on 29 Sep - because four weeks and sixty ADRs later, several
had moved.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Restore the seven files | Every citation resolves exactly | Reuses retired numbers, and restores text that no longer matches the code (0009 §1, 0025's hex values, 0028 §3, 0032's measure) - a stale ADR is trusted |
| Rewrite the forty citations to point at new numbers | No dead link anywhere | Forty edits for a pointer, and the next deleted-file lookup has nowhere to go |
| **One ADR stating what each decision is *now*, and the index rows of the dead numbers pointing at its sections** (chosen) | A citation resolves in one hop (index → section); the text is true today; the numbers stay retired | One more hop than a direct link |

## Decision

What follows is what binds today. Where a later ADR changed a decision, it says
which.

### §1 (was ADR-0009) - Design both surfaces from one vocabulary

The design book (`docs/prototypes/design-book.html`) is a **specification, not a
mockup**: op names, data sources and rung numbers on every plate come from the
core, and when the core changes the book is wrong until it is updated. The
token set, the component idiom and "colour means a temperature" are shared by
every surface; layouts are per surface. A session close **reports the
projection and invents nothing** - no streaks, no points, no badges. A page is
matched against the syllabus **on the device** (since ADR-0090, filing a save:
the text is read by the core and not kept).

Changed since: **both surfaces now bundle the same type** - Fraunces, IBM Plex
Sans and Plex Mono are in `extension/fonts/` and `@font-face` in `popup.css`,
reversing 0009 §1, which kept the extension on system stacks. 0009 §2 (a
temperature pip on every grade) was superseded by §2 below within a day. The
new-tab review card (0009 §5) was never built; if it ever is, its constraints
stand: off by default, `Esc` dismisses for the session, at most three a day,
and its grades are ordinary `CardReviewed` ops.

### §2 (was ADR-0010) - A grade button shows its interval and nothing else

The temperature is said once, at the top of the card, about the concept now.
**Again reads "again today"**: the scheduler has no learning steps and cannot
honestly say ten minutes. `Knowledge` computes the four outcomes; a surface
never builds its own `Params`. Lesson kept from it: draw the screen, then make
the core answer it - the second step is where a design claim gets audited.

### §3 (was ADR-0024) - One scroll feel, and it is Apple's

`OneScroll` in `app/lib/design/skin.dart`: bouncing physics on every platform,
no overscroll glow, no scrollbar. The one deliberate departure from a platform
convention; an Android reader who expects the stretch does not get it, and
that cost is paid knowingly.

### §4 (was ADR-0025) - Mastered is teal, and the scale is a metaphor

The five temperatures run cold to hot and cannot be read as a status palette;
**mastered is teal**. The astronomy explains the order, never a specific hue -
a value is argued by what it does beside its neighbours on its ground.

Changed since: the values moved with the graphite neutrals (ADR-0054) - dark
`#7EE8D2`, light `#0F7A66` - and Dusk has its own (`#4DBA9D`, ADR-0098).
`app/lib/design/tokens.dart` and `extension/src/popup.css` hold them.

### §5 (was ADR-0028) - A receipt, never a catalogue

A feature arrives in place, is said once, and **nothing is ever drawn locked**:
no greyed rows, no *soon* badges, no list of what you cannot have. You keeps a
receipt of what arrived and why, and one switch turns everything on.

Changed since: ADR-0071 (17 Sep) made **nothing gated at all** - every feature
is reachable from day one and the ladder only chooses what to *volunteer*.
0028 §3's "a feature that has not arrived is not in the widget tree" no longer
describes the app; "nothing is drawn locked" still does, and it is why a Today
band whose feature has not arrived is simply absent (ADR-0081).

### §6 (was ADR-0032) - The window decides the layout

`Zone` in `app/lib/design/zone.dart`: compact under 600, medium to 839,
expanded to 1199, large above, read from the window and never from the device -
**there is no `isTablet`** (I-36). A column has a maximum, `measure`, and
`Measured` is a no-op below it (I-37). At expanded and above the bar docks to
the leading edge as a rail - the same component, rotated; a portrait tablet
keeps the bar at the thumb.

Changed since: `measure` is **600**, not 0032's 720. 0032 §4 - phones stay
portrait, anything with a shortest side of 600 or more may rotate - **was never
rebuilt**: Android locks nothing and iOS lists landscape for iPhone, so a phone
turns sideways today. Recorded here as open rather than decided again. 0032
named the two-pane layout as deliberately not built; ADR-0101 builds it.

### §7 (was ADR-0033) - The party, and what a friend may see

The roster is ops (`PartnerPinned`, `PartnerReleased`) because who I study
with is a fact about me; the name rides on the op. Sharing is one op with a
grain - nothing, shape, or warmth - **defaulting to nothing by absence**.
**No surface that appears without being asked for may draw another person's
knowledge**: a partner's landscape is a place you go. The party is uncapped and
**alphabetical, always** - any order that moves with behaviour is a rank with
the numbers filed off. No comparison, no count, no feed. The ops are
`Category::Company`, the first about somebody other than the log's author.

Changed since: ADR-0096 (26 Sep) built it - people meet by a code one of them
showed, what is shared travels sealed and opens only on the partner's phone,
and a partner's day is a date and nothing finer (I-70, I-71, I-72). 0033 §6's
share overlay became ADR-0047's card, rendered on the phone.

## Consequences

**Easy:** every one of the forty citations resolves - look the number up in
`docs/adr/README.md`, whose row names the section here - and what it resolves
to is true of the code today.

**Hard:** a reader following *ADR-0033 section 3* from a comment lands on §7,
which does not keep the old section numbers. The index row says so.

**Forecloses:** reusing any of the seven numbers, and restoring the old files
into this directory - they describe an app that no longer exists in places, and
a stale ADR is trusted.

## Revisit when

- A citation to one of the seven numbers is added to new code. It should cite
  this ADR's section instead; the old number is for comments already written.
- Rotation (§6) is decided again - it wants its own ADR, not an edit here.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

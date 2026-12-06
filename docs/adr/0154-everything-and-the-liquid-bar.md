# ADR-0154: Everything, a liquid bar, coloured doors and glass sheets

- **Status:** Accepted - 5 Nov 2026; **superseded in part by [ADR-0191](0191-one-look-at-launch-ask-as-a-key-tokens-in-the-core.md)** (6 Dec 2026: the lens bar now; the coloured doors and glass sheets screen by screen). Built the same day: the bar's lens and
  All button (`shell/navbar.dart`), Everything (`sheets/everything.dart`), the
  hue tiles (`design/hue.dart`) on Everything, the Settings index, Today's
  door rows, Path's Atlas door and the skill panes, sheets in glass with
  first light (`shell/sheet.dart`), Dawn moved from warm paper to cool
  morning, lighter wells by night. Supersedes ADR-0152 in part (Dawn's warm
  paper; sheets as solid surfaces) and the `taste` rule that tiles are
  neutral. Not yet on a device. **Superseded in part by
  [ADR-0155](0155-quieter-glass-and-places-found-in-ask.md)** (6 Nov 2026):
  the All button and the Everything sheet are gone (Ask finds the places),
  and the tiles are soft tints.
- **Date:** 2026-11-05
- **Deciders:** the owner, with Claude. Their words, 5 Nov 2026: *"Along with
  what we discussed can we make app more easily navigate able rn we have kept
  wayy too minimal let's use glass morphism and liquid glass elements and
  theme a complete theme change and let's make app awesome and cool let's
  take inspiration from apple's app drawer and other apps in market let's
  check internet also and then do this theme change"*.
- **Builds on:** ADR-0152 (glass over your sky, first light, frost),
  ADR-0150 (Ask in the bar, the Atlas a room), ADR-0139 (rooms), ADR-0071
  (nothing drawn locked)

## Context

Saekhi had grown about forty places a reader can go - the list, classes and
the gym, the next three months, the week, a look back, Study mode, a skill,
the reader's own AI, the connectors, the browser - behind four tabs. Most were
reachable one way: a row on one screen, a button inside one sheet, a group in
Settings. The owner found the app hard to get around and still too plain
after phase 1 of the new look.

What the research said (5 Nov 2026):

- **Hidden navigation is found about half as often.** Nielsen Norman Group's
  study (179 people, six sites) found hidden menus used in 27% of cases
  against 48-50% for visible navigation on desktop, with a smaller but real
  cost on phones.
- **iOS's App Library** (iOS 14 onwards) puts search at the top, then
  *Suggestions* and *Recently Added*, then every app in category folders,
  found by colour and shape before it is read.
- **Liquid Glass** (WWDC25, *Meet Liquid Glass*): glass is a functional layer
  for controls and navigation that floats above content; the tab bar floats,
  a separate round search island sits beside it, the selection is a lens. In
  iOS 27 (WWDC 2026) Apple made it **less transparent by default** and added a
  slider, after a year of complaints about legibility.
- **Material 3 Expressive**: Google reports its expressive designs rated
  higher for "energetic", "friendly" and "playful", most of all by people
  aged 18-24 - Saekhi's first readers.

## Options considered

| Option | For | Against |
|---|---|---|
| A fifth tab, *More* | Familiar | A tab with a list of leftovers; five labels at 200% on a 360pt phone do not fit |
| A swipe-up drawer only, like Android's | No new control | A gesture nobody is shown is hidden navigation, the thing the research warns against |
| Put every door on the destinations as rows | Nothing new to learn | Each screen grows a list; the destinations stop answering their one question |
| **All, a round island beside the bar, opening Everything** (search, Right now, folders of coloured tiles), plus the swipe up | Visible on every screen, one tap, the App Library's shape that people already know; the swipe is a shortcut, not the only way | One more control in the bar; ten colours to keep honest |

## Decision

1. **The bar is two islands of liquid glass**, one `BackdropFilter` clipped
   to both shapes: the four destinations, and **All**. Under the destination
   showing is a **lens** - a brighter pane - that glides to a tapped
   destination on `ease` over `D.lens` (320ms) and follows the finger 1:1 when
   the reader drags along the bar, switching as it passes each one. The
   selected tab takes the accent. Under Reduce Motion the lens is simply
   where it belongs; under more contrast both islands are solid.
2. **Everything** (`sheets/everything.dart`), a tall sheet: *Everything* as
   its title, a search field, **Right now** - only what the core proves (a
   practice clock running, cards due, open tasks, things kept to read), each
   with its number, absent when there are none - then six folders: *Your day,
   Keep, Learn, Practise, Connect, Set up*. Every door opens what already
   existed. A search filters the doors by name and other words (*attendance*
   finds *Classes and gym*); words that name no place are offered to Ask,
   which takes them as if typed there - nothing is asked of any model by the
   handing. A door to a destination closes Everything; a sheet or room opens
   over it, and closing it comes back to Everything, as a phone comes back to
   its App Library.
3. **Hue tiles** (`design/hue.dart`): ten gradients, each a rounded square
   with one white mark at the app's 0.28 corner ratio. **A hue belongs to a
   door, not to a fact**: Tasks is coral wherever it is drawn, and no hue
   changes with the reader's state. The same in both themes, as an app icon
   is. Always beside the door's name (I-35). The deep end of every gradient
   holds a white mark at 3:1 or better (`test/hue_test.dart`). Drawn on
   Everything, beside each Settings group, on Today's door rows (to read,
   all notes, things to do, the two look-backs), on Path's Atlas door and on
   each skill pane.
4. **Twenty-two new marks** in `design/glyph.dart`, on the same grid and
   stroke as the rest - drawn, never a font.
5. **Sheets are glass**: a thick tint over a 30-sigma blur of the receding
   page, first light at the top, a rim along the top edge, no drop shadow
   through the glass. Solid, with the old shadow, under more contrast.
6. **Dawn is cool morning**, not warm paper: ground `#F5F6FB`, sunk
   `#E8EAF4`, rules `#C2C6D6` / `#DEE1EC`; inks and temperatures unchanged
   and held to the same contrast floors. The extension's popup and page
   overlay and the launcher icon's background follow.
7. **By night a field is a lighter well** (white at 9% with a faint rim)
   rather than a near-black hole in the glass.
8. **First light fades out as a whole** at its foot, so its pools no longer
   stop in a hard line on Night.

## Consequences

- Every place in the app is two taps from any destination, and searchable.
- The glass budget is now the bar (one pass for both islands), the top
  sheet, and Today's lead over the sky. Real blur still never sits in a
  scrolling list.
- `taste`'s *tiles are neutral* and *no row carries colour that is not a
  temperature* give way for doors only; temperatures and kinds keep their
  meanings on their own screens.
- Tests: `test/everything_test.dart` (11: the All button and its own
  screen-reader node, opening by tap and by swipe, scrubbing the lens, Right
  now from the core, search, handing words to Ask, a destination door, the
  root's doors, names, 200% on the narrow phone) and `test/hue_test.dart`
  (2). The camera redrawn, with a new `everything` set.
- Not done: the bar shrinking on scroll (iOS 26's minimize), a pure-black
  option, Dusk retinted, Today rebuilt around Now and Next, and Everything
  remembering what the reader opens most (it would need its own rule-4
  answer first).

## Revisit when

- Testers miss All, or open Everything for something a destination should
  have shown on its own.
- A mid-range phone drops frames while a glass sheet rises.
- A reader reads a hue as a state ("why is my list red?").

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

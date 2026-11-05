# ADR-0152: Glass over your sky - Dawn and Night, frosted panes, and colour by kind

- **Status:** Accepted - 5 Nov 2026. Phase 1 built the same day:
  `app/lib/design/atmosphere.dart` (the sunrise wash, the frosted pane, the
  kind colours), Night in `Palette.dark` (the extension's popup and page
  overlay follow it), Today's lead on real glass over the sky, the day's
  blocks on frost and marked by kind, the sunrise on Path, Ask and You.
  Supersedes [ADR-0118](0118-the-calm-look.md) in part (its warm charcoal,
  and its rule that colour carries only a temperature or an action) and the
  `glass-and-depth` skill's rule that glass belongs only to the navigation
  layer. Not yet on a device. **Superseded in part by
  [ADR-0154](0154-everything-and-the-liquid-bar.md)** (5 Nov 2026): Dawn is
  cool morning instead of warm paper, and sheets are glass.
- **Date:** 2026-11-05
- **Deciders:** the owner (*"Id like to go with option 1 but won't that make
  our app look totally ai generated...dunno I don't want this app to feel
  boring we are already wayy tooo much minimal let's think around...check our
  website saekhi.com maybe we can use glassmorphisim liquid glass elements and
  design theme"*, 5 Nov 2026; `dec-glass`, 20 Oct: "glass wherever it can be,
  with accessibility fallbacks"), with Claude
- **Builds on:** ADR-0118 (the calm look), ADR-0092 (the season and the moon
  in Today's sky), the website's own system (`website/src/index.css`: first
  light, `.frost`, `.pool`, `.liquid`)

## Context

The app had become, in the owner's words, "wayy tooo much minimal": paper,
hairlines and one blue, while saekhi.com moved on 1 Nov to first light over
the horizon (periwinkle, lavender, a little aqua) with frosted and liquid
glass. The owner asked for the app to take that look, and worried that a
generic gradient and glass would read as AI-generated.

Two facts from research shaped the answer: Tiimo, Apple's iPhone App of the
Year 2025, is praised for turning the day into "a timeline of soothing
colors"; and a 2026 study (in a secondary report) found about 68% of people
prefer dark mode, about 90% at night.

## Options considered

| Option | For | Against |
|---|---|---|
| Keep the calm look | Proven, readable | The owner finds it boring; the site and the app look like two products |
| Copy the site wholesale (its fonts, its gradient hero) | Matches the site | A periwinkle gradient on white is one of the looks that reads as generated; the app would lose what only it has |
| **Glass over the reader's own sky** | The app already draws something no template has - the reader's sky, with its season, time of day and moon (ADR-0092). Glass needs something behind it to be glass; the sky is that. The site's first light and frost carry the rest | Real blur costs a render pass; translucency can cost legibility; colour by kind changes a rule |

## Decision

1. **Dawn by day, Night by night**, following the phone's setting. Dawn keeps
   the warm paper and the calm blue. **Night is deep blue** (`#0B0D1C`
   ground, `#151830` surface), the site's night, not black and not warm
   charcoal. Dusk stays as the reader's third choice for now.
2. **First light at the top of every destination** (`SunriseWash`): three
   plain gradients - the site's periwinkle from the top, lavender pooled to
   the right, aqua low on the left - painted once, no blur.
3. **Frosted panes for content over soft light** (`Frost`): drawn, not
   blurred - a translucent fill, a bright rim, a line of light along the top -
   so they cost nothing while scrolling. **No drop shadow under a translucent
   pane**: Flutter paints a shadow under the whole box, so through glass it
   shows as a darker box inside.
4. **Real glass for the one pane over a picture**: Today's lead rises into the
   bottom of the sky on a blurred pane (`Frost(blur: true)`), one per screen.
   The bar and the sheets keep their own blur.
5. **Colour by kind on the day**: a class, study, exercise, practice, the
   reader's own task and calendar-busy each have a colour, drawn as a short
   bar beside the block and always with the kind's word in the line under it
   (I-35). Learning temperatures keep their colours, on the screens about
   learning.
6. **Every pane turns solid** when the reader asks for more contrast.

## Consequences

- Phase 2, not built: Today rebuilt around Now and Next with the day as a
  coloured timeline, plain words for the temperatures ("know well, learning,
  not started"), one main button per screen, a pure-black option, the setup
  card and sheets in the new glass, Dusk retinted.
- The camera's whole set (222 frames) was redrawn on 5 Nov 2026 in this
  environment; the September set no longer matched on master either.
- The extension's popup and page overlay take Night (`extension/test/
  palette.cjs` holds them to `tokens.dart`).
- Tests: all 464 Flutter tests pass, including `theme_test.dart`'s contrast
  floors on the new Night. Not yet on a device: the blur's cost on a mid-range
  phone, and how the wash and the frost look in sunlight.

## Revisit when

- A mid-range phone drops frames on Today with the blurred card.
- Testers find the frost harder to read than the paper it replaced.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

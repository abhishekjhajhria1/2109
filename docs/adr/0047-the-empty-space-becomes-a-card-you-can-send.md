# ADR-0047: The empty space becomes a card you can send

- **Status:** Accepted
- **Date:** 2026-09-06
- **Deciders:** the user, with three screenshots of dead space and the
  suggestion that You's gap could be sharing
- **Revives:** the share image from ADR-0033 *(removed with the surfaces; not
  reinstated as a number — see below)*

## Context

Three screenshots, all of the same root cause: **a short roadmap with nothing
lit makes every sky and map surface nearly empty.**

Everything drawn so far was designed against the 338-concept world with things
already lit. A reader who picks *Shipping an Android app* — nine concepts — on
day one got:

- **Atlas**: the whole world as a blob in the corner. `_frame` clamped zoom to
  **1.1** and a nine-concept world wants about 1.4, so it could not fill the
  screen. The reader least able to tell that from a broken screen is exactly the
  one who sees it.
- **You**: a third of a screen of grey dust where the portrait should be.
- **Today**: the same, in an 84pt band.

The space was real. What was in it was not earning it.

## Decision

### The framing cap goes to 2.4

The `_home` floor already refuses to frame a rect smaller than about twenty
places across, so there was never anything for the 1.1 cap to protect against —
it only prevented a small world from filling the screen.

### You's gap becomes the share card

The user's suggestion, and it is the right one: the map is the genuinely unusual
thing this product has, and **a person posting theirs is the only organic reach
a product that refuses streaks, badges and notifications is allowed.**

The card is the reader's own contour map, with `N of M held` and the roadmap's
name. It is rendered from the core's answers into a `ui.Image` on the device and
written as a PNG.

The refusals come with it, from ADR-0033:

- **Never uploaded.** Nothing about a reader's graph leaves unless they send the
  picture themselves.
- **No invite code, no watermark, no app name.** An image that advertises is an
  ad, and nobody sends an ad to their friends. If the map is not interesting
  enough on its own, a logo would not have saved it.
- **No comparison.** No rank, no percentile, no "better than".

`MiniaturePainter` is a separate painter rather than `TerrainPainter` in a
fourth mode: the terrain painter takes a camera, a label cache and selection
state, none of which a static 320pt picture has. It drops roads and labels,
which are for a screen somebody can pan and are noise at card size, and draws
only lit places — three hundred grey rings over the contours is not a picture.

### Saved, not shared — and that is stated

The file is written to the documents directory. **A system share sheet needs a
platform channel per OS and this project has none.** Writing the PNG is the
honest half that works today; the share-sheet call is one line on top when the
channel exists. Verified on the emulator: 121,665 bytes at
`app_flutter/your-map.png`.

## Consequences

- Verified on the emulator: the Atlas fills the window, and You's gap holds a
  row that opens a card worth sending.
- **This is the first artefact the product makes for somebody who is not the
  reader**, which is a new category and worth watching. Everything else in the
  app is addressed to one person; a picture is addressed to a room.
- The empty-sky problem is *reduced*, not solved. On Today the band is still
  84pt of dust for a reader with nothing lit. Left alone deliberately: it is a
  mood at that size and the dust reads as a night sky rather than as a fault —
  but if it is ever reported again, the answer is to collapse the band rather
  than to fill it.

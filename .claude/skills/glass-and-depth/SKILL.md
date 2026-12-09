---
name: glass-and-depth
description: Translucency, blur and depth in Constellation — Apple's Liquid Glass rules made concrete (glass belongs to the navigation layer and never to content), the three-layer model, why glass may never sample glass, the material weights, concentric radii, scroll edge effects instead of dividers, and the three accessibility signals that must switch it off. Use whenever adding a navbar, toolbar, sheet, popover, floating panel, blurred surface, shadow or any depth effect, whenever a screen needs visual hierarchy, and whenever a request asks for something to look richer, more premium, more glassy or more layered. Read it BEFORE adding a blur, because a blur in the wrong layer is the single fastest way to make a build look cheap.
---

# Glass, and depth that means something

Blur is the most over-used effect in modern UI and the fastest way to look like
a 2021 dribbble shot. The difference between craft and sticker is entirely
**whether the blur is doing a job.**

Apple's Liquid Glass (iOS 26, the largest visual change since iOS 7) settled the
question with one rule, and it is the rule this project already half-had:

> **Glass belongs to the navigation layer that floats above content. Never to
> the content itself.**

> **Amended 5 Nov 2026 (ADR-0152, the owner: "maybe we can use glassmorphisim
> liquid glass elements").** Two exceptions, both in `design/atmosphere.dart`:
> **drawn frost** (`Frost`) - a translucent pane with a rim and a line of
> light, *no blur* - for content that sits still over the soft first light
> (`SunriseWash`), where a blur would change nothing visible; and **one real
> glass pane per screen over a picture** (`Frost(blur: true)`), Today's lead
> over the reader's own sky. Never a drop shadow under a translucent pane, and
> every pane solid under high contrast. Blurred glass over moving content is
> still only the bar and the sheets.

> **Amended 9 Dec 2026 (ADR-0206, the owner: "Both in customisation
> options").** Glass is back on what floats, as **sharp glass**
> (`PaperGlass`, `design/paper/glass.dart`): the paper at 72% over a blur
> of 20, a hairline rim, a line of light, no shadow. It sits on the bar
> and on a room's head once the body has scrolled, under both settings.
> **The one bend in this skill's rule is the reader's own choice**: under
> *Tiles: Frosted* (Settings > Look and data, Sharp by default) the tiles
> are glass over a painted band of the day's colours (`TileFace`,
> `TileBand`), one `BackdropGroup` per group of tiles. Content that is
> *read* (sheets, rows, the review card) is never glass. Under high
> contrast every pane is solid. Do not add glass anywhere else without a
> new ADR, and do not make Frosted the default.

> **Amended 9 Nov 2026 (ADR-0156): glass is the bar's alone again.** No
> first light, no frost, sheets are paper. The note below describes the bar.
>
> **Amended again 5-6 Nov 2026 (ADR-0154, ADR-0155).** The bar is one pane
> with a sliding **lens** under the destination showing - no shadow, a
> hairline rim, the selected tab in ink (`shell/navbar.dart`). Restraint is
> the owner's word for the glass: *"touch of minimalism"*. **Sheets were
> glass** (`shell/sheet.dart`, deleted 8 Dec 2026; sheets are paper now, `shell/grow.dart`): a thick, near-opaque tint over a blur of the
> receding page, first light at the top, no drop shadow through it. Inside a
> glass sheet, group with a lighter *unblurred* pane, never another blur.

## The three-layer model

```
  ┌─────────────────────────────────────┐
  │  GLASS LAYER    navbar · sheet ·    │   translucent, blurred
  │                 toolbar · popover   │   floats, never scrolls
  ├─────────────────────────────────────┤
  │  CONTENT LAYER  rows · cards ·      │   OPAQUE. always.
  │                 the review card ·   │   this is your data
  │                 the sky             │
  ├─────────────────────────────────────┤
  │  GROUND         --ground            │   flat
  └─────────────────────────────────────┘
```

**Never** apply glass to: lists, rows, cards, the review card, the sky, a
full-screen background, or media. Those are content. Content is opaque.

In this app the glass layer is exactly two things: **`GlassNav`** (the floating
bottom bar) and **sheets**. That is the entire budget, and it is already spent.

## Glass cannot sample glass

Two translucent surfaces adjacent to each other both try to sample what is
behind them, and one of them samples the other. The result is a muddy grey
rectangle that looks like a rendering fault.

- **At most two glass layers visible at once**, and each must have something
  behind it worth seeing.
- If several glass elements sit together they must be **grouped in one
  container** that samples once and shares the result. On iOS that is literally
  `GlassEffectContainer`; in Flutter it is one `BackdropFilter` wrapping the
  group, never one per child.
- **Never stack a light translucent surface on another light translucent
  surface.** Legibility collapses.

**One `BackdropFilter` per glass group. Not per element.** This is also a real
performance rule: on Impeller each backdrop filter is a separate render pass,
and a list of blurred rows will drop frames on a mid-range Android.

## When glass is doing a job

- **Something is actually moving underneath it.** The navbar floats over
  scrolling content, so the blur tells you content continues below. That is
  information.
- **It marks a layer that outranks the content.** A sheet is above; the page
  behind dims to 0.92. The glass is what says *this is temporary, the thing
  behind it is still there.*
- **It stays legible against the worst content that can pass under it** — a
  dense star field, not the average case.

## When it is decoration, and must be deleted

- It sits on a solid background with nothing behind it. Then it is a grey box
  with extra GPU cost, and on a low-end Android it is a grey box **with a
  dropped frame**.
- Every panel has it. If everything is glass, nothing is above anything, and the
  whole depth budget has been spent on texture.
- It carries a border gradient, an inner shadow, a highlight sweep and a noise
  layer. Each is defensible; together they are a sticker.

## Text never sits directly on glass

This is Apple's own hard rule and it is an accessibility requirement, not a
preference. A label on a glass surface must sit on a solid or near-solid
sub-layer, or the glass must be thick enough to be effectively opaque behind it.

Where text must go over translucency, **vibrancy** compensates: raise contrast,
go one weight heavier, add a touch of letter-spacing. Never Ultralight, Thin or
Light weights on glass — they disappear.

## Material weights

Heaviness is relative, not a blur number. Pick by how much the layer must
outrank what is behind it.

| Weight | Use |
|---|---|
| ultraThin | almost never — a hint of separation |
| thin | small floating chips |
| **regular** | **the default. The navbar.** |
| thick | sheets over busy content |
| ultraThick | effectively opaque; prefer a solid surface instead |

This project's tokens: `--glass` / `--glass-edge`, defined per theme. **Use
them rather than inventing a tint**, or the two themes drift apart. Light is
`rgba(255,255,255,.78)`; dark is `rgba(22,25,35,.72)` — note dark is *more*
transparent, because a dark blur over a dark ground needs less help.

## Bigger surfaces read as thicker

A large translucent panel needs a stronger blur and a deeper shadow than a small
chip, or it reads as flimsy. Shadow is **context-aware**: heavier over busy
content, lighter over a plain ground.

`--lift` (the navbar's shadow) is two shadows in light theme — an outer drop and
a 1px inset highlight along the top edge. The inset is the light catching the
rim, and removing it is what makes glass look like a flat grey rectangle.

## Concentric radii — inner = outer − padding

The single most common tell of a build that was assembled rather than designed,
and almost nobody can name it. They just feel that it is off.

A 24pt navbar with 5pt padding holds a **19pt** pill. Not 24, not 16.

| Element | Radius |
|---|---|
| Navbar / its pill | 24 / **19** |
| Panel rows | 16 |
| Review card | 22 |
| Sheet | 26, top only |
| Tile | 9 at 32pt square (0.28 ratio) |
| Buttons, grades | 14 |
| Chip | 99 |
| Field | 12 |
| **Sky, inline** | **0** — full-bleed, never a card |
| Sky, in the Map tab | 18 — there it *is* a panel |

The rule binds at insets of 8pt or less. Beyond that the eye stops reading them
as concentric and a matching radius is fine.

Always use **continuous** (squircle) corners, never a plain circular radius.
Flutter: `ContinuousRectangleBorder` or `RSuperellipse` where available.

## Depth is hierarchy, never texture

Ask of every shadow and every blur: **what does this say outranks what?** If the
answer is "nothing, it looks nice", delete it.

The depth ladder in this app, top to bottom: sheet → navbar → panel → row →
ground. Five levels is already more than most screens need, and no screen uses
all five at once.

## Scroll edge effects instead of dividers

Where content passes under a floating layer, **fade or mask it** rather than
drawing a hard rule. A gradient mask at the boundary says "there is more"; a
1px line says "this ended".

The review card already does this — it fades at whichever edge has something
past it, which is what stopped a scrolling question from clipping mid-glyph and
reading as a rendering fault.

## Materialise on enter and exit

When a glass layer appears, **animate the blur radius and the scale together**,
not just opacity. A sheet that fades in at full blur looks like a screenshot
being cross-faded. One that blurs *up* as it rises looks like it condensed out
of the page.

## The three accessibility signals

All three are independent, and glass must respond to each:

| Signal | Glass becomes |
|---|---|
| `reduce transparency` | frosty or fully solid; drop the blur, raise opacity |
| `increase contrast` | near-solid with a defined, contrasting border |
| `reduce motion` | stops materialising; appears at final state |

On iOS the system handles this for native components automatically. **In Flutter
nothing is automatic** — every one of these is a `MediaQuery` flag you must read
yourself, and none of them is on in a simulator by default, which is why they
are usually discovered by a user rather than a developer.

## Performance, concretely

- One `BackdropFilter` per glass group, never per element.
- A `BackdropFilter` inside a scrolling list re-renders every frame. Put glass
  **outside** the scroll view, floating over it.
- `RepaintBoundary` around anything that animates independently of its
  neighbours — the sky, in particular.
- Budget: 8.3ms per frame at 120Hz. A blur pass over a full screen is a real
  fraction of that.

## Before you add a blur, answer these

1. What is behind it that the user benefits from half-seeing?
2. Is it in the navigation layer, or did I just blur content?
3. Is another glass surface already visible?
4. Does the text on it sit on something solid?
5. What does it look like with Reduce Transparency on?

If question 1 has no answer, you wanted a shadow, or nothing.

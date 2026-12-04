---
name: web-3d-world
description: How to build and judge the 3D world on saekhi.com (website/src/cinema/world.js, three.js) so it looks built, not assembled - layered depth with scale cues, noise terrain, haze that turns distance blue, a sky with sparse shader clouds, sky lighting from the sky itself, one hero object, a scroll story and a cursor that the world answers - plus the frame budget, the adaptive quality steps, how to check it in this container (software WebGL), and the traps already hit. Use whenever touching world.js, the opening or footer scene, anything WebGL or three.js on the site, or when asked to make the site's 3D look better, richer, more real, more "awesome", or less poorly built.
---

# The 3D world on saekhi.com

> **The three.js world is no longer on the site (4 Dec 2026, `dec-site-model-film`).** The home page is now a
> pre-rendered scroll film (Blender frames on a canvas, `website/src/film/player.js`), and
> `website/src/cinema/` was removed, and with it the `three` package (`npm install three` brings it back).
> This skill is kept for the lessons, in case real-time 3D returns; for the
> film's look read `website/src/film/film.css` and the memory node.

The owner judges this scene at a glance and has turned versions down in plain
words: a flat canvas drawing was "nothing"; smooth green domes and sprite
clouds were "very poorly built". Each lesson below came from one of those.
The reference they gave was a photographic render: one object floating over a
sunlit hill, small calm type, the light doing the work.

## Start from the reference, and subtract

The owner's reference (a footer: a cloud of white blocks floating over a
sunlit hill) is the brief. On 30 Nov mountains, woods, sky clouds and birds
were added to make the scene "richer"; the owner pointed back at the
reference, which is *simpler*: one hill, one sky, one low sun on the left
raking across the grass, one dense cloud of big soft cubes turned so their
sides show, its soft shadow on the hill, a long lens. Hold the scene to that.
Before adding scenery, put the reference beside the render and ask what the
reference has that the render lacks - it is almost always light, not things.

## What makes it look built (when scenery is wanted)

| Cue | Do | Never |
|---|---|---|
| **Depth in layers** | Near meadow (blades, flowers), mid hills with woods, far mountains | One hill against an empty sky |
| **Scale** | Trees at 90-300 units, 1.5-2.8 tall; flowers in front; blades that are individually visible near the camera | Trees close and big (they turn into low-poly blobs) |
| **Land** | Noise terrain (`landH`: fbm hills + ridged mountains far back), vertex colours by height, slope and a woods noise | Spheres or smooth primitives as land |
| **Distance** | `FogExp2` toward the sky's horizon colour mixed with its upper blue (`hor` -> `hi`, about 0.75), so far things go cool and blue | Warm or sandy fog: mountains read as desert |
| **Sky** | Gradient by the hour, a small sun disc with glow, clouds in the sky shader (fbm on `d.xz / y`), sparse and low (cover about 0.65, gone above y 0.5) | Sprite or billboard clouds; an overcast blanket that competes with the hero |
| **Light** | One sun direction; ambient from the sky itself (PMREM of the sky dome, re-captured when the hour changes); the hero lit by a key from the front-left at the sun's height | Light that disagrees between objects; flat ambient |
| **Variation** | Per-instance colour, noise patches in grass colour and height, gusts that cross the meadow | Anything repeated identically |
| **Smooth surfaces** | Indexed geometry (`SphereGeometry`) displaced, then `computeVertexNormals` | `toNonIndexed` / icosahedra unless facets are wanted: they shade faceted |
| **Finish** | Bloom only on the sun (threshold about 0.97); depth of field on desktop only, focus on what matters; grade, grain and vignette **after** `OutputPass`, in display colour | Grain before tone mapping; blur everywhere |
| **One hero** | The block cloud is the brightest, sharpest thing in frame; everything else supports it | A second bright object |

Colour rules still hold: no purple, violet or indigo anywhere
(`rule-no-purple`) - check evening skies, where blue mixing into orange goes
mauve; add a warm-teal stop between them.

## What makes it feel alive (from the references)

Researched 30 Nov 2026 (Igloo Inc, Awwwards Site of the Year 2024; Primland;
Oryzo; Hubtown; Elysium): the camera moves through the scene with the scroll;
the world answers the cursor (grass parts, blocks drift aside, the camera
leans); one authored opening move; small life (wind gusts, pollen, fireflies,
birds). Story beats live in `placeBlocks` (grass -> storm -> the week -> the
cloud) and in `storyAt` in `src/entries/cinema.js`. Reduced motion keeps every
state and drops the travel.

## Budget

- Desktop: 200k blades, 1,800 trees, terrain 240x160, shadows only for the
  blocks (updated every other frame), DPR capped at 1.5 (1.25 on big screens).
- Phone: 70k blades, 700 trees, terrain 150x100, no depth of field.
- `adapt()` steps down when 45 of 90 frames take over 24 ms: blur off, then
  DPR x0.75, then half the grass. Measure before adding more.
- The world is a lazy import; the page works before it arrives. The core's
  reader (`public/brain/`) loads only when the footer box is used.

## Checking it here

There is no GPU in the container; Chromium renders WebGL in software, slowly.
- Render with Playwright, `reducedMotion: 'reduce'` (one frame on demand, no
  loop), timeouts of 240 s, and `world-test.html?h=17.9&lift=1` (a throwaway
  page that imports `world.js`; delete it before committing).
- Scroll the real page with `scrollTo` under reduced motion; with Lenis
  running, call `lenisRef.scrollTo(y, { immediate: true })`.
- The footer box needs a built site: `npm run build && npx vite preview`.
- Look at morning, noon, evening and night, lift 0, 0.3, 0.56 and 1, at 1440
  and 390 wide, before saying it is done. A still frame is not the motion:
  say so, and ask the owner to try it on a phone.

## Traps already hit

- `THREE.Fog` does not touch `ShaderMaterial`: the grass does its own haze.
- The sky sphere's radius must sit inside the camera's far plane (700 / 900).
- fbm of value noise has a narrow spread: cloud cover thresholds near 0.45
  give an overcast sky; near 0.65 a few clouds.
- A `python` string replace that does not match fails silently: grep for the
  new code after every scripted edit (the clouds were missing for two rounds).
- Vite's dev server refuses to import scripts from `public/` (known-traps).
- ScrollTrigger `onToggle` does not fire for a trigger that starts at scroll 0
  and is jumped past; the bar's state is computed from rectangles instead.

## Where things are

`website/src/cinema/world.js` (the scene), `daylight.js` (the hour and the
switch), `src/entries/cinema.js` (scroll story, labels, the footer box),
`src/cinema/cinema.css`. Decision record: `dec-site-landscape` in
`docs/memory/graph.json`.

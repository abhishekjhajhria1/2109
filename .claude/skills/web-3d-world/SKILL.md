---
name: web-3d-world
description: How to build and judge the 3D world on saekhi.com (website/src/cinema/world.js, three.js) so it looks built, not assembled - layered depth with scale cues, noise terrain, haze that turns distance blue, a sky with sparse shader clouds, sky lighting from the sky itself, one hero object, a scroll story and a cursor that the world answers - plus the frame budget, the adaptive quality steps, how to check it in this container (software WebGL), and the traps already hit. Use whenever touching world.js, the opening or footer scene, anything WebGL or three.js on the site, or when asked to make the site's 3D look better, richer, more real, more "awesome", or less poorly built.
---

# The 3D world on saekhi.com

The owner judges this scene at a glance and has turned versions down in plain
words: a flat canvas drawing was "nothing"; smooth green domes and sprite
clouds were "very poorly built". Each lesson below came from one of those.
The reference they gave was a photographic render: one object floating over a
sunlit hill, small calm type, the light doing the work.

## One world behind the whole page (since 1 Dec 2026)

**Look at the picture first**: `docs/memory/research/site-reference/owner-reference-2026-11-30.jpg`,
with frames of what was built from it beside it. The site drifted from it
within a day of 30 Nov and the owner had to point back at it twice.

- One canvas (`#world`), fixed behind the whole page; `createWorld(canvas)`
  returns `setLift(0..1)`, `setView(0|1)`, `setHour(h)` and `scatter()`.
- **Lift**: 0 on the meadow, 1 looking 45 degrees up into the sky, where the
  page's sections sit. `src/entries/cinema.js` raises it over the hero and
  lowers it as the footer arrives. At lift 1 the meadow, motes and blur are
  off and the loop stops; a frame is drawn only when the lift changes.
- **View**: 0 the opening's framing (the cloud right of the words), 1 the
  footer's (the cloud in the middle, laid out like the picture). It switches
  only while the camera is up in the sky, so it is never seen.
- The resting shape is the cloud (`cloudCells`, a cumulus: widest in the
  middle, a lumpy domed top, a stepped underside). There is no cube, no
  week, no labels. A tap whirls it apart and it gathers itself again.
- The sun sits half behind the hill's left rim all day (elevation about
  -0.1 rad, the hill hides the rest); the hour shows in the sky's colours.
- **The sky is not empty** (the owner, 1 Dec: "don't make background solid"):
  13 smaller clouds (9 on a phone) of bigger blocks - pixel art in 3D, from
  `cloudCells(size, seed)` with seeded lobes - hang 80-170 units away, mostly
  to the right of the reading column and at the edges, faded by `scene.fog`
  (only their material fogs; the hero cloud does not). `setAlt(0..1)` sinks
  the whole field as the page's middle scrolls by (the field moves, never the
  camera, so the footer only tilts down - a camera climb made the footer a
  dive through beige fog). Up in the sky the camera looks 35 degrees up. They
  are hidden below lift 0.22, so the opening and the footer stay the
  reference.
- The page's sky colours come from the same table (`daylight.js`
  `lightAt`, `paintSky`), so the veil (the sky before WebGL, without it, and
  under Reduce Motion) matches the 3D sky.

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
birds). Since 1 Dec 2026 the one story beat is the camera rising into the
sky and coming back down (`place()` in `src/entries/cinema.js`); under Reduce
Motion the camera stays on the meadow and the veil fades the sky in.

## Budget

Sharp, not soft, since 1 Dec 2026 (the owner: *"Make everything super sharp
crisp and extra High quality"*):
- The scene is drawn into a **4x multisampled, half-float** buffer (the
  composer's render target), so cube edges and blades are clean and the
  sky's gradient does not band. **No depth-of-field blur.** Grain 0.016 by
  day, 0.026 at night: enough to dither the gradient, not enough to fog it.
- Resolution up to **2x** the CSS pixels (1.5x above 1.7 MP of window, 1.25x
  above 2.6 MP). Shadow map 4096 on desktop, 2048 on a phone, updated every
  other frame and only while the cloud is in view. Flowers drawn at 256 px
  with the GPU's full anisotropic filtering.
- Desktop 200k blades; phone 70k.
- `adapt()` steps down when 45 of 90 frames take over 24 ms: multisampling
  off, then resolution x0.75, then half the grass. The canvas carries
  `data-quality` (3 full, 0 lowest). Tested by faking 30 ms frames with a
  threshold of 3 frames: all three steps fire in order, no errors, the scene
  keeps drawing. Frames slower than 200 ms are not counted, so software
  WebGL in this container never triggers it on its own.
- The world is a lazy import; the page works before it arrives (the veil is
  the sky meanwhile). The core's reader (`public/brain/`) loads only when Try
  it comes near.
- Up in the sky only the sky sphere and the post passes are drawn, and only
  when the scroll moves.

## Checking it here

There is no GPU in the container; Chromium renders WebGL in software, slowly.
- Render with Playwright, `reducedMotion: 'reduce'` (one frame on demand, no
  loop), timeouts of 240 s, and `world-test.html?h=17.9&lift=1` (a throwaway
  page that imports `world.js`; delete it before committing).
- Scroll the real page with `scrollTo` under reduced motion; with Lenis
  running, call `lenisRef.scrollTo(y, { immediate: true })`.
- Try it needs a built site: `npm run build && npx vite preview`.
- Measure a scroll position right before scrolling to it, not once at load:
  Try it fills in when it comes near and the page grows (a stale "bottom of
  the page" made the footer look broken on 1 Dec).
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
- `world.js` already has a `var sky` (the sky sphere): a helper named `sky()`
  shadows it and throws "sky is not a function" (1 Dec). It is `inSky()`.
- Lowering the sun below 0 elevation greyed the daisies and the pollen, whose
  brightness was keyed to the sun's height; they are fixed values by day now.

## Where things are

`website/src/cinema/world.js` (the scene), `daylight.js` (the hour and the
switch, and the light table the page shares), `src/entries/cinema.js` (the
scroll's lift and view, Try it, the role switch), `src/cinema/cinema.css`.
Decision records: `dec-site-reference` (current) and `dec-site-landscape` in
`docs/memory/graph.json`; the notes in
`docs/memory/research/2026-12-01-site-reference.md`.

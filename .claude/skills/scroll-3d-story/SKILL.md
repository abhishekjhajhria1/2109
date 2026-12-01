---
name: scroll-3d-story
description: How saekhi.com works and how to change it - one three.js world behind every page where the cloud of sugar cubes (the owner's reference picture) is Saekhi, and each chapter shows one thing it does with real 3D objects (cards with sharp text, a phone, a calendar that rearranges, a bell, a padlock, a glass, a ring) whose sequence plays as the chapter arrives; the home page's ten chapters, the other pages' objects and the guide's nine group tiles; the words and proof rules a visitor and an investor judge; the frame budget; how to check it in this container; and every look the owner has already turned down. Use whenever touching website/ - index.html, world.js, props.js, story.js, cinema.js, sky-page.js, the pages in src/pages - or when asked to make the site clearer, more animated, more 3D, more detailed, more convincing, or "awesome". Replaces the older landing-page and web-3d-world skills (1 Dec 2026).
---

# saekhi.com: the cloud tells the story

The owner, 1 Dec 2026: *"where is high quality 3d animation that moves as
website is scrolled and explain everything ... make some super cool full of
animations and detailed website"*, and then *"Use super High quality
elements and objects and animations"*. Before that, the same day: the
reference picture (*"make website like that website"*), sharpness, minimal,
then explain everything. This skill is what came out of all of it.

Load with it: `positioning` (every word), `taste`, `frontend-design`, and the
MIT skills added the same day - `cinematic-scroll-storytelling` and
`gsap-scrolltrigger-storytelling` (Meng To) for scroll choreography, and
`threejs-fundamentals`, `threejs-animation`, `threejs-lighting`,
`threejs-materials`, `threejs-postprocessing` (CloudAI-X) for three.js.

## Look at the picture first

`docs/memory/research/site-reference/owner-reference-2026-11-30.jpg`: a
cloud of sugar cubes floating over a sunlit hill of grass and daisies, the sun
half behind the hill's left rim, small white type over the sky. The opening
and the footer are that picture. In between, the cloud is Saekhi and the
chapters are the things of a day it takes care of, made as real objects.

## How it works

| Part | File | What it does |
|---|---|---|
| The world | `website/src/cinema/world.js` | One WebGL canvas fixed behind the page: sky by the hour, hill, grass, daisies, the cloud. `createWorld(canvas, { story, phoneOy, phoneU, phoneOx, deskOx })` returns `setLift`, `setView`, `setStory`, `setHour`, `scatter` |
| Lift | world.js | 0 on the meadow, 1 looking 35 degrees up into the sky. Up there the meadow is not drawn |
| The stage | world.js `placeBlocks` | A plane hanging in front of the camera (16 units out, turned so the blocks show their sides), right of the words on a wide screen, above them on a phone. As lift rises each block flies from the cloud to the stage, a little after the one before it |
| The storyboard | `website/src/cinema/story.js` | What the blocks do: `storm` (the day in pieces), `mini(at)` (Saekhi as a small cloud beside a scene, every block in its own place), `aura` (circling the phone), `away`. `HOME_CLOUDS` says where the small cloud waits in each chapter; props.js flies cards out of the same place |
| The objects | `website/src/cinema/props.js` | One scene a chapter, on the same stage. `card()` is a beveled clear-coated slab (`bodyGeo`, smooth-shaded) with a face drawn on a canvas in units (`pen`: `text`, `wrap`, `icon`, `rect`...) at 150 px a block; `note`, `chip`, `pill`, `phone`, `bell`, `padlock`, `ring`, `thread`, `stoneGeo`. `Scene.add(obj, at, { from, d, hidden, parent })`; `S.act(a, q, t, still)` runs the chapter's sequence (`a` seconds since it arrived, `q` how far through a two-chapter scene) and must end on a still picture. Icons: `icons.js`, generated from lucide-react (ISC) |
| Story time | `src/entries/cinema.js`, `sky-page.js` | Each `[data-chapter]` element holds its formation while its centre is near the screen's centre; between two chapters the blocks fly (`storyAt`, smoothstep 0.3-0.8 of the gap). `world.setStory(t)` |
| The footer | world.js | As the footer comes up lift falls and every block flies home into the cloud over the hill |

**Home chapters** (props.js `homeScenes`): storm (the day's messages,
deadlines and screenshots loose among the blocks) -> catch (a share, a
screenshot and a sentence said out loud each wait for Keep, then go into
Kept) -> plan (a week: classes fixed, tasks fly out of the cloud into the
gaps, one thing next) -> keep (the same week: as you scroll the 2 pm runs
an hour late, the next task moves down, one goes to Thursday; a toast and a
busy reply) -> read (a line of light reads a notice; date, room and fee lift
out) -> speak (a phone from 7:30 to 21:00: the morning brief, a reminder
answered with Done, the look back; a bell rings for each) -> answer (a
question, typing, the answer with its source and a thread to it, Remind me)
-> improve (a roadmap of stones, the marker steps to the next, a review card
with the forgetting curve) -> life (spending bars, water to 5 of 8, a run
ring) -> yours (every signal off until Calendar is switched on, the lock
shuts, no account, works offline; the blocks circle the phone) -> away. The
words of each chapter are in `index.html`, few and plain; the objects show
the mechanism, with examples, never a claim the words do not make.

**Other pages** (props.js `pageScenes`, story.js `pageStory`): the page's
object rises in beside its title with Saekhi's small cloud above it (a
1.6 s entrance) - the guide's nine group tiles, work's week, privacy's phone
and lock, contact's envelope that opens, the 404's gold question mark - and
leaves as the long read starts. On a wide screen the guide makes each of its
nine groups a chapter: that group's tile and a card with its first things.
On a phone the object is a small badge at the top right of the head.

## Adding or changing a chapter

1. Write a builder in `props.js`: objects added with `S.add`, then `S.act` for the sequence. Keep it within x -6.3..6.5, y -6..5.5 (units of one block); a card's text no smaller than 0.17 units (about 9 px on a 1440 screen).
2. Add `new Scene([i, i], HOME_CLOUDS[i], build)` to `homeScenes`, a `mini(at)` to `HOME_STORY` in `story.js` at the same index, and an `<article class="chap" data-chapter="i">` with its words in `index.html` (or `data-chapter` on the page's element).
3. Show only what the beta does. A scene is a picture of the mechanism (the meeting that runs late *and* what moves because of it), with real-looking examples, not decoration. The sequence ends on a still picture that says the chapter on its own; under `still` (Reduce Motion) the scene is that picture.
4. Check it at 1440 and 390, day and night, with the scroll stopped on it long enough for the sequence to finish (below).

## The words and the proof (from the landing-page research, 1 Dec 2026)

- The hero carries the problem, the one line of what Saekhi is, **Join the waitlist** and **Try it in your browser**, and one line of facts - from the first frame, before any scroll. About half of visitors never scroll.
- Outcome over description; plain verbs; sentence case; no tracked capital labels, no dot-joined strings, no coloured word in a headline.
- Honest proof only: the count of working features (from `EVERYTHING`), the free beta, the real engine in the demo. No invented quotes, users, ratings or logos. A founder photo is the owner's call.
- One call to action, repeated (Join). Nothing said twice. Before adding a section, find the one it repeats.
- The investor note stays on investors.saekhi.com and is not linked from saekhi.com.

## Budget

- 4x multisampled half-float composer, up to 2x resolution, no depth-of-field blur, light grain; shadows only while the meadow shows. `adapt()` steps down - multisampling, then resolution, then half the grass - and marks the canvas `data-quality`.
- With a storyboard the loop keeps running in the sky (the blocks are always moving); without one it draws only on scroll.
- The objects: a canvas a card face (120 px a block on a small screen), built only after the page's font has loaded, one scene at a time while the page is idle; scenes away from the scroll are hidden. Bloom catches only what is brighter than white (the sun, the line of light, the marker), never a card.
- The clock runs on real time (capped at 0.2 s a frame), so a sequence takes as long on a slow phone as on a fast one.
- Reduce Motion: the camera stays on the meadow and the veil fades the sky in, so the stage, its blocks and its objects are not shown; the chapter words carry the story. A scene built under `still` shows its last picture.

## Checking it here

No GPU: Chromium draws WebGL in software, slowly.
- `npm run build && npx vite preview --port 4173`, then Playwright with `--use-gl=swiftshader`, timeouts of 300 s.
- Scroll each chapter's centre to the screen's centre, wait 13 s (software WebGL draws a few frames a second, so a sequence runs slow), screenshot; 40-60 s to see a sequence's end. Measure positions right before scrolling (the page grows when the demo fills in).
- Element screenshots on a short page time out while Lenis is still gliding; screenshot the page instead.
- Look at day and night, 1440 and 390, before calling it done; a still frame is not the motion - say so, and ask the owner to try it on a phone.

## Turned down - do not bring back without the owner asking

| What | When | The owner |
|---|---|---|
| A flat 2D canvas drawing of the scene | 30 Nov | "This is nothing" |
| Mountains, woods, sky clouds, birds around the cloud | 30 Nov | pointed back at the reference |
| Blocks tumbled in the grass, labels on blocks, a big cube under build | 1 Dec | asked for the reference picture |
| Grey card sections, a long pinned scroll story with headline beats | 1 Dec | replaced by the sky design |
| Small voxel clouds hanging behind every page | 1 Dec | "This ain't good" |
| Pixel-art scenes with an eaglet on the other pages | 1 Dec | "Wtf is this where I high quality 3 d animation" |
| Chapters drawn only in blocks (voxel pictures of a week, a phone, a bell) | 1 Dec | "Use super High quality elements and objects and animations" |

## Traps already hit

- `world.js` has a `var sky` (the sky sphere); a helper named `sky()` shadows it ("sky is not a function"). It is `inSky()`.
- `toward()`-style helpers need both x and y on the object; a missing `y` turns the position into NaN and the thing vanishes.
- SVG cells with a class `w` take the page's `.w` layout width; the pixel icons use `pw`, `ps`, `pg`.
- A python string replace that does not match fails silently: assert the count, and grep after.
- `THREE.Fog` does not touch `ShaderMaterial`; the sky sphere's radius must sit inside the camera's far plane.
- Lowering the sun below 0 elevation greys anything keyed to its height (daisies, pollen); they are fixed by day.
- The low sun is behind the stage, so without the stage key light (world.js `stageKey`) every object shows its dark side and reads grey.
- Lucide icons are several shapes; a shape may start with a relative `m`, so each is its own `Path2D` (icons.js separates them with a bar). Joined into one path, the arrow's head lands off the icon.
- `Scene.update` sets every object's scale after `act` runs: grow a bar or fill water on a child of the object, never on the object itself.
- A chip sized to its first words truncates when its words change: pass `fit` with every text it will show.
- Cloudflare's branch builds fail until the waitlist D1 binding has a `database_id` (`q-d1-id`); the site itself builds.

## Where things are

`website/index.html` (home, plain HTML), `src/entries/cinema.js` (home behaviour), `src/entries/sky-page.js` + `src/components/sky/Sky.tsx` (the other pages: prerendered, not hydrated), `src/cinema/world.js`, `src/cinema/props.js`, `src/cinema/icons.js`, `src/cinema/story.js`, `src/cinema/daylight.js` (the hour, the light table the page shares), `src/cinema/cinema.css`, `src/cinema/pages.css`, `src/content/` (every claim). Decisions: `dec-site-objects`, `dec-site-3d-story` and the `dec-site-*` before them in `docs/memory/graph.json`.

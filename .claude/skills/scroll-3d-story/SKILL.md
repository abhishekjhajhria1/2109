---
name: scroll-3d-story
description: How saekhi.com works and how to change it - one three.js world behind every page where the cloud of sugar cubes (the owner's reference picture) flies through a storyboard of 3D formations as you scroll, each chapter acting out one thing Saekhi does; the home page's ten chapters, the other pages' emblems and the guide's nine group icons; the words and proof rules a visitor and an investor judge; the frame budget; how to check it in this container; and every look the owner has already turned down. Use whenever touching website/ - index.html, world.js, story.js, cinema.js, sky-page.js, the pages in src/pages - or when asked to make the site clearer, more animated, more 3D, more detailed, more convincing, or "awesome". Replaces the older landing-page and web-3d-world skills (1 Dec 2026).
---

# saekhi.com: the cloud tells the story

The owner, 1 Dec 2026: *"where is high quality 3d animation that moves as
website is scrolled and explain everything ... make some super cool full of
animations and detailed website"*. Before that, the same day: the reference
picture (*"make website like that website"*), sharpness, minimal, then
explain everything. This skill is what came out of all of it.

Load with it: `positioning` (every word), `taste`, `frontend-design`, and the
MIT skills added the same day - `cinematic-scroll-storytelling` and
`gsap-scrolltrigger-storytelling` (Meng To) for scroll choreography, and
`threejs-fundamentals`, `threejs-animation`, `threejs-lighting`,
`threejs-materials`, `threejs-postprocessing` (CloudAI-X) for three.js.

## Look at the picture first

`docs/memory/research/site-reference/owner-reference-2026-11-30.jpg`: a
cloud of sugar cubes floating over a sunlit hill of grass and daisies, the sun
half behind the hill's left rim, small white type over the sky. The opening
and the footer are that picture. Everything else on the site is that cloud's
blocks doing things.

## How it works

| Part | File | What it does |
|---|---|---|
| The world | `website/src/cinema/world.js` | One WebGL canvas fixed behind the page: sky by the hour, hill, grass, daisies, the cloud. `createWorld(canvas, { story, phoneOy, phoneU, phoneOx, deskOx })` returns `setLift`, `setView`, `setStory`, `setHour`, `scatter` |
| Lift | world.js | 0 on the meadow, 1 looking 35 degrees up into the sky. Up there the meadow is not drawn |
| The stage | world.js `placeBlocks` | A plane hanging in front of the camera (16 units out, turned so the blocks show their sides), right of the words on a wide screen, above them on a phone. As lift rises each block flies from the cloud to the stage, a little after the one before it |
| The storyboard | `website/src/cinema/story.js` | Formations: for every block a place, a colour, a size, optional spin and motion (`dyn`). Built from voxels (`box`, `bitmap`); blocks a shape does not use gather as a small cloud beside it - Saekhi in every chapter |
| Story time | `src/entries/cinema.js`, `sky-page.js` | Each `[data-chapter]` element holds its formation while its centre is near the screen's centre; between two chapters the blocks fly (`storyAt`, smoothstep 0.3-0.8 of the gap). `world.setStory(t)` |
| The footer | world.js | As the footer comes up lift falls and every block flies home into the cloud over the hill |

**Home chapters** (`HOME_STORY`): storm (your day in pieces) -> catch (three
streams into one tray) -> plan (a week: meetings fixed, tasks in the gaps) ->
keep (the 2 pm runs late, what follows moves, one thing goes to tomorrow) ->
read (a screenshot's lines, facts lifted out) -> speak (three notifications
and a bell) -> answer (a question, its answer and where it came from) ->
improve (a staircase, the top lit) -> life (spending, water, a workout ring)
-> yours (a phone, what it keeps, a lock in front) -> away (up out of frame
while the groups, the demo, the promises and the questions read on a clean
sky). The words of each chapter are in `index.html`, few and plain.

**Other pages** (`pageStory`): the blocks drop in from above (a 1.6 s
entrance) to build the page's emblem beside its title - the guide's nine
sorted stacks, work's tower and week, privacy's phone and lock, contact's
letter, the 404's question mark - and leave as the long read starts. On a
wide screen the guide makes each of its nine groups a chapter and rebuilds
that group's icon (from `src/content/pixels.ts`) in blocks beside it. On a
phone the emblem is a small badge at the top right of the head.

## Adding or changing a chapter

1. Write the formation in `story.js`: a function `(N, cells) => pack(list, N, cells, opts)`. Keep it within x -8..8, y -6..5 (units of one block); `cloudAt` places the small cloud.
2. Add it to the storyboard in order, and an `<article class="chap" data-chapter="i">` with its words in `index.html` (or `data-chapter` on the page's element).
3. Show only what the beta does. A formation is a picture of the mechanism (the meeting that runs late *and* what moves because of it), not decoration.
4. Check it at 1440 and 390 with the scroll stopped on it (below).

## The words and the proof (from the landing-page research, 1 Dec 2026)

- The hero carries the problem, the one line of what Saekhi is, **Join the waitlist** and **Try it in your browser**, and one line of facts - from the first frame, before any scroll. About half of visitors never scroll.
- Outcome over description; plain verbs; sentence case; no tracked capital labels, no dot-joined strings, no coloured word in a headline.
- Honest proof only: the count of working features (from `EVERYTHING`), the free beta, the real engine in the demo. No invented quotes, users, ratings or logos. A founder photo is the owner's call.
- One call to action, repeated (Join). Nothing said twice. Before adding a section, find the one it repeats.
- The investor note stays on investors.saekhi.com and is not linked from saekhi.com.

## Budget

- 4x multisampled half-float composer, up to 2x resolution, no depth-of-field blur, light grain; shadows only while the meadow shows. `adapt()` steps down - multisampling, then resolution, then half the grass - and marks the canvas `data-quality`.
- With a storyboard the loop keeps running in the sky (the blocks are always moving); without one it draws only on scroll.
- Reduce Motion: no idle motion, no spin, no streams; the camera stays on the meadow and the veil fades the sky in; formations still follow the scroll.

## Checking it here

No GPU: Chromium draws WebGL in software, slowly.
- `npm run build && npx vite preview --port 4173`, then Playwright with `--use-gl=swiftshader`, timeouts of 300 s.
- Scroll each chapter's centre to the screen's centre, wait about 5 s, screenshot. Measure positions right before scrolling (the page grows when the demo fills in).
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

## Traps already hit

- `world.js` has a `var sky` (the sky sphere); a helper named `sky()` shadows it ("sky is not a function"). It is `inSky()`.
- `toward()`-style helpers need both x and y on the object; a missing `y` turns the position into NaN and the thing vanishes.
- SVG cells with a class `w` take the page's `.w` layout width; the pixel icons use `pw`, `ps`, `pg`.
- A python string replace that does not match fails silently: assert the count, and grep after.
- `THREE.Fog` does not touch `ShaderMaterial`; the sky sphere's radius must sit inside the camera's far plane.
- Lowering the sun below 0 elevation greys anything keyed to its height (daisies, pollen); they are fixed by day.
- Cloudflare's branch builds fail until the waitlist D1 binding has a `database_id` (`q-d1-id`); the site itself builds.

## Where things are

`website/index.html` (home, plain HTML), `src/entries/cinema.js` (home behaviour), `src/entries/sky-page.js` + `src/components/sky/Sky.tsx` (the other pages: prerendered, not hydrated), `src/cinema/world.js`, `src/cinema/story.js`, `src/cinema/daylight.js` (the hour, the light table the page shares), `src/cinema/cinema.css`, `src/cinema/pages.css`, `src/content/` (every claim). Decisions: `dec-site-3d-story` and the `dec-site-*` before it in `docs/memory/graph.json`.

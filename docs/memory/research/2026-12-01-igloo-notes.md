# Notes: how sites like igloo.inc are built, and what saekhi.com takes from them

1 Dec 2026, for the island look (`dec-site-direction-1dec`, `dec-site-island-stories`).
The owner asked to "take notes and check reddit for instructions and guide".

**Reddit could not be read from here**: reddit.com refuses automated readers,
and the one mirror found (a r/threejs thread, "For 3D landing pages, what is
the stack used") did not resolve. What that thread says is known only from a
search summary, and is marked so below. Everything else comes from the people
who built such sites, in their own write-ups.

## What igloo.inc is made of (Awwwards case study, by Abeto with Bureaux, Oct 2024)
- Stack: Three.js, three-mesh-bvh, Svelte, GSAP, Vite, plain JavaScript; Houdini and Blender for 3D; Figma, Photoshop, Affinity for UI; DaVinci Resolve for sound.
- The intro is real-time shaders, not video, which keeps the download small.
- Shaders are compiled and textures loaded at the start and in the background, so nothing stutters later.
- The UI is drawn in WebGL; text "scrambles" by shifting letters in a font texture.
- Particles that swirl into shapes, frost and chromatic aberration between scenes, sound matched to motion.
- They profiled in the browser on low-end devices.
Source: https://www.awwwards.com/igloo-inc-case-study.html

## From other builders (three.js forum showcases and write-ups)
- Bake lighting where you can; real-time lights are what phones choke on.
- Compress: Draco or meshopt for geometry, KTX2 for textures; instance repeated things.
- Many animations running at once is what makes low-end phones stutter.
- Scale the 3D down on small screens and keep the thumb's path clear.
- A loading delay creates doubt: show progress, and keep the call to action above the fold on a phone.
- Put every word that matters in the page, not only in the 3D, for people and for screen readers.
- One builder rebuilt a WebGL landing page in CSS because it showed off rather than explained: the 3D has to help someone understand the product.
Sources: https://discourse.threejs.org/tag/performance , https://www.utsubo.com/blog/best-threejs-websites-2026 , https://dev.to/thexper_f46a597a4e23988d2/why-i-rebuilt-my-rpg-map-editor-landing-page-with-css-instead-of-webgl-55gf

## The r/threejs thread (from a search summary only, not read)
- A commenter: Houdini and Blender for 3D, Figma and Photoshop for UI.
- Another: Blender, Photoshop and VS Code with three.js and GSAP is enough.

## Applied on the island (website/proto)
- Real-time scene, no video; the phone's screens are the app's own screenshots.
- Shaders compiled before the first frame; a loading screen; an intro flight in.
- Bloom only on what is brighter than white, grain, a touch of chromatic aberration between chapters, labels that scramble in, a pointer ring, hover to see who is in a building.
- Every story line is in the HTML (the cards under each chapter), not only in the 3D.
- Fewer pixels when a machine draws slowly; a wider lens and a smaller phone on tall screens.

## Still to do before it is the live home page
- Merge each building's static parts into one mesh (fewer draw calls) and try KTX2 textures.
- A phone quality tier: no ice transmission, fewer trees, no shadows on weak GPUs.
- Sound, off by default, with a switch (igloo has it).
- Particles that form the waitlist button or the name at the close.
- Say on the privacy page what /api/story reads and that nothing is kept.

## Made mature (1 Dec 2026, later)
The owner: "make this website mature rn it looks like a 9 year dictated". What the
research on premium sites agrees on, and what changed:
- Restraint over decoration; a premium look is a few coherent decisions, not effects
  (https://dev.to/xandertaylor/what-makes-a-website-feel-expensive-20n2,
  https://huemor.rocks/blog/7-design-rules-for-professional-websites/).
- Two or three colours, one accent kept for the call to action; too many colours and
  gimmicks read as amateur (https://www.webfx.com/web-design/learn/what-makes-a-bad-website,
  https://helloyoudesigns.com/website-design/7-website-design-mistakes-that-make-your-site-look-unprofessional/).
- Monochrome lets geometry and light do the work; one model across the page
  (Archivalia case study, https://contra.com/community/hHaASQJl-behind-the-project-archivalia-architecture;
  https://developers.openai.com/showcase/courtyard-house).
Changed: the island is an architect's white model at night (white buildings, pale
sphere trees on dark stems, white scale figures, warm windows, ice underneath); the
trouble is an amber pulse on the ground that turns still and soft once helped,
instead of orange whirling cards; labels are words on a thin line; no cars, no
coloured awnings, umbrellas, track or lawns; near-black and warm white with gold only
on "Join the waitlist"; Instrument Serif headlines, Geist text; the story is set as
"What happened / What Saekhi did" under a thin rule; no scrambling labels, no cursor
ring, no badges; lower exposure and a wider camera.

## Problems over the buildings (1 Dec 2026, no phone)

What was learned building the tags, so the next pass does not repeat it:
- Words alone over a white model do not read: white text on white walls vanished in
  every close shot. Each tag is now a small near-black card with one coloured dot
  (amber for a problem, green once cleared) - the card carries contrast, the dot
  carries meaning, and nothing else is coloured.
- Tags must keep one size on screen (`sizeAttenuation: false`, scaled from the
  projection), or the wide shots make them unreadable and the close ones shout.
- Six or seven cards collide. A per-frame greedy pass places them from the lowest
  up; a card that would cover another stands on top of it, on whichever side of its
  leader line is lower, and the line stretches from the roof to the card.
- A phone has room for about four one-line cards above the text panel. There, only
  the chapter's own problems are cards; the rest are amber dots, and a card that
  would reach the header becomes a dot.
- Timers that run on the frame clock (clamped per frame) stall on a slow device, so
  the pop-up runs on the wall clock.

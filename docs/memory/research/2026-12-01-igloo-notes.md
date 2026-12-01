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

# saekhi.com built from the owner's reference picture (1 Dec 2026)

The owner, 1 Dec 2026: *"Please look at the orginal ss I gave you make
website like that website and use refrence from other websites and then
design some totally new please ... I don't want to waste more tokens redoing
same thing let's do this work so solid we don't waste your time again on
it"*.

**The picture is in this folder now**: `site-reference/owner-reference-2026-11-30.jpg`.
It lived only in a session transcript until today. Look at it before any
change to the home page's look. Beside it are frames of what was built from
it (`built-*.jpg`).

## Why the site kept being redone

Eighteen owner verdicts on saekhi.com in a month (`dec-site-*` in
`docs/memory/graph.json`). The pattern: each version was built before the
look was agreed, then turned down. The 30 Nov reference was the first time
the owner pointed at a picture and said *this*, and the site drifted from it
within a day (blocks tumbled in the grass, labels, a big cube under build,
grey card sections). This version goes back to the picture and holds to it.

## What the reference is

A photographic render, probably AI-made (the brand in it, "nubo", is not a
real company): a cloud of sugar cubes floating over a sunlit hill.

| Part | In the picture |
|---|---|
| Sky | Deep cerulean at the top, softening to pale cyan near the horizon, gold where the sun is |
| Sun | Low at the left edge, half behind the hill's rim |
| The one object | A cumulus made of sugar cubes, widest in the middle, a lumpy domed top, a stepped underside, lit warm from the front-left, its shadow on the grass |
| Ground | One smooth hill, short grass, white daisies, the ones in front soft |
| Type | Small, white, a plain sans; brand top-left with a two-line line under it; link columns top-right with bold heads |
| Mood | Calm, sunny, a lot of empty sky. Nothing else in frame |

## Other sites it was checked against

| Site | What it gave | Source |
|---|---|---|
| ATMOS (Awwwards case study) | One camera on a path through a sky on scroll; the sky a sphere that follows the camera | [awwwards.com/case-study-atmos.html](https://www.awwwards.com/case-study-atmos.html) |
| Daylight Computer (basement.studio) | Light and shadow that follow the rhythm of a day; calm, slow, a soothing palette | [basement.studio/showcase/daylight](https://basement.studio/showcase/daylight) |
| Lusion, 14islands | One shared WebGL canvas fixed behind the whole page, the scene placed against the scroll | [WebGL-Scroll-Sync](https://github.com/lusionltd/WebGL-Scroll-Sync), [14islands](https://14islands.com/blog/progressive-enhancement-with-webgl-and-react) |
| glacéau smartwater, *look up* | Scroll up into the sky | [awwwards.com](https://www.awwwards.com/sites/glaceau-smartwater-look-up) |

These were read as descriptions (search results and case studies), not
opened and measured.

## The design

**One world, top to bottom.** One canvas fixed behind the whole page. The
page opens on the reference (the words top-left, the cloud to the right); as
you scroll, the camera rises and looks 45 degrees up into the sky, and every
section sits on that sky; near the end it comes back down to the meadow, and
the footer is laid out the way the picture is. One WebGL context instead of
two; while only sky is in view the meadow is not drawn and nothing renders
until the scroll moves.

| Token | Value |
|---|---|
| Sky | Not chosen: `daylight.js` paints `--sky-*` from the same table the 3D sky uses, for the visitor's hour |
| Type on the sky | White, and white at 82% and 64% |
| Sugar (the one panel: the demo) | `#fffdf8` lit from the left to `#f2f1ed`; at night `#142840` |
| Ink (on sugar) | `#0e2440`, `#4b5b6d` |
| Sun (small lights: the logo's dot, link underlines, focus) | `#ffd27f`; a role changes it |
| Typeface | Instrument Sans (variable), one family. Headlines at 450, tracked tight; body at 400 |

Principles: one object (the cloud), one white block (the product); text
straight on the sky with hairlines, no card kit; no labels above headings;
one orchestrated motion (the camera rising into the sky), no fade-ups, no
tilting cards, no magnetic buttons.

**What changed in the scene**: the resting shape is the cloud again
(`cloudCells`, reshaped as a cumulus); the big cube under build, the blocks
tumbled in the grass, the bars of the week and the labels are gone; the sun
sits on the hill's rim all day; the sky reaches deep blue sooner and the haze
is pale cyan with gold near the sun; the cubes are lit more from the front.

**What changed in the page**: the 290vh pinned story is gone (the hero is one
screen); every section is on the sky; the footer is the picture's layout. The
content is the minimal set from earlier the same day (hero, Try it, what
Saekhi does, four promises, seven questions, close, footer).

**A call made without asking, that the owner can overrule**: the 30 Nov idea
of the blocks flying into the bars of the week and building a big cube is
not on the page. The reference has neither, and the owner asked for the
reference. It lives in git history (`9a89ca1` and before) if wanted back.

## Checked, and not

Checked in a built preview (software WebGL): 1440 x 900 and 390 x 844, at
dawn, mid-morning and night, every section; the demo sorts 4 of 5 and keeps
1 aside; Reduce Motion keeps the camera still and fades the sky in; keyboard
focus shows at every stop; no sideways scroll at 360; every anchor resolves;
the join sheet opens with the email focused; no console errors; the build and
the 37 worker tests pass.

Not checked: motion at a real frame rate, and real phones (no GPU here).
The other pages (`/guide`, `/work`, `/privacy`, `/contact`) still wear the
older look; the footer links to them.

# ADR-0095: The landscape is painted in the hour's light, and its clouds are what is due

- **Status:** Accepted — **built 26 Sep 2026**: the light and the clouds in the
  core and on both boundaries, the painter rewritten, the home-screen widget
  drawing the landscape, and five camera frames of one day
- **Date:** 2026-09-26
- **Deciders:** the owner (*"make the landscape rich and maybe we can use or
  have anime style sceneries"*), with Claude
- **Supersedes, in part:** [ADR-0094](0094-today-is-a-landscape-the-core-composes.md)
  §4 (*drawn in ink*) and its *Full colour, anime-style* row, which it
  declined. Everything else in ADR-0094 stands: what each fact is, what the
  scene refuses, and that the core composes it
- **Narrows, for this one picture:** [ADR-0053](0053-one-voice-per-screen-and-colour-that-only-means-heat.md)
  (colour means a temperature and nothing else)

## Context

ADR-0094 drew Today's landscape in ink, the only colour its foliage. It
considered a full-colour anime background and turned it down, because ADR-0053
says colour means a learning temperature and nothing else, and a painted sky
would be a second colour system on the screen.

The owner saw the ink landscape and asked for the other one: rich, in the
manner of an anime background. That is the owner's call to make, and they
made it. So the question this ADR answers is not *whether* to paint in colour
but **how to paint in colour without the colour lying**.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Keep ink (ADR-0094 §4) | Inside every rule as written | Not what the owner asked for, twice |
| Anime colours chosen for mood: a fixed golden-hour sky, always | The prettiest single frame | A sky that is always sunset is decoration; and a second colour system with no meaning next to the one that has meaning |
| A random or daily sky | Variety | Pretty and false: the first thing on the screen would change for no reason |
| **Paint the stage in the hour's own light, and keep every fact's colour a temperature** (chosen) | The colour is true - it is the reader's clock - so the picture can be as rich as the owner wants without any colour claiming something about them | More to draw; a sky at noon on a dark-theme phone is bright |
| Use the real sky: location and weather | Most "alive" | Needs where the phone is, which 11x never asks (AGENTS.md rule 4), and a network call for weather |

## Decision

### 1. Two kinds of thing in the picture, kept apart

- **The stage** - sky, far ranges, the lake, the hills, the grass. It claims
  nothing about the reader, and its colour is **the hour on their own clock**.
- **The facts** - mountains (paths), trees (concepts), mist (what is
  slipping), lanterns (today's work), the moon (recall), and now **clouds**.
  Every one is a fact the log proves, and **the only colour a fact carries is a
  temperature**: a tree's crown is its concept's temperature, at every hour.

The stage keeps to cool, low-chroma tones - slate and indigo hills, never
green - so that amber, teal, rust and plum trees are the brightest things on
the land. Trees are told apart by **shape** as well as colour (seed, sapling,
two tiers, three tiers, bare), so the picture keeps I-35 without its colours.

### 2. The light is the reader's clock and the time of year, never their place

`scene::light_at(now, utc_offset)` works the sun's height out from the local
hour and the date (the Almanac's low-precision solar position) at a latitude
chosen once for everybody, **30°N** - between Delhi and Tokyo, and nobody's
home. So June evenings are long and December dark comes early, and the app
still never knows where anyone is. The core names the phase (`night`, `dawn`,
`golden`, `day`, `dusk`) and the surface blends its colours by the sun's
height, so the sky moves through the day without jumping at a phase's edge.

### 3. Clouds are what is due

A cloud per five cards due, rounded up, at most six - the same count the
review button carries, because it is the same question. **None is a clear
sky**, and a clear sky is the picture a finished review leaves: the one
honest moment of reward in the scene, and it is not a reward, it is a fact.
Mist stays what it was (the slipping share of what was learned); clouds are
the day's work waiting, mist is memory fading.

### 4. What moves, and only on a phone

On a phone the clouds drift, the season's specks fall, the lanterns breathe
and the lake glints, at no more than 25 frames a second, in their own layers
so the sky and the land are cached pictures. Nothing that moves is a fact
changing. **Under Reduce Motion, in every test and in the camera it is still**,
because motion is allowed only where the app installs `Ambient(on: true)`, at
its root; a test that pumps a screen on its own gets a still picture.

### 5. The painting goes up behind the status bar

The sky is painted over the whole hero, behind the clock and the date; the
land stands below the date as before. The date and the path's name are the
sky's light, over a shade at the very top; the status bar's icons are light
over the painting (an `AnnotatedRegion` on the hero), and the shell's ground
under the status bar waits until the painting has scrolled away (I-67).

### 6. The widget paints it too, as a still that claims only what keeps

The home-screen widget (ADR-0078) now paints the landscape once there is a
path: noon on a light home screen and night on a dark one, because a picture
the launcher keeps cannot know the hour it is looked at, and **without today's
lanterns or the due clouds**, which would be false by tomorrow
(`SceneView.still`). Before a path it is still the sky of stars.

## Consequences

**Easy:** Today opens on a picture in the hour it is opened in - dawn before
an early session, a lit valley at night - whose mountains, trees, mist, moon,
lanterns and clouds are still the reader's own study, and whose sky clears when
they have done what is due.

**Hard:**

- ADR-0053's rule now has one stated exception, and it is exactly the stage of
  this one picture. Anything else that wants colour for mood must argue its
  own ADR.
- A bright noon sky on a dark-theme phone. The page below stays dark; the hero
  is a window, not a theme.
- The extension's popup still draws the sky of stars, not the scene.
- The goldens hold one hour each; the `hours` frame is the only one that shows
  the day turning.

**Forecloses:** a sky coloured for mood, a random sky, and any use of where
the phone is to paint it.

## Revisit when

- The owner has seen the painted landscape on a phone at two different hours.
- Anyone asks for real weather or the real sun: that needs location, which
  needs its own consent op and its own ADR.
- A reader with many paths finds the land crowded under the lake line.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

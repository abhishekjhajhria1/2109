# ADR-0094: Today is a landscape the core composes from what you do

- **Status:** Accepted — **built 26 Sep 2026** through the core, both
  boundaries and Today, photographed in both themes, and run on the emulator
  against the real core. **§4 (drawn in ink) superseded by
  [ADR-0095](0095-the-landscape-is-painted-in-the-hours-light.md)** the same
  day: the owner asked for the anime background this ADR declined. **The
  extension's popup draws it since 29 Sep 2026** (`extension/src/lib/scene.js`,
  a port of the phone's painter held to it by `extension/test/scene.cjs`)
- **Date:** 2026-09-26
- **Deciders:** the owner (*"make it look like a scenery - pre-store elements
  to make scenery, and let the Rust core make scenery each time as per the
  user's productivity and the tasks the user does or studies"*), with Claude
- **Builds on:** [ADR-0092](0092-a-moon-that-is-what-you-could-recall-and-the-season-in-the-date.md)
  (the moon and the season), [ADR-0058](0058-the-sky-is-the-path.md) (the sky
  is the path), [ADR-0053](0053-one-voice-per-screen-and-colour-that-only-means-heat.md)
  (colour only means heat), [ADR-0054](0054-the-instrument-pass.md) (the
  census on its horizon), [ADR-0087](0087-ink-paper-and-the-seal.md) (ink and
  paper)
- **Supersedes, on Today only:** ADR-0058's stars and ADR-0054's census ruler
  in the hero. The sky of stars stays everywhere else (You, the end of a
  review, the home-screen widget), and the ruler returns whenever there is no
  landscape to draw

## Context

The owner asked for the top of Today to become scenery: a stored library of
elements, and the core composing a scene from them each time, from the
reader's productivity and what they do and study. The same afternoon ADR-0092
had put a moon in the sky; this is the land under it.

A landscape that grows with *productivity* is the easiest thing in this
product to get wrong. The obvious version - a garden that grows with minutes
studied and wilts on a missed day - is Forest's mechanic and a streak in
costume, and this product refuses streaks on record. So the question was not
what to draw but **what each thing drawn is allowed to mean**.

## Options considered

| Option | Pro | Con |
|---|---|---|
| A garden that grows with time spent and wilts on missed days | Familiar, motivating on day one | A streak wearing a different hat: it punishes absence, and it grows for effort rather than for anything learned |
| Unlockable elements (a temple at 100 cards) | Collectable | A badge system; claims nothing about what is known |
| Scenery with no meaning, changing daily | Pretty | Decoration in the one place every mark is data - the first mark on the screen that lies |
| **Every element a fact from the log; the core composes, the surface draws** (chosen) | The picture is true, every surface draws the same one, and it moves only when something real moved | A key is needed; the forest is only as full as what is known |
| Full colour, anime-style | Closest to the reference | Colour means temperature and nothing else (ADR-0053); a painted sky would be the second colour system on the screen |
| **Ink-wash, the only colour the foliage** (chosen) | Within every settled rule, and it reads as a forest in autumn tones because learning is those tones | Quieter than a painted anime sky |

## Decision

### 1. What each element is

| Element | Is | Moves when |
|---|---|---|
| A mountain | A path the reader follows (up to three). Height is the path's size; ink is how much of it they could recall now | They study it, or it fades |
| A tree | A concept on those paths, **at its temperature**: a seed (unlit), a sapling (seen), a young conifer (encoded), a grown conifer (mastered), a bare tree shedding leaves (cooling) | Its temperature changes |
| Mist | What they learned and is slipping, over what they learned. Seen is on neither side (I-61) | Reviews clear it; forgetting brings it |
| A lantern | Work done today, local time: one per five cards, one per note written, one per page saved; at most five | They work today |
| Snow, petals, leaves, fireflies | The season, from the solar term (ADR-0092) | The calendar turns |
| The moon | What they could recall now (ADR-0092) | They study, or it fades |

**A tree stands where its star stood.** Its across and into are the sky's own
two hashes (FNV-1a, salts 3 and 11), ported to Rust byte for byte and pinned
against the app's function, so nothing moves when a concept grows.

### 2. What it refuses

Nothing is earned, unlocked or kept. A tree grows for being *known*, never for
time spent, and nothing dies: a slipping concept sheds leaves because memory
does, and one review brings them back. **Only lit lanterns exist** - no row of
dark ones waiting to be filled, because that is a quota - and a new day starts
with none, which is what a new day is.

### 3. The core composes, the surface draws

`brain_scene(now, utc_offset)` answers the whole scene: peaks, trees (farthest
first, touched ones never dropped by the cap of 120), mist, lanterns and
today's work, and the season. `scene::compose` is pure over its inputs, so a
fixture with no log can be given the same scene the core would give it. The
app's `design/scene.dart` is the element library - three mountain outlines,
five tree stages, the stone lantern, mist, the season's marks - and decides
nothing about what appears. The extension can draw the same answer.

### 4. Drawn in ink

Mountains are washes that fade into paper at their feet; hills a brush line
with a little tone under it; mist the paper showing through. The only colour
is foliage, which is the temperature. At night the land is dark against a
faintly lit horizon. The moon is left unpainted in the wash, as an ink painter
leaves it, so a range under it never clips the share it shows.

### 5. The ruler steps aside

A tick per concept at its temperature and a tree per concept at its
temperature are two pictures of one count. On Today the forest is the census
now; the legend under it keeps every number and gains the lanterns' key
(`04 TODAY`), and the landscape's spoken line says the census the ruler used
to. With no scene the ruler is still the horizon.

## Consequences

**Easy:** the first screen is a picture of the reader's own study that changes
only when they do - a forest that fills as they learn, mist that lifts when
they review, lanterns for the day's work.

**Hard:**

- **Today's hero no longer matches the home-screen widget**, which still
  paints the sky (ADR-0078). The widget should paint the scene, as a still.
- The extension's popup draws neither the moon nor the scene yet.
- The ruler's rise after a review - the one animation Today had - is gone with
  the ruler on Today; the moon's wax now carries that moment. Trees do not yet
  animate when they change stage.
- A reader following many large paths has a crowded hillside. The cap keeps
  touched concepts, so what they know is never dropped.

**What it forecloses:** anything in the scene that is earned, unlocked, kept or
lost for absence; colour that is not a temperature.

## Revisit when

- The owner has seen it on a phone.
- The widget and the popup draw the scene, and the three are compared.
- A trees-growing moment (ADR-0087's bloom) is built - then a stage change
  should grow in place, the way the ticks used to rise.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*

# ADR-0058: The sky is the path, the headline is the finding, and choices are words

- **Status:** Accepted — built 12 Sep 2026. The Atlas's lens readout superseded by ADR-0207 (9 Dec 2026): the two lenses are a choice of pills under the room's head
- **Date:** 2026-09-12
- **Deciders:** the user — "make this app super awesome… the best UI, the best
  functioning app" — acting on the design review published the same day, which
  ranked ten findings from the camera and from the app running on an emulator
- **Builds on:** [ADR-0054](0054-the-instrument-pass.md),
  [ADR-0053](0053-one-voice-per-screen-and-colour-that-only-means-heat.md),
  [ADR-0042](0042-the-review-card-is-centred-and-the-maths-is-set.md)

## Context

The instrument pass made the app consistent. Running it on a phone showed where
it was still weak, and almost none of it was visible to a test or to the
camera, whose fixture is a reader a week in and whose shots are unscrolled:

- **For a reader's first week the sky was dust.** Today's hero and You's
  portrait drew only concepts the reader had touched — one star, on the screen
  with the most expensive space in the product.
- **The headline was a card count** on most days, set in the display face
  directly above a button that already carried the same number.
- **You was a settings page** with a portrait on top: six filled segmented
  pills with shadows, the heaviest objects in the app.
- **The Atlas opened on the whole world** until two concepts were lit — an
  unlabelled grey shape with one dot — behind a white filled "Stars" pill.
- Smaller ones: text scrolled under the status bar; a star landed on the date;
  every *Next* row said "Unlit"; three physics topics sat under a GMAT queue on
  every working day; each review question started at a different height.

## Decision

### 1. The sky draws the path

`CoreView.sky` is every concept on the followed paths — touched ones at the
core's temperature, the rest unlit — joined from the content the phone already
holds, exactly as the Atlas has always drawn the untouched remainder of a
syllabus. Today's hero, You's portrait and the end of a review all draw it.
Day one now shows the territory about to be walked, and every ring that fills
is a review that happened. Touched concepts come first, so a painter's cap can
never drop one the reader has been to.

### 2. The headline is the most specific true thing

`Session::lead` replaces the queue-first headline with an order:

1. **Something slipping, by name** — the most faded first. What is about to be
   lost leads, always.
2. **The gateway** — the next concept on the plan when at least
   `GATEWAY_OPENS` (five, the same threshold every row uses for "opens N")
   stand on it: *"Integers next: 38 concepts stand on it."* The sentence only a
   prerequisite graph can say.
3. **The queue, or what is waiting unread**, as before.

The kind travels as `headline_kind` on `brain_today`, so the review capsule
states the count exactly once — on the headline when the headline is the
queue, on the capsule otherwise — without any surface parsing a sentence. The
browser extension composes its own line from the counts and is unaffected.

### 3. Choices are words

`Segmented` is type on the ground: the chosen word in ink with a 2pt rule under
it, the rest in soft ink, one hairline under the row. The weekday chips are
rings — an ink ring chosen, a hairline not. Nothing on You is filled any more.

### 4. The Atlas opens on the path

Too early for a lit neighbourhood, the map frames the followed syllabus rather
than the world. The lens switch is a readout — `TERRAIN · STARS`, the one in
front in ink — rather than a filled pill naming the lens you are not in.

### 5. The smaller five

- A **solid scroll-edge band under the status bar**, drawn by the shell on
  every destination; the first, translucent version still let a control show
  behind the clock, and was replaced after checking on the device.
- **The sky starts below the date** — solid ground behind the eyebrow line.
- **Unlit goes unsaid on *Next***, where it is the default; a row leads with
  what it opens and which path wants it.
- **Curiosity is one quiet row on a working day** and the full three on a rest
  day, when wandering is the point.
- **Every review question starts on the same line**, a sixth of the way down,
  and the answer grows into the space below — replacing ADR-0042's centring,
  which fixed the empty half-screen but made the eye hunt for each new card.

### 6. The machinery

- `extension/test/palette.cjs` holds `popup.css` and `content.js` to the app's
  `tokens.dart`, 40 colours, and fails when they disagree. The palette drifted
  for a day on 11 Sep with nothing to say so.
- `.github/workflows/check.yml` runs the Rust tests, clippy, rustfmt, the Flutter
  analyzer and tests, and the extension's wiring and palette checks on every
  push — the carry-over doc's single biggest process gap. Goldens stay local:
  they are rendered on Windows, and font rasterisation differs on Linux.

## Consequences

- Every screen now reads differently for a new reader, which is the reader the
  camera never photographed. The Today golden draws the path because the
  camera now hands it the shipped territory.
- A slipping concept is now named in the display face — the one place the
  product raises its voice, spent on what is about to be lost.
- The review card no longer centres; ADR-0042's reasoning about the empty
  half-screen is kept, its conclusion replaced.

## What was considered and rejected

**A daily "streak of reviews" or a progress ring in the hero** to fill the empty
sky. Refused permanently (the product's refusals). The honest thing to fill it
with was already on the phone: the path itself.

**Dimming the star under the date instead of moving the sky's edge.** Tried; a
translucent band turned the star into a smudge on the letters, which is worse
than either.

**Leading with the fade line's sentence** when an exam date exists. It is
already said, in full, by the fade line a hand's width below; the headline
would have repeated it.

## Revisit condition

When a real reader's first week shows the path-sky reading as a wall of rings
rather than as territory — at which point the rings should thin by district
rather than disappear.

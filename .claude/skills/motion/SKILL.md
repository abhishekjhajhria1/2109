---
name: motion
description: The animation and gesture system for Constellation — one curve for system-driven change, springs for anything a finger is touching, the full duration table, what may animate and what may never, staggering, Reduce Motion, and which Flutter mechanism (implicit / AnimationController / SpringSimulation) is right for each. Use whenever you add or change any animation, transition, gesture, scroll behaviour, sheet, drag, parallax, stagger or blur, and whenever a request asks for something to feel smoother, more fluid, more alive or more premium. Read it BEFORE writing animation code — retrofitting the curve, the interrupt path and the reduced-motion branch costs more than doing it once.
---

# Motion

Two mechanisms, and the choice between them is not taste — it is a question
about what actually happened.

| What happened | Mechanism |
|---|---|
| **A finger is on it.** A drag, a sheet being pulled, a swipe. | **Spring.** Velocity is real and must be inherited. |
| **The system changed state.** A destination cross-fade, a feature arriving, a census re-flex, a reveal. | **The curve.** There was no velocity, so a spring would invent physics that did not happen. |

Getting this backwards is the most common motion defect in this codebase's
history: a tap-driven change that overshoots reads as sloppy, and a drag that
runs on a fixed duration reads as broken.

## The curve

```
cubic-bezier(.32, .72, 0, 1)
```

**One curve. A second curve is a second voice, and the eye hears both.** It
leaves fast and arrives slowly, which is what makes an interruption feel caught
rather than cancelled.

In Flutter: `const ease = Cubic(.32, .72, 0, 1);` — define it once in
`design/motion.dart` and let nothing else name a curve. Not `Curves.easeInOut`,
not `Curves.fastOutSlowIn`.

## The springs

Only two, and both are for things being dragged.

| Use | Damping | Response |
|---|---|---|
| Move / reposition / snap back | 1.0 | 0.4 |
| Sheet, drawer, anything thrown | 0.8 | 0.3 |

Damping 1.0 is critically damped — it arrives and stops. Use 0.8 **only** where
momentum is being expressed. Overshoot on something the user placed rather than
threw is noise.

## The table

Every duration in the app. If a moment is not on this list, it does not animate.

| Moment | Duration | Reduced |
|---|---|---|
| Row press — surface fills on tap-down | **0 in / 120 out** | unchanged |
| Reveal an answer — grade row 40ms behind the words | 180 | cross-fade |
| Grade a card — out −100%, in +40%, no fade | 220 | cross-fade |
| Switch destination — **cross-fade only** | 140 | unchanged |
| A feature arrives — rises 6pt, once ever; whisper 80ms later | 340 | appears |
| Whisper dismissed — height collapses, content rises to meet it | 200 | removed |
| Push a sheet — page behind to 0.92, interruptible | 300–400 | cross-fade |
| Push a room — slides in from the trailing edge, leaves the same way; an edge swipe tracks the finger (ADR-0139) | 340 | 140 cross-fade |
| Step along a concept trail — fade-through, 16pt along the travel; the sheet grows to full height once, on the first step (ADR-0088) | 300 (out 100) | fade, no travel |
| Map style change — staggered 0.4ms/star by distance | 520 | 140 cross-fade |
| Census changes — flex-grow | 320 | snaps |
| Session close — moved stars ignite 90ms apart | ~700 | all lit at once |
| Voice hold begins — haptic on the fill, not touch-down | 160 | colour snaps |
| Voice concept matches — row in from 8pt, pip 0.4×→1× | 240 | appears |
| Toast — rises 10pt, holds 2.4s | 160 | appears |

**Destinations cross-fade because they are peers.** A slide between siblings
implies one is inside the other, and the four destinations are not nested.

## What may never animate

- **A number that is a claim about the person.** A count may cross-fade; it may
  never count up. A rolling odometer turns a fact into a slot machine.
- **The sky's colours or radii during a style change.** Only position may move —
  that is what makes it read as the same sky rearranging rather than a different
  sky. Threads hide on frame one and redraw on the last, never tweened.
- **Anything on a rest day.** The screen that says nothing is due is
  deliberately still.
- **A feature arriving, haptically.** It animates; it does not buzz. The person
  did not do it.

## Staggering

Stagger by **spatial distance from the origin of the change**, never by index in
a list. Index order is an implementation detail; distance is what the eye
expects.

- Map style change: **0.4ms per point** of travel distance.
- Session close: stars ignite **90ms apart**, in the order they were reviewed.
- Never stagger more than ~12 items. Beyond that the last one arrives after the
  user has moved on, and the whole thing reads as slow rather than orchestrated.

## Reduce Motion

**Keep the state change, drop the travel.** Never "make it faster".

```dart
final reduced = MediaQuery.disableAnimationsOf(context);
```

- Slides and springs → cross-fade, or appear.
- Overshoot and parallax → gone entirely.
- The sky → renders as static Constellation. No drift, no stream.
- Opacity and colour changes that carry meaning → **kept**. They are
  information, not travel.

If an interaction has nothing left once the travel is gone, the travel was the
whole thing and it should not ship.

Also honour **Low Power Mode** for the sky specifically — the stream stops and
falls back to static, because a 30fps ambient loop on a dying battery is a
choice the app should not make for someone.

## Which Flutter mechanism

| Situation | Use | Why |
|---|---|---|
| A value changes and nothing is touching it | `AnimatedFoo` / `TweenAnimationBuilder` with `ease` | Cheapest, and it already animates from the current value |
| A sequence, a stagger, or anything with two phases | `AnimationController` + `Interval` | You need the timeline |
| **Anything a finger is on** | `AnimationController.animateWith(SpringSimulation(...))` | The only one that takes a velocity |
| A continuous ambient loop (the sky) | `Ticker` + `CustomPainter` | No widget rebuild per frame |

**Never `AnimatedContainer` for a gesture.** It has no concept of velocity and
restarts from wherever it is, which is exactly the jump described in
`apple-feel` §3.

### The interrupt path, written out

```dart
void onDragEnd(DragEndDetails d) {
  final v = d.velocity.pixelsPerSecond.dy;
  final remaining = (target - controller.value).abs() * extent;
  final normalised = remaining == 0 ? 0.0 : v / remaining;
  controller.animateWith(SpringSimulation(
    const SpringDescription(mass: 1, stiffness: 0, damping: 0), // see note
    controller.value,          // ← the presentation value, always
    target,
    normalised,
  ));
}
```

Build the `SpringDescription` from damping ratio and response with
`SpringDescription.withDampingRatio(mass: 1, stiffness: k, ratio: 1.0)` rather
than hand-tuning stiffness, so the two specs in the table above stay readable.

## Performance

- One `Ticker` for the sky, not one per star.
- `RepaintBoundary` around anything animating independently of its neighbours.
- The sky runs at **30fps, not 60** — it is ambient drift, and doubling the
  frame rate doubles the cost for motion nobody is looking directly at.
- **Off-screen, it stops entirely.** Check with `VisibilityDetector` or a scroll
  offset, not with a timer.
- Cache `Paint` objects in a `CustomPainter`. Allocating per frame is the most
  common cause of jank in this kind of drawing.
- Budget is 8.3ms per frame at 120Hz. Measure with DevTools before optimising —
  nothing here is performance-critical until it is measured to be.

## Before you call it done

1. Grab it halfway and drag backwards. A jump means you animated from the target.
2. Flick it hard near a boundary. Snapping backwards means you snapped to
   nearest instead of projecting momentum (`apple-feel` §5).
3. Turn on Reduce Motion. Is every state change still legible?
4. Watch it at 200% text scale. Did a fixed height clip?
5. Do it a hundred times. Delight that does not decay into efficiency becomes
   friction, and a daily-use app is judged at repetition 100, not 1.

## Where the rest lives

- `apple-feel` — interruptibility, velocity handoff, momentum projection,
  rubber-banding, gesture mechanics.
- `glass-and-depth` — materialising blur on enter and exit.
- `taste` — whether the animation should exist.
- `WHAT-WE-ARE-BUILDING.md` Part 10 — the same table, plus haptics and every
  measurement.

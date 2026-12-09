---
name: apple-feel
description: Make Constellation feel native rather than webby — fluid-interface principles from Apple's WWDC design talks, made concrete: respond on touch-down, track 1:1, make every animation interruptible, hand the gesture's velocity to the spring, project momentum before snapping, rubber-band at boundaries, and fire motion/sound/haptics on the same frame. Use when adding navigation, sheets, scrolling, drags, transitions or any gesture, when a screen feels like a website in a phone, and whenever asked to make something feel more polished, more native, more iOS, or more Apple. Pair with `motion` for this project's duration table and `taste` for whether the polish is earning its place.
---

# Feeling native

A build gives itself away in the first three seconds, and almost never through
its colours. It gives itself away because **a finger moved and nothing moved
with it.**

The source material here is Apple's *Designing Fluid Interfaces* (WWDC18) and
*Designing Audio-Haptic Experiences*, plus the community distillation of them
that has become the reference implementation. Everything below is that, made
specific to this codebase.

## The one sentence

> An interface feels alive when motion **starts from the current on-screen
> value**, **inherits the user's velocity**, **projects momentum forward**, and
> **can be grabbed and reversed at any instant.**

Springs give you all four for free. Duration-based tweens give you none of them.
That is the whole reason springs exist in this file at all.

---

## 1. Respond on touch-down, never on release

The highlight goes on at `onPointerDown`. Not on tap-up, not after a 100ms
"is it a scroll?" delay, not after an await.

Audit every source of latency: debounces, artificial timers, waiting for a
transition to finish before accepting the next input, and gesture disambiguation
delays. **Double-tap detection unavoidably delays every single tap** — do not
add one unless the feature cannot exist without it.

In this app: `.row:active` fills immediately, `0ms in / 120ms out`. The
asymmetry is deliberate — instant acknowledgement, unhurried release.

## 2. Track 1:1, and respect where they grabbed

Content stays glued to the finger. If a sheet is grabbed 200pt from its top, it
stays 200pt from the finger for the whole drag — you do not re-centre it.

Keep a short history of recent pointer positions with timestamps. You need it
for velocity in §4, and reading `delta` from the last frame alone is too noisy
to hand to a spring.

## 3. Interruptibility is the principle, not a feature

**Every animation must be grabbable mid-flight.** Nothing in this app is allowed
to lock out input while it plays.

Two rules make it work, and both are easy to get wrong:

- **Animate from the presentation value, not the target value.** On interrupt,
  read what is actually on screen right now. Animating from the target is what
  produces the jump that reads as a bug.
- **Blend velocity on reversal.** Replacing one animation with another at a
  direction change creates a velocity discontinuity — the "brick wall". A spring
  that carries velocity through a re-target does not have one.

Decompose 2D motion into **independent X and Y springs**. A single 2D spring
cannot be reversed on one axis only.

In Flutter: `AnimationController` driven by a `SpringSimulation`, and on
interrupt `controller.value` is already the presentation value —
`controller.animateWith(SpringSimulation(spec, controller.value, target,
velocity))`. Never `AnimatedContainer` for anything a finger touches; it has no
concept of velocity and restarts from wherever it happens to be.

## 4. Velocity handoff — the seam nobody should see

When the finger lifts, the animation continues **at exactly the release
velocity**. Anything else is a visible seam.

```
relativeVelocity = gestureVelocity / (target − current)
```

Pass that as the spring's initial velocity. Flutter's `DragEndDetails` gives you
`velocity.pixelsPerSecond`; divide by the remaining distance before handing it
over, because a spring's velocity is in units of *fraction of the journey per
second*, not pixels.

## 5. Project momentum before you snap

Do **not** snap to whichever boundary is nearest the release point. Project
where the flick was going, then snap to the target nearest *that*.

```
projected = current + (velocity / 1000) * d / (1 − d)      // d ≈ 0.998
```

Use the exponential-decay form above, not the textbook `v² / (2·decel)`. Lower
`d` (0.99) reads snappier; 0.998 matches system scrolling.

**Decide commit-versus-return from the velocity sign, not from position.** A
sheet dragged only 20% down but flicked hard should dismiss. A sheet dragged 80%
down and released dead-still should return if the flick was upward.

## 6. Rubber-band at boundaries, never hard-stop

```
rubberband(overshoot, dimension, c = 0.55)
  = (overshoot * dimension * c) / (dimension + c * |overshoot|)
```

Progressive resistance. A hard stop tells the user the app crashed; resistance
tells them they have reached the end. Flutter's `BouncingScrollPhysics` already
does this for scrolling (ADR-0024, and it is on every platform here) — you need
the formula for anything you drive by hand.

## 7. Spring parameters, in the two flavours this app uses

Think in **damping ratio** and **response**, not in stiffness and mass.

| Interaction | Damping | Response |
|---|---|---|
| Move / reposition | 1.0 | 0.4 |
| Rotation | 0.8 | 0.4 |
| Drawer / sheet | 0.8 | 0.3 |

Default to **damping 1.0** (critically damped, no overshoot) for ordinary UI.
Use **~0.8** only where momentum is being expressed — a flick, a throw, a sheet
that was thrown rather than placed. Overshoot on a tap-driven change reads as
sloppy, not lively.

### How this squares with the project's "one curve" rule

`WHAT-WE-ARE-BUILDING.md` Part 10 says: one curve,
`cubic-bezier(.32,.72,0,1)`, and springs appear in exactly one place —
something being physically dragged. **That rule stands. Here is the line:**

- **A finger is on it → spring.** Velocity is real, so the animation has to
  carry it.
- **The system is changing state → the curve.** A destination cross-fade, a
  feature arriving, a census bar re-flexing. There is no velocity to inherit, so
  a spring would be inventing physics that did not happen.

That is not a compromise between two philosophies. It is the same philosophy:
**motion should describe what actually occurred.**

## 8. Spatial consistency

- **Enter and exit along the same path.** A sheet that slides up dismisses
  down. A pane that came from the right leaves to the right.
- **Anchor to the source.** A concept sheet opened from a star scales from that
  star's position, not from the screen centre.
- **Mirror the easing on reversal** — inverse control points, so an undo looks
  like the action running backwards rather than a second, different animation.

## 9. Hint in the direction of travel

Intermediate frames should telegraph the outcome rather than blindly
interpolate. A row being swiped away should already be leaning out before it
leaves. This is what makes an interaction legible at 50% completion, which is
the only moment the user can still change their mind.

## 10. Gesture mechanics

- **Tap:** highlight on down, commit on up, ~10pt hysteresis, and **cancel by
  dragging away**. A tap the user changed their mind about must not fire.
- **Drag:** ~10pt threshold before committing to an axis, then 1:1 forever.
- **Recognise in parallel, cancel losers confidently.** Do not serialise gesture
  recognition behind a timer.
- **44×44pt minimum on everything**, reached with padding inside the gesture
  detector, never by drawing something bigger. A star draws at 2.6–4.8pt and
  hit-tests at 22pt radius, nearest wins.

## 11. Motion, sound and haptics fire on the same frame

Three rules:

1. **Causality** — trigger on the actual causal event, and match the feedback's
   character to the action's physicality.
2. **Harmony** — visual, audio and haptic must land on the *same frame*. Latency
   between them is worse than omitting one.
3. **Utility** — only where it earns its place. Reserve for commit, snap,
   success, error.

This project's haptic table is in `WHAT-WE-ARE-BUILDING.md` Part 10 and the rule
is stricter than Apple's: **on the state change, never on touch-down, never on
scroll, and never for something the person did not cause.** A feature arriving
gets no haptic. Since ADR-0197 there are six moments, one method each on `Feel`
(`done`, `refused`, `toggle`, `step`, `graded`, `finished`), each Android's own
kind, behind a Vibration switch; pick one of the six rather than calling
`HapticFeedback` - `test/haptics_test.dart` fails if anything else does.

## 12. Accessibility is three independent signals, not one

| Signal | What changes |
|---|---|
| `reduce motion` | Keep the state change, **drop the travel**. Never "make it faster". Drop overshoot and parallax entirely. |
| `reduce transparency` | Glass goes frosty or solid. Raise background opacity, drop blur. |
| `increase contrast` | Near-solid backgrounds, defined borders. |

Also avoid: full-viewport moving backgrounds, slow looping oscillations around
0.2 Hz, and abrupt brightness jumps. The sky's 90-second loop is deliberately
*slower* than that band and its amplitude is 18pt — it reads as drift rather
than pulsing.

**If an interaction has no meaning left once the travel is gone, the travel was
the whole thing and it should not ship.**

## 13. What gives a cross-platform build away

Ranked by how fast a person notices:

1. Nothing happens on touch-down.
2. An animation cannot be interrupted.
3. Scroll does not rubber-band, or rubber-bands with the wrong constant.
4. A sheet snaps to nearest instead of projecting the flick.
5. Back gesture is missing or does not track the finger.
6. Every corner is the same radius regardless of nesting.
7. Type does not respond to the system size setting.
8. Haptics on scroll, or on touch-down.

Numbers 1–4 are all the same defect wearing different clothes: **the animation
did not know a finger was involved.**

## Before you call it done

- Grab every animation halfway through and drag it backwards. Anything that
  jumps is animating from the target value.
- Flick something hard and release near a boundary. If it snaps backwards, you
  are snapping to nearest instead of projecting.
- Turn on Reduce Motion and confirm every state change is still legible.
- Turn on Reduce Transparency and confirm no text became unreadable.
- Set text to 200% and check nothing clips.

## Where the numbers live

- `WHAT-WE-ARE-BUILDING.md` Part 10 — the curve, the duration table, haptics,
  every measurement, the 44pt floor.
- `docs/prototypes/design-book.html` — the same, drawn and running.
- `taste` — whether a given piece of polish should exist at all.
- `motion` — this project's own table and the Flutter implementations.

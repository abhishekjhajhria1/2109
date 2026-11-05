/// One curve, two springs, and the whole duration table.
///
/// ## The choice, which is not taste
///
/// A finger on it gets a **spring**, because velocity is real and has to be
/// inherited. The system changing state gets **the curve**, because there was no
/// velocity and a spring would invent physics that did not happen. Getting this
/// backwards is the most common motion defect in this project's history: a
/// tap-driven change that overshoots reads as sloppy, and a drag on a fixed
/// duration reads as broken.
///
/// ## What may never animate
///
/// - **A number that is a claim about the person.** A count may cross-fade; it
///   may never count up. A rolling odometer turns a fact into a slot machine.
/// - **The sky's colours or radii during a style change.** Only position moves.
/// - **Anything on a rest day.** The screen that says nothing is due is still.
/// - **A feature arriving, haptically.** It animates; it does not buzz.
library;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// The curve. There is exactly one, and nothing else in this app may name a
/// curve — not `Curves.easeInOut`, not `Curves.fastOutSlowIn`.
///
/// A second curve is a second voice and the eye hears both. This one leaves fast
/// and arrives slowly, which is what makes an interruption feel *caught* rather
/// than cancelled.
const Cubic ease = Cubic(0.32, 0.72, 0, 1);

/// The duration table. **If a moment is not here, it does not animate.**
abstract final class D {
  /// A row fills instantly under the finger and releases over 120ms. The
  /// asymmetry is the point: acknowledgement must be immediate, and only the
  /// recovery is allowed to take time.
  static const Duration pressIn = Duration.zero;

  /// The release half of a row press.
  static const Duration pressOut = Duration(milliseconds: 120);

  /// How far a filled control - the capsule, the capture key - settles under
  /// a finger, on [pressIn] and [pressOut]. A row fills instead; a filled thing
  /// cannot fill further, so it gives a little. Dropped under Reduce Motion.
  static const double pressScale = 0.97;

  /// Revealing an answer. The grade row follows 40ms behind the words, so the
  /// eye reads before it is asked to judge.
  static const Duration reveal = Duration(milliseconds: 180);

  /// The lag of the grade row behind [reveal].
  static const Duration revealLag = Duration(milliseconds: 40);

  /// Grading a card: out to −100%, in from +40%, no fade.
  static const Duration grade = Duration(milliseconds: 220);

  /// Switching destination. **Cross-fade only** — the four destinations are
  /// peers, and a slide between siblings implies one is inside the other.
  static const Duration destination = Duration(milliseconds: 140);

  /// The bar's lens gliding to the destination just chosen (ADR-0154), on
  /// [ease]: a tap set it moving, no finger is on it. Dragged along the bar it
  /// follows the finger 1:1 and settles on this when let go. Travel - under
  /// Reduce Motion the lens is simply where it belongs.
  static const Duration lens = Duration(milliseconds: 320);

  /// A feature arriving. Rises 6pt, once ever.
  static const Duration arrive = Duration(milliseconds: 340);

  /// The whisper that follows an arrival.
  static const Duration whisperLag = Duration(milliseconds: 80);

  /// A whisper dismissed: the height collapses and the content rises to meet it.
  static const Duration whisperOut = Duration(milliseconds: 200);

  /// Pushing a sheet, with the page behind going to 0.92. Interruptible.
  static const Duration sheet = Duration(milliseconds: 340);

  /// A room slides in from the trailing edge, and back along the same path
  /// (ADR-0139). A sheet rises above; a room is inside. Reduce Motion
  /// cross-fades in [destination].
  static const Duration room = Duration(milliseconds: 340);

  /// How small the page behind a sheet goes: 0.92, on the sheet's own rise,
  /// so dragging the sheet brings the page back in step. Travel - dropped
  /// under Reduce Motion.
  static const double behind = 0.92;

  /// A step along a concept trail, whole: the page goes, the next comes, and a
  /// sheet growing to its full height on the first step takes the same time.
  ///
  /// **A fade-through, 16pt along the direction of travel** (ADR-0088): the old
  /// page is gone before the new one arrives, so two pages never overlap and
  /// the scroll can be put back while nothing is drawn. Deeper travels left,
  /// back travels right — the same path in both directions. Reduced: the fade
  /// is kept and the 16pt dropped.
  static const Duration trail = Duration(milliseconds: 300);

  /// The going half of [trail]. Short, because the reader has already chosen
  /// where they are going and is waiting on the page, not on the leaving.
  static const Duration trailOut = Duration(milliseconds: 100);

  /// A map style change, staggered by [stagger] per point of travel.
  static const Duration style = Duration(milliseconds: 520);

  /// The census re-flexing.
  static const Duration census = Duration(milliseconds: 320);

  /// The end of a session, as the stars that moved ignite.
  static const Duration sessionClose = Duration(milliseconds: 700);

  /// A voice hold beginning. The haptic fires on the fill, not on touch-down.
  static const Duration voiceHold = Duration(milliseconds: 160);

  /// A concept matching mid-sentence: the row comes in from 8pt and the pip
  /// scales 0.4x to 1x.
  static const Duration voiceMatch = Duration(milliseconds: 240);

  /// A toast rising 10pt.
  static const Duration toast = Duration(milliseconds: 160);

  /// How long a toast holds before it leaves.
  static const Duration toastHold = Duration(milliseconds: 2400);

  /// Stagger per logical point of distance from the origin of a change.
  ///
  /// **By spatial distance, never by index.** Index order is an implementation
  /// detail; distance is what the eye expects. Never stagger more than about
  /// twelve items — past that the last arrives after the reader has moved on and
  /// the whole thing reads as slow rather than orchestrated.
  static const double stagger = 0.4;

  /// The gap between two stars igniting at the end of a session.
  static const Duration ignite = Duration(milliseconds: 90);
}

/// The two springs. Both are for things a finger is on.
abstract final class Springs {
  /// Move, reposition, snap back. Critically damped — it arrives and stops.
  ///
  /// Overshoot on something the reader *placed* rather than threw is noise.
  static final SpringDescription move = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: _stiffnessFor(0.4),
    ratio: 1.0,
  );

  /// A sheet, a drawer, anything thrown. Under-damped, because momentum is
  /// being expressed rather than a position being set.
  static final SpringDescription thrown = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: _stiffnessFor(0.3),
    ratio: 0.8,
  );

  /// Response time in seconds becomes stiffness, so the table above stays
  /// readable as "damping 1.0, response 0.4" rather than as a tuned constant.
  static double _stiffnessFor(double response) {
    final double w = 2 * 3.141592653589793 / response;
    return w * w;
  }
}

/// Whether this reader has asked for less movement.
///
/// The rule is **keep the state change, drop the travel** — never "make it
/// faster". Slides and springs become a cross-fade or simply appear; overshoot
/// and parallax go entirely; opacity and colour changes that *carry meaning*
/// are kept, because they are information rather than travel.
///
/// If an interaction has nothing left once the travel is gone, the travel was
/// the whole thing and it should not ship.
bool reduced(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// A duration that collapses to zero under Reduce Motion.
///
/// For travel only. Never wrap a cross-fade in this: the fade is how the state
/// change stays legible once the movement is gone.
Duration travel(BuildContext context, Duration d) =>
    reduced(context) ? Duration.zero : d;

/// Hands a drag's velocity to a spring and lets it finish the movement.
///
/// The two things this gets right, and that hand-rolled versions get wrong:
/// it starts from `controller.value` — the **presentation** value, so grabbing
/// something mid-flight continues from where it visibly is rather than jumping —
/// and it normalises pixels per second into the controller's 0..1 space, so the
/// throw carries the speed the finger actually had.
void handOff(
  AnimationController controller, {
  required double target,
  required double pixelsPerSecond,
  required double extent,
  SpringDescription? spring,
}) {
  final double remaining = extent == 0 ? 0 : extent;
  final double normalised = remaining == 0 ? 0 : pixelsPerSecond / remaining;
  controller.animateWith(
    SpringSimulation(
      spring ?? Springs.thrown,
      controller.value,
      target,
      normalised,
    ),
  );
}

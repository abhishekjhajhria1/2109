/// The light the app sits in (ADR-0159): soft orbs of colour drifting slowly
/// behind one frosted surface, and everything on the frost.
///
/// The owner's words, 9 Nov 2026: *"moving orbs or spheres soft glowing in
/// different colours in background below a frost glass surface on which we
/// show something"*.
///
/// ## Why it costs almost nothing
///
/// - **The frost is painted, not sampled.** Each orb is a radial gradient
///   that is already soft, so a blur over them would change nothing a reader
///   can see and would cost a full-screen pass every frame. One translucent
///   fill over the orbs is the frost.
/// - **One painter, one layer.** The orbs repaint inside a
///   [RepaintBoundary]; the page above them is never repainted for them.
/// - **The display's own clock.** An [AnimationController] ticks on vsync, so
///   the drift runs at the phone's refresh rate - 60, 90 or 120 - never a
///   timer's 25 frames a second, which is what made the old landscape read as
///   broken (ADR-0158).
/// - **It stops** when a room or sheet covers it ([MovingLight.moving]),
///   when the reader turns Moving light off, and under Reduce Motion.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../shell/power.dart';
import '../shell/prefs.dart';
import 'motion.dart';
import 'skin.dart';
import 'tokens.dart';

/// How long one full turn of the drift takes. Long, so the movement is felt
/// rather than watched.
const Duration lightTurn = Duration(seconds: 64);

/// How much of each orb's colour is let through. Under half: enough to tint
/// the page, never enough to read as shapes behind the text.
const double lightStrength = 0.42;

/// Whether any light may move at all. True in the app; the test harness sets
/// it false (`test/flutter_test_config.dart`), because a drift that never
/// ends never lets `pumpAndSettle` settle - and a photograph of a moving
/// thing is a different photograph every time. `light_test.dart` turns it
/// back on to prove the drift starts and stops when it should.
bool lightMayMove = true;

/// The moving light, under [child].
class MovingLight extends StatefulWidget {
  const MovingLight({super.key, this.moving = true, this.seed = 0, this.child});

  /// False while something covers this light - a room, a sheet - so only the
  /// light the reader can see is moving.
  final bool moving;

  /// Which arrangement of the orbs: each room has its own, so moving from
  /// one to another reads as a different place under the same sky.
  final int seed;

  final Widget? child;

  @override
  State<MovingLight> createState() => _MovingLightState();
}

class _MovingLightState extends State<MovingLight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: lightTurn,
  );

  @override
  void initState() {
    super.initState();
    Power.saving.addListener(_settle);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _settle();
  }

  @override
  void didUpdateWidget(MovingLight old) {
    super.didUpdateWidget(old);
    if (old.moving != widget.moving) _settle();
  }

  /// Runs or holds the drift, from what may move: never under Reduce Motion,
  /// never with the switch off, never while covered, and never while the
  /// phone is saving battery (ADR-0162).
  void _settle() {
    if (!mounted) return;
    final bool run =
        lightMayMove &&
        widget.moving &&
        !Power.saving.value &&
        (SettingsHost.maybeOf(context)?.movingLight ?? false) &&
        !reduced(context);
    if (run && !_turn.isAnimating) {
      _turn.repeat();
    } else if (!run && _turn.isAnimating) {
      _turn.stop();
    }
  }

  @override
  void dispose() {
    Power.saving.removeListener(_settle);
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    // Calm and Paper have no light at all: one flat ground, nothing painted
    // per frame, nothing to animate (ADR-0161). Calm is the default.
    final bool lit = SettingsHost.maybeOf(context)?.backdrop.lit ?? false;
    final Widget light = lit
        ? RepaintBoundary(
            child: CustomPaint(
              painter: LightPainter(turn: _turn, palette: p, seed: widget.seed),
              child: const SizedBox.expand(),
            ),
          )
        : ColoredBox(color: p.ground, child: const SizedBox.expand());
    final Widget? child = widget.child;
    if (child == null) return light;
    return Stack(fit: StackFit.expand, children: <Widget>[light, child]);
  }
}

/// Paints the base, the orbs where the turn has carried them, and the frost.
///
/// Public so a still picture of the light (a widget, a test) can be painted
/// at a chosen moment of the turn.
class LightPainter extends CustomPainter {
  LightPainter({required this.turn, required this.palette, this.seed = 0})
    : super(repaint: turn);

  final Animation<double> turn;
  final Palette palette;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect all = Offset.zero & size;
    canvas.drawRect(all, Paint()..color = palette.base);
    final double w = size.width;
    final double t = turn.value * 2 * math.pi;
    final List<Color> orbs = palette.orbs;
    for (int i = 0; i < orbs.length; i++) {
      final _Orb orb = _orb(i, orbs.length, seed);
      // Whole frequencies, so a turn ends where it began and the loop has no
      // seam.
      final double dx = math.sin(t * orb.fx + orb.phase) * w * 0.22;
      final double dy = math.cos(t * orb.fy + orb.phase) * w * 0.18;
      final double grow = 1 + 0.12 * math.sin(t * orb.fy + orb.phase * 2);
      final Offset centre = Offset(orb.x * w + dx, orb.y * size.height + dy);
      final double radius = w * orb.size * grow;
      // Quiet on purpose (ADR-0161): the colour is a hint behind the page,
      // not a picture. The owner asked for the light "more minimal and
      // pleasing"; at full strength it competed with the words on it.
      final Color full = orbs[i];
      final Color c = full.withValues(alpha: full.a * lightStrength);
      canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              c,
              c.withValues(alpha: c.a * 0.45),
              c.withValues(alpha: 0),
            ],
            stops: const <double>[0, 0.45, 1],
          ).createShader(Rect.fromCircle(center: centre, radius: radius)),
      );
    }
    canvas.drawRect(all, Paint()..color = palette.frost);
  }

  @override
  bool shouldRepaint(LightPainter old) =>
      old.palette != palette || old.seed != seed || old.turn != turn;
}

/// Where one orb rests, how big it is and how it drifts.
class _Orb {
  const _Orb(this.x, this.y, this.size, this.fx, this.fy, this.phase);

  final double x;
  final double y;
  final double size;
  final double fx;
  final double fy;
  final double phase;
}

/// The arrangement: orbs down the screen, alternating sides, so colour
/// reaches every part of the page and no two sit on top of each other.
_Orb _orb(int i, int n, int seed) {
  final double side = (i + seed).isEven ? 0.08 : 0.92;
  final double y = (i + 0.5) / n;
  final double size = 0.62 + 0.08 * ((i * 7 + seed * 3) % 3);
  final double fx = 1.0 + ((i + seed) % 2);
  final double fy = 1.0 + ((i + seed + 1) % 2);
  final double phase = (i * 1.7 + seed * 0.9) % (2 * math.pi);
  return _Orb(side, y, size, fx, fy, phase);
}

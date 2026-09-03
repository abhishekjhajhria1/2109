/// Map: what you know, as a sky.
///
/// The signature screen — the metaphor of the whole product, full-bleed. The
/// sky fills the window and the glass navbar floats over it with the stars
/// passing underneath, which is the one job the app's blur is spent on.
///
/// **The sky is a picture and is never scaled** by the reader's type size; two
/// people at different sizes must read the same map. So the chrome scales and
/// the canvas does not. The chrome is deliberately spare: a title, and a control
/// for how the stars are arranged. A star's colour is decoded by tapping it —
/// which opens the concept behind it — and by the census, which carries the
/// words. No always-on legend competes with the sky for the screen.
///
/// The class is `MapScreen`, not `Map`, because `Map` is `dart:core`.
library;

import 'package:flutter/widgets.dart';

import '../core/view.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/sky.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/prefs.dart';
import '../sheets/concept.dart';

/// The third destination. Arrives at rung 4, once ten concepts are lit.
class MapScreen extends StatelessWidget {
  const MapScreen({super.key, required this.view});

  /// Everything the core currently says.
  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final SkyStyle style = SettingsHost.skyOf(context);
    final double top = MediaQuery.paddingOf(context).top;

    return Stack(
      fit: StackFit.expand,
      children: [
        // The whole window is the map, and the whole map is tappable. Nearest
        // star within 22pt wins; the header text above only shadows the handful
        // of stars directly behind it.
        Positioned.fill(
          child: SkyView(
            nodes: view.nodes,
            tuning: SkyTuning.mapTab,
            style: style,
            onStarTapped: (node) => showConcept(context, node.id),
          ),
        ),
        // A vignette so the title holds up over a bright star that happens to
        // land behind it. Ignores pointers, so the stars under it stay live.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: top + 168,
          child: const IgnorePointer(child: _TopScrim()),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Padding(
            padding: EdgeInsets.only(
              left: M.margin,
              right: M.margin,
              top: top + 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Map', style: Typo.title(context).copyWith(color: p.ink)),
                const SizedBox(height: 12),
                const SkyStylePicker(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The top vignette: the ground fading up into nothing, so text laid over the
/// sky reads. In the ground's own colour, so it works in both themes with no
/// branch — deep space in dark, paper in light.
class _TopScrim extends StatelessWidget {
  const _TopScrim();

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            p.ground.withValues(alpha: 0.92),
            p.ground.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }
}

/// The picture of the reader's path, at the top of Grow (ADR-0158).
///
/// It was Today's opening from ADR-0054 to ADR-0157: the reader's own
/// landscape - a mountain per path, a tree per concept at its temperature,
/// mist for what is slipping, a lantern per piece of today's work, a cloud per
/// five cards due, the moon lit by what they could recall (ADR-0092, 0094,
/// 0095). The owner found Today "no where minimal or cool", and the picture
/// answers *how far along am I*, which is Grow's question, not Today's. So it
/// stands here now, in a frame, **still**: it drew its drift at 25 frames a
/// second, which on a phone refreshing at 90 or 120 read as broken.
///
/// **The core composes it; this draws it.** Nothing here decides what a
/// reader's landscape contains; `brain_scene` answers that.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/scene.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';

/// The landscape in a frame, with what it holds keyed under it. One gesture,
/// a tap, which opens the Atlas: it is a picture of the map, not the map.
class PathPicture extends StatelessWidget {
  const PathPicture({super.key, required this.view, this.onOpen});

  final CoreView view;

  /// Opens the Atlas. Null draws the picture without a way in.
  final VoidCallback? onOpen;

  /// The frame's height. Never scaled by the reader's type size: the picture
  /// is a picture, and two people at different text sizes see the same one.
  static const double height = 176;

  /// The moon's radius (ADR-0092): the one thing the eye goes to first.
  static const double _moonRadius = 20;

  /// Where the moon stands inside the frame, from its top and trailing edge.
  static const double _moonInset = 16;

  @override
  Widget build(BuildContext context) {
    final double? recall = view.today.recall;
    final SceneView scene = view.scene;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final Offset moonAt = Offset(
          box.maxWidth - _moonInset - _moonRadius,
          _moonInset + _moonRadius,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // **One node to a screen reader when it is a way in** - the
            // landscape, then the moon - as it is one tap to everyone else.
            _MergeWhen(
              merge: onOpen != null,
              child: Semantics(
                button: onOpen != null,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onOpen,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(R.panel),
                    child: SizedBox(
                      height: height,
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          Positioned.fill(
                            child: TweenAnimationBuilder<double>(
                              // **The moon moves only when the core's answer
                              // moved** - after a review it waxes by what the
                              // review earned, over the census's time and
                              // curve. A rebuild with the same share starts
                              // nothing; under Reduce Motion it is simply at
                              // the new share.
                              tween: Tween<double>(end: recall ?? 0),
                              duration: travel(context, D.census),
                              curve: ease,
                              // **Still** (ADR-0158): its drift ran at 25
                              // frames a second and read as broken on a phone
                              // at 90 or 120. A picture of where you stand
                              // does not need to move to be true.
                              builder:
                                  (
                                    BuildContext context,
                                    double lit,
                                    Widget? _,
                                  ) => Ambient(
                                    on: false,
                                    child: SceneCanvas(
                                      scene: scene,
                                      moon: recall == null
                                          ? null
                                          : Moon(
                                              lit: lit,
                                              centre: moonAt,
                                              radius: _moonRadius,
                                            ),
                                    ),
                                  ),
                            ),
                          ),
                          // With no landscape - no path, or a core older than
                          // the scene - the ruler is the horizon.
                          if (scene.isEmpty)
                            Positioned(
                              left: 16,
                              right: 16,
                              bottom: 12,
                              child: CensusTicks(census: view.today.census),
                            ),
                          // What the landscape holds, for somebody who cannot
                          // see it, then the moon: where they are before how
                          // much of it they hold.
                          if (!scene.isEmpty)
                            Positioned.fill(
                              child: Semantics(
                                image: true,
                                label: sceneSpoken(scene, view.today.census),
                                child: const SizedBox.expand(),
                              ),
                            ),
                          if (recall != null)
                            Positioned(
                              top: _moonInset,
                              left: moonAt.dx - _moonRadius,
                              width: _moonRadius * 2,
                              height: _moonRadius * 2,
                              child: Semantics(
                                image: true,
                                label: moonSpoken(recall),
                                child: const SizedBox.expand(),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            PictureLegend(
              census: view.today.census,
              recall: recall,
              lanterns: scene.lanterns,
            ),
          ],
        );
      },
    );
  }

  /// What a screen reader hears for the landscape: what has grown, what is
  /// slipping, and today's lanterns - the facts the picture is drawn from.
  static String sceneSpoken(SceneView scene, Map<Heat, int> census) {
    final int trees = scene.trees.length;
    final int grown = scene.trees
        .where((SceneTree t) => t.stage != Heat.unlit)
        .length;
    final int bare = scene.trees
        .where((SceneTree t) => t.stage == Heat.cooling)
        .length;
    final int peaks = scene.peaks.length;
    final String counted = <String>[
      for (final Heat h in censusOrder)
        if ((census[h] ?? 0) > 0)
          '${census[h]} ${heatToken(h).word.toLowerCase()}',
    ].join(', ');
    final List<String> parts = <String>[
      'Your landscape: ${peaks == 1 ? 'one mountain for your path' : '$peaks mountains for your paths'}',
      grown == 0
          ? '$trees seeds, nothing grown yet'
          : '$grown of $trees trees grown',
      if (counted.isNotEmpty) counted,
      if (bare > 0) '$bare bare and losing leaves, slipping',
      if (scene.mist > 0) 'mist in the valley',
      if (scene.lanterns > 0)
        '${scene.lanterns} ${scene.lanterns == 1 ? 'lantern' : 'lanterns'} '
            "lit for today's work",
      _skySpoken(scene),
    ];
    return '${parts.join(', ')}.';
  }

  /// The sky in words: the hour it is painted in, and what its clouds are.
  static String _skySpoken(SceneView scene) {
    final String hour = switch (scene.light.phase) {
      SkyPhase.night => 'a night sky',
      SkyPhase.dawn => 'a dawn sky',
      SkyPhase.golden => 'low golden light',
      SkyPhase.day => 'a day sky',
      SkyPhase.dusk => 'a dusk sky',
    };
    if (scene.clouds == 0) return '$hour, clear: nothing is due';
    return '$hour with ${scene.clouds} '
        '${scene.clouds == 1 ? 'cloud' : 'clouds'} for '
        '${scene.due} ${scene.due == 1 ? 'card' : 'cards'} due';
  }

  /// What a screen reader hears for the moon. Rounded to a whole percent, as
  /// the legend draws it, so the two never disagree.
  static String moonSpoken(double recall) {
    final int percent = (recall * 100).round();
    return percent == 0
        ? 'A new moon: nothing on your path has been answered yet, so there '
              'is nothing yet to recall.'
        : 'The moon is $percent percent lit: you could recall about '
              '$percent percent of what your path covers, right now.';
  }
}

/// The words under the picture: each temperature present, counted, with its
/// pip - **the word travels with the colour** (I-35) - then the moon's share
/// and today's lanterns.
class PictureLegend extends StatelessWidget {
  const PictureLegend({
    super.key,
    required this.census,
    required this.recall,
    this.lanterns = 0,
  });

  final Map<Heat, int> census;

  /// The moon's share. **Absent below one percent**: a new moon on day one is
  /// a picture of a beginning, and "00% RECALL" under it would be a zero said
  /// out loud.
  final double? recall;

  /// Today's lanterns (ADR-0094): absent at none.
  final int lanterns;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double? r = recall;
    final int percent = r == null ? 0 : (r * 100).round();
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) => CensusLegend(
        census: census,
        per: Ticks.per(
          box.maxWidth,
          census.values.fold<int>(0, (int a, int b) => a + b),
        ),
        after: <Widget>[
          if (r != null && percent >= 1)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                MoonPip(size: 9 * drawScale(context)),
                const SizedBox(width: 6),
                Text(
                  '${padded(percent)}% RECALL',
                  style: Typo.instrument.copyWith(color: p.inkSoft),
                ),
              ],
            ),
          if (lanterns > 0)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                LanternPip(size: 11 * drawScale(context)),
                const SizedBox(width: 6),
                Text(
                  '${padded(lanterns)} TODAY',
                  style: Typo.instrument.copyWith(color: p.inkSoft),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Merges its child's semantics into one node only when [merge].
class _MergeWhen extends StatelessWidget {
  const _MergeWhen({required this.merge, required this.child});

  final bool merge;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      merge ? MergeSemantics(child: child) : child;
}

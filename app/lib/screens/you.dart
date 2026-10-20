/// You: what have I kept, and where do I stand? (ADR-0117)
///
/// The order is the argument: **the reader's own sky, short**, with what they
/// hold counted under it, then **the Desk** - what they wrote, kept and said
/// they would do. The switches are behind the gear at the top right, in
/// Settings, one tap away and out of the way.
///
/// What is deliberately **not** here is a level, a rank, a score, a badge
/// shelf, or a comparison against another person - this product refuses those
/// permanently, and You is the screen where a lesser app would have grown them.
///
/// ## The sky is the portrait, in less room
///
/// It was a fifth of the screen, and on a short roadmap with nothing lit it
/// was a fifth of the screen of grey dust. The owner asked for it *"cool
/// minimal more detailed"*: a band about a ninth of the screen, the same
/// drawing at the same temperatures, *You* written on it, and the census ruler
/// directly under it as its caption. **Never scaled by the reader's type
/// size** - the sky is a picture, and two people at different text sizes must
/// see the same one. Tapping it opens the Atlas.
///
/// ## The percentage went, and stays gone
///
/// It once said `2%` over `of your syllabus held`, and a percentage of a person
/// is a score. It says `3 of 48 held`, which is the same fact, cannot be
/// compared to anybody, and matches how Path states the same quantity
/// (ADR-0039).
///
/// ## The gear, in the one corner `mobile-ux` keeps empty
///
/// A top corner is the hardest place on the screen to reach, which is exactly
/// right for Settings: opened a few times a month, never the thing somebody
/// came to You for. Nothing else goes up there.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/view.dart';
import '../design/glyph.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/sky.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import '../sheets/capture.dart';
import '../sheets/settings.dart';
import '../shell/prefs.dart';
import '../shell/shell.dart';
import 'desk.dart';

/// The fourth destination. Present from the first chosen path (ADR-0071).
class You extends StatelessWidget {
  const You({super.key, required this.view, this.onOpenMap});

  /// Everything the core currently says.
  final CoreView view;

  /// Opens the Atlas. Null before the map has arrived, and then the sky is
  /// simply a picture.
  ///
  /// **A door rather than a poster.** The sky here is the reader's own, and the
  /// place to explore it is one tap away - Today's band already works exactly
  /// this way.
  final VoidCallback? onOpenMap;

  /// How tall the short sky stands, before the status bar: about a ninth of
  /// the screen, and never so short that it stops being a picture.
  static double skyHeight(BuildContext context) =>
      (MediaQuery.sizeOf(context).height * 0.11).clamp(112.0, 180.0);

  @override
  Widget build(BuildContext context) {
    final TodayView today = view.today;
    final double top = MediaQuery.paddingOf(context).top;
    // The foot holds the capture key alone; the list scrolls clear of it.
    final double foot = Capsule.height * drawScale(context) + 40;

    return Stack(
      children: <Widget>[
        CustomScrollView(
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: _ShortSky(view: view, top: top, onOpenMap: onOpenMap),
            ),
            SliverToBoxAdapter(
              child: Measured(
                child: Padding(
                  padding: EdgeInsets.only(
                    left: M.margin,
                    right: M.margin,
                    bottom: bottomRoom(context) + foot,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // **The sky counted**, as the same ruler Today stands on
                      // its horizon (ADR-0054) - one tick per concept, so the
                      // two screens state one quantity in one drawing. Directly
                      // under the picture it counts, which is the only place it
                      // reads as a caption rather than a scoreboard.
                      CensusTicks(census: today.census),
                      const SizedBox(height: 9),
                      LayoutBuilder(
                        builder: (BuildContext context, BoxConstraints box) =>
                            CensusLegend(
                              census: today.census,
                              per: Ticks.per(
                                box.maxWidth,
                                today.census.values.fold<int>(
                                  0,
                                  (int a, int b) => a + b,
                                ),
                              ),
                            ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        held(view.roadmap),
                        style: Typo.body.copyWith(
                          color: Skin.of(context).inkSoft,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Desk(view: view),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        // **The same key in the same corner as on Today** (ADR-0074, ADR-0117):
        // the way to write, say or record is never hunted for.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ShellFoot(
            child: CapsuleFoot(
              child: Row(
                children: <Widget>[
                  const Spacer(),
                  CaptureKey(onTap: () => showCapture(context)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// How much of the syllabus is held, **as counts and never as a percentage**.
  ///
  /// Read from `roadmap`, which is where Path reads it, rather than summed from
  /// the census - one source, so the two screens cannot disagree.
  static String held(RoadmapView roadmap) {
    final int total = roadmap.total;
    if (total <= 0) return 'Your sky fills in as concepts come into scope.';
    final int held = (roadmap.mastery * total).round().clamp(0, total);
    return '$held of $total held';
  }
}

/// The reader's own sky, short and full-bleed, with *You* written on it and
/// the gear in its corner.
class _ShortSky extends StatelessWidget {
  const _ShortSky({required this.view, required this.top, this.onOpenMap});

  final CoreView view;
  final double top;
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return SizedBox(
      height: You.skyHeight(context) + top,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          // Full-bleed and above the safe area, because a portrait that stops
          // at the status bar is a picture in a box. It fades into the ground
          // over its last quarter, which is what lets it end with no edge.
          Semantics(
            label: 'Your sky. ${You.held(view.roadmap)}.',
            button: onOpenMap != null,
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onOpenMap,
              child: SkyView(
                nodes: view.sky,
                tuning: SkyTuning.portrait,
                style: SettingsHost.skyOf(context),
                fadeBottom: true,
              ),
            ),
          ),
          // The title sits low on the picture, on the faded ground, which is
          // what keeps it legible the day a mastered star - the one
          // temperature that glows - lands right behind the word. It ignores
          // pointers, so a tap there is a tap on the sky.
          Positioned(
            left: M.margin,
            right: M.margin,
            bottom: 6,
            child: IgnorePointer(
              child: Text(
                'You',
                style: Typo.hero(context).copyWith(color: p.ink),
              ),
            ),
          ),
          Positioned(top: top + 4, right: M.margin - 10, child: const _Gear()),
        ],
      ),
    );
  }
}

/// The way to Settings: a 44pt target holding a small disc and a gear.
///
/// **A disc of the ground's own colour**, so the mark reads over whatever star
/// is behind it without colour of its own - a temperature is the only colour
/// on this screen.
class _Gear extends StatelessWidget {
  const _Gear();

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    final double disc = 34 * k;
    return Semantics(
      button: true,
      label: 'Settings',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => showSettings(context),
        builder: (BuildContext context, bool down, Duration follow) => SizedBox(
          width: 44 * k,
          height: 44 * k,
          child: Center(
            child: Pressed(
              down: down,
              follow: follow,
              child: Container(
                width: disc,
                height: disc,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.ground.withValues(alpha: 0.78),
                  shape: BoxShape.circle,
                  border: Border.all(color: p.rule, width: M.hair),
                ),
                child: Glyph(Glyphs.gear, size: 20 * k, color: p.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

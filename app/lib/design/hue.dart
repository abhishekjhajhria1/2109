/// The coloured tiles that say where a door leads (ADR-0154).
///
/// A door is found by colour and shape before it is read (ADR-0154). Since
/// 6 Nov 2026 (ADR-0155) the colour is a soft tint and the mark a deeper
/// shade of it, beside the rows that open a place and in Ask's *Go to*.
///
/// ## What a hue may claim
///
/// **Only which door this is.** A hue belongs to a place in the app - Tasks
/// is coral wherever it is drawn - and never to a fact about the reader: it
/// does not get warmer as a skill does, or redder as a deadline nears. The
/// temperatures and the kinds of a block (`atmosphere.dart`) keep their own
/// colours on their own screens. And a tile is **never without its word**
/// (I-35): the name under it on the sheet, the row's title beside it in a
/// list.
///
/// ## The same hue by day and by night
///
/// A reader learns a door by its colour; a door that changes colour at
/// sunset is two doors. The tint and the mark change in weight with the
/// ground, never in hue. The mark holds 3:1 against its tint on both
/// grounds (`test/hue_test.dart`), and the name beside the tile carries the
/// meaning either way.
library;

import 'package:flutter/widgets.dart';

import 'glyph.dart';
import 'kit.dart';
import 'skin.dart';

/// The colours a door may be. Each is a gradient from a lighter top-left to
/// a deeper bottom-right: light falling on a rounded square.
enum Hue {
  blue(Color(0xFF5AA9FF), Color(0xFF1F63D8)),
  indigo(Color(0xFF8189FF), Color(0xFF4740CF)),
  violet(Color(0xFFB792FF), Color(0xFF7344D6)),
  pink(Color(0xFFFF84B9), Color(0xFFD43C78)),
  coral(Color(0xFFFF9378), Color(0xFFDB4A33)),
  orange(Color(0xFFFFB25C), Color(0xFFDB6A0B)),
  green(Color(0xFF5FD992), Color(0xFF1C9850)),
  teal(Color(0xFF52D5C7), Color(0xFF0F8A7F)),
  cyan(Color(0xFF62C9F5), Color(0xFF1580BF)),
  graphite(Color(0xFFA2A8B6), Color(0xFF575D6B));

  const Hue(this.light, this.deep);

  /// The top-left of the tile.
  final Color light;

  /// The bottom-right, and the colour the white mark is held against.
  final Color deep;
}

/// A door's tile: a rounded square softly tinted in its [hue], with the
/// [glyph] drawn in a deeper shade of the same colour (ADR-0155).
///
/// **Quiet on purpose.** ADR-0154 drew these as saturated gradients with a
/// white mark, like app icons; the owner found the result "very cartoonish"
/// (6 Nov 2026). Now the colour is a tint, not a fill: enough to tell doors
/// apart at a glance, never louder than the words beside it. No gradient,
/// no highlight, no shadow. The radius keeps the app's 0.28 ratio.
class HueTile extends StatelessWidget {
  const HueTile({
    super.key,
    required this.hue,
    required this.glyph,
    this.size = 32,
  });

  final Hue hue;
  final GlyphSpec glyph;

  /// The side, in logical points, before the reader's text size.
  final double size;

  /// The tile's fill on this ground: the hue at a whisper.
  static Color well(Hue hue, {required bool dark}) =>
      hue.deep.withAlpha(dark ? 0x3D : 0x1F);

  /// The mark's colour: the hue's light end by night; by day its deep end,
  /// darkened a touch so it holds 3:1 on the tint (`test/hue_test.dart`).
  static Color mark(Hue hue, {required bool dark}) =>
      dark ? hue.light : Color.lerp(hue.deep, const Color(0xFF000000), 0.22)!;

  @override
  Widget build(BuildContext context) {
    final double side = size * drawScale(context);
    final bool dark = Skin.of(context).isDark;
    final bool solid = MediaQuery.highContrastOf(context);
    return Squircle(
      radius: side * 0.28,
      child: SizedBox.square(
        dimension: side,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: well(hue, dark: dark),
            // More contrast asked for: the tile gets an edge to stand on.
            border: solid
                ? Border.all(color: mark(hue, dark: dark), width: 1)
                : null,
            borderRadius: BorderRadius.circular(side * 0.28),
          ),
          child: Center(
            child: Glyph(
              glyph,
              size: side * 0.56,
              color: mark(hue, dark: dark),
            ),
          ),
        ),
      ),
    );
  }
}

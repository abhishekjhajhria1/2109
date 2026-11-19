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
import 'tokens.dart';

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

/// A door's tile: a small sunk square with one ink mark (ADR-0156).
///
/// **Ink and paper.** ADR-0154 drew these as saturated gradients, ADR-0155
/// as soft tints; on 9 Nov 2026 the owner asked for the calm, earlier look,
/// so the tile is the app's own well with the mark in ink - shape tells the
/// doors apart, and the word beside the tile names it. [hue] is kept on each
/// door (it says which family a door belongs to) and is not painted.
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

  /// The tile's fill on this palette: the well.
  static Color well(Palette p) => p.surfaceSunk;

  /// The mark's colour: soft ink, as every glyph beside a row.
  static Color mark(Palette p) => p.inkSoft;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double side = size * drawScale(context);
    return Squircle(
      radius: side * 0.28,
      child: SizedBox.square(
        dimension: side,
        child: ColoredBox(
          color: well(p),
          child: Center(
            child: Glyph(glyph, size: side * 0.56, color: mark(p)),
          ),
        ),
      ),
    );
  }
}

/// The coloured tiles that say where a door leads (ADR-0154).
///
/// The owner, 5 Nov 2026: *"can we make app more easily navigate able rn we
/// have kept wayy too minimal ... let's take inspiration from apple's app
/// drawer"*. A phone's own app drawer is found by colour and shape before it
/// is read: every app is a rounded square of its own colour with one white
/// mark on it, and the name under it. Saekhi's doors take the same form, on
/// the Everything sheet and beside the rows that open them.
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
/// ## Why the same colours by day and by night
///
/// An app's icon is the same in light and dark on every phone, and a reader
/// learns a door by its colour; a door that changes colour at sunset is two
/// doors. The deep end of every gradient holds a white mark at 3:1 or better
/// (`test/hue_test.dart`), and the name beside the tile carries the meaning
/// either way.
library;

import 'package:flutter/widgets.dart';

import 'glyph.dart';
import 'kit.dart';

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

/// A door's tile: a rounded square in its [hue] with one white [glyph].
///
/// The radius keeps the 0.28 ratio every tile in the app has, so a tile of
/// any size has the same corner as the 32pt one in a row. **No drop shadow**:
/// the tile sits on glass, and a shadow through glass is a darker box.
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

  @override
  Widget build(BuildContext context) {
    final double side = size * drawScale(context);
    final bool solid = MediaQuery.highContrastOf(context);
    return Squircle(
      radius: side * 0.28,
      child: SizedBox.square(
        dimension: side,
        child: DecoratedBox(
          decoration: BoxDecoration(
            // More contrast asked for: one deep colour, no light across it.
            color: solid ? hue.deep : null,
            gradient: solid
                ? null
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[hue.light, hue.deep],
                  ),
          ),
          child: DecoratedBox(
            // The light along the top edge, the one detail that makes a
            // coloured square read as a thing rather than a swatch.
            decoration: BoxDecoration(
              gradient: solid
                  ? null
                  : const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.center,
                      colors: <Color>[Color(0x40FFFFFF), Color(0x00FFFFFF)],
                    ),
            ),
            child: Center(
              child: Glyph(
                glyph,
                size: side * 0.56,
                color: const Color(0xFFFFFFFF),
                // A touch heavier than a row's mark: white on colour is
                // vibrancy, and a thin white line on a gradient thins out.
                weight: side * 0.56 * 2.2 / 24,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

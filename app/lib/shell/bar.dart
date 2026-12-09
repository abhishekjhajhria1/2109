/// The bar (ADR-0191): Today, Path and You as words with one ink marker
/// under the one showing, and the **+ Ask** key - an ink pill sized to its
/// word - that opens Ask over whatever screen you are on.
///
/// The founder's answer on 6 Dec 2026 was "+ Ask key, as drawn": Ask is no
/// longer a tab. A tab you leave the day for is a place; a key is a hand
/// that is always there, and what Ask makes lands on the screen you were
/// looking at.
///
/// **Sharp glass** (ADR-0206, superseding "no glass" here): the paper at 72%
/// over a blur of what scrolls under it, a hairline rim and a line of light,
/// no shadow - the owner's *"frost and glass morphism but more shrp and
/// minimal"*. It is the navigation layer, where glass belongs; with high
/// contrast on it is solid ground with a rule. At a very
/// large text size the key keeps its + and drops the word, never running off
/// the edge; a screen reader still hears "Ask, or add anything".
///
/// Each tab and the key build from their own context, below the shell's
/// scope - the `ShellScope` dead-tap trap in `docs/known-traps.md`.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../design/paper/glass.dart';
import '../design/paper/kit.dart';
import '../design/paper/pict.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import 'navbar.dart' show Dest;

/// How tall the bar is at this reader's text size, without the gesture
/// inset, which the shell adds.
double paperBarHeight(BuildContext context) {
  final double word = MediaQuery.textScalerOf(context).scale(PaperSize.control);
  return math.max(PaperSpace.bar, word + 40);
}

/// The bar itself. Floats at the foot, outside every scroll view.
class PaperBar extends StatelessWidget {
  const PaperBar({
    super.key,
    required this.current,
    required this.destinations,
    required this.onChanged,
    required this.onAsk,
    this.askKey,
  });

  final Dest current;
  final List<Dest> destinations;
  final ValueChanged<Dest> onChanged;

  /// Opens Ask, grown from the key - [key] is the key's own context, so the
  /// sheet can measure where to grow from and go back into.
  final void Function(BuildContext key)? onAsk;

  /// The key's identity, so the shell can grow Ask out of it when the
  /// asking came from somewhere else.
  final Key? askKey;

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width;
    final double gutter = PaperSpace.gutterFor(width);
    final double bottom = MediaQuery.paddingOf(context).bottom;
    final List<Dest> tabs = destinations;
    final int chosen = math.max(0, tabs.indexOf(current));
    // Whether three words and "Ask" fit at this size; if not, the key drops
    // its word. Measured at the reader's size, not guessed from the scale.
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    double words = 0;
    for (final Dest d in tabs) {
      words += _measure(d.label, PaperType.control, scaler) + 28;
    }
    final double key = _measure('Ask', PaperType.control, scaler) + 18 + 7 + 37;
    final bool tight = words + key + gutter * 2 - 22 > width;

    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: PaperGlass(
        child: Padding(
          padding: EdgeInsets.only(
            left: gutter - 14,
            right: gutter - 8,
            bottom: bottom,
          ),
          child: SizedBox(
            height: paperBarHeight(context),
            child: Row(
              // The key at the far edge; the words take everything else (a
              // Spacer beside them would halve their room).
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                // **Every word, always.** At 200% on a 360-point phone the
                // three words and the key do not fit even with the key's
                // word dropped, and a row that clipped cut *Path* to *P* and
                // lost *You*. So the words shrink together, only as far as
                // they must, and stay where a thumb finds them.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: MarkedWords(
                      words: <String>[for (final Dest d in tabs) d.label],
                      chosen: chosen,
                      onChoose: (int i) => onChanged(tabs[i]),
                      style: PaperType.control,
                      // The drawing's marker: 5 under the word's foot.
                      markerFromBottom:
                          paperBarHeight(context) / 2 -
                          scaler.scale(PaperSize.control) / 2 -
                          7,
                      height: paperBarHeight(context),
                    ),
                  ),
                ),
                if (onAsk != null)
                  Builder(
                    builder: (BuildContext keyContext) => AskKey(
                      key: askKey,
                      tight: tight,
                      onTap: () => onAsk!(keyContext),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static double _measure(String text, TextStyle style, TextScaler scaler) {
    final TextPainter tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final double w = tp.width;
    tp.dispose();
    return w;
  }
}

/// The + Ask key: an ink pill, the + drawn, the word in on-ink.
class AskKey extends StatelessWidget {
  const AskKey({super.key, required this.onTap, this.tight = false});

  final VoidCallback onTap;

  /// Drop the word: very large text.
  final bool tight;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Semantics(
      button: true,
      label: 'Ask, or add anything',
      excludeSemantics: true,
      onTap: onTap,
      child: PaperPress(
        squish: true,
        onTap: onTap,
        button: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 46, minWidth: 46),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: p.ink,
              borderRadius: BorderRadius.circular(PaperRadius.action),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                tight ? 14 : 16,
                10,
                tight ? 14 : 21,
                10,
              ),
              child: AskFace(color: p.onInk, tight: tight),
            ),
          ),
        ),
      ),
    );
  }
}

/// What the key shows: the drawn + and the word. Also what the grown sheet
/// shows in the key's ink while it fades.
///
/// The word goes when [tight] says so - the bar decides that from the whole
/// row - and also whenever the room this face is given is narrower than the
/// word: the grown sheet lays the face out in the key's own rectangle, and
/// at 200% that is the square key with no word in it.
class AskFace extends StatelessWidget {
  const AskFace({super.key, required this.color, this.tight = false});

  final Color color;
  final bool tight;

  @override
  Widget build(BuildContext context) {
    final Widget plus = SizedBox.square(
      dimension: 18,
      child: CustomPaint(painter: _PlusPainter(color)),
    );
    if (tight) return plus;
    final TextStyle style = PaperType.control.copyWith(
      color: color,
      fontWeight: FontWeight.w600,
      fontVariations: const <FontVariation>[FontVariation('wght', 600)],
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double word = PaperBar._measure(
          'Ask',
          style,
          MediaQuery.textScalerOf(context),
        );
        if (box.maxWidth < 18 + 7 + word) return Center(child: plus);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            plus,
            const SizedBox(width: 7),
            Text('Ask', maxLines: 1, style: style),
          ],
        );
      },
    );
  }
}

class _PlusPainter extends CustomPainter {
  _PlusPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 18);
    canvas.drawPath(
      PenMarks.plus,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PlusPainter old) => old.color != color;
}

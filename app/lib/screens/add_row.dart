/// **Add** (ADR-0177): four labelled ways to put something in, on Today.
///
/// Until this, the way in was one unlabelled round key floating in the
/// corner, opening a list of eight (ADR-0074). Walking day one as a new
/// student (10 Nov 2026) found it read as decoration: nothing said what it
/// was for. The four things a student most often has in hand are named
/// here, each one tap: a note, a reminder, a photo, something said. The
/// rest - recording a room, scanning, a PDF - stay one tap away in the same
/// sheet, from You and from Ask's *Go to*.
library;

import 'package:flutter/widgets.dart';

import '../core/shot.dart' as edge;
import '../design/glyph.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../sheets/notes.dart';
import '../sheets/shot.dart';
import '../sheets/speak.dart';
import '../sheets/tasks.dart';

/// One of the four.
class AddWay {
  const AddWay(this.label, this.glyph, this.spoken, this.open);

  final String label;
  final GlyphSpec glyph;

  /// What a screen reader hears: what the tap does, not only the word.
  final String spoken;

  final void Function(BuildContext) open;
}

/// The four, in the order a student reaches for them.
final List<AddWay> addWays = <AddWay>[
  AddWay('Note', Glyphs.note, 'Write a note', writeNote),
  AddWay(
    'Reminder',
    Glyphs.clock,
    'Add a reminder or a thing to do',
    showReminder,
  ),
  AddWay('Photo', Glyphs.photo, 'Keep the words in a photo', _photos),
  AddWay('Speak', Glyphs.voice, 'Say something to keep', showSpeak),
];

/// Android's own picker, then the review a shared image goes through
/// (ADR-0126). Choosing nothing leaves the reader where they were.
Future<void> _photos(BuildContext context) async {
  final edge.SharedShots? chosen = await edge.pickPhotos();
  if (!context.mounted || chosen == null) return;
  showShots(context, chosen.uris);
}

class AddRow extends StatelessWidget {
  const AddRow({super.key, this.ways});

  /// For a test that wants to see a tap land. Null in the app.
  final List<AddWay>? ways;

  /// Between the buttons.
  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final List<AddWay> ways = this.ways ?? addWays;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 16),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          // **Four across while the longest word fits a quarter, two by two
          // when it does not.** Measured at the reader's own text size, so
          // 200% on a small phone wraps the row instead of breaking
          // *Reminder* in the middle.
          final TextStyle style = weighted(Typo.sub, 500);
          final TextScaler scale = MediaQuery.textScalerOf(context);
          double longest = 0;
          for (final AddWay way in ways) {
            final TextPainter word = TextPainter(
              text: TextSpan(text: way.label, style: style),
              textDirection: TextDirection.ltr,
              textScaler: scale,
            )..layout();
            if (word.width > longest) longest = word.width;
            word.dispose();
          }
          final int across = longest + 16 <= (box.maxWidth - _gap * 3) / 4
              ? 4
              : 2;
          final double width = (box.maxWidth - _gap * (across - 1)) / across;
          return Wrap(
            spacing: _gap,
            runSpacing: _gap,
            children: <Widget>[
              for (final AddWay way in ways)
                SizedBox(
                  width: width,
                  child: _AddButton(way: way, style: style),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.way, required this.style});

  final AddWay way;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    return Semantics(
      button: true,
      label: way.spoken,
      excludeSemantics: true,
      child: Pressable(
        onTap: () => way.open(context),
        builder: (BuildContext context, bool down, Duration follow) =>
            AnimatedContainer(
              duration: follow,
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
              decoration: BoxDecoration(
                color: down ? p.surfaceHover : p.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: p.rule, width: M.hair * 2),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Glyph(way.glyph, size: 21 * k, color: p.ink),
                  const SizedBox(height: 5),
                  Text(
                    way.label,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: style.copyWith(color: p.ink),
                  ),
                ],
              ),
            ),
      ),
    );
  }
}

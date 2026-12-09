/// The topics the reader named for themselves (ADR-0090).
///
/// The one sentence: **what am I studying that no syllabus here holds?**
///
/// Each row is a concept like any other — it has a page, cards, a temperature
/// that moves when those cards are answered, and a place on the Atlas — and
/// the only thing different about it is who named it. So every row opens the
/// same concept page every other concept has, and the list itself says nothing
/// the core did not answer.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/view.dart';
import '../design/kit.dart' show Pip, drawScale, heatToken;
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../shell/grow.dart';
import 'card.dart';
import 'concept.dart';

/// Opens the list, grown out of [origin].
void showYours(BuildContext origin) {
  showGrown(
    origin,
    title: 'Your own topics',
    body: (BuildContext c) => const YoursSheet(),
  );
}

class YoursSheet extends StatelessWidget {
  const YoursSheet({super.key, this.view});

  /// The answers to draw from. Null reads the host's, and a sheet with no host
  /// above it - the camera, a test - draws an empty list rather than failing.
  final CoreView? view;

  @override
  Widget build(BuildContext context) {
    final List<OwnConcept> yours =
        (view ?? CoreHost.maybeOf(context))?.yours ?? const <OwnConcept>[];
    final double pip = 6 * drawScale(context);

    return ListSheet(
      lead:
          'For what you are studying that no syllabus here holds. Each one '
          'holds the cards you write about it, and is asked like any other.',
      sections: <SheetSection>[
        SheetSection(
          rows: <Widget>[
            for (final OwnConcept c in yours)
              PaperRow(
                title: c.title,
                sub: _line(c),
                mark: c.heat == Heat.unlit
                    ? null
                    : Pip(heatToken(c.heat), size: pip),
                chevron: true,
                onTap: (BuildContext row) => showConcept(row, c.concept),
              ),
            PaperRow(
              title: 'A new topic',
              sub: 'Named by you, with its first card',
              onTap: showCardMaker,
            ),
          ],
        ),
      ],
    );
  }

  /// Its temperature where it has one, and how many cards it holds.
  ///
  /// The temperature's own word comes first whenever the pip is drawn, so the
  /// colour never travels alone (I-35).
  static String _line(OwnConcept c) {
    final String cards = c.cards == 1 ? '1 card' : '${c.cards} cards';
    if (c.heat == Heat.unlit) return cards;
    return '${heatToken(c.heat).word} · $cards';
  }
}

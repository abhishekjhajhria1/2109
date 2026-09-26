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
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import 'card.dart';
import 'concept.dart';

/// Opens the list.
void showYours(BuildContext context) {
  showSheet(context, (BuildContext c) => const YoursSheet());
}

class YoursSheet extends StatelessWidget {
  const YoursSheet({super.key, this.view});

  /// The answers to draw from. Null reads the host's, and a sheet with no host
  /// above it - the camera, a test - draws an empty list rather than failing.
  final CoreView? view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final List<OwnConcept> yours =
        (view ?? CoreHost.maybeOf(context))?.yours ?? const <OwnConcept>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'Your own topics',
          style: Typo.title(context).copyWith(color: p.ink),
        ),
        const SizedBox(height: 4),
        Text(
          'For what you are studying that no syllabus here holds. Each one '
          'holds the cards you write about it, and is asked like any other.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 18),
        Ledger(
          children: <Widget>[
            for (final OwnConcept c in yours)
              AppRow(
                flat: true,
                title: c.title,
                subtitle: _line(c),
                temperature: c.heat == Heat.unlit ? null : heatToken(c.heat),
                onTap: () => showConcept(context, c.concept),
              ),
            AppRow(
              flat: true,
              chevron: false,
              title: 'A new topic',
              subtitle: 'Named by you, with its first card',
              onTap: () => showCardMaker(context),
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

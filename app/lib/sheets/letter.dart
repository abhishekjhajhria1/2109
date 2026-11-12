/// A letter from Saekhi (ADR-0170, plan step M44, `dec-growth-view`).
///
/// A month of the reader's own record written to them, in the tone they
/// chose: what they practised, how often they exercised, the days they
/// studied, what they finished and spent, their classes so far. Never a
/// rank, a badge or a streak; a quiet month is said kindly.
///
/// The sheet shows the last whole month, and this month so far one tap
/// away. Every sentence is the core's (`letter.rs`); this lays them out as
/// a letter.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/view.dart';
import '../design/atmosphere.dart';
import '../design/glyph.dart';
import '../design/hue.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import 'life.dart' show Choice;

/// Opens the letter.
void showLetter(BuildContext context) {
  showSheet(context, (BuildContext c) => const LetterSheet());
}

/// The row on You.
class LetterRow extends StatelessWidget {
  const LetterRow({super.key, required this.letter});

  final Letter letter;

  @override
  Widget build(BuildContext context) => Frost(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    child: AppRow(
      flat: true,
      leading: HueTile(hue: Hue.violet, glyph: Glyphs.page),
      title: letter.month.isEmpty
          ? 'A letter each month'
          : 'A letter for ${letter.month}',
      subtitle: letter.month.isEmpty
          ? 'Your month, from your own record'
          : letter.opening,
      subtitleLines: 2,
      onTap: () => showLetter(context),
    ),
  );
}

/// The letter, last month or this month so far.
class LetterSheet extends StatefulWidget {
  const LetterSheet({super.key, this.last, this.soFar});

  /// The letters to show; read from the host when not given.
  final Letter? last;
  final Letter? soFar;

  @override
  State<LetterSheet> createState() => _LetterSheetState();
}

class _LetterSheetState extends State<LetterSheet> {
  bool _soFar = false;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final CoreView? view = CoreHost.maybeOf(context);
    final Letter last = widget.last ?? view?.letter ?? Letter.none;
    final Letter soFar = widget.soFar ?? view?.letterSoFar ?? Letter.none;
    final Letter shown = _soFar ? soFar : last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Heading(shown.month.isEmpty ? 'Your letter' : shown.month),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            if (last.month.isNotEmpty)
              Choice(
                label: last.month,
                on: !_soFar,
                onTap: () => setState(() => _soFar = false),
              ),
            if (soFar.month.isNotEmpty)
              Choice(
                label: '${soFar.month} so far',
                on: _soFar,
                onTap: () => setState(() => _soFar = true),
              ),
          ],
        ),
        const SizedBox(height: 18),
        if (shown.opening.isNotEmpty)
          Text(
            shown.opening,
            style: Typo.title(context).copyWith(color: p.ink, height: 1.35),
          ),
        for (final String line in shown.lines) ...<Widget>[
          const SizedBox(height: 12),
          Text(line, style: Typo.body.copyWith(color: p.ink, height: 1.55)),
        ],
        if (shown.closing.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          Text(
            shown.closing,
            style: Typo.body.copyWith(color: p.inkSoft, height: 1.55),
          ),
        ],
        if (shown.signed.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          Text(
            '- ${shown.signed}',
            style: Typo.body.copyWith(color: p.inkSoft),
          ),
        ],
        const SizedBox(height: 18),
        Text(
          'Written on this phone from what you logged. Nothing here is a '
          'score, and nothing is compared with anyone else.',
          style: Typo.sub.copyWith(color: p.inkFaint),
        ),
      ],
    );
  }
}

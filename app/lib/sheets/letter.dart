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
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';

/// Opens the letter, grown out of [origin].
void showLetter(BuildContext origin) {
  showGrown(
    origin,
    title: 'Your letter',
    body: (BuildContext c) => const LetterSheet(),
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
    final Paper p = Paper.of(context);
    final CoreView? view = CoreHost.maybeOf(context);
    final Letter last = widget.last ?? view?.letter ?? Letter.none;
    final Letter soFar = widget.soFar ?? view?.letterSoFar ?? Letter.none;
    final Letter shown = _soFar ? soFar : last;
    final List<(bool, String)> months = <(bool, String)>[
      if (last.month.isNotEmpty) (false, last.month),
      if (soFar.month.isNotEmpty) (true, '${soFar.month} so far'),
    ];
    final TextStyle letter = PaperType.body.copyWith(
      color: p.ink,
      height: 1.55,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (months.length > 1) ...<Widget>[
          PaperChoice<bool>(
            options: months,
            chosen: _soFar,
            heard: 'Which month',
            onChoose: (bool soFar) => setState(() => _soFar = soFar),
          ),
          const SizedBox(height: PaperSpace.s5),
        ] else if (shown.month.isNotEmpty) ...<Widget>[
          Text(shown.month, style: PaperType.label.copyWith(color: p.inkSoft)),
          const SizedBox(height: PaperSpace.s3),
        ],
        if (shown.opening.isNotEmpty)
          Text(
            shown.opening,
            style: PaperType.focus.copyWith(color: p.ink, height: 1.35),
          ),
        for (final String line in shown.lines) ...<Widget>[
          const SizedBox(height: PaperSpace.s3),
          Text(line, style: letter),
        ],
        if (shown.closing.isNotEmpty) ...<Widget>[
          const SizedBox(height: PaperSpace.s4),
          Text(shown.closing, style: letter.copyWith(color: p.inkSoft)),
        ],
        if (shown.signed.isNotEmpty) ...<Widget>[
          const SizedBox(height: PaperSpace.s3),
          Text(
            '- ${shown.signed}',
            style: PaperType.body.copyWith(color: p.inkSoft),
          ),
        ],
        const SizedBox(height: PaperSpace.s5),
        Text(
          'Written on this phone from what you logged. Nothing here is a '
          'score, and nothing is compared with anyone else.',
          style: PaperType.small.copyWith(color: p.inkFaint),
        ),
      ],
    );
  }
}

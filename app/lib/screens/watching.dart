/// What the reader asked Saekhi to watch for, in *Needs you* (ADR-0183,
/// ADR-0184): *"bring anything about the Infosys drive to Today"*.
///
/// Each watch rule is the reader's words, searched in what they kept and
/// wrote, as Ask searches; the three best are shown under the core's
/// sentence for the rule. **Absent when nothing matches**, as every card on
/// Today is when it has nothing to say.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import 'desk.dart' show FoundRow;

/// The card, or nothing.
class Watching extends StatelessWidget {
  const Watching({super.key});

  /// The most each rule brings: Today is a glance, Ask is for the rest.
  static const int most = 3;

  /// Each watch rule with what it found, the rules that found nothing left
  /// out. *Needs you* counts these (ADR-0184), so the row and the card read
  /// one answer.
  static List<(RuleSaid, Found)> found(BuildContext context) {
    // Depends on the view, so a rule made, or something kept, redraws it.
    if (CoreHost.maybeOf(context) == null) return const <(RuleSaid, Found)>[];
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return const <(RuleSaid, Found)>[];
    return <(RuleSaid, Found)>[
      for (final RuleSaid rule in host.rules())
        if (rule.words case final String words?)
          if (host.query<Found>(
                (Brain b) => Found.parse(b.search(words, limit: most)),
              )
              case final Found f? when f.hits.isNotEmpty)
            (rule, f),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final List<(RuleSaid, Found)> found = Watching.found(context);
    if (found.isEmpty) return const SizedBox.shrink();
    final Palette p = Skin.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final (RuleSaid rule, Found f) in found) ...<Widget>[
            Heading(rule.words ?? ''),
            Text(rule.plain, style: Typo.sub.copyWith(color: p.inkSoft)),
            const SizedBox(height: 8),
            Ledger(
              children: <Widget>[
                for (final FoundHit hit in f.hits.take(most))
                  FoundRow(hit: hit),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

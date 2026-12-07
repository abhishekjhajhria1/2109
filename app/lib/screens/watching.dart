/// What the reader asked Saekhi to watch for, in *Needs you* (ADR-0183,
/// ADR-0184): *"bring anything about the Infosys drive to Today"*.
///
/// Each watch rule is the reader's words, searched in what they kept and
/// wrote, as Ask searches; the three best are shown under the core's
/// sentence for the rule. **Absent when nothing matches**, as every part of
/// *Needs you* is when it has nothing to say.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import 'desk.dart' show foundSaid, openFound;

/// What each watch rule found, and the sections *Needs you* draws of it.
abstract final class Watching {
  /// The most each rule brings: *Needs you* is a glance, Ask is for the
  /// rest.
  static const int most = 3;

  /// Each watch rule with what it found, the rules that found nothing left
  /// out. *Needs you* counts these (ADR-0184), so the row and the sheet
  /// read one answer.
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

  /// One section for each rule in [found]: the reader's own words as its
  /// label, the core's sentence for the rule, then what it found. A row
  /// opens its note or page on top, so the list is there after.
  static List<SheetSection> sections(List<(RuleSaid, Found)> found) =>
      <SheetSection>[
        for (final (RuleSaid rule, Found f) in found)
          SheetSection(
            label: rule.words,
            rows: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: PaperSpace.s3),
                child: SheetLead(rule.plain),
              ),
              for (final FoundHit hit in f.hits.take(most))
                PaperRow(
                  title: hit.title.isEmpty ? 'Untitled' : hit.title,
                  sub: foundSaid(hit),
                  subLines: 2,
                  chevron: true,
                  onTap: (BuildContext row) => openFound(row, hit),
                ),
            ],
          ),
      ];
}

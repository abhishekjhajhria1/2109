/// The week, looked back on (ADR-0131).
///
/// The one sentence: **what did this week hold?**
///
/// What the week's notification opens, and what Today and the Desk offer on
/// the review day. It names what was kept, done, still open and practised -
/// a few of each, then *and others* - and **never a number**: no count, no
/// total, nothing measured against last week. Every word above the rows is
/// the core's.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/view.dart';
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';
import 'look_back.dart' show LookBackSheet;
import 'tasks.dart' show showTask;

/// Opens the week, grown out of [origin] - or, with [rise], from the
/// window's foot, when its notification opened it.
void showWeek(BuildContext origin, {bool rise = false}) {
  showGrown(
    origin,
    title: WeekSheet.title,
    rise: rise,
    body: (BuildContext c) => const WeekSheet(),
  );
}

class WeekSheet extends StatelessWidget {
  const WeekSheet({super.key, this.view, this.goals, this.spending});

  /// The sheet's title.
  static const String title = 'Look back';

  /// What to draw. Null in the app, which reads the core's current answer.
  final WeekView? view;

  /// The reader's goals this week (ADR-0167). Null in the app, which reads
  /// the core's current answer.
  final List<GoalRow>? goals;

  /// The week's spending (ADR-0168). Null in the app, which reads the
  /// core's current answer.
  final Spending? spending;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final WeekView week = view ?? CoreHost.of(context).week;
    final List<GoalRow> goals =
        this.goals ?? CoreHost.maybeOf(context)?.goals ?? const <GoalRow>[];
    final Spending money =
        spending ?? CoreHost.maybeOf(context)?.spending ?? Spending.none;
    final Health health = CoreHost.maybeOf(context)?.health ?? Health.none;

    Widget lines(List<Widget> words) => Padding(
      padding: const EdgeInsets.only(top: PaperSpace.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: words,
      ),
    );
    Widget soft(String line) =>
        Text(line, style: PaperType.small.copyWith(color: p.inkSoft));

    return ListSheet(
      head: Text(
        week.said,
        style: PaperType.body.copyWith(color: p.ink, height: 1.5),
      ),
      sections: <SheetSection>[
        // **The weekly check-in** (ADR-0167): each goal's week, and the size
        // the weeks behind it suggest - the look back is where it is asked.
        SheetSection(
          label: 'Your goals',
          rows: <Widget>[
            for (final GoalRow g in goals)
              PaperRow(
                title: g.said,
                titleLines: 2,
                sub: g.checkIn,
                subLines: 3,
              ),
          ],
        ),
        // **Spent** (ADR-0168): the week's money in the core's sentence,
        // only when something was logged.
        if (money.total > 0)
          SheetSection(
            label: 'Spent',
            rows: <Widget>[
              lines(<Widget>[
                Text(money.said, style: PaperType.body.copyWith(color: p.ink)),
                for (final String line in money.lines) soft(line),
              ]),
            ],
          ),
        // **Food and water** (ADR-0171): plain facts, only when logged.
        if (health.weekLines.isNotEmpty)
          SheetSection(
            label: 'Food and water',
            rows: <Widget>[
              lines(<Widget>[
                for (final String line in health.weekLines) soft(line),
              ]),
            ],
          ),
        _part('Kept', week.kept, more: week.keptMore),
        _part('Done', week.done, more: week.doneMore),
        SheetSection(
          label: 'Still open',
          rows: <Widget>[
            for (final MoveRow row in week.open)
              PaperRow(
                title: row.title,
                chevron: true,
                onTap: (BuildContext at) => showTask(at, row.task),
              ),
            if (week.open.isNotEmpty && week.openMore)
              const PaperRow(title: 'And others'),
          ],
        ),
        if (week.practised.isNotEmpty)
          SheetSection(
            label: 'Practised',
            rows: <Widget>[
              lines(<Widget>[
                Text(
                  LookBackSheet.named(week.practised, more: week.practisedMore),
                  style: PaperType.body.copyWith(color: p.inkSoft, height: 1.5),
                ),
              ]),
            ],
          ),
      ],
    );
  }

  static SheetSection _part(
    String label,
    List<String> titles, {
    required bool more,
  }) => SheetSection(
    label: label,
    rows: <Widget>[
      for (final String title in titles) PaperRow(title: title),
      if (titles.isNotEmpty && more) const PaperRow(title: 'And others'),
    ],
  );
}

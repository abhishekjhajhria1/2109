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
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import 'look_back.dart' show LookBackSheet;
import 'tasks.dart' show showTask;

/// Opens the week.
void showWeek(BuildContext context) {
  showSheet(context, (BuildContext c) => const WeekSheet());
}

class WeekSheet extends StatelessWidget {
  const WeekSheet({super.key, this.view, this.goals, this.spending});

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
    final Palette p = Skin.of(context);
    final WeekView week = view ?? CoreHost.of(context).week;
    final List<GoalRow> goals =
        this.goals ?? CoreHost.maybeOf(context)?.goals ?? const <GoalRow>[];
    final Spending money =
        spending ?? CoreHost.maybeOf(context)?.spending ?? Spending.none;
    final Health health = CoreHost.maybeOf(context)?.health ?? Health.none;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading('Look back'),
        Text(week.said, style: Typo.body.copyWith(color: p.ink, height: 1.5)),
        // **The weekly check-in** (ADR-0167): each goal's week, and the size
        // the weeks behind it suggest - the look back is where it is asked.
        if (goals.isNotEmpty) ...<Widget>[
          const SizedBox(height: 20),
          const SectionLabel('Your goals'),
          Ledger(
            children: <Widget>[
              for (final GoalRow g in goals)
                AppRow(
                  flat: true,
                  chevron: false,
                  title: g.said,
                  subtitle: g.checkIn,
                  subtitleLines: 3,
                ),
            ],
          ),
        ],
        // **Spent** (ADR-0168): the week's money in the core's sentence,
        // only when something was logged.
        if (money.total > 0) ...<Widget>[
          const SizedBox(height: 20),
          const SectionLabel('Spent'),
          Text(money.said, style: Typo.body.copyWith(color: p.ink)),
          for (final String line in money.lines)
            Text(line, style: Typo.sub.copyWith(color: p.inkSoft)),
        ],
        // **Food and water** (ADR-0171): plain facts, only when logged.
        if (health.weekLines.isNotEmpty) ...<Widget>[
          const SizedBox(height: 20),
          const SectionLabel('Food and water'),
          for (final String line in health.weekLines)
            Text(line, style: Typo.sub.copyWith(color: p.inkSoft)),
        ],
        ..._part('Kept', week.kept, more: week.keptMore),
        ..._part('Done', week.done, more: week.doneMore),
        if (week.open.isNotEmpty) ...<Widget>[
          const SizedBox(height: 20),
          const SectionLabel('Still open'),
          Ledger(
            children: <Widget>[
              for (final MoveRow row in week.open)
                AppRow(
                  flat: true,
                  title: row.title,
                  onTap: () => showTask(context, row.task),
                ),
              if (week.openMore)
                const AppRow(flat: true, chevron: false, title: 'And others'),
            ],
          ),
        ],
        if (week.practised.isNotEmpty) ...<Widget>[
          const SizedBox(height: 20),
          const SectionLabel('Practised'),
          Text(
            LookBackSheet.named(week.practised, more: week.practisedMore),
            style: Typo.body.copyWith(color: p.inkSoft, height: 1.5),
          ),
        ],
      ],
    );
  }

  static List<Widget> _part(
    String label,
    List<String> titles, {
    required bool more,
  }) => <Widget>[
    if (titles.isNotEmpty) ...<Widget>[
      const SizedBox(height: 20),
      SectionLabel(label),
      Ledger(
        children: <Widget>[
          for (final String title in titles)
            AppRow(flat: true, chevron: false, title: title),
          if (more)
            const AppRow(flat: true, chevron: false, title: 'And others'),
        ],
      ),
    ],
  ];
}

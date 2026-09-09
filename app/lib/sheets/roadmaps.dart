/// Every roadmap, as a sheet.
///
/// The same list day one shows, reached from You once a roadmap is already
/// chosen. It is a sheet rather than a block on the settings screen because
/// there are thirty-seven of them: drawn inline they were the longest thing on
/// You by a wide margin, sitting at the bottom of a page nobody scrolls to
/// browse.
///
/// **It reuses the picker's own rows rather than reimplementing them.** The
/// blurb, the count at the trailing edge, the two-line subtitle and the shelves
/// are all decisions made in ADR-0041, and a second list of the same thirty-
/// seven things with different rules is exactly how two screens start
/// disagreeing about one set of facts.
///
/// What it adds is the one thing day one cannot show: which are already yours,
/// and how much of a new one you would already have done.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';

/// Opens the roadmap list.
void showRoadmaps(BuildContext context, CoreView view) {
  showSheet(context, (BuildContext c) => RoadmapsSheet(view: view));
}

/// Chosen first, then everything else, on the shelves the content names.
class RoadmapsSheet extends StatelessWidget {
  const RoadmapsSheet({super.key, required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);

    // Chosen first, because those are the ones somebody came to check. Then the
    // rest on their own shelves, in the order the picker uses — a reader who
    // learnt where Rust was on day one should find it in the same place here.
    final List<ExamStanding> chosen = <ExamStanding>[
      for (final ExamStanding e in view.exams)
        if (e.chosen) e,
    ]..sort(_byName);

    final Map<String, List<ExamStanding>> shelves = <String, List<ExamStanding>>{};
    for (final ExamStanding e in view.exams) {
      if (e.chosen) continue;
      shelves.putIfAbsent(view.examGroup(e.id), () => <ExamStanding>[]).add(e);
    }
    for (final List<ExamStanding> on in shelves.values) {
      on.sort(_byName);
    }
    final List<String> order = shelves.keys.toList()..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Roadmaps', style: Typo.title(context).copyWith(color: p.ink)),
        const SizedBox(height: 4),
        Text(
          'Adding one is an overlay, not a restart — anything the two share is '
          'already done.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 20),
        if (chosen.isNotEmpty) ...<Widget>[
          const Heading('Yours'),
          _Shelf(exams: chosen, view: view),
          const SizedBox(height: 26),
        ],
        for (final String shelf in order) ...<Widget>[
          Heading(shelf),
          _Shelf(exams: shelves[shelf]!, view: view),
          const SizedBox(height: 26),
        ],
      ],
    );
  }

  int _byName(ExamStanding a, ExamStanding b) =>
      view.examName(a.id).toLowerCase().compareTo(
        view.examName(b.id).toLowerCase(),
      );
}

class _Shelf extends StatelessWidget {
  const _Shelf({required this.exams, required this.view});

  final List<ExamStanding> exams;
  final CoreView view;

  @override
  Widget build(BuildContext context) => Panel(
    children: <Widget>[
      for (int i = 0; i < exams.length; i++) ...<Widget>[
        if (i > 0) RowRule(inset: RowRule.forRow(context, hasTile: false)),
        _Row(exam: exams[i], view: view),
      ],
    ],
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.exam, required this.view});

  final ExamStanding exam;
  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return AppRow(
      title: view.examName(exam.id),
      // **The overlap where there is one**, because it is the only line here
      // about this reader rather than about the roadmap — and it is the number
      // that makes "an overlay, not a restart" true rather than a promise.
      // Otherwise the curator's sentence, exactly as the picker draws it.
      subtitle: !exam.chosen && exam.shares > 0
          ? '${exam.shares} shared with your syllabus'
          : view.examBlurb(exam.id),
      subtitleLines: 2,
      trailing: Text(
        exam.chosen ? 'Chosen' : '${exam.concepts}',
        maxLines: 1,
        style: exam.chosen
            ? Typo.caption.copyWith(color: p.inkFaint)
            : Typo.numeral.copyWith(color: p.inkFaint),
      ),
      chevron: false,
      // A chosen roadmap has nothing to do; the rest are one tap to add. There
      // is no "remove", and that is not an oversight — the log is append-only
      // and un-choosing an exam is a real op nobody has designed yet.
      onTap: exam.chosen
          ? null
          : () => CoreHost.actOn(
              context,
            ).act((Brain brain) => brain.chooseExam(exam.id, DateTime.now())),
    );
  }
}

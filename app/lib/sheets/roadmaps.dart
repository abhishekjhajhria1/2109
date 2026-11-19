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
import '../core/updates.dart' show CatalogEntry;
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';

/// Opens the roadmap list. With [closeOnPick] - day one - choosing one
/// closes the sheet, so the page behind says what was added with *Continue*
/// under it (ADR-0158): walked as a student, the sheet stayed open over the
/// page with no word for how to leave it, and the next tap chose a second
/// exam.
void showRoadmaps(
  BuildContext context,
  CoreView view, {
  bool closeOnPick = false,
}) {
  showSheet(
    context,
    (BuildContext c) => RoadmapsSheet(view: view, closeOnPick: closeOnPick),
  );
}

/// Chosen first, then everything else, on the shelves the content names.
class RoadmapsSheet extends StatelessWidget {
  const RoadmapsSheet({
    super.key,
    required this.view,
    this.closeOnPick = false,
  });

  final CoreView view;

  /// Whether choosing a roadmap closes the sheet. Dropping one never does.
  final bool closeOnPick;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);

    // Chosen first, because those are the ones somebody came to check. Then the
    // rest on their own shelves, in the order the picker uses — a reader who
    // learnt where Rust was on day one should find it in the same place here.
    // What shipped, then what only the database lists (ADR-0055), so a roadmap
    // written this morning is on its shelf today.
    final List<ExamStanding> all = <ExamStanding>[
      ...view.exams,
      for (final CatalogEntry c in view.catalog)
        ExamStanding(
          id: c.id,
          concepts: c.concepts,
          chosen: view.today.exams.contains(c.id),
          shares: 0,
        ),
    ];
    final List<ExamStanding> chosen = <ExamStanding>[
      for (final ExamStanding e in all)
        if (e.chosen) e,
    ]..sort(_byName);

    final Map<String, List<ExamStanding>> shelves =
        <String, List<ExamStanding>>{};
    for (final ExamStanding e in all) {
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
          _Shelf(exams: chosen, view: view, closeOnPick: closeOnPick),
          const SizedBox(height: 26),
        ],
        for (final String shelf in order) ...<Widget>[
          Heading(shelf),
          _Shelf(exams: shelves[shelf]!, view: view, closeOnPick: closeOnPick),
          const SizedBox(height: 26),
        ],
      ],
    );
  }

  int _byName(ExamStanding a, ExamStanding b) => view
      .examName(a.id)
      .toLowerCase()
      .compareTo(view.examName(b.id).toLowerCase());
}

class _Shelf extends StatelessWidget {
  const _Shelf({
    required this.exams,
    required this.view,
    this.closeOnPick = false,
  });

  final List<ExamStanding> exams;
  final CoreView view;
  final bool closeOnPick;

  @override
  Widget build(BuildContext context) {
    // What the reader holds, so each sigil lights what they already know and
    // the one they would be a third of the way through shows it before a tap.
    final Map<String, Heat> heat = <String, Heat>{
      for (final MapNode n in view.nodes) n.id: n.heat,
    };
    return Ledger(
      children: <Widget>[
        for (final ExamStanding exam in exams)
          _Row(exam: exam, view: view, heat: heat, closeOnPick: closeOnPick),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.exam,
    required this.view,
    required this.heat,
    this.closeOnPick = false,
  });

  final ExamStanding exam;
  final CoreView view;
  final Map<String, Heat> heat;
  final bool closeOnPick;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final List<String> concepts =
        view.territory.syllabi[exam.id] ?? const <String>[];
    final String trailing = view.waiting.contains(exam.id)
        ? 'When online'
        : exam.chosen
        ? 'Following'
        : exam.shares > 0
        ? '${exam.shares} SHARED'
        : '${exam.concepts}';
    return AppRow(
      flat: true,
      leading: concepts.isEmpty
          ? null
          : Sigil(concepts: concepts, heat: heat, following: exam.chosen),
      title: view.examName(exam.id),
      // The curator's sentence, exactly as the picker draws it. The overlap —
      // the one fact here about this reader rather than the roadmap — moved to
      // the trailing readout, where it is scanned down the column.
      subtitle: view.examBlurb(exam.id),
      subtitleLines: 2,
      trailing: Text(
        trailing,
        maxLines: 1,
        style: Typo.instrument.copyWith(
          // Following is the state, in ink; a count is a readout, quieter.
          color: exam.chosen ? p.ink : p.inkFaint,
        ),
      ),
      chevron: false,
      // **Every row toggles** (ADR-0055). `ExamDropped` has been in the schema
      // since ADR-0023 and no screen offered it; the second tap on the same
      // row is where it lives. Nothing learned is lost either way — only the
      // scope narrows, and tapping again brings it back.
      onTap: () {
        final CoreHostState host = CoreHost.actOn(context);
        host.act(
          (Brain brain) => exam.chosen
              ? brain.dropExam(exam.id, DateTime.now())
              : brain.chooseExam(exam.id, DateTime.now()),
        );
        // Followed and not on the phone: fetch it now (ADR-0055).
        if (!exam.chosen) host.follow(exam.id);
        if (!exam.chosen && closeOnPick) ShellScope.of(context).dismissTop();
      },
    );
  }
}

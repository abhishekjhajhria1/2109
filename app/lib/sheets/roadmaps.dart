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
import '../design/instrument.dart' show Sigil;
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';

/// Opens the roadmap list, grown out of [origin] - or, with [rise], from
/// the foot of the screen, when no row was tapped (day one's button). With
/// [closeOnPick] - day one - choosing one closes the sheet, so the page
/// behind says what was added with *Continue* under it (ADR-0158): walked
/// as a student, the sheet stayed open over the page with no word for how
/// to leave it, and the next tap chose a second exam.
void showRoadmaps(
  BuildContext origin,
  CoreView view, {
  bool closeOnPick = false,
  bool rise = false,
}) {
  showGrown(
    origin,
    title: 'Roadmaps',
    rise: rise,
    body: (BuildContext c) =>
        RoadmapsSheet(view: view, closeOnPick: closeOnPick),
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

    // What the reader holds, so each sigil lights what they already know and
    // the one they would be a third of the way through shows it before a tap.
    final Map<String, Heat> heat = <String, Heat>{
      for (final MapNode n in view.nodes) n.id: n.heat,
    };
    List<Widget> rows(List<ExamStanding> exams) => <Widget>[
      for (final ExamStanding exam in exams)
        _Row(exam: exam, view: view, heat: heat, closeOnPick: closeOnPick),
    ];

    return ListSheet(
      lead:
          'Adding one is an overlay, not a restart. Anything the two share is '
          'already done.',
      sections: <SheetSection>[
        SheetSection(label: 'Yours', rows: rows(chosen)),
        for (final String shelf in order)
          SheetSection(label: shelf, rows: rows(shelves[shelf]!)),
      ],
    );
  }

  int _byName(ExamStanding a, ExamStanding b) => view
      .examName(a.id)
      .toLowerCase()
      .compareTo(view.examName(b.id).toLowerCase());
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
    final Paper p = Paper.of(context);
    final List<String> concepts =
        view.territory.syllabi[exam.id] ?? const <String>[];
    final String trailing = view.waiting.contains(exam.id)
        ? 'When online'
        : exam.chosen
        ? 'Following'
        : exam.shares > 0
        ? '${exam.shares} shared'
        : '${exam.concepts}';
    return PaperRow(
      leading: concepts.isEmpty
          ? null
          : Sigil(concepts: concepts, heat: heat, following: exam.chosen),
      title: view.examName(exam.id),
      // The curator's sentence, exactly as the picker draws it. The overlap —
      // the one fact here about this reader rather than the roadmap — moved to
      // the trailing readout, where it is scanned down the column.
      sub: view.examBlurb(exam.id),
      subLines: 2,
      trailing: Text(
        trailing,
        maxLines: 1,
        style: PaperType.control.copyWith(
          // Following is the state, in ink; a count is a readout, quieter.
          color: exam.chosen ? p.ink : p.inkFaint,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        ),
      ),
      // **Every row toggles** (ADR-0055). `ExamDropped` has been in the schema
      // since ADR-0023 and no screen offered it; the second tap on the same
      // row is where it lives. Nothing learned is lost either way — only the
      // scope narrows, and tapping again brings it back.
      onTap: (BuildContext row) {
        final CoreHostState host = CoreHost.actOn(row);
        host.act(
          (Brain brain) => exam.chosen
              ? brain.dropExam(exam.id, DateTime.now())
              : brain.chooseExam(exam.id, DateTime.now()),
        );
        // Followed and not on the phone: fetch it now (ADR-0055).
        if (!exam.chosen) host.follow(exam.id);
        if (!exam.chosen && closeOnPick) Grown.close(row);
      },
    );
  }
}

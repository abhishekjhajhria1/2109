/// A new reader's first steps on Today (ADR-0176).
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../sheets/capture.dart';
import '../sheets/concept.dart';
import '../sheets/practice.dart' show showSkill;
import '../sheets/quarterly.dart' show showQuarterly;
import '../sheets/work_hours.dart' show showWorkHours;
import '../shell/navbar.dart';
import '../shell/shell.dart';

/// **Start here** (ADR-0176): a new reader's first steps - add a
/// timetable, keep one thing, add work hours for a reader who works
/// (ADR-0192), start improving. The owner, 10 Nov 2026,
/// said what bothered them most was that it is not clear what to do; this
/// says it, in a few rows that each make the plan real.
///
/// Every word is the core's; whether a step is done is the core's answer
/// from the log. A done step stays as a tick, so the reader sees how far
/// they came; the card goes when the core sends none - all done, or *Not
/// now*, which writes `OfferDeclined` and is for good (ADR-0157's rule).
class FirstSteps extends StatelessWidget {
  const FirstSteps({super.key, required this.steps, this.onNotNow});

  final List<FirstStep> steps;

  /// *Not now*. Null writes the decline through the core; a test passes its
  /// own.
  final VoidCallback? onNotNow;

  /// The key the core reads the decline by (`start::FIRST_STEPS_OFFER`).
  static const String offer = 'first-steps';

  void _open(BuildContext context, FirstStep step) {
    switch (step.key) {
      case 'timetable':
        showQuarterly(context);
      case 'keep':
        showCapture(context);
      case 'work':
        showWorkHours(context, CoreHost.maybeOf(context)?.life.workHours);
      case 'learn':
        final String? concept = step.concept;
        if (concept != null) showConcept(context, concept);
      case 'practise':
        final String? skill = step.skill;
        if (skill != null) showSkill(context, skill);
      case 'path':
        ShellScope.maybeOf(context)?.go(Dest.path);
    }
  }

  void _notNow(BuildContext context) {
    final VoidCallback? given = onNotNow;
    if (given != null) return given();
    CoreHost.maybeActOn(
      context,
    )?.act((Brain brain) => brain.declineOffer(offer));
    Feel.done();
  }

  @override
  Widget build(BuildContext context) {
    if (steps.isEmpty) return const SizedBox.shrink();
    // In the paper look since ADR-0205: a label with its count, an ink bar
    // on the sunk ground, paper rows, a tick for a step that is done. It was
    // the old look's title, coloured tiles and the indigo bar, on Today.
    final Paper p = Paper.of(context);
    final int done = steps.where((FirstStep s) => s.done).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaperLabel(
          'Start here',
          gutter: 0,
          trailing: Text(
            '$done of ${steps.length} done',
            style: PaperType.small.copyWith(color: p.inkSoft),
          ),
        ),
        const SizedBox(height: PaperSpace.s3),
        Semantics(
          label: '$done of ${steps.length} first steps done',
          excludeSemantics: true,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: SizedBox(
              height: 4,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  ColoredBox(color: p.sunk),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: math.max(0.04, done / steps.length),
                    child: ColoredBox(color: p.ink),
                  ),
                ],
              ),
            ),
          ),
        ),
        for (final FirstStep step in steps)
          PaperRow(
            title: step.title,
            sub: step.done ? 'Done' : step.said,
            subLines: 2,
            chevron: !step.done,
            trailing: step.done
                ? PenTick(done: true, onTap: null, label: step.title)
                : null,
            onTap: step.done ? null : (BuildContext _) => _open(context, step),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: PaperPress(
            onTap: () => _notNow(context),
            label: 'Not now: hide these steps',
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              child: Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Align(
                  alignment: Alignment.centerRight,
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    'Not now',
                    style: PaperType.control.copyWith(color: p.inkSoft),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

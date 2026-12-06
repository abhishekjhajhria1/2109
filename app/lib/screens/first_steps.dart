/// A new reader's first steps on Today (ADR-0176).
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/glyph.dart';
import '../design/hue.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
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
    final Palette p = Skin.of(context);
    final int done = steps.where((FirstStep s) => s.done).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: M.blockGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Expanded(
                child: Text(
                  'Start here',
                  style: Typo.title(context).copyWith(color: p.ink),
                ),
              ),
              Text(
                '$done of ${steps.length} done',
                style: Typo.caption.copyWith(color: p.inkSoft),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            label: '$done of ${steps.length} first steps done',
            excludeSemantics: true,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                height: 6,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    ColoredBox(color: p.inkFaint.withValues(alpha: 0.25)),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: steps.isEmpty
                          ? 0
                          : math.max(0.04, done / steps.length),
                      child: ColoredBox(color: p.accent),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Ledger(
            children: <Widget>[
              for (final FirstStep step in steps)
                AppRow(
                  flat: true,
                  leading: HueTile(
                    hue: step.done ? Hue.green : _hueOf(step.key),
                    glyph: step.done ? Glyphs.ticked : _glyphOf(step.key),
                  ),
                  title: step.title,
                  subtitle: step.done ? 'Done' : step.said,
                  subtitleLines: 2,
                  chevron: !step.done,
                  onTap: step.done ? null : () => _open(context, step),
                ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Semantics(
              button: true,
              label: 'Not now: hide these steps',
              excludeSemantics: true,
              child: Pressable(
                onTap: () => _notNow(context),
                builder: (BuildContext context, bool down, Duration follow) =>
                    Container(
                      constraints: const BoxConstraints(
                        minHeight: 44,
                        minWidth: 44,
                      ),
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(left: 12),
                      child: Text(
                        'Not now',
                        style: Typo.body.copyWith(
                          color: down ? p.ink : p.inkSoft,
                        ),
                      ),
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Hue _hueOf(String key) => switch (key) {
    'timetable' => Hue.blue,
    'keep' => Hue.orange,
    'work' => Hue.teal,
    _ => Hue.violet,
  };

  static GlyphSpec _glyphOf(String key) => switch (key) {
    'timetable' => Glyphs.calendar,
    'keep' => Glyphs.note,
    'work' => Glyphs.clock,
    _ => Glyphs.path,
  };
}

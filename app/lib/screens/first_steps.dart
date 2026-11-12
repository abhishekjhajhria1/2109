/// A new reader's first steps on Today (ADR-0176).
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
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
import '../sheets/quarterly.dart' show showQuarterly;

/// **Start here** (ADR-0176): a new reader's three first steps - add a
/// timetable, keep one thing, learn a first topic. The owner, 10 Nov 2026,
/// said what bothered them most was that it is not clear what to do; this
/// says it, in three rows that each make the plan real.
///
/// Every word is the core's; whether a step is done is the core's answer
/// from the log. A done step stays as a tick, so the reader sees how far
/// they came; the card goes when the core sends none.
class FirstSteps extends StatelessWidget {
  const FirstSteps({super.key, required this.steps});

  final List<FirstStep> steps;

  void _open(BuildContext context, FirstStep step) {
    switch (step.key) {
      case 'timetable':
        showQuarterly(context);
      case 'keep':
        showCapture(context);
      case 'learn':
        final String? concept = step.concept;
        if (concept != null) showConcept(context, concept);
    }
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
                  onTap:
                      step.done || (step.key == 'learn' && step.concept == null)
                      ? null
                      : () => _open(context, step),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static Hue _hueOf(String key) => switch (key) {
    'timetable' => Hue.blue,
    'keep' => Hue.orange,
    _ => Hue.violet,
  };

  static GlyphSpec _glyphOf(String key) => switch (key) {
    'timetable' => Glyphs.calendar,
    'keep' => Glyphs.note,
    _ => Glyphs.path,
  };
}

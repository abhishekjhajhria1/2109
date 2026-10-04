/// A line to come back to, and when (ADR-0104).
///
/// The one sentence: **when do you want this line back?**
///
/// The reader picked a line their words were found in; this asks only when.
/// One tap writes a task — *Come back to: "…"*, worded by the core — planned
/// at that time with the note and the line as where it came from. The day plan
/// places it, and the plan's nudge is the reminder. There is no second kind of
/// reminder for a line: a reminder at a time is a thing to do at a time.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/brain.dart';
import '../core/view.dart';
import '../core/when.dart';
import '../design/feel.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';

/// Opens the choice for [line] from [note].
void showComeBack(
  BuildContext context, {
  required String note,
  required String line,
  List<String> words = const <String>[],
}) {
  showSheet(
    context,
    (BuildContext c) => ComeBackSheet(note: note, line: line, words: words),
  );
}

class ComeBackSheet extends StatelessWidget {
  const ComeBackSheet({
    super.key,
    required this.note,
    required this.line,
    this.words = const <String>[],
  });

  /// The note the line is in.
  final String note;

  /// The line itself.
  final String line;

  /// Which of the reader's words it holds, said under it.
  final List<String> words;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final DateTime now = DateTime.now();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading('Come back to this'),
        Text('“$line”', style: Typo.body.copyWith(color: p.ink, height: 1.5)),
        if (words.isNotEmpty) ...<Widget>[
          const SizedBox(height: 4),
          Text(words.join(' · '), style: Typo.sub.copyWith(color: p.inkFaint)),
        ],
        const SizedBox(height: 16),
        Ledger(
          children: <Widget>[
            for (final WhenChoice choice in comeBackChoices(now))
              AppRow(
                flat: true,
                chevron: false,
                title: choice.label,
                subtitle: choice.says,
                onTap: () => _plan(context, choice.when),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'It goes into your day at that time, and the phone tells you when it '
          'comes.',
          style: Typo.sub.copyWith(color: p.inkFaint),
        ),
      ],
    );
  }

  void _plan(BuildContext context, DateTime when) {
    final CoreHostState core = CoreHost.actOn(context);
    core.act(
      (Brain brain) => brain.setTask(
        planned: when,
        note: note,
        line: line,
        at: DateTime.now(),
      ),
    );
    Feel.captured();
    // **Asked now, at the moment of value** — the reader just chose to be
    // reminded — and never at launch.
    unawaited(core.nudges.ask());
    final ShellScope shell = ShellScope.of(context);
    shell.dismissTop();
    shell.say?.call('Back ${daySaid(when, DateTime.now())}');
  }
}

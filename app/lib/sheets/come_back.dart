/// A line to come back to, and when (ADR-0104).
///
/// The one sentence: **when do you want this line back?**
///
/// The reader picked a line their words were found in; this asks only when.
/// One tap writes a task — *Come back to: "…"*, worded by the core — planned
/// at that time with the note and the line as where it came from. The day plan
/// places it, and the plan's nudge is the reminder. There is no second kind of
/// reminder for a line: a reminder at a time is a thing to do at a time.
///
/// A picker (ADR-0198): the times are rows, and a tap is the choice.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/brain.dart';
import '../core/view.dart';
import '../core/when.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';

/// Opens the choice for [line] from [note], growing out of [origin].
void showComeBack(
  BuildContext origin, {
  required String note,
  required String line,
  List<String> words = const <String>[],
}) {
  showGrown(
    origin,
    title: 'Come back to this',
    body: (BuildContext c) =>
        ComeBackSheet(note: note, line: line, words: words),
  );
}

class ComeBackSheet extends StatelessWidget {
  const ComeBackSheet({
    super.key,
    required this.note,
    required this.line,
    this.words = const <String>[],
    this.write,
  });

  /// The note the line is in.
  final String note;

  /// The line itself.
  final String line;

  /// Which of the reader's words it holds, said under it.
  final List<String> words;

  /// The time, in place of the core, in a test.
  final ValueChanged<DateTime>? write;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final CoreHostState? host = CoreHost.maybeActOn(context);
    return PickerSheet<DateTime>(
      lead: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            '“$line”',
            style: PaperType.body.copyWith(color: p.ink, height: 1.5),
          ),
          if (words.isNotEmpty)
            Text(
              words.join(' · '),
              style: PaperType.small.copyWith(color: p.inkFaint),
            ),
        ],
      ),
      options: <PickerOption<DateTime>>[
        for (final WhenChoice choice in comeBackChoices(DateTime.now()))
          PickerOption<DateTime>(choice.when, choice.label, sub: choice.says),
      ],
      note:
          'It goes into your day at that time, and the phone tells you when '
          'it comes.',
      onPick: (DateTime when) {
        final ValueChanged<DateTime>? given = write;
        if (given != null) {
          given(when);
        } else {
          if (!sheetWrite(
            host,
            (Brain brain) => brain.setTask(
              planned: when,
              note: note,
              line: line,
              at: DateTime.now(),
            ),
          )) {
            return null;
          }
          // **Asked now, at the moment of value** — the reader just chose to
          // be reminded — and never at launch.
          unawaited(host!.nudges.ask());
        }
        return Pick('Back ${daySaid(when, DateTime.now())}');
      },
    );
  }
}

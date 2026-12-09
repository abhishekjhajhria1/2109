/// The evening look-back (ADR-0138).
///
/// The one sentence: **how did today go?**
///
/// What the evening notification opens, and what Today offers after five. It
/// names what was done and what moves to tomorrow, by title and never by
/// count - a tally of a day is a score - and asks, with one tap, how the day
/// felt. Every word above the mood is the core's.
///
/// *Tomorrow* on a row moves that task's time to the same hour tomorrow, the
/// reader's own edit through the op every task edit is (`TaskSet`). The mood
/// is one tap and it is done: there is no *Save*.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';
import '../shell/shell.dart';

/// Opens the look-back for today, grown out of [origin] - or, with [rise],
/// from the window's foot, when the evening's notification opened it. Its
/// title is the core's evening greeting.
void showLookBack(BuildContext origin, {bool rise = false}) {
  final WardView? ward = CoreHost.maybeOf(origin)?.ward;
  showGrown(
    origin,
    title: ward == null ? 'Today' : LookBackSheet.titleOf(ward),
    rise: rise,
    body: (BuildContext c) => const LookBackSheet(),
  );
}

class LookBackSheet extends StatelessWidget {
  const LookBackSheet({super.key, this.view});

  /// What to draw. Null in the app, which reads the core's current answer.
  final WardView? view;

  /// The sheet's title: the core's greeting for the hour.
  static String titleOf(WardView ward) =>
      ward.hello.isEmpty ? 'Today' : ward.hello;

  /// The three answers, in the words the core reads.
  static const List<(String, String)> moods = <(String, String)>[
    ('low', 'Low'),
    ('okay', 'Okay'),
    ('good', 'Good'),
  ];

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final WardView ward = view ?? CoreHost.of(context).ward;
    final LookBackView back = ward.lookBack;
    final List<String> reviewed = back.reviewed;

    return ListSheet(
      head: Text(
        back.said,
        style: PaperType.body.copyWith(color: p.ink, height: 1.5),
      ),
      sections: <SheetSection>[
        SheetSection(
          label: 'Done today',
          rows: <Widget>[
            for (final String title in back.done) PaperRow(title: title),
            if (reviewed.isNotEmpty)
              PaperRow(
                title: 'Reviewed ${named(reviewed, more: back.reviewedMore)}',
                titleLines: 2,
              ),
          ],
        ),
        SheetSection(
          label: 'Moves to tomorrow',
          rows: <Widget>[
            for (final MoveRow move in back.moves)
              PaperRow(
                title: move.title,
                trailing: _Tomorrow(task: move.task, title: move.title),
              ),
          ],
        ),
        if (back.askMood)
          SheetSection(
            label: 'How did today feel?',
            rows: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: PaperSpace.s3),
                child: Wrap(
                  spacing: PaperSpace.s2,
                  runSpacing: PaperSpace.s2,
                  children: <Widget>[
                    for (final (String wire, String word) in moods)
                      QuietButton(
                        label: word,
                        onTap: () => _note(context, wire),
                      ),
                  ],
                ),
              ),
            ],
          ),
      ],
      note: back.askMood
          ? 'One tap. It stays on this phone, and a low day makes tomorrow '
                'lighter.'
          : null,
    );
  }

  /// `Ratios, Bayes and Fractions`, or `…, and others`.
  static String named(List<String> names, {required bool more}) {
    if (more) return '${names.join(', ')} and others';
    if (names.length == 1) return names.first;
    return '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
  }

  void _note(BuildContext context, String mood) {
    if (!sheetWrite(
      CoreHost.maybeActOn(context),
      (Brain brain) => brain.noteMood(mood),
    )) {
      return;
    }
    sheetDone(context, 'Noted. Good night.');
  }
}

/// *Tomorrow*: the task's time moved to the same hour tomorrow.
class _Tomorrow extends StatelessWidget {
  const _Tomorrow({required this.task, required this.title});

  final String task;
  final String title;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Move $title to tomorrow',
    onTap: () => _move(context),
    excludeSemantics: true,
    child: WordButton(label: 'Tomorrow', onTap: () => _move(context)),
  );

  void _move(BuildContext context) {
    final CoreHostState? core = CoreHost.maybeActOn(context);
    final TaskRow? row = core?.view?.tasks.open
        .where((TaskRow t) => t.task == task)
        .firstOrNull;
    if (row == null) return;
    DateTime? later(DateTime? at) => at?.add(const Duration(days: 1));
    final DateTime now = DateTime.now();
    final DateTime fallback = DateTime(now.year, now.month, now.day + 1, 9);
    if (!sheetWrite(
      core,
      (Brain brain) => brain.setTask(
        task: row.task,
        title: row.title,
        due: later(row.due),
        planned: later(row.planned) ?? (row.due == null ? fallback : null),
        minutes: row.minutes,
        concept: row.concept,
        // Carried, or the task would forget the line it came from and the
        // note would offer it again (ADR-0116).
        note: row.note,
        line: row.line,
        at: now,
      ),
    )) {
      return;
    }
    Feel.done();
    ShellScope.maybeOf(context)?.say?.call('$title moves to tomorrow');
  }
}

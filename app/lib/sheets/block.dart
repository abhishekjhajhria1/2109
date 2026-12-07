/// One row of the day, opened (ADR-0191): the drawing's item sheet, grown
/// out of the row that was tapped.
///
/// The title, when it is, where it came from and why it is here - every
/// word of those the core's - then the buttons its kind has, and no others:
///
/// - **review, learn, practice** - *Start*;
/// - **a class** whose attendance is kept - *I was there* and *Missed it*,
///   each a `ClassMarked`;
/// - **a task** - *Done* (`TaskDone`) and *Open To do*. There is no
///   *Not today* yet: the core has no op that moves a task off today, and
///   choosing tomorrow's time here would be a scheduling rule in Dart;
/// - **exercise** - *Done* (`ExerciseLogged`, the block's minutes) and
///   *Skip* (`ExerciseSkipped`);
/// - a rest, a break, a busy hour - nothing to press.
///
/// **A row that already stands writes nothing again.** A class is marked
/// only once it has begun (the core gives a class not yet begun no tick),
/// and a row from earlier today that is done or marked - a logged session,
/// a marked class, a done task - opens to read, not to write: a second
/// press was a second `ExerciseLogged`, a class counted twice, a task's
/// Undo marking it not done. Its tick on the row is where it is taken back.
///
/// Each button writes its op and the sheet goes home into its row, so the
/// strike lands where the eye already is.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../core/when.dart' show clockSaid;
import '../design/feel.dart';
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';
import '../shell/shell.dart';
import 'concept.dart';
import 'practice.dart';
import 'tasks.dart';

/// Writes a tick or a mark in place of the core, in a test: the op's kind
/// and its fields.
typedef BlockWrite = void Function(String kind, Map<String, Object?> fields);

/// Opens [block]'s sheet grown out of [row], the row's own context. [from]
/// is the row's Pastel fill, when it stands on one.
void showBlock(
  BuildContext row,
  DayBlock block, {
  Color? from,
  String? mark,
  VoidCallback? onReview,
  BlockWrite? write,
}) {
  showGrown(
    row,
    title: block.title,
    from: from,
    body: (BuildContext _) => BlockSheet(
      block: block,
      mark: mark,
      origin: row,
      onReview: onReview,
      write: write,
    ),
  );
}

/// The sheet's body.
class BlockSheet extends StatelessWidget {
  const BlockSheet({
    super.key,
    required this.block,
    this.mark,
    this.origin,
    this.onReview,
    this.write,
  });

  final DayBlock block;

  /// How the row reads when it is from earlier today (`Earlier.mark`):
  /// `done` and `marked` stand, and offer nothing that writes them again.
  final String? mark;

  bool get _stands => mark == 'done' || mark == 'marked';

  /// The row the sheet grew from, which outlives it: what *Start* opens
  /// after the sheet has gone home opens from there.
  final BuildContext? origin;

  /// Review over everything, from the app's root.
  final VoidCallback? onReview;

  /// The ops, in place of the core, in a test.
  final BlockWrite? write;

  /// `11:00 am to 12:00 pm`, or the start alone for a moment.
  String get _when {
    final DateTime? ends = block.ends;
    if (ends == null || !ends.isAfter(block.starts)) {
      return clockSaid(block.starts);
    }
    return '${clockSaid(block.starts)} to ${clockSaid(ends)}';
  }

  /// Writes through the core; false when it refused, and the sheet stays
  /// open on the row as it was rather than going home as if it had landed.
  static bool _act(CoreHostState? host, void Function(Brain) op) {
    if (host == null) return false;
    try {
      host.act(op);
    } on BrainError {
      Feel.refused();
      return false;
    }
    return true;
  }

  bool _write(BuildContext context, String kind, Map<String, Object?> f) {
    final BlockWrite? given = write;
    if (given != null) {
      given(kind, f);
      return true;
    }
    return _act(CoreHost.maybeActOn(context), (Brain b) => b.lifeOp(kind, f));
  }

  void _done(BuildContext context) {
    final String? task = block.task;
    if (task == null) return;
    final BlockWrite? given = write;
    final CoreHostState? host = CoreHost.maybeActOn(context);
    final ShellScope? shell = ShellScope.maybeOf(context);
    if (given != null) {
      given('task_done', <String, Object?>{'task': task, 'done': true});
    } else if (!_act(
      host,
      (Brain b) => b.markTask(task, true, DateTime.now()),
    )) {
      return;
    }
    Feel.done();
    Grown.close(
      context,
      then: () => shell?.say?.call(
        'Done',
        action: host == null ? null : 'Undo',
        onAction: host == null
            ? null
            : () => _act(
                host,
                (Brain b) => b.markTask(task, false, DateTime.now()),
              ),
      ),
    );
  }

  /// Closes the sheet, then runs [open] from the row it grew from: this
  /// sheet's context is gone by then.
  void _thenOpen(BuildContext context, void Function(BuildContext) open) {
    final BuildContext? row = origin;
    Grown.close(
      context,
      then: () {
        if (row != null && row.mounted) open(row);
      },
    );
  }

  List<Widget> _buttons(BuildContext context) {
    switch (block.kind) {
      case 'review':
        return <Widget>[
          InkButton(
            label: 'Start',
            wide: true,
            onTap: () => Grown.close(context, then: onReview),
          ),
        ];
      case 'learn' when block.concept != null:
        final String concept = block.concept!;
        return <Widget>[
          InkButton(
            label: 'Start',
            wide: true,
            onTap: () =>
                _thenOpen(context, (BuildContext c) => showConcept(c, concept)),
          ),
        ];
      case 'practice' when block.skill != null:
        final String skill = block.skill!;
        return <Widget>[
          InkButton(
            label: 'Start',
            wide: true,
            onTap: () =>
                _thenOpen(context, (BuildContext c) => showSkill(c, skill)),
          ),
        ];
      case 'class' when block.course != null && block.tick != null && !_stands:
        final String course = block.course!;
        void mark(bool attended) {
          if (!_write(context, 'class_marked', <String, Object?>{
            'course': course,
            'attended': attended,
          })) {
            return;
          }
          Feel.done();
          Grown.close(context);
        }
        return <Widget>[
          InkButton(label: 'I was there', wide: true, onTap: () => mark(true)),
          const SizedBox(height: PaperSpace.s2),
          QuietButton(label: 'Missed it', onTap: () => mark(false)),
        ];
      case 'task' when block.task != null:
        return <Widget>[
          if (!_stands) ...<Widget>[
            InkButton(label: 'Done', wide: true, onTap: () => _done(context)),
            const SizedBox(height: PaperSpace.s2),
          ],
          QuietButton(
            label: 'Open To do',
            onTap: () => _thenOpen(context, showTasks),
          ),
        ];
      case 'exercise' when !_stands:
        return <Widget>[
          InkButton(
            label: 'Done',
            wide: true,
            onTap: () {
              if (!_write(context, 'exercise_logged', <String, Object?>{
                'minutes': block.minutes,
              })) {
                return;
              }
              Feel.done();
              Grown.close(context);
            },
          ),
          const SizedBox(height: PaperSpace.s2),
          QuietButton(
            label: 'Skip',
            onTap: () {
              if (!_write(
                context,
                'exercise_skipped',
                const <String, Object?>{},
              )) {
                return;
              }
              Grown.close(context);
            },
          ),
        ];
      default:
        return const <Widget>[];
    }
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final List<Widget> buttons = _buttons(context);
    final String? from = block.from;
    final String? kind = block.fillWord;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(_when, style: PaperType.body.copyWith(color: p.inkSoft)),
        if (kind != null || from != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              <String>[?kind, ?from].join(' · '),
              style: PaperType.small.copyWith(color: p.inkFaint),
            ),
          ),
        if (block.why.isNotEmpty) ...<Widget>[
          const SizedBox(height: PaperSpace.s4),
          Text(block.why, style: PaperType.body.copyWith(color: p.ink)),
        ],
        if (buttons.isNotEmpty) ...<Widget>[
          const SizedBox(height: PaperSpace.s5),
          ...buttons,
        ],
      ],
    );
  }
}

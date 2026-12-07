/// One deadline from Today's *Due soon*, opened (feat-deadlines): the
/// drawing's tap sheet, grown out of its row as a day row's is.
///
/// Every sentence is the core's: when it is due (`long`), where it came from
/// (`from`, beside its kind word), and when the phone will ring for it
/// (`reminds`, ADR-0193). Then, for a task:
///
/// - **Done** - `TaskDone`, with Undo at the foot, as a day row's sheet;
/// - **Later** - the task's own sheet, where the reader picks when to be
///   reminded. The app does not choose a later time here: that would be a
///   scheduling rule in Dart, and a time the reader picks replaces both
///   derived rings (ADR-0193), so it should be one they chose.
///
/// The exam opens to read: it has no tick and nothing to write.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';
import '../shell/shell.dart';
import 'block.dart' show BlockWrite;
import 'tasks.dart' show showTask;

/// Opens [item]'s sheet grown out of [row], the row's own context. [from]
/// is the row's Pastel fill, when it stands on one.
void showDue(BuildContext row, DueSoon item, {Color? from, BlockWrite? write}) {
  showGrown(
    row,
    title: item.title,
    from: from,
    body: (BuildContext _) => DueSheet(item: item, origin: row, write: write),
  );
}

/// The sheet's body.
class DueSheet extends StatelessWidget {
  const DueSheet({super.key, required this.item, this.origin, this.write});

  final DueSoon item;

  /// The row the sheet grew from, which outlives it: *Later* opens the
  /// task's own sheet from there once this one has gone home.
  final BuildContext? origin;

  /// The ops, in place of the core, in a test.
  final BlockWrite? write;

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

  void _done(BuildContext context, String task) {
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

  void _later(BuildContext context, String task) {
    final BuildContext? row = origin;
    Grown.close(
      context,
      then: () {
        if (row != null && row.mounted) showTask(row, task);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final String? task = item.task;
    final String? kind = item.fillWord;
    final String? from = item.from;
    final String? reminds = item.reminds;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          item.long.isNotEmpty ? item.long : item.said,
          style: PaperType.body.copyWith(
            color: item.overdue ? p.ink : p.inkSoft,
          ),
        ),
        if (kind != null || from != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              <String>[?kind, ?from].join(' · '),
              style: PaperType.small.copyWith(color: p.inkFaint),
            ),
          ),
        if (reminds != null) ...<Widget>[
          const SizedBox(height: PaperSpace.s4),
          Text(reminds, style: PaperType.body.copyWith(color: p.ink)),
        ],
        if (task != null) ...<Widget>[
          const SizedBox(height: PaperSpace.s5),
          InkButton(
            label: 'Done',
            wide: true,
            onTap: () => _done(context, task),
          ),
          const SizedBox(height: PaperSpace.s2),
          QuietButton(label: 'Later', onTap: () => _later(context, task)),
        ],
      ],
    );
  }
}

/// Someone to get back to, opened from Today's *Get back to* group
/// (ADR-0194): the drawing's person sheet, grown out of its row as a day
/// row's is.
///
/// Every sentence is the core's: when and where they wrote (`wrote`) and
/// when the phone will ring for them (`reminds`). Then:
///
/// - **Open WhatsApp** - only when the core says the chat can be opened and
///   the person is one of the reader's picked people with a number
///   (ADR-0182): the chat itself, through the core's `chat_link`. Nothing is
///   typed into it and nothing is sent;
/// - **Replied** - `TaskDone`, with Undo at the foot;
/// - **Later** - the task's own sheet, where the reader picks the time. A
///   time they pick is the one ring (ADR-0194).
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/messages.dart';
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
void showGetBack(
  BuildContext row,
  GetBack item, {
  Color? from,
  BlockWrite? write,
  String? number,
}) {
  showGrown(
    row,
    title: item.person,
    from: from,
    body: (BuildContext _) =>
        GetBackSheet(item: item, origin: row, write: write, number: number),
  );
}

/// The sheet's body.
class GetBackSheet extends StatelessWidget {
  const GetBackSheet({
    super.key,
    required this.item,
    this.origin,
    this.write,
    this.number,
  });

  final GetBack item;

  /// The row the sheet grew from, which outlives it: *Later* opens the
  /// task's own sheet from there once this one has gone home.
  final BuildContext? origin;

  /// The ops, in place of the core, in a test.
  final BlockWrite? write;

  /// The person's number, in place of the phone's picked people, in a test.
  final String? number;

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

  /// The number to open the chat with: one of the reader's picked people
  /// whose name is this person's, with a number.
  String? _number(BuildContext context) {
    if (number != null) return number;
    final Picked? picked = CoreHost.maybeActOn(
      context,
    )?.messaging.named(item.person);
    return picked == null || picked.number.isEmpty ? null : picked.number;
  }

  void _replied(BuildContext context) {
    final BlockWrite? given = write;
    final CoreHostState? host = CoreHost.maybeActOn(context);
    final ShellScope? shell = ShellScope.maybeOf(context);
    final String task = item.task;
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

  void _later(BuildContext context) {
    final BuildContext? row = origin;
    Grown.close(
      context,
      then: () {
        if (row != null && row.mounted) showTask(row, item.task);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final String? open = item.open;
    final String? number = open == null ? null : _number(context);
    final bool opens = open != null && number != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (item.own case final String own)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(own, style: PaperType.body.copyWith(color: p.ink)),
          ),
        Text(item.wrote, style: PaperType.body.copyWith(color: p.inkSoft)),
        const SizedBox(height: PaperSpace.s4),
        Text(item.reminds, style: PaperType.body.copyWith(color: p.ink)),
        const SizedBox(height: PaperSpace.s5),
        if (opens) ...<Widget>[
          InkButton(
            label: open,
            wide: true,
            onTap: () {
              final CoreHostState? host = CoreHost.maybeActOn(context);
              if (host != null) unawaited(host.openChat(number, ''));
            },
          ),
          const SizedBox(height: PaperSpace.s2),
          QuietButton(label: 'Replied', onTap: () => _replied(context)),
        ] else
          InkButton(
            label: 'Replied',
            wide: true,
            onTap: () => _replied(context),
          ),
        const SizedBox(height: PaperSpace.s2),
        QuietButton(label: 'Later', onTap: () => _later(context)),
      ],
    );
  }
}

/// *While you were busy* (ADR-0182), in *Needs you* since ADR-0184: who wrote,
/// what each message is, what Saekhi did, and replies to send in one tap -
/// or *Reply later*, which puts the person on Today's *Get back to*
/// (ADR-0194) with the app and the time, never the message.
///
/// Every word is the core's (`brain_messages_with`) except the message itself,
/// which is the sender's, shown as the notification showed it. **Nothing here
/// sends without a tap**: a reply goes back through the conversation's own
/// Reply button while it is there, else opens the reader's app with the words
/// in it. *Done* deletes everything caught.
library;

import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter/widgets.dart';

import '../core/answers.dart' show TaskReply, TaskRow;
import '../core/brain.dart';
import '../core/messages.dart';
import '../core/view.dart';
import '../core/when.dart';
import '../design/feel.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../sheets/life.dart' show Act;
import '../shell/shell.dart';

/// The card, or nothing when nothing was caught.
class WhileBusy extends StatelessWidget {
  const WhileBusy({super.key, this.messaging, this.open});

  /// The phone's messaging, by default the core host's; a test hands one in.
  final Messaging? messaging;

  /// The open tasks, by default the core's answer; a test hands them in.
  final List<TaskRow>? open;

  @override
  Widget build(BuildContext context) {
    final Messaging? m = messaging ?? CoreHost.maybeActOn(context)?.messaging;
    if (m == null) return const SizedBox.shrink();
    final List<TaskRow> tasks =
        open ?? CoreHost.maybeOf(context)?.tasks.open ?? const <TaskRow>[];
    return ListenableBuilder(
      listenable: m,
      builder: (BuildContext context, _) {
        final BusyDigest? d = m.digest;
        if (d == null || d.rows.isEmpty) return const SizedBox.shrink();
        final Palette p = Skin.of(context);
        return Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Heading('While you were busy'),
              Text(d.said, style: Typo.body.copyWith(color: p.ink)),
              const SizedBox(height: 12),
              Panel(
                children: <Widget>[
                  for (final BusyRow row in d.rows)
                    _Row(row: row, messaging: m, open: tasks),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Act(label: 'Done', onTap: () => unawaited(m.clear())),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Row extends StatefulWidget {
  const _Row({required this.row, required this.messaging, required this.open});

  final BusyRow row;
  final Messaging messaging;

  /// The open tasks the core answered with.
  final List<TaskRow> open;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  BusyRow get row => widget.row;
  Messaging get messaging => widget.messaging;

  /// Whether this person is already on Today's *Get back to*: an open task
  /// the core recorded with their name and app. Read from the core's answer,
  /// not kept here, so it still holds when the card is built again - a flag
  /// in this state was lost on the way back to *Needs you*, and a second tap
  /// put them on Today twice.
  bool get _waiting => widget.open.any(
    (TaskRow t) =>
        t.reply?.person == row.who && (t.reply?.app ?? '') == row.app,
  );

  /// *Reply later* (ADR-0194): who wrote, the app and when - never what they
  /// said - as someone to get back to on Today. The message itself is still
  /// deleted with the rest, after a day or on *Done*.
  void _later(BuildContext context) {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;
    String? made;
    try {
      host.act(
        (Brain b) => made = b.setTask(
          reply: TaskReply(
            person: row.who,
            app: row.app,
            wrote: row.at,
            via: row.done == 'replied' ? 'told' : 'busy',
          ),
          at: DateTime.now(),
        ),
      );
    } on BrainError {
      Feel.refused();
      return;
    }
    final String? id = made;
    if (id == null) return;
    Feel.done();
    ShellScope.maybeOf(context)?.say?.call(
      'On Today, to get back to',
      action: 'Undo',
      onAction: () => host.act((Brain b) => b.dropTask(id, DateTime.now())),
    );
  }

  /// The reply the reader picked: back the way the message came, else their
  /// app with the words in it, else on the clipboard to paste.
  Future<void> _send(BuildContext context, String words) async {
    final ShellScope? shell = ShellScope.maybeOf(context);
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (await messaging.reply(row.who, words)) {
      Feel.done();
      shell?.say?.call('Sent to ${row.who}');
      return;
    }
    final Picked? person = messaging.named(row.who);
    if (person != null && person.number.isNotEmpty) {
      await host?.openChat(person.number, words);
      return;
    }
    await Clipboard.setData(ClipboardData(text: words));
    shell?.say?.call('Copied - paste it to ${row.who} in ${row.app}');
  }

  void _list(BuildContext context, String task) {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;
    try {
      host.act(
        (Brain b) => b.addIntention('remember to $task', DateTime.now()),
      );
    } on BrainError {
      Feel.refused();
      return;
    }
    Feel.done();
    ShellScope.maybeOf(context)?.say?.call('Added to To do');
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final String? task = row.task;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            '${row.who} · ${row.app} · ${clockSaid(row.at)}',
            style: Typo.sub.copyWith(color: p.inkSoft),
          ),
          const SizedBox(height: 4),
          Text(
            row.said,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Typo.body.copyWith(color: p.ink),
          ),
          if (row.done == 'replied') ...<Widget>[
            const SizedBox(height: 4),
            Text(
              'Told you\'d reply later.',
              style: Typo.sub.copyWith(color: p.inkSoft),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final String words in row.replies)
                Act(
                  label: words,
                  soft: true,
                  onTap: () => unawaited(_send(context, words)),
                ),
              if (task != null)
                Act(label: 'Add to To do', onTap: () => _list(context, task)),
              if (!_waiting)
                Act(label: 'Reply later', onTap: () => _later(context)),
            ],
          ),
        ],
      ),
    );
  }
}

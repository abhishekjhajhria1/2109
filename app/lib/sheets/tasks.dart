/// What the reader means to do (ADR-0103).
///
/// The one sentence: **what have I said I would do, and when?**
///
/// A line to write one down, the open ones soonest first, and the few most
/// recently done. **Nothing here is counted.** No tally of what was done, no
/// percentage of the list, no streak of days with everything ticked — a list of
/// things done is a record, and a number made from it is a score (ADR-0103
/// section 5). The day plan on Today is where these are given a time; this is
/// where they are kept.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../core/when.dart';
import '../design/feel.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/prefs.dart' show Segmented;
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'note.dart';

/// Opens the list.
void showTasks(BuildContext context) {
  showSheet(context, (BuildContext c) => const TasksSheet());
}

/// Opens one task: done, a time, or off the list.
void showTask(BuildContext context, String task) {
  showSheet(context, (BuildContext c) => TaskSheet(task: task));
}

class TasksSheet extends StatefulWidget {
  const TasksSheet({super.key, this.view, this.now});

  /// The answers to draw from. Null reads the host's; a sheet with no host —
  /// the camera, a test — draws an empty list rather than failing.
  final CoreView? view;

  /// The moment the dates are said from. Null in the app, where it is now;
  /// the camera fixes it, or "today at 7 pm" makes a golden that fails every
  /// morning.
  final DateTime? now;

  @override
  State<TasksSheet> createState() => _TasksSheetState();
}

class _TasksSheetState extends State<TasksSheet> {
  final TextEditingController _title = TextEditingController();

  /// Which deadline the next task gets: none, or one of [dueChoices]' labels.
  String _due = _anyTime;

  /// What the core said when it refused, shown under the field.
  String? _refused;

  static const String _anyTime = 'Any time';

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _add() {
    final String title = _title.text.trim();
    if (title.isEmpty) return;
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (core == null) return;
    final DateTime now = DateTime.now();
    final DateTime? due = _due == _anyTime
        ? null
        : dueChoices(now).firstWhere((WhenChoice c) => c.label == _due).when;
    try {
      core.act((Brain brain) => brain.setTask(title: title, due: due, at: now));
    } on BrainError catch (refused) {
      setState(() => _refused = refused.message);
      return;
    }
    Feel.captured();
    // **Cleared only once it is in the log**, so a refusal leaves what was
    // typed where it was (nothing typed is lost).
    _title.clear();
    setState(() {
      _refused = null;
      _due = _anyTime;
    });
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final TasksView tasks =
        (widget.view ?? CoreHost.maybeOf(context))?.tasks ?? TasksView.none;
    final DateTime now = widget.now ?? DateTime.now();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading('Things to do'),
        Text(
          'Anything you mean to do, with a date or without. The ones with a '
          'date are planned into your day.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 16),
        Writing(
          controller: _title,
          hint: 'What needs doing',
          onChanged: (String _) {
            if (_refused != null) setState(() => _refused = null);
          },
        ),
        const SizedBox(height: 12),
        Segmented<String>(
          options: <String>[
            _anyTime,
            for (final WhenChoice c in dueChoices(now)) c.label,
          ],
          selected: _due,
          label: (String option) => option,
          onChanged: (String option) => setState(() => _due = option),
        ),
        if (_refused != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(_refused!, style: Typo.sub.copyWith(color: p.ink)),
        ],
        const SizedBox(height: 4),
        // **A row, not a ledger**: the date control above already ends in a
        // rule, and a ledger's own would draw a second one a few points
        // under it.
        AppRow(
          flat: true,
          chevron: false,
          title: 'Add it',
          subtitle: _due == _anyTime
              ? 'No date yet'
              : 'Due ${dueChoices(now).firstWhere((WhenChoice c) => c.label == _due).says}',
          onTap: _add,
        ),
        if (tasks.open.isNotEmpty) ...<Widget>[
          const SizedBox(height: M.blockGap),
          const SectionLabel('Still to do'),
          Ledger(
            children: <Widget>[
              for (final TaskRow t in tasks.open)
                AppRow(
                  flat: true,
                  title: t.title,
                  subtitle: taskSaid(t, now),
                  onTap: () => showTask(context, t.task),
                ),
            ],
          ),
        ],
        if (tasks.done.isNotEmpty) ...<Widget>[
          const SizedBox(height: M.blockGap),
          const SectionLabel('Done lately'),
          Ledger(
            children: <Widget>[
              for (final TaskRow t in tasks.done)
                AppRow(
                  flat: true,
                  title: t.title,
                  subtitle: 'Done',
                  onTap: () => showTask(context, t.task),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// A task's dates and where it came from, in one line.
String taskSaid(TaskRow t, DateTime now) {
  final List<String> parts = <String>[
    if (t.planned != null) 'Planned ${daySaid(t.planned!, now)}',
    if (t.due != null) 'Due ${daySaid(t.due!, now)}',
    if (t.note != null) 'From ${t.noteTitle ?? 'a note'}',
  ];
  return parts.isEmpty ? 'No date' : parts.join(' · ');
}

/// One task, and the four honest answers to it.
///
/// One tap writes the op and closes the sheet, as the remind sheet does: there
/// is no Save to forget. **None of the answers is louder than the others** —
/// taking something off the list is as real an answer as doing it.
class TaskSheet extends StatelessWidget {
  const TaskSheet({super.key, required this.task, this.view});

  final String task;

  /// The answers to draw from; null reads the host's.
  final CoreView? view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final TaskRow? t = (view ?? CoreHost.maybeOf(context))?.tasks.find(task);
    // Dropped on another device while this was open: nothing left to decide.
    if (t == null) {
      return Text(
        'This is no longer on your list.',
        style: Typo.body.copyWith(color: p.inkSoft),
      );
    }
    final DateTime now = DateTime.now();
    final String? line = t.line;
    final String? note = t.note;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          t.title,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: Typo.title(context).copyWith(color: p.ink),
        ),
        const SizedBox(height: 4),
        Text(taskSaid(t, now), style: Typo.body.copyWith(color: p.inkSoft)),
        if (line != null) ...<Widget>[
          const SizedBox(height: 12),
          Text('“$line”', style: Typo.body.copyWith(color: p.ink, height: 1.5)),
        ],
        const SizedBox(height: 16),
        Ledger(
          children: <Widget>[
            if (!t.done)
              AppRow(
                flat: true,
                chevron: false,
                title: 'Done',
                subtitle: 'Off today’s plan, kept under done',
                onTap: () {
                  Feel.done();
                  _answer(
                    context,
                    (Brain b) => b.markTask(t.task, true, DateTime.now()),
                    said: 'Done',
                    undo: (Brain b) =>
                        b.markTask(t.task, false, DateTime.now()),
                  );
                },
              )
            else
              AppRow(
                flat: true,
                chevron: false,
                title: 'Not done after all',
                subtitle: 'Back on the list',
                onTap: () => _answer(
                  context,
                  (Brain b) => b.markTask(t.task, false, DateTime.now()),
                ),
              ),
            if (!t.done)
              for (final WhenChoice choice in comeBackChoices(now))
                AppRow(
                  flat: true,
                  chevron: false,
                  title: choice.label,
                  subtitle: 'Plan it for ${choice.says}',
                  onTap: () {
                    _answer(
                      context,
                      (Brain b) => b.setTask(
                        task: t.task,
                        title: t.title,
                        due: t.due,
                        planned: choice.when,
                        minutes: t.minutes,
                        concept: t.concept,
                        note: t.note,
                        line: t.line,
                        at: DateTime.now(),
                      ),
                    );
                    unawaited(CoreHost.maybeActOn(context)?.nudges.ask());
                  },
                ),
            if (note != null)
              AppRow(
                flat: true,
                title: 'Open the note',
                subtitle: t.noteTitle ?? 'Where the line came from',
                onTap: () {
                  ShellScope.of(context).dismissTop();
                  showNote(context, note);
                },
              ),
            AppRow(
              flat: true,
              chevron: false,
              title: 'Take it off the list',
              subtitle: 'Not doing it. Nothing is counted against you.',
              onTap: () => _answer(
                context,
                (Brain b) => b.dropTask(t.task, DateTime.now()),
                said: 'Off the list',
                // **Written again, whole**, rather than an "undrop" op that
                // does not exist: a `TaskSet` after a `TaskDropped` is the
                // task back, and the log keeps both.
                // Done is its own op, so a task that was done comes back done.
                undo: (Brain b) {
                  b.setTask(
                    task: t.task,
                    title: t.title,
                    due: t.due,
                    planned: t.planned,
                    minutes: t.minutes,
                    concept: t.concept,
                    note: t.note,
                    line: t.line,
                    at: DateTime.now(),
                  );
                  if (t.done) b.markTask(t.task, true, DateTime.now());
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Writes the answer through the one write path and closes - and, for an
  /// answer that can be taken back, says so at the foot with the way back
  /// (`mobile-ux`: undo beats confirm).
  static void _answer(
    BuildContext context,
    void Function(Brain) op, {
    String? said,
    void Function(Brain)? undo,
  }) {
    final CoreHostState core = CoreHost.actOn(context);
    final ShellScope shell = ShellScope.of(context);
    core.act(op);
    shell.dismissTop();
    if (said != null) {
      shell.say?.call(
        said,
        action: undo == null ? null : 'Undo',
        onAction: undo == null ? null : () => core.act(undo),
      );
    }
  }
}

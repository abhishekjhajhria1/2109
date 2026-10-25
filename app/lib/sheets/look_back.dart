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
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';

/// Opens the look-back for today.
void showLookBack(BuildContext context) {
  showSheet(context, (BuildContext c) => const LookBackSheet());
}

class LookBackSheet extends StatelessWidget {
  const LookBackSheet({super.key, this.view});

  /// What to draw. Null in the app, which reads the core's current answer.
  final WardView? view;

  /// The three answers, in the words the core reads.
  static const List<(String, String)> moods = <(String, String)>[
    ('low', 'Low'),
    ('okay', 'Okay'),
    ('good', 'Good'),
  ];

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final WardView ward = view ?? CoreHost.of(context).ward;
    final LookBackView back = ward.lookBack;
    final List<String> reviewed = back.reviewed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Heading(ward.hello.isEmpty ? 'Today' : ward.hello),
        Text(back.said, style: Typo.body.copyWith(color: p.ink, height: 1.5)),
        if (back.done.isNotEmpty || reviewed.isNotEmpty) ...<Widget>[
          const SizedBox(height: 20),
          const SectionLabel('Done today'),
          Ledger(
            children: <Widget>[
              for (final String title in back.done)
                AppRow(flat: true, chevron: false, title: title),
              if (reviewed.isNotEmpty)
                AppRow(
                  flat: true,
                  chevron: false,
                  title:
                      'Reviewed ${_named(reviewed, more: back.reviewedMore)}',
                ),
            ],
          ),
        ],
        if (back.moves.isNotEmpty) ...<Widget>[
          const SizedBox(height: 20),
          const SectionLabel('Moves to tomorrow'),
          Ledger(
            children: <Widget>[
              for (final MoveRow move in back.moves)
                AppRow(
                  flat: true,
                  chevron: false,
                  title: move.title,
                  trailing: _Tomorrow(task: move.task, title: move.title),
                ),
            ],
          ),
        ],
        if (back.askMood) ...<Widget>[
          const SizedBox(height: 20),
          const SectionLabel('How did today feel?'),
          Row(
            children: <Widget>[
              for (final (String wire, String word) in moods) ...<Widget>[
                Expanded(
                  child: _Mood(word: word, onTap: () => _note(context, wire)),
                ),
                if (wire != moods.last.$1) const SizedBox(width: 10),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'One tap. It stays on this phone, and a low day makes tomorrow '
            'lighter.',
            style: Typo.sub.copyWith(color: p.inkFaint),
          ),
        ],
      ],
    );
  }

  /// `Ratios, Bayes and Fractions`, or `…, and others`.
  static String _named(List<String> names, {required bool more}) {
    if (more) return '${names.join(', ')} and others';
    if (names.length == 1) return names.first;
    return '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
  }

  void _note(BuildContext context, String mood) {
    CoreHost.actOn(context).act((Brain brain) => brain.noteMood(mood));
    Feel.captured();
    final ShellScope shell = ShellScope.of(context);
    shell.dismissTop();
    shell.say?.call('Noted. Good night.');
  }
}

/// One of the three answers: a word in a well, the whole of it the target.
class _Mood extends StatelessWidget {
  const _Mood({required this.word, required this.onTap});

  final String word;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      button: true,
      label: word,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        builder: (BuildContext context, bool down, Duration follow) => Pressed(
          down: down,
          follow: follow,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.rule, width: M.hair),
            ),
            child: Text(
              word,
              style: weighted(Typo.body, 600).copyWith(color: p.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// *Tomorrow*: the task's time moved to the same hour tomorrow.
class _Tomorrow extends StatelessWidget {
  const _Tomorrow({required this.task, required this.title});

  final String task;
  final String title;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      button: true,
      label: 'Move $title to tomorrow',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => _move(context),
        builder: (BuildContext context, bool down, Duration follow) => Pressed(
          down: down,
          follow: follow,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            child: Text(
              'Tomorrow',
              style: weighted(Typo.label, 600).copyWith(color: p.accent),
            ),
          ),
        ),
      ),
    );
  }

  void _move(BuildContext context) {
    final CoreHostState core = CoreHost.actOn(context);
    final TaskRow? row = core.view?.tasks.open
        .where((TaskRow t) => t.task == task)
        .firstOrNull;
    if (row == null) return;
    DateTime? later(DateTime? at) => at?.add(const Duration(days: 1));
    final DateTime now = DateTime.now();
    final DateTime fallback = DateTime(now.year, now.month, now.day + 1, 9);
    core.act(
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
    );
    Feel.captured();
    ShellScope.of(context).say?.call('$title moves to tomorrow');
  }
}

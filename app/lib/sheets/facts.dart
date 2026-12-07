/// What a page the reader handed over holds that they may act on (plan step
/// M33, ADR-0151): the block the screenshot and PDF reviews draw.
///
/// The one sentence: **in this page, here is what you can do something
/// with.** The core read every fact and the line it came from; this says each
/// in a row and hands it to the right place - the calendar, the list, the
/// browser, the dialler, the email app, the clipboard, the map.
///
/// ## Nothing is written until a tap
///
/// Showing a fact writes nothing, and the page itself is not kept unless the
/// reader taps Keep. *Remind me* is a task, written on its tap and undone from
/// the toast; *Add to calendar* hands the date to the calendar app, which
/// writes it when they save it there; the rest open another app or copy.
/// One-time codes and card numbers never reach this file: the core left them
/// out, and only says how many.
library;

import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/calendar.dart';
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
import 'found_date.dart' show foundDateSaid;

/// The facts in a page, or nothing at all when there are none.
class FactsBlock extends StatelessWidget {
  const FactsBlock({super.key, required this.facts, this.onRemind});

  final Facts facts;

  /// Puts a found date on the list and answers the task's id; the core by
  /// default. A test hands one in.
  final String? Function(FoundDate date, DateTime? planned)? onRemind;

  @override
  Widget build(BuildContext context) {
    if (facts.isEmpty) return const SizedBox.shrink();
    final Palette p = Skin.of(context);
    final DateTime now = DateTime.now();
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (facts.dates.isNotEmpty || facts.facts.isNotEmpty) ...<Widget>[
            const Heading('Found in this'),
            Ledger(
              children: <Widget>[
                for (final FoundDate date in facts.dates)
                  AppRow(
                    flat: true,
                    title: date.title,
                    subtitle: foundDateSaid(date, now),
                    onTap: () => showSheet(
                      context,
                      (BuildContext _) =>
                          _DateChoices(date: date, onRemind: onRemind),
                    ),
                  ),
                for (final Fact fact in facts.facts) _FactRow(fact: fact),
              ],
            ),
          ],
          if (facts.withheld > 0) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              facts.withheld == 1
                  ? 'A one-time code or card number was left out.'
                  : '${facts.withheld} one-time codes or card numbers were '
                        'left out.',
              style: Typo.caption.copyWith(color: p.inkFaint),
            ),
          ],
        ],
      ),
    );
  }
}

/// What a row says a fact is, in the reader's words.
String factKind(Fact fact) => switch (fact.kind) {
  'link' => switch (fact.label) {
    'form' => 'A form',
    'meeting' => 'A meeting link',
    'document' => 'A document',
    'video' => 'A video',
    _ => 'A link',
  },
  'phone' => 'Phone',
  'email' => 'Email',
  'amount' => 'Amount',
  'reference' => fact.label ?? 'Number',
  'address' => 'Address',
  _ => fact.kind,
};

class _FactRow extends StatelessWidget {
  const _FactRow({required this.fact});

  final Fact fact;

  @override
  Widget build(BuildContext context) {
    final String kind = factKind(fact);
    final bool link = fact.kind == 'link';
    // A link's row leads with what it is and shows where it really goes; the
    // others lead with the fact itself.
    return AppRow(
      flat: true,
      title: link ? kind : fact.said,
      subtitle: link ? fact.said : kind,
      subtitleLines: 1,
      trailing: _Copy(value: fact.value),
      onTap: () => _act(context, fact),
    );
  }
}

Future<void> _act(BuildContext context, Fact fact) async {
  final bool opened = switch (fact.kind) {
    'link' => canOpenPage && await openPage(fact.value),
    'phone' => await openDial(fact.value),
    'email' => await openWrite(fact.value),
    'address' => await openPlace(fact.value),
    _ => false,
  };
  if (opened || !context.mounted) return;
  // Amounts and numbers are copied, and so is anything no app took.
  await _copy(context, fact.value);
}

Future<void> _copy(BuildContext context, String value) async {
  await Clipboard.setData(ClipboardData(text: value));
  if (!context.mounted) return;
  Feel.done();
  ShellScope.maybeOf(context)?.say?.call('Copied');
}

class _Copy extends StatelessWidget {
  const _Copy({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    // **Its own node**, or a screen reader hears "Copy" as part of the row
    // and a double tap opens the link instead of copying it.
    return Semantics(
      container: true,
      button: true,
      label: 'Copy',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _copy(context, value),
        child: Container(
          constraints: BoxConstraints(
            minHeight: M.touch * drawScale(context),
            minWidth: M.touch,
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            'Copy',
            style: weighted(Typo.caption, 600).copyWith(color: p.accent),
          ),
        ),
      ),
    );
  }
}

/// A found date's two choices: the calendar, or a reminder.
class _DateChoices extends StatelessWidget {
  const _DateChoices({required this.date, this.onRemind});

  final FoundDate date;
  final String? Function(FoundDate date, DateTime? planned)? onRemind;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final DateTime now = DateTime.now();
    // The latest reminder still ahead comes first from the core: an hour
    // before, or that morning.
    final DateReminder? first = date.remind.isEmpty ? null : date.remind.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Heading(date.deadline ? 'A deadline' : 'A date'),
        Text(date.title, style: Typo.title(context).copyWith(color: p.ink)),
        const SizedBox(height: 4),
        Text(
          foundDateSaid(date, now),
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 18),
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              chevron: false,
              title: first == null ? 'Add to To do' : 'Remind me',
              subtitle: first?.label ?? 'With its date',
              onTap: () => _remind(context, first?.at),
            ),
            if (canOpenPage)
              AppRow(
                flat: true,
                chevron: false,
                title: 'Add to calendar',
                subtitle: 'Your calendar app saves it',
                onTap: () async {
                  final ShellScope shell = ShellScope.of(context);
                  final bool opened = await addToCalendar(date);
                  if (!opened) {
                    shell.say?.call('No calendar app took it.');
                    return;
                  }
                  shell.dismissTop();
                },
              ),
          ],
        ),
      ],
    );
  }

  void _remind(BuildContext context, DateTime? planned) {
    final ShellScope shell = ShellScope.of(context);
    String? made;
    final String? Function(FoundDate, DateTime?)? given = onRemind;
    if (given != null) {
      made = given(date, planned);
    } else {
      final CoreHostState? host = CoreHost.maybeActOn(context);
      if (host == null) return;
      try {
        host.act(
          (Brain brain) => made = brain.setTask(
            title: date.title,
            due: date.deadline ? date.due : null,
            planned: planned,
            line: date.line,
            at: DateTime.now(),
          ),
        );
      } on BrainError {
        Feel.refused();
        return;
      }
      // **Asked now, at the moment of value**, and never at launch.
      unawaited(host.nudges.ask());
    }
    final String? task = made;
    if (task == null) return;
    Feel.done();
    shell.dismissTop();
    final CoreHostState? host = CoreHost.maybeActOn(context);
    shell.say?.call(
      'Added to To do',
      action: host == null ? null : 'Undo',
      onAction: host == null
          ? null
          : () => host.act((Brain b) => b.dropTask(task, DateTime.now())),
    );
  }
}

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
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';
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
    final Paper p = Paper.of(context);
    final DateTime now = DateTime.now();
    return Padding(
      padding: const EdgeInsets.only(top: PaperSpace.s5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (facts.dates.isNotEmpty || facts.facts.isNotEmpty) ...<Widget>[
            const PaperLabel('Found in this', gutter: 0),
            for (final FoundDate date in facts.dates)
              PaperRow(
                title: date.title,
                sub: foundDateSaid(date, now),
                chevron: true,
                onTap: (BuildContext row) => showGrown(
                  row,
                  title: date.title,
                  body: (BuildContext _) =>
                      DateChoicesSheet(date: date, onRemind: onRemind),
                ),
              ),
            for (final Fact fact in facts.facts) _FactRow(fact: fact),
          ],
          if (facts.withheld > 0) ...<Widget>[
            const SizedBox(height: PaperSpace.s3),
            Text(
              facts.withheld == 1
                  ? 'A one-time code or card number was left out.'
                  : '${facts.withheld} one-time codes or card numbers were '
                        'left out.',
              style: PaperType.small.copyWith(color: p.inkFaint),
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
    return PaperRow(
      title: link ? kind : fact.said,
      sub: link ? fact.said : kind,
      trailing: _Copy(value: fact.value),
      onTap: (BuildContext row) => _act(row, fact),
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
    void copy() => _copy(context, value);
    // **Its own node**, or a screen reader hears "Copy" as part of the row
    // and a double tap opens the link instead of copying it.
    return Semantics(
      container: true,
      button: true,
      label: 'Copy',
      onTap: copy,
      excludeSemantics: true,
      child: WordButton(label: 'Copy', onTap: copy),
    );
  }
}

/// A found date's two choices: a reminder, or the calendar. Opened from
/// its row in [FactsBlock], grown out of it.
class DateChoicesSheet extends StatelessWidget {
  const DateChoicesSheet({super.key, required this.date, this.onRemind});

  final FoundDate date;
  final String? Function(FoundDate date, DateTime? planned)? onRemind;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final DateTime now = DateTime.now();
    // The latest reminder still ahead comes first from the core: an hour
    // before, or that morning.
    final DateReminder? first = date.remind.isEmpty ? null : date.remind.first;
    return ListSheet(
      head: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            date.deadline ? 'A deadline' : 'A date',
            style: PaperType.small.copyWith(color: p.inkSoft),
          ),
          Text(
            foundDateSaid(date, now),
            style: PaperType.body.copyWith(color: p.ink),
          ),
          const SizedBox(height: PaperSpace.s2),
          Text(
            '“${date.line}”',
            style: PaperType.small.copyWith(color: p.inkSoft, height: 1.4),
          ),
        ],
      ),
      sections: <SheetSection>[
        SheetSection(
          rows: <Widget>[
            PaperRow(
              title: first == null ? 'Add to To do' : 'Remind me',
              sub: first?.label ?? 'With its date',
              subLines: 2,
              onTap: (BuildContext row) => _remind(row, first?.at),
            ),
            if (canAddToCalendar)
              PaperRow(
                title: 'Add to calendar',
                sub: 'Your calendar opens with it filled in',
                subLines: 2,
                onTap: _calendar,
              ),
          ],
        ),
      ],
      note: 'Nothing is written until you choose.',
    );
  }

  Future<void> _calendar(BuildContext context) async {
    final ShellScope? shell = ShellScope.maybeOf(context);
    final bool opened = await addToCalendar(date);
    if (!context.mounted) return;
    if (!opened) {
      shell?.say?.call('No calendar app took it.');
      return;
    }
    Grown.close(context);
  }

  void _remind(BuildContext context, DateTime? planned) {
    String? made;
    final String? Function(FoundDate, DateTime?)? given = onRemind;
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (given != null) {
      made = given(date, planned);
    } else {
      if (!sheetWrite(
        host,
        (Brain brain) => made = brain.setTask(
          title: date.title,
          due: date.deadline ? date.due : null,
          planned: planned,
          line: date.line,
          at: DateTime.now(),
        ),
      )) {
        return;
      }
      // **Asked now, at the moment of value**, and never at launch.
      unawaited(host!.nudges.ask());
    }
    final String? task = made;
    if (task == null) return;
    sheetDone(
      context,
      'Added to To do',
      action: host == null ? null : 'Undo',
      onAction: host == null
          ? null
          : () =>
                sheetWrite(host, (Brain b) => b.dropTask(task, DateTime.now())),
    );
  }
}

/// A date found in what the reader kept, and what can be done with it
/// (ADR-0111).
///
/// The one sentence: **this date - on your calendar, or a reminder?**
///
/// The core read it out of a note's words and sent everything this draws: what
/// it is, when it begins and ends, where, the sentence for the calendar entry,
/// and the times it could be a reminder at. This file says the date in the
/// reader's own way and decides nothing else.
///
/// ## Nothing is written until a tap
///
/// Finding the date wrote nothing. *Add to calendar* hands it to the reader's
/// calendar app, which writes the event when they save it there; *Remind me*
/// is a task; *Hide* is the one op a found date has, and it is undone from the
/// toast rather than confirmed.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/calendar.dart';
import '../core/view.dart';
import '../core/when.dart';
import '../design/feel.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'note.dart';

/// Opens [date]. [inNote] is true when it was opened from its own note, so
/// the sheet does not offer the note the reader is already in. [after] runs
/// once something was written, for a sheet below that holds its own reading.
void showFoundDate(
  BuildContext context,
  FoundDate date, {
  bool inNote = false,
  VoidCallback? after,
}) {
  showSheet(
    context,
    (BuildContext c) =>
        FoundDateSheet(date: date, inNote: inNote, after: after),
  );
}

/// When, and where, in one line: `By Sat 31 Oct`, `Fri 23 Oct · 6 pm · Hall
/// B`, and the reminder when there is one.
String foundDateSaid(FoundDate date, DateTime now) {
  final String when = dateSaid(
    date.start,
    allDay: date.allDay,
    days: date.days,
    now: now,
  );
  final String? place = date.place;
  final DateTime? reminded = date.reminded;
  return <String>[
    date.deadline ? 'By $when' : when,
    ?place,
    if (reminded != null) 'reminder ${daySaid(reminded, now)}',
  ].join(' · ');
}

/// One date in a list: what it is, then when and where.
class FoundDateRow extends StatelessWidget {
  const FoundDateRow({
    super.key,
    required this.date,
    this.inNote = false,
    this.after,
  });

  final FoundDate date;
  final bool inNote;
  final VoidCallback? after;

  @override
  Widget build(BuildContext context) => AppRow(
    flat: true,
    title: date.title,
    subtitle: foundDateSaid(date, DateTime.now()),
    onTap: () => showFoundDate(context, date, inNote: inNote, after: after),
  );
}

class FoundDateSheet extends StatelessWidget {
  const FoundDateSheet({
    super.key,
    required this.date,
    this.inNote = false,
    this.after,
  });

  final FoundDate date;
  final bool inNote;
  final VoidCallback? after;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final DateTime now = DateTime.now();
    final DateTime? reminded = date.reminded;
    final String? place = date.place;
    final String from = date.noteTitle == null
        ? 'From your notes'
        : 'From “${date.noteTitle}”';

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
        const SizedBox(height: 10),
        Text(
          '“${date.line}”',
          style: Typo.sub.copyWith(color: p.inkFaint, height: 1.4),
        ),
        Text(from, style: Typo.caption.copyWith(color: p.inkFaint)),
        const SizedBox(height: 16),
        Ledger(
          children: <Widget>[
            if (canAddToCalendar)
              AppRow(
                flat: true,
                title: 'Add to calendar',
                subtitle: 'Your calendar opens with it filled in',
                onTap: () => _calendar(context),
                chevron: false,
              ),
            if (place != null && canAddToCalendar)
              AppRow(
                flat: true,
                title: 'Open in Maps',
                subtitle: place,
                onTap: () => _map(context, place),
                chevron: false,
              ),
            if (!inNote)
              AppRow(
                flat: true,
                title: 'Open the note',
                subtitle: date.noteTitle ?? 'Untitled',
                onTap: () => showNote(context, date.note),
              ),
          ],
        ),
        if (reminded == null && date.remind.isNotEmpty) ...<Widget>[
          const SizedBox(height: 20),
          const Heading('Remind me'),
          Ledger(
            children: <Widget>[
              for (final DateReminder choice in date.remind)
                AppRow(
                  flat: true,
                  chevron: false,
                  title: choice.label,
                  subtitle: daySaid(choice.at, now),
                  onTap: () => _remind(context, choice.at),
                ),
            ],
          ),
        ],
        if (reminded != null) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            'A reminder is set for ${daySaid(reminded, now)}. It is on your '
            'list of things to do.',
            style: Typo.sub.copyWith(color: p.inkFaint),
          ),
        ],
        const SizedBox(height: 20),
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              chevron: false,
              title: 'Hide',
              subtitle: 'Not a date, or not one to be offered',
              onTap: () => _hide(context),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Read from your note on this phone. Nothing was sent anywhere to find '
          'it.',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
      ],
    );
  }

  Future<void> _calendar(BuildContext context) async {
    final ShellScope? shell = ShellScope.maybeOf(context);
    final bool opened = await addToCalendar(date);
    if (!opened) {
      shell?.say?.call(
        'No calendar app answered. The date is still in your note.',
      );
    }
  }

  Future<void> _map(BuildContext context, String place) async {
    final ShellScope? shell = ShellScope.maybeOf(context);
    if (!await openPlace(place)) {
      shell?.say?.call('No map app answered.');
    }
  }

  void _remind(BuildContext context, DateTime at) {
    final CoreHostState core = CoreHost.actOn(context);
    core.act(
      (Brain brain) => brain.remindOfFoundDate(
        noteId: date.note,
        blockId: date.block,
        said: date.said,
        remind: at,
        at: DateTime.now(),
      ),
    );
    Feel.captured();
    // **Asked now, at the moment of value** - the reader just chose to be
    // reminded - and never at launch.
    unawaited(core.nudges.ask());
    after?.call();
    final ShellScope shell = ShellScope.of(context);
    shell.dismissTop();
    shell.say?.call('Reminder ${daySaid(at, DateTime.now())}');
  }

  /// Hidden at once, and offered back from the toast. **Undo beats confirm**:
  /// hiding a date loses nothing, so nothing is asked.
  void _hide(BuildContext context) {
    final CoreHostState core = CoreHost.actOn(context);
    void hide(bool hidden) => core.act(
      (Brain brain) => brain.hideFoundDate(
        noteId: date.note,
        blockId: date.block,
        said: date.said,
        hidden: hidden,
        at: DateTime.now(),
      ),
    );
    hide(true);
    after?.call();
    final ShellScope shell = ShellScope.of(context);
    shell.dismissTop();
    shell.say?.call(
      'Hidden',
      action: 'Undo',
      onAction: () {
        hide(false);
        after?.call();
      },
    );
  }
}

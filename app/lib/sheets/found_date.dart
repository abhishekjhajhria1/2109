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
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';
import '../shell/shell.dart';
import 'note.dart';

/// Opens [date], grown out of [origin]. [inNote] is true when it was opened
/// from its own note, so the sheet does not offer the note the reader is
/// already in. [after] runs once something was written, for a sheet below
/// that holds its own reading.
void showFoundDate(
  BuildContext origin,
  FoundDate date, {
  bool inNote = false,
  VoidCallback? after,
}) {
  showGrown(
    origin,
    title: date.title,
    body: (BuildContext c) =>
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
    final Paper p = Paper.of(context);
    final DateTime now = DateTime.now();
    final DateTime? reminded = date.reminded;
    final String? place = date.place;
    final String from = date.noteTitle == null
        ? 'From your notes'
        : 'From “${date.noteTitle}”';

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
          Text(from, style: PaperType.small.copyWith(color: p.inkFaint)),
          if (reminded != null) ...<Widget>[
            const SizedBox(height: PaperSpace.s2),
            Text(
              'A reminder is set for ${daySaid(reminded, now)}. It is on your '
              'list of things to do.',
              style: PaperType.small.copyWith(color: p.inkSoft),
            ),
          ],
        ],
      ),
      sections: <SheetSection>[
        SheetSection(
          rows: <Widget>[
            if (canAddToCalendar)
              PaperRow(
                title: 'Add to calendar',
                sub: 'Your calendar opens with it filled in',
                onTap: _calendar,
              ),
            if (place != null && canAddToCalendar)
              PaperRow(
                title: 'Open in Maps',
                sub: place,
                onTap: (BuildContext row) => _map(row, place),
              ),
            if (!inNote)
              PaperRow(
                title: 'Open the note',
                sub: date.noteTitle ?? 'Untitled',
                chevron: true,
                onTap: (BuildContext row) => showNote(row, date.note),
              ),
          ],
        ),
        if (reminded == null)
          SheetSection(
            label: 'Remind me',
            rows: <Widget>[
              for (final DateReminder choice in date.remind)
                PaperRow(
                  title: choice.label,
                  sub: daySaid(choice.at, now),
                  onTap: (BuildContext row) => _remind(row, choice.at),
                ),
            ],
          ),
        SheetSection(
          rows: <Widget>[
            PaperRow(
              title: 'Hide',
              sub: 'Not a date, or not one to be offered',
              onTap: _hide,
            ),
          ],
        ),
      ],
      note:
          'Read from your note on this phone. Nothing was sent anywhere to find '
          'it.',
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
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (!sheetWrite(
      core,
      (Brain brain) => brain.remindOfFoundDate(
        noteId: date.note,
        blockId: date.block,
        said: date.said,
        remind: at,
        at: DateTime.now(),
      ),
    )) {
      return;
    }
    // **Asked now, at the moment of value** - the reader just chose to be
    // reminded - and never at launch.
    unawaited(core!.nudges.ask());
    after?.call();
    sheetDone(context, 'Reminder ${daySaid(at, DateTime.now())}');
  }

  /// Hidden at once, and offered back from the toast. **Undo beats confirm**:
  /// hiding a date loses nothing, so nothing is asked.
  void _hide(BuildContext context) {
    final CoreHostState? core = CoreHost.maybeActOn(context);
    bool hide(bool hidden) => sheetWrite(
      core,
      (Brain brain) => brain.hideFoundDate(
        noteId: date.note,
        blockId: date.block,
        said: date.said,
        hidden: hidden,
        at: DateTime.now(),
      ),
    );
    if (!hide(true)) return;
    after?.call();
    sheetDone(
      context,
      'Hidden',
      action: 'Undo',
      onAction: () {
        if (hide(false)) after?.call();
      },
    );
  }
}

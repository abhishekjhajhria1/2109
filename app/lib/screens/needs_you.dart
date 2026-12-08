/// **Needs you** (ADR-0184): everything on Today that waits on one tap from
/// the reader, behind one row.
///
/// Today had grown a card for almost every feature - while you were busy,
/// what you asked to watch, Saekhi's own offers, ready for your go-ahead, a
/// class at risk, what's in the way, what can wait - each right when it was
/// added, and together they pushed the day itself down the screen. They are
/// the same kind of thing: something prepared that wants a yes, a reply or a
/// choice. So they live here, in the order they were on Today, and Today
/// draws one row that says how many there are and of what.
///
/// **Nothing about what is shown changed.** Each card reads the same core
/// answer and writes the same op on the same tap; this file only moved
/// them. The count is the sum of what those cards would draw, read through
/// each card's own filter, so the row and the sheet cannot disagree. The
/// row is absent when nothing waits, which is most of the day - an empty
/// row would be a door to nothing.
///
/// **A list on the list template** since ADR-0198: the sheet grows out of
/// the row on Today that was tapped, each card is a section under the name
/// Today's row gave it, and a row that opens something - a note, Settings,
/// the week - stacks it on top, so *Needs you* is still here after.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/messages.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/motion.dart' show ease, reduced;
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../sheets/look_back.dart' show showLookBack;
import '../sheets/settings.dart' show SettingsGroup, showSettings;
import '../sheets/ward.dart' show kindSaid;
import '../sheets/week.dart' show showWeek;
import '../shell/grow.dart';
import '../shell/shell.dart' show ShellScope;
import 'can_wait.dart';
import 'desk.dart' show openResurfaced;
import 'ready.dart';
import 'today_life.dart';
import 'watching.dart';
import 'while_busy.dart';

/// The kinds, as Today's rows say them and the sheet's sections are named -
/// one set of words, so Today's picture for a kind cannot drift from it.
abstract final class NeedsKind {
  static const String busy = 'While you were busy';
  static const String ready = 'Ready for your go-ahead';
  static const String way = "What's in the way";
  static const String watch = 'What you watch';
  static const String wait = 'What can wait';
}

/// What waits on the reader, by kind, in the sheet's order. Kinds with
/// nothing waiting are left out.
List<(String, int)> needsYou(
  BuildContext context,
  CoreView view, {
  int busy = 0,
}) {
  final Set<String> ready = readyKeys(view);
  return <(String, int)>[
    (NeedsKind.busy, busy),
    (NeedsKind.ready, view.ready.length),
    (NeedsKind.way, TodayLife.taps(view.life, ready)),
    (NeedsKind.watch, Watching.found(context).length),
    (
      view.ward.name,
      wardCount(view.ward, back: backHere(view), week: view.week),
    ),
    (NeedsKind.wait, _waits(view.day) ? 1 : 0),
  ].where(((String, int) k) => k.$2 > 0).toList();
}

/// Whether the day holds things that can wait, with the core's sentence.
bool _waits(DayView day) => day.canWait.isNotEmpty && day.canWaitSaid != null;

/// The tasks and courses already in *Ready for your go-ahead*, which the
/// week's cards do not draw a second time (ADR-0157).
Set<String> readyKeys(CoreView view) => <String>{
  for (final Offer o in view.ready) ?(o.task ?? o.course),
};

/// The thing come back to, unless Today already draws it in its own *Come
/// back to* section (ADR-0196): one note is never offered twice on a
/// screen, as [readyKeys] keeps a task out of the week's cards. Whether the
/// section is there is the core's answer; this only declines to repeat it.
Resurfaced? backHere(CoreView view) =>
    view.day.sections.any((DaySection s) => s.key == 'come_back')
    ? null
    : view.resurfaced;

/// The busy digest's row count, kept up to date as messages are caught.
Widget _withBusy(
  BuildContext context,
  Messaging? given,
  Widget Function(BuildContext, int) builder,
) {
  final Messaging? m = given ?? CoreHost.maybeActOn(context)?.messaging;
  if (m == null) return builder(context, 0);
  return ListenableBuilder(
    listenable: m,
    builder: (BuildContext c, _) => builder(c, m.digest?.rows.length ?? 0),
  );
}

/// Opens *Needs you*, grown out of the row on Today that was tapped.
void showNeedsYou(BuildContext origin) => showGrown(
  origin,
  title: 'Needs you',
  body: (BuildContext _) => const NeedsYouSheet(),
);

/// The sheet: every card that waits on a tap, live - a card answered here
/// goes from here, and the row on Today counts down behind it.
class NeedsYouSheet extends StatelessWidget {
  const NeedsYouSheet({super.key, this.view, this.messaging});

  /// The core's answer; the live one by default, a literal one in a test.
  final CoreView? view;

  final Messaging? messaging;

  @override
  Widget build(BuildContext context) {
    final CoreView v = view ?? CoreHost.of(context);
    return _withBusy(context, messaging, (BuildContext context, int busy) {
      final Paper p = Paper.of(context);
      final Set<String> ready = readyKeys(v);
      // **What was answered goes, and the list closes over it** (ADR-0158):
      // the height eases shut and what is below rises to meet it, rather
      // than jumping.
      return AnimatedSize(
        duration: PaperMs.of(reduced(context) ? PaperMs.fade : PaperMs.rowIn),
        curve: ease,
        alignment: Alignment.topCenter,
        child: ListSheet(
          empty: 'Nothing waits on you. Anything new will be here.',
          sections: <SheetSection>[
            SheetSection(
              label: NeedsKind.busy,
              rows: <Widget>[if (busy > 0) WhileBusy(messaging: messaging)],
            ),
            SheetSection(
              label: NeedsKind.ready,
              trailing: v.ready.length > 1
                  ? Text(
                      '${v.ready.length}',
                      style: PaperType.label.copyWith(
                        color: p.inkFaint,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    )
                  : null,
              rows: <Widget>[
                if (v.ready.isNotEmpty)
                  ReadyList(offers: v.ready, asks: v.life.ask),
              ],
            ),
            SheetSection(
              label: NeedsKind.way,
              rows: <Widget>[
                if (TodayLife.taps(v.life, ready) > 0)
                  TodayLife(life: v.life, ready: ready),
              ],
            ),
            SheetSection(
              label: NeedsKind.watch,
              rows: Watching.rows(Watching.found(context)),
            ),
            // Named as Today's row names it: a bare name says nothing.
            SheetSection(
              label: 'From ${v.ward.name}',
              rows: wardRows(v.ward, back: backHere(v), week: v.week),
            ),
            SheetSection(
              label: NeedsKind.wait,
              rows: <Widget>[if (_waits(v.day)) CanWait(day: v.day)],
            ),
          ],
        ),
      );
    });
  }
}

/// How many things the assistant's own section offers - the rows *Needs
/// you* counts (ADR-0184). The week's offer and its *Not now* are one
/// thing.
int wardCount(
  WardView ward, {
  Resurfaced? back,
  WeekView week = WeekView.none,
}) =>
    (back != null ? 1 : 0) +
    (ward.setting == null && ward.hello.isNotEmpty ? 1 : 0) +
    (week.offer ? 1 : 0) +
    (week.due ? 1 : 0) +
    (ward.part == 'evening' && ward.setting != null ? 1 : 0) +
    ward.paused.length;

/// The assistant's own section (ADR-0138): only what it has to offer now -
/// one of the reader's own things back when it matters (ADR-0130), the
/// week on its review day (ADR-0131), the evening's look back, a kind of
/// message it stopped. **Absent beats empty**: set up, in the morning and
/// the afternoon, with nothing paused, there are no rows.
List<Widget> wardRows(
  WardView ward, {
  Resurfaced? back,
  WeekView week = WeekView.none,
}) {
  final bool meet = ward.setting == null && ward.hello.isNotEmpty;
  final bool evening = ward.part == 'evening' && ward.setting != null;
  return <Widget>[
    if (back != null)
      PaperRow(
        title: back.title,
        sub: 'Back to this · ${back.why}',
        subLines: 2,
        chevron: true,
        onTap: (BuildContext row) => openResurfaced(row, back),
      ),
    if (meet)
      PaperRow(
        title: 'A brief each morning, a look back each evening',
        titleLines: 2,
        sub: '${ward.name} says nothing until you choose when',
        subLines: 2,
        chevron: true,
        onTap: (BuildContext row) =>
            showSettings(row, at: SettingsGroup.assistant),
      ),
    // **Offered once**, after two weeks of use (ADR-0131): either answer is
    // remembered and the row does not come back.
    if (week.offer) ...<Widget>[
      PaperRow(
        title: 'A quiet look back at your week',
        titleLines: 2,
        sub:
            'Each ${week.day}: what you kept, did and practised, by name. Tap '
            'to turn it on',
        subLines: 2,
        onTap: (BuildContext row) => _answerWeek(row, true),
      ),
      PaperRow(
        title: 'Not now',
        sub: 'It stays in Settings if you want it later',
        onTap: (BuildContext row) => _answerWeek(row, false),
      ),
    ],
    if (week.due)
      PaperRow(
        title: 'Look back at your week',
        sub: week.said,
        subLines: 2,
        chevron: true,
        onTap: showWeek,
      ),
    if (evening)
      PaperRow(
        title: 'Look back at today',
        sub: ward.lookBack.said,
        subLines: 2,
        chevron: true,
        onTap: showLookBack,
      ),
    for (final String kind in ward.paused)
      PaperRow(
        title: '${kindSaid[kind] ?? kind} stopped',
        sub: 'The last five went unopened. Start it again in Settings',
        subLines: 2,
        chevron: true,
        onTap: (BuildContext row) =>
            showSettings(row, at: SettingsGroup.assistant),
      ),
  ];
}

/// The reader's answer to the week's one offer (ADR-0131).
void _answerWeek(BuildContext context, bool on) {
  final DateTime now = DateTime.now();
  if (!sheetWrite(
    CoreHost.maybeActOn(context),
    (Brain brain) => on
        ? brain.enableFeature('weekly_review', now)
        : brain.dismissFeature('weekly_review', now),
  )) {
    return;
  }
  Feel.done();
  if (on) {
    ShellScope.maybeOf(context)?.say?.call('Look back at your week is on.');
  }
}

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
/// **Nothing about what is shown changed.** Each card is the same widget,
/// reading the same core answer, writing the same op on the same tap; this
/// file only moves them. The count is the sum of what those cards would
/// draw, read through each card's own filter, so the row and the sheet
/// cannot disagree. The row is absent when nothing waits, which is most of
/// the day - an empty row would be a door to nothing.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/messages.dart';
import '../core/view.dart';
import '../design/atmosphere.dart';
import '../design/glyph.dart';
import '../design/hue.dart';
import '../design/instrument.dart' show Ledger, SectionLabel;
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../sheets/look_back.dart' show showLookBack;
import '../sheets/settings.dart' show SettingsGroup, showSettings;
import '../sheets/ward.dart' show kindSaid;
import '../sheets/week.dart' show showWeek;
import '../shell/sheet.dart';
import '../shell/shell.dart' show ShellScope;
import 'can_wait.dart';
import 'desk.dart' show openResurfaced;
import 'ready.dart';
import 'today_life.dart';
import 'watching.dart';
import 'while_busy.dart';

/// What waits on the reader, by kind, in the sheet's order. Kinds with
/// nothing waiting are left out.
List<(String, int)> needsYou(
  BuildContext context,
  CoreView view, {
  int busy = 0,
}) {
  final Set<String> ready = readyKeys(view);
  final int canWait =
      view.day.canWait.isNotEmpty && view.day.canWaitSaid != null ? 1 : 0;
  return <(String, int)>[
    ('While you were busy', busy),
    ('Ready for your go-ahead', view.ready.length),
    ("What's in the way", TodayLife.taps(view.life, ready)),
    ('What you watch', Watching.found(context).length),
    (
      view.ward.name,
      WardCard.count(view.ward, back: backHere(view), week: view.week),
    ),
    ('What can wait', canWait),
  ].where(((String, int) k) => k.$2 > 0).toList();
}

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

/// The one row on Today, or nothing.
class NeedsYouRow extends StatelessWidget {
  const NeedsYouRow({super.key, required this.view, this.messaging});

  final CoreView view;

  /// The phone's messaging, by default the core host's; a test hands one in.
  final Messaging? messaging;

  /// The row's title for [n] things.
  static String title(int n) =>
      n == 1 ? '1 thing needs you' : '$n things need you';

  @override
  Widget build(BuildContext context) => _withBusy(context, messaging, (
    BuildContext context,
    int busy,
  ) {
    final List<(String, int)> kinds = needsYou(context, view, busy: busy);
    final int n = kinds.fold(0, (int sum, (String, int) k) => sum + k.$2);
    // Answered things go and the row closes over them, as the go-ahead list
    // always did (ADR-0158), rather than jumping.
    return AnimatedSize(
      duration: travel(context, D.whisperOut),
      curve: ease,
      alignment: Alignment.topCenter,
      child: n == 0
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Frost(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 2,
                ),
                child: AppRow(
                  flat: true,
                  leading: HueTile(hue: Hue.cyan, glyph: Glyphs.inbox),
                  title: title(n),
                  subtitle: kinds.map(((String, int) k) => k.$1).join(' · '),
                  subtitleLines: 2,
                  onTap: () => showNeedsYou(context),
                ),
              ),
            ),
    );
  });
}

/// Opens *Needs you*.
void showNeedsYou(BuildContext context) =>
    showSheet(context, (BuildContext c) => const NeedsYouSheet());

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
    final Palette p = Skin.of(context);
    return _withBusy(context, messaging, (BuildContext context, int busy) {
      final bool empty = needsYou(context, v, busy: busy).isEmpty;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Heading('Needs you'),
          if (empty)
            Text(
              'Nothing waits on you. Anything new will be here.',
              style: Typo.body.copyWith(color: p.inkSoft),
            ),
          WhileBusy(messaging: messaging),
          ReadyList(offers: v.ready, asks: v.life.ask),
          TodayLife(life: v.life, ready: readyKeys(v), part: LifePart.taps),
          const Watching(),
          WardCard(ward: v.ward, back: backHere(v), week: v.week),
          CanWait(day: v.day),
        ],
      );
    });
  }
}

/// Ward (ADR-0138): only what it has to offer now. In *Needs you* since
/// ADR-0184.
///
/// **Absent beats empty.** Set up, in the morning and the afternoon, with
/// nothing paused, this draws nothing - the day below is the brief.
class WardCard extends StatelessWidget {
  const WardCard({
    super.key,
    required this.ward,
    this.back,
    this.week = WeekView.none,
  });

  /// How many things this card offers - the rows *Needs you* counts
  /// (ADR-0184). The week's offer and its *Not now* are one thing.
  static int count(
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

  final WardView ward;

  /// The week, offered all of its review day (ADR-0131).
  final WeekView week;

  /// One of the reader's own things, back when it matters (ADR-0130).
  final Resurfaced? back;

  @override
  Widget build(BuildContext context) {
    final bool meet = ward.setting == null && ward.hello.isNotEmpty;
    final bool evening = ward.part == 'evening' && ward.setting != null;
    final Resurfaced? back = this.back;
    final bool weekly = week.due;
    final bool offerWeek = week.offer;
    if (!meet &&
        !evening &&
        !weekly &&
        !offerWeek &&
        ward.paused.isEmpty &&
        back == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: M.blockGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionLabel(ward.name),
          Ledger(
            children: <Widget>[
              if (back != null)
                AppRow(
                  flat: true,
                  title: back.title,
                  subtitle: 'Back to this · ${back.why}',
                  subtitleLines: 2,
                  onTap: () => openResurfaced(context, back),
                ),
              if (meet)
                AppRow(
                  flat: true,
                  title: 'A brief each morning, a look back each evening',
                  subtitle: '${ward.name} says nothing until you choose when',
                  subtitleLines: 2,
                  onTap: () => showSettings(context, at: SettingsGroup.butler),
                ),
              // **Offered once**, after two weeks of use (ADR-0131): either
              // answer is remembered and the row does not come back.
              if (offerWeek) ...<Widget>[
                AppRow(
                  flat: true,
                  chevron: false,
                  title: 'A quiet look back at your week',
                  subtitle:
                      'Each ${week.day}: what you kept, did and practised, by '
                      'name. Tap to turn it on',
                  subtitleLines: 2,
                  onTap: () => _answerWeek(context, true),
                ),
                AppRow(
                  flat: true,
                  chevron: false,
                  title: 'Not now',
                  subtitle: 'It stays in Settings if you want it later',
                  onTap: () => _answerWeek(context, false),
                ),
              ],
              if (weekly)
                AppRow(
                  flat: true,
                  leading: HueTile(hue: Hue.cyan, glyph: Glyphs.bars),
                  title: 'Look back at your week',
                  subtitle: week.said,
                  subtitleLines: 2,
                  onTap: () => showWeek(context),
                ),
              if (evening)
                AppRow(
                  flat: true,
                  leading: HueTile(hue: Hue.indigo, glyph: Glyphs.moon),
                  title: 'Look back at today',
                  subtitle: ward.lookBack.said,
                  subtitleLines: 2,
                  onTap: () => showLookBack(context),
                ),
              for (final String kind in ward.paused)
                AppRow(
                  flat: true,
                  title: '${kindSaid[kind] ?? kind} stopped',
                  subtitle:
                      'The last five went unopened. Start it again in '
                      'Settings',
                  subtitleLines: 2,
                  onTap: () => showSettings(context, at: SettingsGroup.butler),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The reader's answer to the week's one offer (ADR-0131).
void _answerWeek(BuildContext context, bool on) {
  final DateTime now = DateTime.now();
  CoreHost.actOn(context).act(
    (Brain brain) => on
        ? brain.enableFeature('weekly_review', now)
        : brain.dismissFeature('weekly_review', now),
  );
  if (on) ShellScope.of(context).say?.call('Look back at your week is on.');
}

/// Naming the day an exam is sat.
///
/// **This is the one thing that gives the outlook a horizon.** Until a
/// `GoalSet` op exists, `brain_outlook` answers `has_date: false` and every
/// number in it is zero — which is the honest answer rather than an empty one.
/// A horizon nobody named is not a horizon, and decay measured against a date
/// the reader never gave would be a deadline the app invented for them.
///
/// ## Why a calendar, when the routine gets four buttons
///
/// `_Routine` in You offers *Morning, Midday, Evening, Night* on purpose: a
/// picker asking for 07:34 asks a precision nobody has about their own habits.
/// An exam date is the opposite kind of fact. People know it exactly, it is
/// printed on an admit card, and offering *in about two months* would be the
/// app being vague about something the reader is certain of.
///
/// So: a real month, hand-drawn, no Material. The rules it keeps —
///
/// - **The past is not offered.** An exam sat yesterday is not an exam, and
///   the core already refuses to report a rising "at risk" count towards a date
///   behind you. Better to make it unreachable than to accept it and clamp.
/// - **Nothing lands until a day is tapped.** Paging through months writes
///   nothing; there is no Save button to forget to press and no half-written
///   state to leave behind.
/// - **No year picker.** Arrows page a month at a time and go as far as anybody
///   wants; a year control would be a third dimension on a sheet that has one
///   decision on it.
///
/// A picker (ADR-0198): a tap on a day writes it, closes and says the day.
/// The grid is drawn in the Paper look - the chosen day in ink, the past in
/// faint ink and untappable.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/brain.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/paper/kit.dart';
import '../design/paper/pict.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';
import '../shell/shell.dart';

/// Opens the day picker for [examId], named [examName] on screen, growing
/// out of [origin].
///
/// [current] is the day already set, if there is one, so the sheet opens on
/// that month with it marked rather than on today with nothing.
void showExamDay(
  BuildContext origin,
  String examId,
  String examName, {
  DateTime? current,
}) {
  showGrown(
    origin,
    title: 'When do you sit $examName?',
    body: (BuildContext c) =>
        ExamDaySheet(examId: examId, examName: examName, current: current),
  );
}

/// The month grid, and the one tap that writes the op.
class ExamDaySheet extends StatefulWidget {
  const ExamDaySheet({
    super.key,
    required this.examId,
    required this.examName,
    required this.current,
    this.write,
  });

  /// The exam the date belongs to. An op names an exam, because a reader with
  /// two syllabuses has two sittings and one of them is not the other.
  final String examId;

  /// What that exam is called, for what is said once the day is set.
  final String examName;

  /// The day already named, if any.
  final DateTime? current;

  /// The day, in place of the core, in a test.
  final ValueChanged<DateTime>? write;

  @override
  State<ExamDaySheet> createState() => _ExamDaySheetState();
}

class _ExamDaySheetState extends State<ExamDaySheet> {
  /// The first of the month on show. **A date, not a month number**, so paging
  /// off either end of a year is arithmetic rather than a special case:
  /// `DateTime(y, 13)` is January of the next year and Dart already knows it.
  late DateTime _month;

  /// A day was tapped: a second tap while the sheet goes home writes
  /// nothing more.
  bool _picked = false;

  @override
  void initState() {
    super.initState();
    final DateTime open = widget.current ?? DateTime.now();
    _month = DateTime(open.year, open.month);
  }

  /// Midnight today, in the reader's own time. Every comparison in this sheet
  /// is against a day rather than an instant — "is this date before today" must
  /// not depend on what time it is when the sheet was opened.
  static DateTime get _today {
    final DateTime now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// Whether the month on show has any day left that could be picked. Stops the
  /// back arrow one month short of a grid nothing can be tapped in.
  bool get _canGoBack {
    final DateTime previous = DateTime(_month.year, _month.month - 1);
    final DateTime lastOfPrevious = DateTime(
      previous.year,
      previous.month + 1,
      0,
    );
    return !lastOfPrevious.isBefore(_today);
  }

  void _page(int months) =>
      setState(() => _month = DateTime(_month.year, _month.month + months));

  void _pick(DateTime day) {
    if (_picked) return;
    final ShellScope? shell = ShellScope.maybeOf(context);
    final ValueChanged<DateTime>? given = widget.write;
    if (given != null) {
      given(day);
    } else if (!sheetWrite(
      CoreHost.maybeActOn(context),
      (Brain brain) => brain.setGoal(
        exam: widget.examId,
        sittingOn: day,
        at: DateTime.now(),
      ),
    )) {
      return;
    }
    _picked = true;
    Feel.done();
    // The sheet has one decision on it, so it is finished the moment that
    // decision is made. Leaving it open would ask the reader to dismiss a
    // question they have already answered.
    final String said =
        '${widget.examName}: ${day.day} ${monthNames[day.month - 1]}';
    if (GrownScope.maybeOf(context) == null) {
      shell?.say?.call(said);
    } else {
      Grown.close(context, then: () => shell?.say?.call(said));
    }
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final DateTime today = _today;
    final DateTime? chosen = widget.current;

    // Where the first of the month falls in a week that starts on Monday.
    // Dart's `weekday` is 1 = Monday, so this is already the blank count.
    final int lead = _month.weekday - 1;
    final int days = DateTime(_month.year, _month.month + 1, 0).day;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Says what the date is *for*, because a date the app does nothing
        // with is a form field, and this one changes a number on Today.
        const SheetLead(
          'It is only used to say what will have faded by then. Nothing '
          'counts down.',
        ),
        const SizedBox(height: PaperSpace.s5),
        _MonthBar(
          month: _month,
          canGoBack: _canGoBack,
          onBack: () => _page(-1),
          onForward: () => _page(1),
        ),
        const SizedBox(height: PaperSpace.s3),
        ExcludeSemantics(
          child: Row(
            children: <Widget>[
              for (final String letter in const <String>[
                'M',
                'T',
                'W',
                'T',
                'F',
                'S',
                'S',
              ])
                Expanded(
                  child: Text(
                    letter,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: PaperType.small.copyWith(color: p.inkFaint),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: PaperSpace.s1),
        // Six rows always, so the grid does not change height as the months are
        // paged and the sheet does not jump under the finger doing the paging.
        for (int week = 0; week < 6; week++)
          Padding(
            padding: const EdgeInsets.only(top: PaperSpace.s1),
            child: Row(
              children: <Widget>[
                for (int slot = 0; slot < 7; slot++)
                  Expanded(
                    child: Builder(
                      builder: (BuildContext context) {
                        final int number = week * 7 + slot - lead + 1;
                        if (number < 1 || number > days) {
                          return const SizedBox(height: 44);
                        }
                        final DateTime day = DateTime(
                          _month.year,
                          _month.month,
                          number,
                        );
                        return _Day(
                          number: number,
                          month: _month.month,
                          // Comparing the whole date rather than the day
                          // number: the sheet can be paged, and October 12
                          // must not light up in November.
                          chosen:
                              chosen != null &&
                              chosen.year == day.year &&
                              chosen.month == day.month &&
                              chosen.day == day.day,
                          past: day.isBefore(today),
                          onTap: () => _pick(day),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The month, and the two arrows that page it.
class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.month,
    required this.canGoBack,
    required this.onBack,
    required this.onForward,
  });

  final DateTime month;
  final bool canGoBack;
  final VoidCallback onBack;
  final VoidCallback onForward;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Row(
      children: <Widget>[
        _Arrow(
          back: true,
          // **Absent, not greyed.** Nothing in this app is drawn locked, and an
          // arrow that does nothing teaches a reader that arrows might not work.
          onTap: canGoBack ? onBack : null,
        ),
        Expanded(
          child: Text(
            '${monthNames[month.month - 1]} ${month.year}',
            textAlign: TextAlign.center,
            maxLines: 1,
            style: PaperType.control.copyWith(
              color: p.ink,
              fontWeight: FontWeight.w600,
              fontVariations: const <FontVariation>[FontVariation('wght', 600)],
            ),
          ),
        ),
        _Arrow(back: false, onTap: onForward),
      ],
    );
  }
}

/// One paging arrow: the pen's chevron, turned to point back.
class _Arrow extends StatelessWidget {
  const _Arrow({required this.back, required this.onTap});

  final bool back;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    if (onTap == null) return const SizedBox(width: 44, height: 44);
    return PaperPress(
      onTap: onTap,
      label: back ? 'Previous month' : 'Next month',
      child: SizedBox.square(
        dimension: 44,
        child: Center(
          child: ExcludeSemantics(
            child: Transform.rotate(
              angle: back ? math.pi : 0,
              child: PenView(PenMarks.chevron, size: 20, color: p.inkSoft),
            ),
          ),
        ),
      ),
    );
  }
}

/// One day in the grid: a round mark in ink when it is the day set.
class _Day extends StatelessWidget {
  const _Day({
    required this.number,
    required this.month,
    required this.chosen,
    required this.past,
    required this.onTap,
  });

  final int number;
  final int month;
  final bool chosen;

  /// A day already gone. Drawn, so the month reads as a month, but not tappable
  /// — an exam sat yesterday is not an exam.
  final bool past;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final Widget face = SizedBox(
      height: 44,
      child: Center(
        child: Container(
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          alignment: Alignment.center,
          decoration: chosen
              ? BoxDecoration(color: p.ink, shape: BoxShape.circle)
              : null,
          child: Text(
            '$number',
            maxLines: 1,
            style: PaperType.body.copyWith(
              color: chosen
                  ? p.onInk
                  : past
                  ? p.inkFaint
                  : p.ink,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
    final String label = '$number ${monthNames[month - 1]}';
    if (past) {
      return Semantics(label: label, excludeSemantics: true, child: face);
    }
    return Semantics(
      selected: chosen,
      child: PaperPress(
        onTap: onTap,
        fill: true,
        radius: PaperRadius.press,
        fillAt: const EdgeInsets.symmetric(horizontal: 2),
        label: label,
        child: ExcludeSemantics(child: face),
      ),
    );
  }
}

/// Month names, spelled out. Shared with You, which prints the date back.
///
/// Written here rather than reached for from a formatting package: this app
/// ships one locale's worth of prose everywhere else, and a date that read
/// `12/10` would be ambiguous to half the people who might read it.
const List<String> monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

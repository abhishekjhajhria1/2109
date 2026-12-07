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
library;

import 'package:flutter/widgets.dart';

import '../core/view.dart';
import '../design/feel.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';

/// Opens the day picker for [examId], named [examName] on screen.
///
/// [current] is the day already set, if there is one, so the sheet opens on
/// that month with it marked rather than on today with nothing.
void showExamDay(
  BuildContext context,
  String examId,
  String examName, {
  DateTime? current,
}) {
  showSheet(
    context,
    (BuildContext c) =>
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
  });

  /// The exam the date belongs to. An op names an exam, because a reader with
  /// two syllabuses has two sittings and one of them is not the other.
  final String examId;

  /// What that exam is called, for the sentence at the top.
  final String examName;

  /// The day already named, if any.
  final DateTime? current;

  @override
  State<ExamDaySheet> createState() => _ExamDaySheetState();
}

class _ExamDaySheetState extends State<ExamDaySheet> {
  /// The first of the month on show. **A date, not a month number**, so paging
  /// off either end of a year is arithmetic rather than a special case:
  /// `DateTime(y, 13)` is January of the next year and Dart already knows it.
  late DateTime _month;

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
    Feel.step();
    CoreHost.actOn(context).act(
      (brain) => brain.setGoal(
        exam: widget.examId,
        sittingOn: day,
        at: DateTime.now(),
      ),
    );
    // The sheet has one decision on it, so it is finished the moment that
    // decision is made. Leaving it open would ask the reader to dismiss a
    // question they have already answered.
    ShellScope.of(context).dismissTop();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final DateTime today = _today;
    final DateTime? chosen = widget.current;

    // Where the first of the month falls in a week that starts on Monday.
    // Dart's `weekday` is 1 = Monday, so this is already the blank count.
    final int lead = _month.weekday - 1;
    final int days = DateTime(_month.year, _month.month + 1, 0).day;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'When do you sit ${widget.examName}?',
          style: Typo.title(context).copyWith(color: p.ink),
        ),
        const SizedBox(height: 8),
        Text(
          // Says what the date is *for*, because a date the app does nothing
          // with is a form field, and this one changes a number on Today.
          'It is only used to say what will have faded by then. Nothing '
          'counts down.',
          style: Typo.body.copyWith(color: p.inkSoft, height: 1.45),
        ),
        const SizedBox(height: 22),
        _MonthBar(
          month: _month,
          canGoBack: _canGoBack,
          onBack: () => _page(-1),
          onForward: () => _page(1),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (final String letter in const [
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
                  style: Typo.caption.copyWith(color: p.inkFaint),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        // Six rows always, so the grid does not change height as the months are
        // paged and the sheet does not jump under the finger doing the paging.
        for (int week = 0; week < 6; week++)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                for (int slot = 0; slot < 7; slot++)
                  Expanded(
                    child: Builder(
                      builder: (BuildContext context) {
                        final int number = week * 7 + slot - lead + 1;
                        if (number < 1 || number > days) {
                          return const SizedBox(height: 40);
                        }
                        final DateTime day = DateTime(
                          _month.year,
                          _month.month,
                          number,
                        );
                        return _Day(
                          number: number,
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
    final Palette p = Skin.of(context);
    return Row(
      children: [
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
            style: Typo.label.copyWith(color: p.ink),
          ),
        ),
        _Arrow(back: false, onTap: onForward),
      ],
    );
  }
}

/// One paging arrow, drawn rather than typed — there is no icon font here.
class _Arrow extends StatelessWidget {
  const _Arrow({required this.back, required this.onTap});

  final bool back;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double side = M.touch * drawScale(context);
    if (onTap == null) return SizedBox(width: side, height: side);

    return Semantics(
      button: true,
      label: back ? 'Previous month' : 'Next month',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: side,
          height: side,
          child: Center(
            child: Transform.rotate(
              angle: back ? 0 : 3.14159,
              child: CustomPaint(
                size: const Size(10, 16),
                painter: _Chevron(colour: p.inkSoft),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Chevron extends CustomPainter {
  const _Chevron({required this.colour});

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint stroke = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = M.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(size.width, 0)
        ..lineTo(0, size.height / 2)
        ..lineTo(size.width, size.height),
      stroke,
    );
  }

  @override
  bool shouldRepaint(_Chevron old) => old.colour != colour;
}

/// One day in the grid.
class _Day extends StatelessWidget {
  const _Day({
    required this.number,
    required this.chosen,
    required this.past,
    required this.onTap,
  });

  final int number;
  final bool chosen;

  /// A day already gone. Drawn, so the month reads as a month, but not tappable
  /// — an exam sat yesterday is not an exam.
  final bool past;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Widget face = Container(
      height: 40,
      alignment: Alignment.center,
      decoration: chosen
          ? BoxDecoration(
              color: p.surfaceSunk,
              borderRadius: BorderRadius.circular(R.chip),
              border: Border.all(color: p.inkFaint, width: M.hair * 2),
            )
          : null,
      child: Text(
        '$number',
        maxLines: 1,
        style: Typo.body.copyWith(color: past ? p.inkFaint : p.ink),
      ),
    );

    if (past) return face;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: face,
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

/// Today's three new pieces (ADR-0159): the day as an arc from the reader's
/// own waking to their bed, the Day / Week switch, and the week ahead.
///
/// Every fact drawn here is the core's - the hours (`DayView.wake`/`bed`),
/// each block's kind and start, the week's days, lines and sentence
/// (`WeekAhead`). The arc says only what the clock says: how much of the
/// waking day is left.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../design/atmosphere.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../sheets/quarterly.dart';

/// The day as the sun's arc from waking to bed, now on it, and the day's
/// blocks as points along it in their kind's colour.
class DayArc extends StatelessWidget {
  const DayArc({super.key, required this.day, required this.at});

  final DayView day;

  /// The screen's clock.
  final DateTime at;

  /// Minutes past local midnight, for an instant.
  static int _minute(DateTime t) => t.hour * 60 + t.minute;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final int wake = day.wake;
    final int bed = day.bed > wake ? day.bed : day.bed + 24 * 60;
    final int nowMinute = () {
      final int m = _minute(at);
      // Past midnight but before bed: still today's arc.
      return m < wake && m + 24 * 60 <= bed ? m + 24 * 60 : m;
    }();
    final double t = ((nowMinute - wake) / (bed - wake)).clamp(0.0, 1.0);
    final int left = math.max(0, bed - nowMinute);
    final String leftSaid = left >= 60
        ? '${left ~/ 60} h${left % 60 == 0 ? '' : ' ${left % 60} min'} of today left'
        : left > 0
        ? '$left min of today left'
        : 'Past your bedtime';
    final List<(double, Color)> marks = <(double, Color)>[
      for (final DayBlock b in day.blocks)
        if (kindTint(context, b.kind) case final Color c)
          (((_minute(b.starts) - wake) / (bed - wake)).clamp(0.0, 1.0), c),
    ];
    final TextStyle small = Typo.caption.copyWith(color: p.inkFaint);
    return Semantics(
      label: 'Your waking day: ${_clock(wake)} to ${_clock(bed)}. $leftSaid.',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AspectRatio(
              aspectRatio: 3.2,
              child: CustomPaint(
                painter: _ArcPainter(
                  t: t,
                  marks: marks,
                  track: p.inkFaint.withValues(alpha: 0.35),
                  line: p.ink.withValues(alpha: 0.10),
                  accent: p.accent,
                ),
              ),
            ),
            // Clear of the dot's halo, which sits on the arc's foot at
            // waking and drew over the "7" of the label at 6.
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Text('${_clock(wake)} woke', style: small),
                Expanded(
                  child: Text(
                    leftSaid,
                    textAlign: TextAlign.center,
                    style: weighted(
                      Typo.caption,
                      550,
                    ).copyWith(color: p.inkSoft),
                  ),
                ),
                Text('bed ${_clock(bed)}', style: small),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _clock(int minute) {
    final int m = minute % (24 * 60);
    final int h = m ~/ 60;
    final int min = m % 60;
    return min == 0 ? '$h:00' : '$h:${min.toString().padLeft(2, '0')}';
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter({
    required this.t,
    required this.marks,
    required this.track,
    required this.line,
    required this.accent,
  });

  final double t;
  final List<(double, Color)> marks;
  final Color track;
  final Color line;
  final Color accent;

  Offset _at(Size size, double u) {
    final double rx = size.width / 2 - 6;
    final double ry = size.height - 10;
    final double cx = size.width / 2;
    final double cy = size.height - 2;
    return Offset(
      cx - rx * math.cos(math.pi * u),
      cy - ry * math.sin(math.pi * u),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double base = size.height - 2;
    canvas.drawLine(
      Offset(0, base),
      Offset(size.width, base),
      Paint()
        ..color = line
        ..strokeWidth = 1,
    );
    // The whole day, dotted.
    final Paint dots = Paint()..color = track;
    for (double u = 0; u <= 1.0001; u += 1 / 60) {
      canvas.drawCircle(_at(size, u), 0.9, dots);
    }
    // The part already lived, drawn.
    final Path done = Path();
    const int steps = 48;
    for (int i = 0; i <= steps; i++) {
      final Offset o = _at(size, t * i / steps);
      i == 0 ? done.moveTo(o.dx, o.dy) : done.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      done,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    for (final (double u, Color c) in marks) {
      canvas.drawCircle(_at(size, u), 4, Paint()..color = c);
    }
    final Offset sun = _at(size, t);
    canvas.drawCircle(sun, 16, Paint()..color = accent.withValues(alpha: 0.16));
    canvas.drawCircle(sun, 7, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.t != t || old.accent != accent || old.marks.length != marks.length;
}

/// Day or Week, at Today's top.
class DayWeekSwitch extends StatelessWidget {
  const DayWeekSwitch({super.key, required this.week, required this.onWeek});

  final bool week;
  final ValueChanged<bool> onWeek;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    Widget option(String label, bool isWeek) {
      final bool on = week == isWeek;
      return Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onWeek(isWeek),
          child: AnimatedContainer(
            duration: travel(context, D.destination),
            curve: ease,
            constraints: const BoxConstraints(minHeight: 34),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
            decoration: BoxDecoration(
              color: on ? p.paneStrong : const Color(0x00000000),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              style: weighted(
                Typo.label,
                on ? 600 : 500,
              ).copyWith(color: on ? p.ink : p.inkSoft),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.pane,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.rim, width: M.hair * 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[option('Day', false), option('Week', true)],
        ),
      ),
    );
  }
}

/// The week ahead (ADR-0159): seven days the core planned, each a strip of
/// what it holds between waking and bed, and the core's line for it.
class AheadPane extends StatelessWidget {
  const AheadPane({super.key, required this.ahead, required this.day});

  final WeekAhead ahead;

  /// For the reader's waking hours, the strip's two ends.
  final DayView day;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    if (ahead.days.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: Text(
          'Nothing planned this week yet.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
      );
    }
    final int wake = day.wake;
    final int bed = day.bed > wake ? day.bed : day.bed + 24 * 60;
    final Set<String> kinds = <String>{
      for (final DayAhead d in ahead.days)
        for (final Stretch s in d.stretches)
          if (kindTint(context, s.kind) != null) s.kind,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 8),
        for (final DayAhead d in ahead.days)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Frost(
              strong: d.today,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: 48 * drawScale(context),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          d.today ? 'Today' : d.weekday,
                          style: Typo.caption.copyWith(color: p.inkFaint),
                        ),
                        Text(
                          '${d.date}',
                          style: weighted(
                            Typo.row,
                            600,
                          ).copyWith(color: p.ink, fontSize: 20),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const SizedBox(height: 4),
                        _Strip(stretches: d.stretches, from: wake, until: bed),
                        const SizedBox(height: 8),
                        Text(
                          d.line,
                          style: Typo.sub.copyWith(color: p.inkSoft),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (kinds.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 14),
            child: Wrap(
              spacing: 14,
              runSpacing: 6,
              children: <Widget>[
                for (final String kind in kinds)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: kindTint(context, kind),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        kindWord(kind) ?? kind,
                        style: Typo.caption.copyWith(color: p.inkSoft),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        Frost(
          padding: EdgeInsets.zero,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => showQuarterly(context),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'The next three months',
                          style: Typo.row.copyWith(color: p.ink),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'From a timetable photo, a calendar file or a group chat',
                          style: Typo.sub.copyWith(color: p.inkFaint),
                        ),
                      ],
                    ),
                  ),
                  Text('Bring in', style: Typo.label.copyWith(color: p.accent)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One day's blocks as a strip from waking to bed, each in its kind's
/// colour. The day's line, beside it, says the same in words (I-35).
class _Strip extends StatelessWidget {
  const _Strip({
    required this.stretches,
    required this.from,
    required this.until,
  });

  final List<Stretch> stretches;
  final int from;
  final int until;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 12,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final double w = box.maxWidth;
            final double span = math.max(1, until - from).toDouble();
            return Stack(
              children: <Widget>[
                Positioned.fill(
                  child: ColoredBox(color: p.ink.withValues(alpha: 0.07)),
                ),
                for (final Stretch s in stretches)
                  if (kindTint(context, s.kind) case final Color c)
                    Positioned(
                      left:
                          (((s.start < from ? s.start + 1440 : s.start) -
                                      from) /
                                  span *
                                  w)
                              .clamp(0.0, w),
                      top: 0,
                      bottom: 0,
                      width: math.max(4, s.minutes / span * w),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: c,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}

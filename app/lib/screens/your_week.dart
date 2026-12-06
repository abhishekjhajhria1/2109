/// The week, behind Today's *Week* (ADR-0191): one line of words per day,
/// no strips and no dots, as drawn. Every line is the core's
/// (`brain_week_ahead`); this draws them in the order sent.
///
/// It reads as the day's own page zoomed out: the same gutter, the same
/// time column - holding the day's short name and date instead of a time -
/// and the same row height, so moving between the two is a zoom rather than
/// a change of place.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';

/// The seven days, today first.
class YourWeek extends StatelessWidget {
  const YourWeek({super.key, required this.ahead, this.onToday});

  final WeekAhead ahead;

  /// A tap on today's line: back to the day.
  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final double gutter = PaperSpace.gutterFor(width);
    final bool narrow = width <= PaperSpace.narrow;
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final TextStyle dayStyle = PaperType.time.copyWith(
      fontWeight: FontWeight.w600,
      fontVariations: const <FontVariation>[FontVariation('wght', 600)],
    );
    // The day's time column - unless *Wed 16* is wider than a time, as it
    // is on a narrow phone, where the date was cut to *1*.
    double widest = 0;
    for (final DayAhead d in ahead.days) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          style: dayStyle,
          children: <InlineSpan>[
            TextSpan(text: d.weekday),
            TextSpan(
              text: ' ${d.date}',
              style: PaperType.time.copyWith(fontWeight: FontWeight.w400),
            ),
          ],
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      widest = math.max(widest, tp.width.ceilToDouble() + 2);
      tp.dispose();
    }
    final double column = math.max(
      widest,
      scaler.scale(PaperSize.small) *
          (narrow ? PaperSpace.timeColumnNarrow : PaperSpace.timeColumn),
    );
    final double gap = narrow
        ? PaperSpace.columnGapNarrow
        : PaperSpace.columnGap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final DayAhead d in ahead.days)
          PaperPress(
            fill: true,
            onTap: d.today ? onToday : null,
            label: '${d.weekday} ${d.date}. ${d.line}',
            // The hairline inset by the gutter, as the day's rows are.
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: p.hairline)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      SizedBox(
                        width: column,
                        child: Text.rich(
                          TextSpan(
                            children: <InlineSpan>[
                              TextSpan(
                                text: d.weekday,
                                style: TextStyle(
                                  color: d.today ? p.ink : p.inkSoft,
                                  fontWeight: FontWeight.w600,
                                  fontVariations: const <FontVariation>[
                                    FontVariation('wght', 600),
                                  ],
                                ),
                              ),
                              TextSpan(text: ' ${d.date}'),
                            ],
                          ),
                          maxLines: 1,
                          softWrap: false,
                          style: PaperType.time.copyWith(color: p.inkFaint),
                        ),
                      ),
                      SizedBox(width: gap),
                      Expanded(
                        child: Text(
                          d.line,
                          style: PaperType.body.copyWith(
                            color: d.today ? p.ink : p.inkSoft,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

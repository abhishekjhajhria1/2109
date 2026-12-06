/// The week, behind Today's *Week* (ADR-0191): one line of words per day,
/// no strips and no dots, as drawn. Every line is the core's
/// (`brain_week_ahead`); this draws them in the order sent.
///
/// It reads as the day's own page zoomed out: the same gutter, the same
/// time column - holding the day's short name and date instead of a time -
/// and the same row height, so moving between the two is a zoom rather than
/// a change of place.
library;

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
    final double column =
        MediaQuery.textScalerOf(context).scale(PaperSize.small) *
        (narrow ? PaperSpace.timeColumnNarrow : PaperSpace.timeColumn);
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
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: p.hairline)),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(gutter, 14, gutter, 14),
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
      ],
    );
  }
}

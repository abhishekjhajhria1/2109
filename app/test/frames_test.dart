/// The frame meter behind *Speed on this phone* (ADR-0191): a tap is timed
/// to the end of the frame after it, and a frame is late only past one
/// refresh of the display.
library;

import 'package:constellation/shell/frames.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a tap is timed to the frame after it, even one that changes '
      'nothing', (WidgetTester tester) async {
    final FrameMeter meter = FrameMeter.instance..start();
    meter.start(); // twice does nothing
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: Text('Nothing to change')),
      ),
    );
    expect(meter.lastTapUs, 0);
    await tester.tap(find.text('Nothing to change'), warnIfMissed: false);
    await tester.pump();
    expect(meter.lastTapUs, greaterThan(0));
    expect(meter.worstTapUs, greaterThanOrEqualTo(meter.lastTapUs));
  });

  test('the budget is one refresh of the display', () {
    final int budget = FrameMeter.instance.budgetUs;
    // 30 to 240 Hz: somewhere between 4.2 and 33.3 ms.
    expect(budget, inInclusiveRange(4166, 33334));
  });
}

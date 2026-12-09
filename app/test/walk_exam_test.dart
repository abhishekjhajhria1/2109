/// An exam student's first day, walked through the real app with the real
/// core (ADR-0158): day one's roadmap sheet closes on a pick, Today leads
/// with the path, and a review runs card to card. See `walk_test.dart` for
/// why, and how to run it.
library;

import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';
import 'walk.dart';

void main() {
  setUpAll(loadShippedFonts);

  testWidgets('an exam student picks an exam, lands on Today and reviews', (
    WidgetTester tester,
  ) async {
    final Walk walk = await Walk.begin(tester);

    // Day one, page 1: what fills their days (ADR-0185).
    await walk.tap('Studying');
    await walk.tap('Continue');

    // The roadmap sheet closes on a pick, so the page behind says what was
    // added - and the next tap cannot choose a second exam.
    await walk.tap('An exam or roadmap');
    await walk.tap('GMAT Focus');
    expect(find.text('Roadmaps'), findsNothing, reason: 'the sheet closed');
    expect(
      find.text('Roadmap'),
      findsOneWidget,
      reason: 'the page behind says what was added (ADR-0209)',
    );
    await walk.tap('Continue');
    await walk.tap('Skip');
    // Their roadmap is what each day is planned around.
    await walk.waitFor('Plan each day around your roadmap.');
    await walk.tap('Open Today');

    // Today says the day in the core's sentence (ADR-0191) and offers a
    // start: the review or the first topic, whichever the planner put
    // first, or - after bed - Start under the lead. Which one depends on
    // the hour the walk runs, so review is opened the way that does not:
    // from + Ask, by its name.
    expect(walk.said, isNotEmpty);
    expect(find.text('Start'), findsWidgets);
    expect(
      find.textContaining('· now'),
      findsNothing,
      reason: 'never "Next · now"',
    );

    await walk.tap('Ask');
    await walk.write('review');
    await walk.tap('Review');
    expect(find.text('10 left'), findsOneWidget);
    await walk.tap('Show answer');
    await walk.tap('Good');
    expect(find.text('9 left'), findsOneWidget, reason: 'the next card');
    await walk.back();
    expect(find.text('9 left'), findsNothing, reason: 'review closed');
    expect(find.text('Start'), findsWidgets, reason: 'Today again');
  }, skip: !hostCore);

  if (!hostCore) {
    test('the walk needs a host core', () {}, skip: noHostCore);
  }
}

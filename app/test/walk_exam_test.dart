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
    expect(find.text('Added'), findsOneWidget);
    expect(find.text('Roadmaps'), findsNothing, reason: 'the sheet closed');
    await walk.tap('Continue');
    await walk.tap('Continue');
    await walk.tap('Skip this question');
    await walk.tap('Skip this question');
    // Whether the phone may fill in the rest is asked only sometimes.
    await walk.tapIfAsked('Not now');

    // Today leads with the path, and the review is there to begin.
    expect(find.text('GMAT Focus'), findsWidgets);
    expect(find.text('Begin review'), findsOneWidget);
    expect(
      find.textContaining('· now'),
      findsNothing,
      reason: 'never "Next · now"',
    );

    await walk.tap('Begin review');
    expect(find.text('01/10'), findsOneWidget);
    await walk.tap('Show answer');
    await walk.tap('Good');
    expect(find.text('02/10'), findsOneWidget, reason: 'the next card');
    await walk.back();
    expect(find.text('Begin review'), findsOneWidget, reason: 'Today again');
  }, skip: !hostCore);

  if (!hostCore) {
    test('the walk needs a host core', () {}, skip: noHostCore);
  }
}

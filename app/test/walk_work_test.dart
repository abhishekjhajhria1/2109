/// A working person's first day, walked through the real app with the
/// **real core** (ADR-0185).
///
/// Until 18 Nov 2026 day one would not end without something to study or
/// learn, so someone who only works could not get in. This boots
/// `ConstellationApp` over a temporary folder and answers day one as a
/// working person with nothing to study.
///
/// **Its own file** because the walk boots the app once per process: a
/// second boot in `walk_test.dart` drew a blank screen. Run it as that one
/// is run: `cargo build -p brain-ffi`, then
/// `LD_LIBRARY_PATH=../target/debug flutter test test/walk_work_test.dart`.
/// Where no host core loads, it is skipped and says so.
library;

import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';
import 'walk.dart';

void main() {
  setUpAll(loadShippedFonts);

  testWidgets(
    'a working person with nothing to study is let in and spoken to plainly',
    (WidgetTester tester) async {
      final Walk walk = await Walk.begin(tester);
      await walk.tap('Working');
      await walk.tap('Continue');
      expect(find.text('What are you studying?'), findsNothing);
      await walk.waitFor('Anything you want to get better at?');
      await walk.tap('Skip'); // nothing to get better at, yet
      await walk.tap('Skip'); // sleep and the gym
      // Their Today is the Work setup, picked from the first answer.
      await walk.waitFor('Get back to, Due soon, Goals');
      expect(find.text('Plan each day around what you add.'), findsOneWidget);
      await walk.tap('Open Today');

      // In, with a clear day and first steps in their words: no timetable
      // (they named no course), and something to get better at, not learn.
      expect(find.bySemanticsLabel('Your day is clear.'), findsOneWidget);
      expect(find.text('Keep one thing'), findsOneWidget);
      expect(find.text('Pick something to get better at'), findsOneWidget);
      expect(find.text('Add your timetable'), findsNothing);
      expect(find.textContaining('cards due'), findsNothing);

      // Path offers a roadmap, not an exam first.
      await walk.tap('Path');
      await walk.waitFor('Add a roadmap');
      expect(find.text('Add an exam or a roadmap'), findsNothing);
    },
    skip: !hostCore,
  );

  if (!hostCore) {
    test('the walk needs a host core', () {}, skip: noHostCore);
  }
}

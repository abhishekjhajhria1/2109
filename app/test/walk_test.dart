/// A student's first day, walked through the real app with the **real
/// core** (ADR-0158).
///
/// Every other test here builds a `CoreView` by hand; none of them runs the
/// compiled core, and none of them catches a sentence the core says that no
/// reader should hear. This one does: it boots `ConstellationApp` over a
/// temporary folder, answers day one as two students would - one with
/// college courses and a skill, one preparing for an exam - and checks what
/// each is told. It found, on 9 Nov 2026, a courses-only student told "10
/// cards due" of GMAT arithmetic, Grow saying "Toward your exam" to someone
/// with none, day one's roadmap sheet trapping the page behind it, and an
/// empty day called "Nothing here yet".
///
/// **It needs a host build of the core**, which the phone build does not
/// make: `cargo build -p brain-ffi`, then
/// `LD_LIBRARY_PATH=../target/debug flutter test test/walk_test.dart`.
/// Where no host core loads, it is skipped and says so; it never passes by
/// asserting nothing.
library;

import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';
import 'walk.dart';

void main() {
  setUpAll(loadShippedFonts);

  testWidgets(
    'a student with courses and a skill is told nothing that is not theirs',
    (WidgetTester tester) async {
      final Walk walk = await Walk.begin(tester);

      // Day one, page 1: what fills their days (ADR-0185).
      await walk.tap('Studying');
      await walk.tap('Continue');
      // Page 2 (ADR-0209): two courses, typed with a comma, and a skill.
      await walk.typeInto(
        'Course names, with commas between',
        'Physics, Chemistry',
      );
      expect(find.text('Physics'), findsOneWidget);
      expect(find.text('Chemistry'), findsOneWidget);
      await walk.typeInto('Guitar, coding, public speaking', 'Guitar');
      expect(find.text('Guitar'), findsOneWidget);
      await walk.tap('Continue');
      // Page 3: sleep and the gym, skipped; the phone not asked.
      await walk.tap('Skip');
      // Page 4: what Saekhi will do, in the real core's words - from what
      // was answered and nothing else (`start::lines`).
      await walk.waitFor("Here's your Today.");
      expect(
        find.text('Plan each day around Physics and Chemistry.'),
        findsOneWidget,
      );
      expect(find.text('Remind you at the right moment.'), findsOneWidget);
      expect(
        find.text('Keep your study and Guitar going, a little at a time.'),
        findsOneWidget,
      );
      expect(find.text('Due soon, Timetable, Get back to'), findsOneWidget);
      await walk.tap('Open Today');

      // **Today tells them nothing that is not theirs**: no exam was chosen,
      // so nothing is due. The day's sentence (ADR-0191) names the skill
      // they gave if the planner has placed it before bed, and is the clear
      // day otherwise - which one depends on the hour the walk runs.
      expect(walk.said, anyOf('Your day is clear.', contains('Guitar')));
      expect(find.textContaining('cards due'), findsNothing);

      // **And says where to start** (ADR-0176), from the real core: they
      // named courses, so a timetable; nothing kept yet; and with a skill
      // and no roadmap, the improving step is to practise it once.
      expect(find.text('Start here'), findsOneWidget);
      expect(find.text('0 of 3 done'), findsOneWidget);
      expect(find.text('Add your timetable'), findsOneWidget);
      expect(find.text('Keep one thing'), findsOneWidget);
      expect(find.text('Practise Guitar once'), findsOneWidget);

      // Ask does a job. Ask is a key since ADR-0191: the + Ask sheet grows
      // out of it, and Go answers in a thread under the field.
      await walk.tap('Ask');
      await walk.ask("email my professor that I'll miss class tomorrow");
      expect(find.text('Your email'), findsOneWidget);
      expect(find.text('Open in email'), findsOneWidget);
      expect(
        find.text('Wrote the email. Nothing is sent until you tap Send.'),
        findsOneWidget,
      );
      // **And answers about the day itself** (ADR-0163), from the core:
      // courses were named on day one, but no timetable yet, and it says so
      // rather than searching what was kept.
      await walk.ask('when is my next class?');
      expect(find.textContaining('No classes are set up yet.'), findsOneWidget);
      expect(find.text('Open your timetable'), findsOneWidget);
      expect(find.textContaining('Nothing on this phone'), findsNothing);

      // **And acts on what is said** (ADR-0165): the skill named on day one
      // is practised by saying so. Offered first; written on the tap; and
      // the next question about it is answered from the log the tap wrote.
      await walk.ask('45min of guitar');
      expect(find.text('Log 45 min of Guitar?'), findsOneWidget);
      await walk.tap('Log it');
      expect(find.text('Logged.'), findsOneWidget);
      await walk.ask('how much did I practise guitar');
      expect(
        find.text('Guitar: 45 min this week over 1 day, 45 min in all.'),
        findsOneWidget,
      );

      // **A commitment weighed** (ADR-0173): the week planned twice by the
      // real planner, said in the core's words, and nothing written.
      await walk.ask('what if I take an internship, weekdays 10 to 6?');
      expect(
        find.text('The internship: weekdays, 10:00 am to 6:00 pm.'),
        findsOneWidget,
      );
      expect(
        find.text('It fits around everything you have planned.'),
        findsOneWidget,
      );

      // **Money, said** (ADR-0168): a spend offered from the words, written
      // on the tap, and the week answered from what the tap wrote.
      await walk.ask('spent 120 on lunch');
      expect(find.text('Log ₹120 on lunch?'), findsOneWidget);
      await walk.tap('Log it');
      expect(find.text("Logged in this week's spending."), findsOneWidget);
      await walk.ask('how much did I spend this week');
      // Ask answers in its thread; and Today, behind it, carries the day's
      // spend in its Money tile, because a student's Today has one and a
      // number is a tile until the reader says otherwise (ADR-0195 §6).
      expect(find.text('₹120 spent this week.'), findsOneWidget);
      expect(find.text('₹120'), findsOneWidget);
      expect(find.text('spent today'), findsOneWidget);
      expect(find.text('₹120 spent today'), findsNothing, reason: 'not rows');
      expect(find.text('Most on food: ₹120.'), findsOneWidget);

      // **Food and water, said** (ADR-0171): offered, logged on the tap,
      // and answered from the log.
      await walk.ask('had 2 glasses of water');
      expect(find.text('Log 2 glasses of water?'), findsOneWidget);
      await walk.tap('Log it');
      await walk.ask('skipped breakfast');
      await walk.tap('Log it');
      await walk.ask('how much water did I drink today');
      expect(
        find.text('2 glasses of water today. Breakfast skipped.'),
        findsOneWidget,
      );

      // **A rule of the reader's own** (ADR-0183): said once, offered,
      // kept on the tap - and what was offered never wrote before it.
      await walk.ask('never study after 11');
      expect(
        find.text('Make it a rule? No study after 11:00 pm.'),
        findsOneWidget,
      );
      await walk.tap('Make it a rule');
      expect(
        find.text(
          'Done. Your days follow it from now, until you take it away.',
        ),
        findsOneWidget,
      );
      // Read back where rules are kept, and taken away with a tap.
      await walk.write('rules');
      await walk.tap('Your days');
      await walk.waitFor('No study after 11:00 pm.');
      await walk.tap('No study after 11:00 pm.');
      expect(find.text('No study after 11:00 pm.'), findsNothing);
      await walk.back();

      // **This month, in a letter** (ADR-0170): what was just practised and
      // spent, in the core's sentences, from the same log. Going to a place
      // closed the + Ask sheet into its key, so the key opens it again.
      await walk.tap('Ask');
      await walk.ask('how is this month going');
      expect(
        find.textContaining('so far, from your own record.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('You practised Guitar for 45 min.'),
        findsOneWidget,
      );
      expect(find.text('Read the whole letter'), findsOneWidget);

      // Back closes the sheet into the key, and Today is in front again.
      await walk.back();
      expect(find.text('Your email'), findsNothing, reason: 'back to Today');
      expect(walk.said, anyOf('Your day is clear.', contains('Guitar')));

      // **The practice said in Ask ticked its step** (ADR-0176): the core
      // read it from the log the tap wrote. Then *Not now* takes the card
      // away for good - a decline in the log, as every offer's is.
      await walk.waitFor('1 of 3 done');
      expect(find.text('Done'), findsOneWidget);
      await walk.tap('Not now');
      await walk.settle();
      expect(find.text('Start here'), findsNothing);

      // **Path shows what they said they study**, and offers an exam rather
      // than claiming one.
      await walk.tap('Path');
      expect(find.text('Your courses'), findsOneWidget);
      expect(find.text('Add an exam or a roadmap'), findsOneWidget);
      expect(find.textContaining('Toward'), findsNothing);
      expect(find.text('Guitar'), findsOneWidget);

      // **A goal, set and counted** (ADR-0167): the Coming card is gone, a
      // goal of their own is set from Path's sheet, counted once, and the
      // core says the week in its own words.
      expect(find.text('Coming'), findsNothing);
      await walk.tap('+  Set a goal');
      await walk.type('Read 20 pages');
      await walk.tap('My own');
      await walk.tap('3 times');
      await walk.tap('Set the goal');
      await walk.waitFor('Read 20 pages: nothing yet this week, of 3 times.');
      await walk.tap('Done once');
      await walk.waitFor('Read 20 pages: 1 of 3 times this week.');
      expect(
        find.text('Read 20 pages: 1 of 3 times this week.'),
        findsOneWidget,
      );
    },
    skip: !hostCore,
  );

  if (!hostCore) {
    test('the walk needs a host core', () {}, skip: noHostCore);
  }
}

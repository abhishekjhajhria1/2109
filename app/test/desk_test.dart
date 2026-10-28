/// You holds the Desk, and the switches are behind the gear (ADR-0117).
///
/// Built from literal core answers in the shape `brain_library` and
/// `brain_composition` send, never from mocks: the bug this app actually has is
/// the surface and the core disagreeing about a field name.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/desk.dart';
import 'package:constellation/screens/you.dart';
import 'package:constellation/sheets/settings.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:constellation/shell/target.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// `brain_library`: one page to read, one for later.
const String _library =
    '{"inbox":[{"id":"cap-1","title":"Bayes, plainly","url":"https://ex.am/bayes",'
    '"kind":"article","minutes":4,"highlights":0,"state":"unlit"}],'
    '"later":[{"id":"cap-2","title":"Ratios, quickly","url":"https://ex.am/r",'
    '"kind":"article","minutes":2,"highlights":1,"state":"unlit"}],'
    '"archived":[],"inbox_count":1,"later_count":1,"archived_count":0}';

void main() {
  testWidgets('what was kept is on You, by its queue, and a page opens', (
    WidgetTester tester,
  ) async {
    final List<WidgetBuilder> pushed = <WidgetBuilder>[];
    await _pump(
      tester,
      _Scrolled(
        child: Desk(view: _view(library: _library)),
      ),
      pushed: pushed,
    );

    expect(find.text('To read · 1'), findsOneWidget);
    expect(find.text('Later · 1'), findsOneWidget);
    // Absent, not empty: nothing is archived, so there is no heading for it.
    expect(find.textContaining('Archived'), findsNothing);
    // Something kept means something to find.
    expect(find.byType(EditableText), findsOneWidget);

    await tester.tap(find.text('Bayes, plainly'));
    await tester.pump();
    expect(pushed, hasLength(1), reason: 'the kept page, as a sheet');
  });

  testWidgets('a door opens You at the section it named, once', (
    WidgetTester tester,
  ) async {
    final List<Dest> went = <Dest>[];
    final ValueNotifier<DeskPart?> target = ValueNotifier<DeskPart?>(null);
    addTearDown(target.dispose);
    await _pump(
      tester,
      DeskTarget(
        target: target,
        child: Builder(
          builder: (BuildContext context) => Column(
            children: <Widget>[
              GestureDetector(
                onTap: () => openDesk(context, DeskPart.saved),
                child: const Text('N to read'),
              ),
              Expanded(
                child: _Scrolled(
                  child: Desk(view: _view(library: _library)),
                ),
              ),
            ],
          ),
        ),
      ),
      went: went,
    );

    await tester.tap(find.text('N to read'));
    await tester.pumpAndSettle();
    expect(went, <Dest>[Dest.you]);
    // **Consumed, not read**: left set, every later visit would scroll back.
    expect(target.value, isNull);
  });

  testWidgets('the gear opens Settings, and You holds no switch', (
    WidgetTester tester,
  ) async {
    final List<WidgetBuilder> pushed = <WidgetBuilder>[];
    await _pump(tester, You(view: _view()), pushed: pushed);

    expect(find.text('Theme'), findsNothing);
    expect(find.text('Share your map'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Settings'));
    await tester.pump();
    expect(pushed, hasLength(1));
  });

  testWidgets('Settings lists every group, finds a switch, and holds nothing '
      'kept', (WidgetTester tester) async {
    await _pump(
      tester,
      _Scrolled(
        child: SettingsIndex(view: _view(library: _library)),
      ),
    );

    final List<double> at = <double>[
      for (final SettingsGroup group in SettingsGroup.values)
        tester.getTopLeft(find.text(group.title(_view()))).dy,
    ];
    expect(at, orderedEquals(List<double>.of(at)..sort()));
    // **Never a second way to what was kept**: no notes, no pages.
    expect(find.text('Bayes, plainly'), findsNothing);
    expect(find.text('Write a note'), findsNothing);

    // The search finds a switch by a word it is never called.
    await tester.enterText(find.byType(EditableText), 'dark');
    await tester.pump();
    expect(find.text('Theme'), findsOneWidget);
    expect(find.text(SettingsGroup.path.heading), findsNothing);
  });

  testWidgets('one of yours comes back on the Desk, with why, and only then', (
    WidgetTester tester,
  ) async {
    final Resurfaced? back = Resurfaced.parse(
      '{"kind":"note","id":"note-1","title":"Ratios - the trick",'
      '"concept":"gmat/ratio","why":"About Ratios, next on your path"}',
    );
    await _pump(
      tester,
      _Scrolled(
        child: Desk(view: _view(back: back)),
      ),
    );
    expect(find.text('Back to this'), findsOneWidget);
    expect(find.text('Ratios - the trick'), findsOneWidget);
    expect(find.text('About Ratios, next on your path'), findsOneWidget);

    await _pump(tester, _Scrolled(child: Desk(view: _view())));
    expect(find.text('Back to this'), findsNothing);
    expect(Resurfaced.parse('null'), isNull);
  });

  testWidgets('a question is answered with your own words, cited', (
    WidgetTester tester,
  ) async {
    final Asked asked = Asked.parse(
      '{"asking":true,"said":"From your notes.","cited":[{"kind":"note",'
      '"id":"note-1","title":"Applying","passage":"My GMAT application '
      'number is GM-48213.","url":null}]}',
    );
    await _pump(
      tester,
      _Scrolled(
        child: Desk(
          view: _view(library: _library),
          ask: (String _) => asked,
          search: (String _) => Found.none,
        ),
      ),
    );
    await tester.enterText(
      find.byType(EditableText).first,
      'what is my number?',
    );
    await tester.pump();
    expect(find.text('From what you kept'), findsOneWidget);
    expect(find.text('From your notes.'), findsOneWidget);
    expect(find.text('Your note “Applying”'), findsOneWidget);
    expect(
      find.text('My GMAT application number is GM-48213.'),
      findsOneWidget,
    );

    expect(
      Asked.parse('{"asking":false,"said":"","cited":[]}').asking,
      isFalse,
    );
    // **Your own AI only with its own grant** (ADR-0143).
    expect(find.text('Word this with your AI'), findsNothing);
    expect(Asked.parse('{"asking":true,"lend":true,"cited":[]}').lend, isTrue);
    expect(Asked.parse('{"asking":true,"cited":[]}').lend, isFalse);
  });

  test('the search needs every word, and an empty one finds nothing', () {
    expect(settingsFound('dark theme').map((r) => r.$1), <String>['Theme']);
    expect(settingsFound('   '), isEmpty);
    expect(settingsFound('screen time').first.$2, SettingsGroup.signals);
  });

  testWidgets('You opens on a greeting from the core, not a sky', (
    WidgetTester tester,
  ) async {
    await _pump(tester, You(view: _view()));
    expect(find.text('Good evening'), findsOneWidget);
    expect(find.text('Saturday 25 October'), findsOneWidget);
    expect(find.text('1 page to read.'), findsOneWidget);
    expect(find.textContaining('UNLIT'), findsNothing);
    expect(find.textContaining(' held'), findsNothing);
  });
}

/// A body in a scroll view, the way You and a sheet present one.
class _Scrolled extends StatelessWidget {
  const _Scrolled({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      SingleChildScrollView(padding: const EdgeInsets.all(20), child: child);
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  List<WidgetBuilder>? pushed,
  List<Dest>? went,
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: const Size(412, 915),
        textScaler: TextScaler.linear(textScale),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SettingsHost(
          child: Chrome(
            palette: Palette.dark,
            child: ShellScope(
              go: (Dest dest) => went?.add(dest),
              pushSheet: (WidgetBuilder b) => pushed?.add(b),
              dismissTop: () => false,
              claimBack: (bool Function() _) {},
              releaseBack: (bool Function() _) {},
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

CoreView _view({String library = '{}', Resurfaced? back}) => CoreView(
  today: TodayView.parse(
    '{"headline":"Nothing due.","due_cards":0,"due_minutes":0,'
    '"inbox_count":0,"inbox_minutes":0,"slipping":0,"next_to_learn":[],'
    '"census":{"unlit":4},"exams":[],"offer":null,"concepts_known":0,'
    '"mastered":0}',
  ),
  exams: const <ExamStanding>[],
  nodes: const <MapNode>[],
  roadmap: RoadmapView.parse('{"slipping":[],"ready":[],"blocked":[]}'),
  ladder: const <LadderRung>[],
  titles: const <String, String>{},
  routine: RoutineView.parse('{}'),
  kept: null,
  checkIn: null,
  outlook: null,
  opCount: 0,
  library: LibraryView.parse(library),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
  examBlurbs: const <String, String>{},
  notes: const <NoteRow>[],
  wanted: const <String>[],
  resurfaced: back,
  // A literal `brain_ward` answer, as the core sends it (ADR-0138).
  ward: WardView.parse(
    '{"name":"Saekhi","setting":null,"part":"evening","hello":"Good evening",'
    '"date":"Saturday 25 October","you":"1 page to read.",'
    '"morning":{"said":null,"lines":[],"body":null},'
    '"look_back":{"said":"A quiet day. Nothing was due.","done":[],'
    '"reviewed":[],"reviewed_more":false,"moves":[],"ask_mood":true},'
    '"paused":[],"helpful":1}',
  ),
);

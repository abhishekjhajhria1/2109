/// The two screens the shell draws at `Positioned.fill` with nothing around
/// them.
///
/// `showSheet` wraps its child in [Sheet], which brings a scrim, a panel, a
/// handle and a spoken way out. **`pushSheet` brings none of that** — the shell
/// puts the widget straight over the live destination underneath. Two screens
/// are pushed that way, and each therefore owes two things nothing else in the
/// app owes:
///
/// 1. **An opaque ground.** Curious drew a bare `CustomScrollView` for a while
///    and Today showed straight through it: two full screens of text on top of
///    one another, stable, not a transition. Every harness was green — the
///    analyzer, 173 widget tests and the camera all shoot a screen standing on
///    its own, where there is nothing underneath to show through.
/// 2. **A drawn way out.** A sheet has a scrim to tap and a handle to pull; a
///    mode has neither, and the shell has no `Navigator`, so nothing here can
///    be edge-swiped. On Android system back reaches it. **On iOS there is no
///    system back**, so a mode with no mark on it is a room with no door.
///
/// This file asserts both for Curious, which is a room since M6 (the room
/// brings the ground and the back arrow, as Settings' does). It is
/// structural rather than photographic on purpose: the ground is a paint, and
/// a golden of a screen alone cannot see a screen that is missing one.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/paper/kit.dart' show PaperGround;
import 'package:constellation/design/paper/tokens.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/curious.dart';
import 'package:constellation/shell/navbar.dart' show Dest;
import 'package:constellation/shell/room.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

const Size phone = Size(412, 915);

void main() {
  setUpAll(loadShippedFonts);

  testWidgets('Curious paints a ground over the destination underneath', (
    WidgetTester tester,
  ) async {
    await _pump(tester, CuriousDest.room(_view()));

    // It stands on the room's paper ground, opaque (a mode's own until M6,
    // and the moving light from ADR-0159 to M5): it is drawn over a live
    // destination, so a translucent ground would show two screens at once.
    expect(find.byType(Curious), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(Room),
        matching: find.byType(PaperGround),
      ),
      findsOneWidget,
    );
    expect(Paper.light.ground.a, 1.0);
    expect(Paper.dark.ground.a, 1.0);

    // And it covers the window rather than only the text it holds.
    final Size covered = tester.getSize(
      find
          .descendant(of: find.byType(Room), matching: find.byType(PaperGround))
          .first,
    );
    expect(
      covered,
      phone,
      reason: 'the whole window, not a band behind a list',
    );
  });

  testWidgets('Curious can be left without system back', (
    WidgetTester tester,
  ) async {
    bool dismissed = false;
    await _pump(
      tester,
      CuriousDest.room(_view()),
      onDismiss: () => dismissed = true,
    );

    // Found the way a screen reader finds it: an arrow on its own says
    // nothing.
    final Finder out = find.bySemanticsLabel('Back');
    expect(
      out,
      findsOneWidget,
      reason: 'iOS has no back button, and this is not a route to swipe',
    );

    await tester.tap(out);
    await tester.pump();
    expect(dismissed, isTrue, reason: 'the mark has to actually close it');
  });
}

/// The mode, under the scope it reads and nothing else — no shell, so what is
/// asserted is the screen's own doing rather than something the shell lends it.
Future<void> _pump(
  WidgetTester tester,
  Widget mode, {
  VoidCallback? onDismiss,
}) async {
  await tester.binding.setSurfaceSize(phone);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(
        size: phone,
        devicePixelRatio: 1,
        padding: EdgeInsets.only(top: 48, bottom: 24),
        viewPadding: EdgeInsets.only(top: 48, bottom: 24),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.light,
          child: ShellScope(
            go: (Dest _) {},
            pushSheet: (WidgetBuilder _) {},
            dismissTop: () {
              onDismiss?.call();
              return true;
            },
            claimBack: (bool Function() _) {},
            releaseBack: (bool Function() _) {},
            child: mode,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Enough of a core answer for a screen that reads only titles and heat.
CoreView _view() => CoreView(
  today: TodayView.parse(
    '{"headline":"Nothing due.","due_cards":0,"due_minutes":0,'
    '"inbox_count":0,"inbox_minutes":0,"slipping":0,"next_to_learn":[],'
    '"census":{"unlit":1},"exams":[],"offer":null,"concepts_known":0,'
    '"mastered":0}',
  ),
  exams: const <ExamStanding>[],
  nodes: const <MapNode>[],
  roadmap: RoadmapView.parse('{"slipping":[],"ready":[],"blocked":[]}'),
  ladder: const <LadderRung>[],
  titles: const <String, String>{'world/light/lenses': 'Lenses and focus'},
  routine: RoutineView.parse('{}'),
  kept: null,
  checkIn: null,
  outlook: null,
  opCount: 0,
  library: LibraryView.parse('{}'),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
  examBlurbs: const <String, String>{},
  notes: const <NoteRow>[],
  wanted: const <String>[],
);

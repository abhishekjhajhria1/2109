/// Walking the real app with the real core (ADR-0158): the folder, the
/// waits and the few things a walk does. Shared by `walk_test.dart` and
/// `walk_exam_test.dart` - one student to a file, because each file runs in
/// its own process and a second app launch in one process does not start
/// from nothing.
library;

import 'dart:ffi' show DynamicLibrary;
import 'dart:io';

import 'package:constellation/main.dart';
import 'package:constellation/design/paper/kit.dart' show PaperField;
import 'package:constellation/design/paper/say.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Whether a host build of the core can be loaded here.
final bool hostCore = () {
  try {
    DynamicLibrary.open('libbrain.so');
    return true;
  } on Object {
    return false;
  }
}();

/// Why a walk is skipped where there is no host core.
const String noHostCore =
    'no host core: cargo build -p brain-ffi, then run with '
    'LD_LIBRARY_PATH pointing at target/debug';

/// The app over a fresh folder, and the few things a walk does to it.
class Walk {
  Walk(this.tester);

  final WidgetTester tester;

  static Future<Walk> begin(WidgetTester tester) async {
    final Directory dir = Directory.systemTemp.createTempSync('saekhi-walk');
    addTearDown(() => dir.deleteSync(recursive: true));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall call) async => dir.path,
        );
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final Walk walk = Walk(tester);
    await tester.pumpWidget(const ConstellationApp());
    await walk.waitFor('What fills your days?');
    // The shipped roadmaps load after the first frame; give them their time.
    await walk.settle(40);
    return walk;
  }

  /// Pumps until [text] is on screen, for at most about ten seconds: the
  /// core's file work is real, and its time is not a constant.
  Future<void> waitFor(String text) async {
    for (int i = 0; i < 250 && find.text(text).evaluate().isEmpty; i++) {
      await settle(1);
    }
    if (find.text(text).evaluate().isEmpty) {
      final List<String> seen = <String>[
        for (final Element e in find.byType(Text).evaluate())
          if ((e.widget as Text).data case final String d) d,
      ];
      fail('waited for "$text"; the screen says: ${seen.take(12).join(' | ')}');
    }
  }

  /// Lets the core's file work and the frames after it finish. The app
  /// moves on its own (the clock), so it is pumped rather than settled.
  Future<void> settle([int rounds = 15]) async {
    for (int i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> tap(String text) async {
    await waitFor(text);
    final Finder f = find.text(text);
    await tester.ensureVisible(f.last);
    await tester.pump();
    await tester.tap(f.last, warnIfMissed: false);
    await settle();
  }

  Future<void> type(String words) async {
    await tester.enterText(find.byType(EditableText).last, words);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(6);
  }

  /// Types [words] into the field whose hint is [hint], and presses done:
  /// for a page with more than one field, as day one's second page has.
  Future<void> typeInto(String hint, String words) async {
    await waitFor(hint);
    final Finder field = find.descendant(
      of: find.ancestor(of: find.text(hint), matching: find.byType(PaperField)),
      matching: find.byType(EditableText),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, words);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(6);
  }

  /// Writes [words] in Ask's box without sending, as a reader does while
  /// the doors under it narrow to what they typed.
  Future<void> write(String words) async {
    await tester.enterText(find.byType(EditableText).last, words);
    await settle(4);
  }

  Future<void> ask(String words) async {
    await tester.enterText(find.byType(EditableText).last, words);
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await settle();
  }

  /// Taps [text] if it appears within about a second - for a question the
  /// app asks only sometimes, such as whether the phone may fill in the rest.
  Future<void> tapIfAsked(String text) async {
    for (int i = 0; i < 25 && find.text(text).evaluate().isEmpty; i++) {
      await settle(1);
    }
    if (find.text(text).evaluate().isNotEmpty) await tap(text);
  }

  /// The screen's one sentence (ADR-0191), drawn word by word, so not one
  /// `Text` a finder can match.
  String get said => tester.widget<SayLine>(find.byType(SayLine)).text;

  /// The system's back.
  Future<void> back() async {
    await tester.binding.handlePopRoute();
    await settle();
  }
}

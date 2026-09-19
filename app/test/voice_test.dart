/// A thought spoken, and the states between the button and the note.
///
/// The recogniser is Android's and cannot run here, so what is tested is the
/// part that is ours: **the state machine, and the two places it would be wrong
/// in a way nobody would notice on a working phone.**
library;

import 'package:constellation/core/speech.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:constellation/sheets/speak.dart' show biasWords;

const MethodChannel _voice = MethodChannel('constellation/voice');

/// Stands in for `Speech.kt`. [answers] is what `start` replies with.
void _platform(WidgetTester tester, {String answers = 'listening'}) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_voice, (
    MethodCall call,
  ) async {
    return switch (call.method) {
      'available' => true,
      'start' => answers,
      _ => null,
    };
  });
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _voice,
      null,
    ),
  );
}

/// Sends what the platform would send, through the handler [Dictation] installed.
Future<void> _fromPlatform(
  WidgetTester tester,
  String method, [
  Object? argument,
]) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    _voice.name,
    _voice.codec.encodeMethodCall(MethodCall(method, argument)),
    (_) {},
  );
}

void main() {
  // The recogniser takes a *hint*, and a hint that is 460 terms long is no
  // hint at all: every word added makes every other word matter less.
  test('the words to expect are capped, and nothing blank is offered', () {
    final List<String> many = <String>[
      for (int i = 0; i < 460; i++) 'Concept $i',
    ];
    expect(biasWords(many).length, 100);
    expect(
      biasWords(many).first,
      'Concept 0',
      reason: 'stable across launches',
    );
    expect(
      biasWords(<String>['Bayes', '  ', '', 'Thevenin']),
      <String>['Bayes', 'Thevenin'],
      reason: 'a blank term teaches the recogniser nothing and costs a slot',
    );
  });

  testWidgets('a partial revises the transcript rather than appending to it', (
    WidgetTester tester,
  ) async {
    // **The one thing about recognisers that breaks naive code.** They rewrite
    // what they already said — `bays` becomes `Bayes` two words later — so a
    // surface that appended partials would end up with every draft of the
    // sentence concatenated.
    _platform(tester);
    final Dictation voice = Dictation();
    addTearDown(voice.dispose);

    await voice.start();
    await _fromPlatform(tester, 'partial', 'bays');
    expect(voice.said, 'bays');
    await _fromPlatform(tester, 'partial', 'Bayes theorem');
    expect(voice.said, 'Bayes theorem');
  });

  testWidgets('release is not commit', (WidgetTester tester) async {
    // A recogniser deciding what you said is not an explicit user action, and
    // rule 4 says nothing is captured without one. So the end of an utterance
    // is `heard` — a transcript waiting to be read back — never a write.
    _platform(tester);
    final Dictation voice = Dictation();
    addTearDown(voice.dispose);

    await voice.start();
    await _fromPlatform(tester, 'partial', 'base rates matter');
    await _fromPlatform(tester, 'said', 'Base rates matter.');

    expect(voice.state, Dictating.heard);
    expect(voice.said, 'Base rates matter.');
  });

  testWidgets('an empty final answer does not throw away the words', (
    WidgetTester tester,
  ) async {
    // A recogniser that times out on the tail of a real sentence sends an empty
    // result. Taking it would erase words the reader watched arrive, which is
    // the worst thing this screen could do.
    _platform(tester);
    final Dictation voice = Dictation();
    addTearDown(voice.dispose);

    await voice.start();
    await _fromPlatform(tester, 'partial', 'conditional probability');
    await _fromPlatform(tester, 'said', '');

    expect(voice.said, 'conditional probability');
    expect(voice.state, Dictating.heard);
  });

  testWidgets('a timeout after real words is not a failure', (
    WidgetTester tester,
  ) async {
    _platform(tester);
    final Dictation voice = Dictation();
    addTearDown(voice.dispose);

    await voice.start();
    await _fromPlatform(tester, 'partial', 'prior and likelihood');
    await _fromPlatform(tester, 'failed', 'nothing was said');

    expect(voice.state, Dictating.heard, reason: 'the words are kept');
    expect(voice.failure, isNull);
  });

  testWidgets('a grant does not open the microphone', (
    WidgetTester tester,
  ) async {
    // **The dialog outlives the finger.** It goes up while somebody is holding
    // the button and is answered after they have let go, so a grant that
    // started listening would open the microphone with nobody holding anything
    // and nothing on screen to stop it. Found on a real emulator, where the
    // status bar lit up after the dialog closed.
    _platform(tester, answers: 'asking');
    final Dictation voice = Dictation();
    addTearDown(voice.dispose);

    await voice.start();
    expect(voice.state, Dictating.asking);
    await _fromPlatform(tester, 'granted');

    expect(voice.state, Dictating.allowed);
    expect(voice.state, isNot(Dictating.live));
  });

  testWidgets('a refusal is said in words, and is not a crash', (
    WidgetTester tester,
  ) async {
    _platform(tester, answers: 'asking');
    final Dictation voice = Dictation();
    addTearDown(voice.dispose);

    await voice.start();
    await _fromPlatform(tester, 'refused');

    expect(voice.state, Dictating.failed);
    expect(voice.failure, isNotNull);
  });

  testWidgets('the platform names what went wrong, and the app repeats it', (
    WidgetTester tester,
  ) async {
    // Eleven recogniser errors, each a state somebody can actually be in.
    // "Something went wrong" for all of them would be the app refusing to say
    // which — and the one that matters most, no offline model for this
    // language, is fixed somewhere this app cannot reach.
    _platform(tester);
    final Dictation voice = Dictation();
    addTearDown(voice.dispose);

    await voice.start();
    await _fromPlatform(
      tester,
      'failed',
      'this phone has no offline speech model for your language',
    );

    expect(
      voice.failure,
      'this phone has no offline speech model for your language',
    );
  });

  testWidgets('a phone with no recogniser answers false rather than throwing', (
    WidgetTester tester,
  ) async {
    // iOS today: there is no implementation behind the channel at all. The
    // surface draws the absence rather than a button that does nothing.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _voice,
      (MethodCall call) async => throw MissingPluginException(),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _voice,
        null,
      ),
    );

    expect(await Dictation.available(), isFalse);
  });
}

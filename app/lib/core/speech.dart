/// The microphone, and the only thing in this app that talks to it.
///
/// ## What is here and what is not
///
/// This file gets **words**. It decides nothing about them. Which concepts a
/// sentence names, what it should read like once the disfluencies are gone, and
/// what op it becomes are `brain_heard` and `brain_polish` in the core — the
/// edge half of ADR-0027, exactly like the screenshot reader.
///
/// ## Why there is a Kotlin file behind this
///
/// Flutter has no speech recognition and cannot have: it needs a microphone and
/// a recogniser, and both live on the platform. Every Dart package that offers
/// it is a `MethodChannel` onto `SpeechRecognizer` with a wrapper round it, and
/// ours is `android/app/src/main/kotlin/.../Speech.kt` — a hundred lines we can
/// read, against a dependency whose lifecycle handling we could not.
///
/// **iOS is not built yet.** `SFSpeechRecognizer` is the same shape and belongs
/// in a Swift file beside this one; until it exists [Dictation.available]
/// answers false there and the surface draws the absence rather than a button
/// that does nothing.
///
/// ## The audio is never kept
///
/// The transcript is the capture. There is no recording to leak, to sync, or to
/// have to explain — and from Android 12 the recogniser is an on-device one, so
/// the sound never leaves the phone either.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Where a dictation is.
///
/// **[heard] is a real state and not a formality.** Release is not commit: a
/// recogniser deciding what you said is not an explicit user action, and rule 4
/// says nothing is captured without one. So stopping shows the transcript, and
/// the op is written when the reader sends it.
enum Dictating {
  /// Nothing said yet.
  idle,

  /// The permission dialog is up.
  asking,

  /// The microphone was just allowed, and nothing is being held down.
  ///
  /// **A state of its own because the dialog outlives the finger.** It goes up
  /// while somebody is pressing the button and is answered after they have let
  /// go, so a grant that started listening would open the microphone with
  /// nobody holding anything and no way on screen to stop it.
  allowed,

  /// Listening.
  live,

  /// Stopped, with a transcript waiting to be read back and confirmed.
  heard,

  /// The recogniser gave up, and [Dictation.failure] says why.
  failed,
}

/// One dictation, from the button to the transcript.
class Dictation extends ChangeNotifier {
  Dictation() {
    _channel.setMethodCallHandler(_fromPlatform);
  }

  static const MethodChannel _channel = MethodChannel('constellation/voice');

  Dictating _state = Dictating.idle;

  /// The transcript as it stands. **The whole thing, revised in place** — a
  /// recogniser rewrites what it already said, so this is never appended to.
  String said = '';

  /// Loudness, roughly 0 to 10, for something on screen that moves. Null until
  /// the platform reports one.
  double level = 0;

  /// What went wrong, in the platform's own words. Null unless [state] is
  /// [Dictating.failed].
  String? failure;

  Dictating get state => _state;

  /// Whether this phone can do it at all.
  ///
  /// A device with no recogniser is a real state — and on Android 11 and up it
  /// is also what you get when the manifest forgets to declare that it can see
  /// one. The surface draws the absence rather than a button that does nothing.
  static Future<bool> available() async {
    try {
      return await _channel.invokeMethod<bool>('available') ?? false;
    } on Object {
      // No implementation on this platform, which is iOS today. Not an error.
      return false;
    }
  }

  /// Starts listening, asking for the microphone if this is the first time.
  ///
  /// The permission is requested **here**, at the moment it is used, and never
  /// at launch: a microphone permission requested by an app you have not yet
  /// asked to listen is one most people refuse, and rightly.
  /// [expect] is words this reader is likely to say — their own syllabus.
  ///
  /// **A hint, not a vocabulary.** From Android 13 the recogniser will take a
  /// list of strings to lean towards, which is the one cheap thing that makes
  /// *Thevenin* and *conditional probability* come back as themselves instead
  /// of as something ordinary. Older phones ignore it, and nothing here
  /// depends on it having been read.
  Future<void> start({List<String> expect = const <String>[]}) async {
    // **Whoever listens hears.** Ask's box and the Say it sheet each hold a
    // Dictation on the one channel; the one that starts takes the events back,
    // so a sheet that closed (and let go of the channel) never deafens Ask.
    _channel.setMethodCallHandler(_fromPlatform);
    said = '';
    level = 0;
    failure = null;
    _move(Dictating.asking);
    try {
      final String? answer = await _channel.invokeMethod<String>(
        'start',
        <String, Object?>{'bias': expect},
      );
      if (answer == 'listening') _move(Dictating.live);
      // 'asking' leaves the dialog up; the grant arrives through the channel.
    } on Object catch (e) {
      failure = '$e';
      _move(Dictating.failed);
    }
  }

  /// Asks the recogniser for its final answer.
  ///
  /// **Not the same as [cancel].** Stopping is "release to read it back";
  /// cancelling throws the utterance away.
  Future<void> stop() async {
    if (_state != Dictating.live && _state != Dictating.asking) return;
    // A press that only raised the permission dialog has nothing to stop.
    if (_state == Dictating.asking && said.isEmpty) {
      _move(Dictating.idle);
      return;
    }
    try {
      await _channel.invokeMethod<void>('stop');
    } on Object {
      // A recogniser that has already stopped is not a failure.
    }
  }

  /// Throws the utterance away.
  Future<void> cancel() async {
    said = '';
    _move(Dictating.idle);
    try {
      await _channel.invokeMethod<void>('cancel');
    } on Object {
      // As above.
    }
  }

  @override
  void dispose() {
    // **Released, not left running.** A recogniser holds the microphone, and
    // one that outlives the screen that started it is an app quietly listening,
    // which is the exact thing this product refuses to do.
    unawaited(_channel.invokeMethod<void>('cancel').catchError((Object _) {}));
    _channel.setMethodCallHandler(null);
    super.dispose();
  }

  Future<void> _fromPlatform(MethodCall call) async {
    switch (call.method) {
      case 'granted':
        _move(Dictating.allowed);
      case 'listening':
      case 'ready':
        _move(Dictating.live);
      case 'level':
        level = (call.arguments as num?)?.toDouble() ?? 0;
        notifyListeners();
      case 'partial':
        said = (call.arguments as String?) ?? said;
        notifyListeners();
      case 'said':
        final String finished = (call.arguments as String?) ?? '';
        // **The last partial wins when the final answer is empty.** A
        // recogniser that times out after a sentence sends an empty result, and
        // taking it would throw away words the reader watched arrive.
        if (finished.isNotEmpty) said = finished;
        _move(said.isEmpty ? Dictating.idle : Dictating.heard);
      case 'ended':
        // The speaker stopped; the final answer is still coming.
        break;
      case 'refused':
        failure = 'the microphone was not allowed';
        _move(Dictating.failed);
      case 'failed':
        final String why =
            (call.arguments as String?) ?? 'the recogniser stopped';
        // "Nothing was said" after words have arrived is a timeout on the tail
        // of a real sentence, not a failure — keep what was heard.
        if (said.isNotEmpty && why == 'nothing was said') {
          _move(Dictating.heard);
        } else {
          failure = why;
          _move(Dictating.failed);
        }
    }
  }

  void _move(Dictating to) {
    _state = to;
    notifyListeners();
  }
}

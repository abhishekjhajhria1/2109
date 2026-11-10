/// A room, recorded and turned into words on this phone (ADR-0072).
///
/// The sibling of [Dictation] in `speech.dart`, and deliberately shaped like
/// it: a state, a level to draw, and a transcript at the end. That one is a
/// sentence said into a field by a finger held down; this one is a lecture or a
/// conversation, recorded and transcribed afterwards by a model on the device.
///
/// **Everything after the words is the core's**, exactly as before — the
/// transcript goes through `brain_heard` and `brain_polish` like any other, so
/// swapping the engine underneath changes nothing above this file.
///
/// ## The model is fetched once, and checked
///
/// Whisper's weights are tens of megabytes, most readers will never ask for
/// them, and they are **not in the app**. They are downloaded on request and
/// verified against a SHA-256 this app knew before it asked — so a truncated
/// download, a proxy's error page, or a substituted file is refused rather than
/// run. The hashes below are Hugging Face's own LFS object ids, which *are* the
/// sha256 of the file.
///
/// ## What this will not do
///
/// Record a call. No third-party Android app has had access to call audio since
/// 10, Play's policy closed the accessibility route in 2022, and iOS exposes
/// none at all. This is a microphone in a room, which is a different thing and
/// is allowed.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// One size of the voice model a reader can choose.
///
/// There is no per-language Whisper: one file covers every language, and the
/// `.en` variants are the same size as the multilingual ones. **The size lever
/// is quantization, not locale** — the first three are `q5_1`, about 5.5 bits
/// per weight instead of 16, and the largest is `q5_0`, which is what upstream
/// publishes for it.
@immutable
class VoiceModel {
  const VoiceModel({
    required this.id,
    required this.name,
    required this.file,
    required this.bytes,
    required this.sha256,
    required this.multilingual,
    required this.note,
  });

  /// The four worth offering. Smallest first: the cheapest phone is the one
  /// most likely to be asked to do this, and the largest is a deliberate cliff
  /// rather than a fourth step — see [offered]'s last entry.
  static const List<VoiceModel> offered = <VoiceModel>[
    VoiceModel(
      id: 'tiny.en',
      name: 'Small',
      file: 'ggml-tiny.en-q5_1.bin',
      bytes: 32166155,
      sha256:
          'c77c5766f1cef09b6b7d47f21b546cbddd4157886b3b5d6d4f709e91e66c7c2b',
      multilingual: false,
      note: 'English only. For an older phone, or a slow connection.',
    ),
    VoiceModel(
      id: 'base.en',
      name: 'Standard',
      file: 'ggml-base.en-q5_1.bin',
      bytes: 59721011,
      sha256:
          '4baf70dd0d7c4247ba2b81fafd9c01005ac77c2f9ef064e00dcf195d0e2fdd2f',
      multilingual: false,
      note: 'English only, and noticeably better. The one to take.',
    ),
    VoiceModel(
      id: 'small',
      name: 'Every language',
      file: 'ggml-small-q5_1.bin',
      bytes: 190085487,
      sha256:
          'ae85e4a935d7a567bd102fe55afc16bb595bdb618e11b2fc7591bc08120411bb',
      multilingual: true,
      note: 'Handles switching language mid-sentence.',
    ),
    // **`large-v3-turbo`, and not `medium`.** The obvious next rung up from
    // `small` is `medium-q5_0` at 539 MB, and it is the wrong one: turbo is
    // 574 MB — 35 MB more, on a download this size a rounding error — and it
    // is both more accurate and several times faster, because the decoder is
    // four layers where medium's is twenty-four. Offering medium as well would
    // be a longer list where every added row is dominated by one already on it.
    //
    // **Not verified against this device's engine.** `whisper-android` 1.0.0
    // vendors a `libwhisper.so` whose model table reads tiny/base/small/medium/
    // large, and upstream reports every `large-v3` variant as `large` — so the
    // strings cannot say whether its whisper.cpp is new enough to read a
    // four-layer decoder. If it is not, `Whisper.loadModel` fails and `Ears`
    // says so: that path catches `Throwable`, not `Exception` (ADR-0075), so
    // the cost of being wrong here is a wasted download and a sentence on
    // screen, never a crash. It has not been run on a phone.
    VoiceModel(
      id: 'large-v3-turbo',
      name: 'Best',
      file: 'ggml-large-v3-turbo-q5_0.bin',
      bytes: 574041195,
      sha256:
          '394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2',
      multilingual: true,
      note:
          'Every language, and the most accurate by a long way. '
          'A big download, and it wants a recent phone.',
    ),
  ];

  /// The default for a phone in [locale] — the multilingual one where English
  /// is not the language of the place, because that is where a sentence is
  /// most likely to change language half way through.
  ///
  /// **`firstWhere` is load-bearing**, now that there are two multilingual
  /// models: it takes the smaller. A default is a thing chosen for somebody
  /// who has not chosen, and choosing a 574 MB download on their behalf —
  /// possibly on mobile data — is not a default, it is a decision.
  static VoiceModel forLocale(String locale) {
    final bool english = locale.toLowerCase().startsWith('en');
    return english
        ? offered.firstWhere((VoiceModel m) => m.id == 'base.en')
        : offered.firstWhere((VoiceModel m) => m.multilingual);
  }

  final String id;

  /// What the reader is choosing between. Never the model's own name: *base.en*
  /// is a fact about a file, not a choice a person can weigh.
  final String name;

  final String file;
  final int bytes;

  /// Hugging Face's LFS object id, which is the file's sha256.
  final String sha256;

  final bool multilingual;
  final String note;

  /// Where it comes from.
  String get url =>
      'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/$file';

  /// Its size, said the way a download is said.
  String get size => '${(bytes / 1000000).round()} MB';
}

/// Where a recording is.
enum Hearing {
  /// Nothing is being recorded.
  idle,

  /// The permission dialog is up.
  asking,

  /// Recording.
  listening,

  /// Stopped, and the model is reading it.
  thinking,

  /// There is a transcript waiting to be read and kept.
  heard,

  /// Something went wrong, and [Ears.failure] says what.
  failed,
}

/// The microphone, the model, and the transcript they produce.
class Ears extends ChangeNotifier {
  Ears({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('constellation/ears') {
    _channel.setMethodCallHandler(_fromPlatform);
  }

  final MethodChannel _channel;

  Hearing state = Hearing.idle;

  /// Loudness, 0..10, while recording. Something on screen to move.
  int level = 0;

  /// What was said, once [state] is [Hearing.heard].
  String said = '';

  /// Why it stopped, in words a person can act on.
  String? failure;

  /// 0..100 while a model is downloading, and null when none is.
  int? fetching;

  /// Whether a recording notice would actually be seen (ADR-0075).
  ///
  /// The recording runs either way — a foreground service does not need the
  /// notification permission to exist, only to be *visible*. But a reader
  /// recording with nothing on screen saying so, and no way back into the app
  /// from outside it, is worse than one who was told, so the sheet says it.
  ///
  /// True on any platform that does not have the question, which is the honest
  /// answer there: nothing is being hidden.
  Future<bool> noticed() async {
    try {
      return await _channel.invokeMethod<bool>('notices') ?? true;
    } on Object {
      return true;
    }
  }

  /// Whether a model is on this phone, and how big it is.
  Future<({bool present, int bytes})> model() async {
    try {
      final Map<Object?, Object?>? answer = await _channel
          .invokeMethod<Map<Object?, Object?>>('model');
      return (
        present: answer?['present'] == true,
        bytes: (answer?['bytes'] as num?)?.toInt() ?? 0,
      );
    } on Object {
      return (present: false, bytes: 0);
    }
  }

  /// Fetches [choice], refusing anything whose hash is not the expected one.
  Future<bool> fetch(VoiceModel choice) async {
    fetching = 0;
    failure = null;
    notifyListeners();
    try {
      await _channel.invokeMethod<bool>('fetch', <String, Object?>{
        'url': choice.url,
        'sha256': choice.sha256,
      });
      return true;
    } on PlatformException catch (e) {
      failure = e.message ?? 'the model could not be fetched';
      return false;
    } finally {
      fetching = null;
      notifyListeners();
    }
  }

  /// Throws the model away. Tens of megabytes is worth being able to undo.
  Future<void> forget() async {
    await _channel.invokeMethod<bool>('forget');
    notifyListeners();
  }

  /// Starts recording. The permission is asked for here, never at launch.
  Future<void> start() async {
    said = '';
    level = 0;
    failure = null;
    _move(Hearing.asking);
    try {
      final String? answer = await _channel.invokeMethod<String>('start');
      if (answer == 'listening') {
        _move(Hearing.listening);
      } else if (answer == 'failed') {
        failure = 'the microphone could not be opened';
        _move(Hearing.failed);
      }
      // 'asking' leaves the dialog up; the answer arrives through the channel.
    } on PlatformException catch (e) {
      failure = e.message ?? 'the microphone could not be opened';
      _move(Hearing.failed);
    }
  }

  /// Stops, and reads what was recorded. The audio is deleted either way.
  Future<void> stop({String language = 'en'}) async {
    if (state != Hearing.listening) return;
    _move(Hearing.thinking);
    try {
      final String? take = await _channel.invokeMethod<String>('stop');
      if (take == null) {
        failure = 'nothing was recorded';
        _move(Hearing.failed);
        return;
      }
      final String? words = await _channel.invokeMethod<String>(
        'transcribe',
        <String, Object?>{'path': take, 'language': language},
      );
      said = (words ?? '').trim();
      if (said.isEmpty) {
        failure = 'nothing was said';
        _move(Hearing.failed);
        return;
      }
      _move(Hearing.heard);
    } on PlatformException catch (e) {
      failure = e.message ?? 'that could not be read back';
      _move(Hearing.failed);
    }
  }

  /// Throws the recording away without reading it.
  Future<void> cancel() async {
    said = '';
    level = 0;
    _move(Hearing.idle);
    try {
      await _channel.invokeMethod<void>('cancel');
    } on Object {
      // Cancelling is best effort: there may be nothing to cancel.
    }
  }

  /// The language to transcribe in, from the phone's own locale.
  ///
  /// Forced rather than detected: it is faster, and more accurate, and the
  /// phone already knows.
  static String languageOf(String locale) {
    final String head = locale.split(RegExp('[_-]')).first.toLowerCase();
    return head.isEmpty ? 'en' : head;
  }

  /// This phone's language, for callers that do not want to think about it.
  static String get here => languageOf(Platform.localeName);

  Future<void> _fromPlatform(MethodCall call) async {
    switch (call.method) {
      case 'level':
        level = (call.arguments as num?)?.toInt() ?? 0;
        notifyListeners();
      case 'fetching':
        final int percent = (call.arguments as num?)?.toInt() ?? -1;
        fetching = percent < 0 ? null : percent;
        notifyListeners();
      case 'listening':
        _move(Hearing.listening);
      case 'refused':
        failure = 'the microphone was not allowed';
        _move(Hearing.failed);
    }
  }

  void _move(Hearing next) {
    state = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _channel.setMethodCallHandler(null);
    super.dispose();
  }
}

/// The phone's own small model, which understands what Ask's rules did not
/// (ADR-0180).
///
/// Ask's rules read a few dozen ways of saying each thing. A sentence they
/// find nothing in - *"finally wrapped up that chem lab thing"*, *"aaj physics
/// nahi gaya"* - goes to a 270M model trained on Saekhi's own actions, which
/// writes one call. The core reads the call, looks up the task, course or
/// skill, and offers exactly what the rules would have offered; nothing is
/// written until the reader taps.
///
/// This file is the model's state and the one question it is asked. It
/// decides nothing.
///
/// ## A choice, fetched on Wi-Fi
///
/// About 290 MB, so never in the app. The reader turns it on in Settings (or
/// says yes when Ask offers it once); Android's download manager fetches it
/// on an unmetered network, and the file is checked against [modelSha256]
/// before it is kept. Everything in Ask works without it.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'beat.dart';

/// Where the model is fetched from: set at build time
/// (`--dart-define=BRAIN_MODEL_URL=...`, `tools/build-apk.cjs`). Empty in a
/// build that names none, and then the model is not offered.
const String modelUrl = String.fromEnvironment('BRAIN_MODEL_URL');

/// The model file's SHA-256, known before it is asked for: a download that
/// does not match is deleted, never run. Changes with every retraining
/// (`tools/understood/README.md`).
const String modelSha256 = String.fromEnvironment(
  'BRAIN_MODEL_SHA256',
  defaultValue: '',
);

/// About how big the download is, for the sentence that offers it.
const int modelMegabytes = 290;

/// Where the model stands on this phone.
enum ModelState {
  /// Not on the phone, and not being fetched.
  none,

  /// Asked for, waiting for Wi-Fi.
  waiting,

  /// Coming down; [Understanding.percent] says how far.
  fetching,

  /// Down, being checked against its hash.
  checking,

  /// On the phone, and checked.
  ready,

  /// Something went wrong; [Understanding.reason] says what.
  failed,
}

/// The model's state, and the one thing it is asked.
class Understanding extends ChangeNotifier {
  Understanding({MethodChannel? channel, this.url = modelUrl, this.sha256 = modelSha256})
    : _channel = channel ?? const MethodChannel('constellation/understanding');

  final MethodChannel _channel;

  /// Where this build fetches the model from, and its hash.
  final String url;
  final String sha256;

  ModelState state = ModelState.none;

  /// How far a download has come, 0 to 100.
  int percent = 0;

  /// Why it failed: `download`, `wrong` (not the file expected) or `check`.
  String? reason;

  /// Whether the reader said *Not now* to Ask's one offer of it.
  bool declined = false;

  Beat? _watch;

  /// Whether this build can fetch the model at all. A phone other than
  /// Android has no runtime for it yet.
  bool get offered => url.isNotEmpty && sha256.isNotEmpty && Platform.isAndroid;

  /// Whether a sentence can be handed to it now.
  bool get ready => state == ModelState.ready;

  /// Asks the phone where the model stands, and keeps asking while it is on
  /// its way.
  Future<void> refresh() async {
    if (!Platform.isAndroid) return;
    try {
      final Map<Object?, Object?>? answer = await _channel
          .invokeMethod<Map<Object?, Object?>>('status');
      _take(answer);
    } on Object {
      // No channel (a test, another platform): nothing is on the phone.
      _set(ModelState.none);
    }
  }

  /// Fetches the model on Wi-Fi. Returns at once; [state] follows it.
  Future<void> fetch() async {
    if (!offered) return;
    try {
      _take(
        await _channel.invokeMethod<Map<Object?, Object?>>(
          'fetch',
          <String, Object?>{'url': url, 'sha256': sha256},
        ),
      );
    } on PlatformException catch (e) {
      reason = e.message;
      _set(ModelState.failed);
    }
  }

  /// *Not now*, to Ask's offer: Ask does not offer it again.
  Future<void> decline() async {
    declined = true;
    notifyListeners();
    try {
      _take(await _channel.invokeMethod<Map<Object?, Object?>>('decline'));
    } on Object {
      // Remembered for this run at least.
    }
  }

  /// Stops a download that has not finished.
  Future<void> cancel() async {
    try {
      _take(await _channel.invokeMethod<Map<Object?, Object?>>('cancel'));
    } on Object {
      _set(ModelState.none);
    }
  }

  /// Throws the model away: 290 MB is worth being able to undo.
  Future<void> forget() async {
    try {
      await _channel.invokeMethod<bool>('forget');
    } on Object {
      // Nothing to forget.
    }
    _set(ModelState.none);
  }

  /// What the model writes for [prompt] - the core's prompt, never words
  /// built here - or null when it is not ready or could not read it.
  Future<String?> read(String prompt) async {
    if (!ready) return null;
    try {
      return await _channel.invokeMethod<String>(
        'read',
        <String, Object?>{'prompt': prompt},
      );
    } on Object {
      return null;
    }
  }

  void _take(Map<Object?, Object?>? answer) {
    final String said = (answer?['state'] as String?) ?? 'none';
    percent = (answer?['percent'] as num?)?.toInt() ?? 0;
    reason = answer?['reason'] as String?;
    declined = answer?['declined'] == true || declined;
    _set(switch (said) {
      'waiting' => ModelState.waiting,
      'fetching' => ModelState.fetching,
      'checking' => ModelState.checking,
      'ready' => ModelState.ready,
      'failed' => ModelState.failed,
      _ => ModelState.none,
    });
  }

  void _set(ModelState next) {
    state = next;
    // While it is on its way, look again each second; once it has arrived
    // or stopped, stop looking.
    final bool moving =
        next == ModelState.waiting ||
        next == ModelState.fetching ||
        next == ModelState.checking;
    if (moving) {
      // Only while the app is in front (ADR-0200): the download carries on
      // without us, and coming back looks at once.
      _watch ??= Beat(every: const Duration(seconds: 1), onBeat: refresh);
    } else {
      _watch?.dispose();
      _watch = null;
    }
    notifyListeners();
  }

  /// What the state is, in a sentence a reader can act on.
  String get line => switch (state) {
    ModelState.none => 'About $modelMegabytes MB, on Wi-Fi only.',
    ModelState.waiting => 'Waiting for Wi-Fi.',
    ModelState.fetching => 'Downloading, $percent%.',
    ModelState.checking => 'Checking the download.',
    ModelState.ready => 'On this phone. Nothing you type leaves it.',
    ModelState.failed => switch (reason) {
      'wrong' => 'That download was not the right file, so it was deleted.',
      _ => 'The download did not finish. Try again on Wi-Fi.',
    },
  };

  @override
  void dispose() {
    _watch?.dispose();
    super.dispose();
  }
}

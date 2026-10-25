/// Today's screen time, as one number (ADR-0103 section 4).
///
/// Read only when **both** consents hold: *Usage access*, which the reader
/// turns on in Android's own settings, and `WatchingAllowed` in the log, which
/// the core answers ([Brain.mayWatch]). Then one total is handed to the core as
/// an argument, the way the clock is, and dropped — never an op, never a file.
/// Which apps were used never crosses into Dart at all.
///
/// iOS gives an app no such number, and there this answers nothing.
library;

import 'package:flutter/services.dart';

/// The phone's usage statistics, as this app talks to them.
class ScreenTime {
  ScreenTime({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('constellation/screen');

  final MethodChannel _channel;

  /// Whether Usage access is on for this app. False on a phone that cannot
  /// say, and in every test.
  Future<bool> granted() async {
    try {
      return await _channel.invokeMethod<bool>('granted') ?? false;
    } on Object {
      return false;
    }
  }

  /// Whether this phone can be asked at all. The channel answering is the
  /// test: a platform without it is a real state, not a refusal.
  Future<bool> available() async {
    try {
      await _channel.invokeMethod<bool>('granted');
      return true;
    } on Object {
      return false;
    }
  }

  /// Opens the system's Usage access screen. The answer arrives as the app
  /// resuming, when [granted] is asked again.
  Future<void> ask() async {
    try {
      await _channel.invokeMethod<void>('ask');
    } on Object {
      // No screen to open: nothing to say about it.
    }
  }

  /// Which apps today's screen time went to, the top few, as `{name,
  /// minutes}`. **The caller checks the core first** ([Brain.signals]).
  Future<List<Map<String, Object?>>> apps() async {
    try {
      final List<Object?> rows =
          await _channel.invokeMethod<List<Object?>>('apps') ?? <Object?>[];
      return <Map<String, Object?>>[
        for (final Object? row in rows)
          if (row is Map)
            <String, Object?>{
              'name': row['name'] as String? ?? '',
              'minutes': (row['minutes'] as num?)?.toInt() ?? 0,
            },
      ];
    } on Object {
      return const <Map<String, Object?>>[];
    }
  }

  /// Whether this copy was installed from outside a store - then Android
  /// blocks Usage access until restricted settings are allowed for it.
  Future<bool> sideloaded() async {
    try {
      return await _channel.invokeMethod<bool>('sideloaded') ?? false;
    } on Object {
      return false;
    }
  }

  /// Opens this app's info page, where *Allow restricted settings* is.
  Future<void> appInfo() async {
    try {
      await _channel.invokeMethod<void>('appInfo');
    } on Object {
      // No page to open: the steps are still said.
    }
  }

  /// Minutes the screen has been on and in use since local midnight, or null
  /// when Usage access is off or the phone could not say.
  ///
  /// **The caller checks [Brain.mayWatch] first.** The core ignores the number
  /// without the grant anyway; asking the platform for it would still be
  /// reading a signal the reader did not agree to.
  Future<int?> today() async {
    try {
      return (await _channel.invokeMethod<num>('today'))?.toInt();
    } on Object {
      return null;
    }
  }
}

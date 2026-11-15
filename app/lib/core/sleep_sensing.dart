/// Sleep for a reader with no watch, sensed by the phone itself (ADR-0181,
/// plan M55).
///
/// Google's Sleep API tells the phone, once a day, when its owner slept - from
/// motion and light, no watch, no stages. `SleepSensing.kt` keeps those times
/// on the phone for fourteen days; this hands them to the core as nights, in
/// the shape Health Connect's are. **It decides nothing.**
///
/// Only while the log holds both `SignalAllowed { sleep }` and
/// `{ sleep_sensed }` - the core's `signals()` answers `sleep_sensed: true`
/// only then - and only after Android's *Physical activity* permission,
/// asked at the reader's tap. Withdrawn, the phone unsubscribes and deletes
/// every night it kept.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'rest.dart';

/// The phone's sensed sleep, behind its channel.
class SleepSensing {
  const SleepSensing._();

  static const MethodChannel _channel = MethodChannel('constellation/sleep');

  /// Asks for Android's *Physical activity* permission, at a tap. True when it
  /// is already there; otherwise the dialog is up and [answered] completes with
  /// the reader's answer.
  static Future<bool> ask() async {
    if (!Platform.isAndroid) return false;
    final Completer<bool> answer = Completer<bool>();
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'permission' && !answer.isCompleted) {
        answer.complete(call.arguments == true);
      }
    });
    try {
      if (await _channel.invokeMethod<bool>('ask') == true) return true;
    } on Object {
      return false;
    }
    return answer.future;
  }

  /// Subscribes, idempotently - a subscription does not survive a restart, so
  /// this runs on every open while both grants stand. False with no
  /// permission or no Play services.
  static Future<bool> start() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('start') ?? false;
    } on Object {
      return false;
    }
  }

  /// Withdrawn: unsubscribes, and deletes every night kept.
  static Future<void> stop() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('stop');
    } on Object {
      // Nothing was kept.
    }
  }

  /// The nights the phone sensed, newest last.
  static Future<List<Night>> nights() async {
    if (!Platform.isAndroid) return const <Night>[];
    try {
      final List<Object?>? rows = await _channel.invokeListMethod<Object?>(
        'nights',
      );
      return <Night>[
        for (final Object? row in rows ?? const <Object?>[])
          if (row is Map<Object?, Object?>)
            Night(
              wokeMs: (row['woke_ms'] as num?)?.toInt() ?? 0,
              minutes: (row['minutes'] as num?)?.toInt() ?? 0,
            ),
      ];
    } on Object {
      return const <Night>[];
    }
  }

  /// The watch's nights, with the phone's added for any morning the watch has
  /// none: a watch that recorded a night knows it better than the phone does.
  static List<Night> merged(List<Night> watched, List<Night> sensed) {
    int day(Night n) =>
        DateTime.fromMillisecondsSinceEpoch(n.wokeMs).difference(DateTime(1970)).inDays;
    final Set<int> mornings = <int>{for (final Night n in watched) day(n)};
    return <Night>[
      ...watched,
      for (final Night n in sensed)
        if (!mornings.contains(day(n))) n,
    ]..sort((Night a, Night b) => a.wokeMs.compareTo(b.wokeMs));
  }
}

/// The phone's health store, read and never copied (ADR-0073).
///
/// Sleep is the one health signal with a mechanism that touches this product:
/// consolidation happens while you sleep, so a night is part of what a review
/// the next day is measuring. Steps and heart rate have no such link, and none
/// is read.
///
/// ## Nothing here is stored, by anybody
///
/// The nights are fetched, handed to the core as an argument — the way the
/// clock is — and dropped. They are never written to the op log, because the
/// log is append-only, exported in every backup and synced to every device,
/// while Health Connect holds this history already and will answer again
/// tomorrow.
///
/// ## The permission is the reader's to take back
///
/// Asked for at the moment they turn this on, never at launch, and revocable in
/// Health Connect itself — after which this simply sees no nights and the app
/// says nothing rather than complaining.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Whether this phone can answer at all.
enum HealthStore {
  /// Health Connect is there and can be asked.
  available,

  /// It is there but too old — the reader has to update it.
  needsUpdate,

  /// This phone does not have it. A real state, and not a refusal.
  absent,
}

/// One night, as the health store reported it.
@immutable
class Night {
  const Night({required this.wokeMs, required this.minutes});

  /// When the sleep ended, in epoch milliseconds.
  final int wokeMs;

  /// How long it lasted.
  final int minutes;

  Map<String, Object?> toJson() => <String, Object?>{
    'woke_ms': wokeMs,
    'minutes': minutes,
  };
}

/// What the core made of them, or null when there is not enough to compare.
@immutable
class RestFinding {
  const RestFinding({
    required this.nights,
    required this.shortNights,
    required this.afterShort,
    required this.afterFull,
    required this.shortRecall,
    required this.fullRecall,
    required this.said,
  });

  /// Reads the core's answer. `null` — the JSON literal — is the ordinary case.
  static RestFinding? parse(String json) {
    final Object? answer = jsonDecode(json);
    if (answer is! Map<String, dynamic>) return null;
    return RestFinding(
      nights: (answer['nights'] as num?)?.toInt() ?? 0,
      shortNights: (answer['short_nights'] as num?)?.toInt() ?? 0,
      afterShort: (answer['after_short'] as num?)?.toInt() ?? 0,
      afterFull: (answer['after_full'] as num?)?.toInt() ?? 0,
      shortRecall: (answer['short_recall'] as num?)?.toDouble() ?? 0,
      fullRecall: (answer['full_recall'] as num?)?.toDouble() ?? 0,
      said: answer['said'] as String?,
    );
  }

  final int nights;
  final int shortNights;
  final int afterShort;
  final int afterFull;
  final double shortRecall;
  final double fullRecall;

  /// The one sentence, or null when the gap is too small to be worth one.
  final String? said;
}

/// The health store, as this app talks to it.
class Rest extends ChangeNotifier {
  /// The fewest ops a log can hold and still produce a finding (ADR-0074).
  ///
  /// **A floor, not a copy of the gate.** `crates/core/src/rest.rs` needs
  /// `ENOUGH` reviews after short nights *and* `ENOUGH` after full ones, so a
  /// log with fewer than `ENOUGH * 2` ops of any kind cannot possibly contain
  /// enough reviews — whatever the nights say. The core still decides; this
  /// only avoids asking the platform a question whose answer cannot matter.
  ///
  /// It is worth the two lines because the alternative is waking Health
  /// Connect, requesting sixty days of sleep sessions and calling the core on
  /// **every cold start**, for every reader, for the first several weeks of
  /// their use — to be told `null` each time. `a_short_log_can_never_produce_a_
  /// finding` in the core pins the number this mirrors.
  static const int leastOps = 40;

  /// Whether a log this size could hold a finding at all.
  static bool couldSayAnything(int opCount) => opCount >= leastOps;

  Rest({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('constellation/rest') {
    _channel.setMethodCallHandler(_fromPlatform);
  }

  final MethodChannel _channel;

  /// Whether this phone has a health store. Null until it has been asked.
  HealthStore? store;

  /// Whether it will answer about sleep.
  bool allowed = false;

  /// Whether it will answer about steps (ADR-0141).
  bool stepsAllowed = false;

  /// Asks what is there. Safe to call on a phone with nothing.
  Future<void> look() async {
    try {
      final String? said = await _channel.invokeMethod<String>('available');
      store = switch (said) {
        'available' => HealthStore.available,
        'needs-update' => HealthStore.needsUpdate,
        _ => HealthStore.absent,
      };
      allowed =
          store == HealthStore.available &&
          (await _channel.invokeMethod<bool>('granted') ?? false);
      stepsAllowed =
          store == HealthStore.available &&
          (await _channel.invokeMethod<bool>('stepsGranted') ?? false);
    } on Object {
      store = HealthStore.absent;
      allowed = false;
      stepsAllowed = false;
    }
    notifyListeners();
  }

  /// Opens the permission screen. The answer arrives through the channel.
  Future<void> ask() async {
    try {
      await _channel.invokeMethod<void>('ask');
    } on PlatformException {
      // A phone with no screen to ask from. Nothing to say about it.
    }
  }

  /// Opens Health Connect's steps permission. The answer arrives through
  /// the channel.
  Future<void> askSteps() async {
    try {
      await _channel.invokeMethod<void>('askSteps');
    } on PlatformException {
      // No screen to ask from.
    }
  }

  /// Whether Health Connect will answer about steps, asked without taking
  /// the channel's answers away from a [Rest] a screen is holding.
  static Future<bool> stepsGranted([
    MethodChannel channel = const MethodChannel('constellation/rest'),
  ]) async {
    try {
      return await channel.invokeMethod<bool>('stepsGranted') ?? false;
    } on Object {
      return false;
    }
  }

  /// Asks for steps, likewise.
  static Future<void> askForSteps([
    MethodChannel channel = const MethodChannel('constellation/rest'),
  ]) async {
    try {
      await channel.invokeMethod<void>('askSteps');
    } on Object {
      // No screen to ask from.
    }
  }

  /// Whether Health Connect will answer about sleep, asked without taking
  /// the channel's answers away from a [Rest] a screen is holding.
  static Future<bool> sleepGranted([
    MethodChannel channel = const MethodChannel('constellation/rest'),
  ]) async {
    try {
      return await channel.invokeMethod<bool>('granted') ?? false;
    } on Object {
      return false;
    }
  }

  /// Asks for sleep, likewise - only after `SignalAllowed { sleep }` says
  /// yes (ADR-0174).
  static Future<void> askForSleep([
    MethodChannel channel = const MethodChannel('constellation/rest'),
  ]) async {
    try {
      await channel.invokeMethod<void>('ask');
    } on Object {
      // No screen to ask from.
    }
  }

  /// Whether Health Connect will answer about workouts (ADR-0174).
  static Future<bool> workoutsGranted([
    MethodChannel channel = const MethodChannel('constellation/rest'),
  ]) async {
    try {
      return await channel.invokeMethod<bool>('workoutsGranted') ?? false;
    } on Object {
      return false;
    }
  }

  /// Asks for workouts, only after `SignalAllowed { workouts }` says yes.
  static Future<void> askForWorkouts([
    MethodChannel channel = const MethodChannel('constellation/rest'),
  ]) async {
    try {
      await channel.invokeMethod<void>('askWorkouts');
    } on Object {
      // No screen to ask from.
    }
  }

  /// This week's workouts from a watch or a fitness app, as
  /// `{ended_ms, minutes, kind}`, or none without the grant. Read, handed to
  /// the core, dropped (ADR-0174): whether one counts is the core's answer.
  static Future<List<Map<String, Object?>>> workouts([
    MethodChannel channel = const MethodChannel('constellation/rest'),
  ]) async {
    try {
      final List<Object?>? rows = await channel.invokeListMethod<Object?>(
        'workouts',
      );
      return <Map<String, Object?>>[
        for (final Object? row in rows ?? const <Object?>[])
          if (row is Map<Object?, Object?>)
            <String, Object?>{
              'ended_ms': (row['ended_ms'] as num?)?.toInt() ?? 0,
              'minutes': (row['minutes'] as num?)?.toInt() ?? 0,
              'kind': row['kind'] is String ? row['kind'] : '',
            },
      ];
    } on Object {
      return const <Map<String, Object?>>[];
    }
  }

  /// Today's steps, or null without the grant. Read, handed to the core,
  /// dropped (ADR-0141).
  static Future<int?> steps([
    MethodChannel channel = const MethodChannel('constellation/rest'),
  ]) async {
    try {
      return (await channel.invokeMethod<num>('steps'))?.toInt();
    } on Object {
      return null;
    }
  }

  /// Every night in the window the platform looks at. Empty when not allowed.
  Future<List<Night>> nights() => read(_channel);

  /// The same, without registering anything on the channel — for the one
  /// caller that wants last night for the day plan (ADR-0103) and must not take
  /// the permission answer away from a [Rest] a screen is holding.
  static Future<List<Night>> read([
    MethodChannel channel = const MethodChannel('constellation/rest'),
  ]) async {
    try {
      final List<Object?>? rows = await channel.invokeListMethod<Object?>(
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

  /// The nights as the core takes them.
  static String encode(List<Night> nights) =>
      jsonEncode(<Object?>[for (final Night night in nights) night.toJson()]);

  Future<void> _fromPlatform(MethodCall call) async {
    if (call.method == 'granted') {
      allowed = call.arguments == true;
      notifyListeners();
    }
    if (call.method == 'stepsGranted') {
      stepsAllowed = call.arguments == true;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _channel.setMethodCallHandler(null);
    super.dispose();
  }
}

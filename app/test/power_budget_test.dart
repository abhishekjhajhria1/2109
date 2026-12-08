/// **Nothing wakes the phone but what the reader asked for** (the 8 Dec
/// plan, step 7; I-92).
///
/// Every call in the Android project that can wake the phone, keep it
/// awake or run work while the app is away is listed below, each with the
/// reader's act that starts it and the ADR that decided it. A new one fails
/// here until it is listed - and listing it means writing its ADR first.
/// The same goes for the Dart side: nothing repeats on its own except the
/// Moving light, which is the reader's own switch and off by default.
///
/// It reads the sources, not the merged manifest a build makes: a plugin
/// that adds a wake lock at merge time is not seen here, and
/// `tools/build-apk.cjs` is where a built APK's permissions are checked.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// What can wake the phone, keep it awake or work in the background.
const Map<String, String> _wakes = <String, String>{
  'an alarm that wakes the phone': r'_WAKEUP\b',
  'a repeating alarm': r'\bset(Inexact)?Repeating\(',
  'a wake lock': r'WakeLock|WAKE_LOCK',
  'WorkManager': r'androidx\.work|\bWorkManager\b',
  'a scheduled job': r'\bJobScheduler\b|\bJobInfo\b',
  'a foreground service': r'\bstartForeground(Service)?\(',
  'location updates': r'requestLocationUpdates|FusedLocationProvider',
  'a sensor': r'\bSensorManager\b',
  'the screen kept on': r'FLAG_KEEP_SCREEN_ON|keepScreenOn',
  'a push service': r'FirebaseMessaging',
  // Android arms a widget's own period with a waking alarm every half hour
  // (AppWidgetServiceImpl), looked at or not; a widget redraws when the app
  // writes, or on a quiet RTC alarm (ADR-0204).
  'a widget that updates itself': r'updatePeriodMillis="[1-9]',
};

/// Each one there is, by file, how many times, and why it may be there.
const Map<String, (int, String)> _allowed = <String, (int, String)>{
  // A reminder the reader set rings at its minute, asleep or not
  // (ADR-0122), and *Later* on its notice is the reader's tap (ADR-0124).
  'Nudges.kt: an alarm that wakes the phone': (
    4,
    'reminders the reader set, and Later',
  ),
  // The end of a Study mode stretch the reader started (ADR-0128).
  'Focus.kt: an alarm that wakes the phone': (1, 'a Study mode stretch ending'),
  // The quarter-hour check while the reader's scroll watch is set
  // (ADR-0157). ELAPSED_REALTIME: it never wakes the phone, and runs when
  // something else did.
  'ScrollWatch.kt: a repeating alarm': (1, 'the scroll watch the reader set'),
  // Recording a lecture the reader started, which must survive the
  // screen turning off (ADR-0074).
  'Listening.kt: a foreground service': (2, 'a recording the reader started'),
  // Keeping the screen, after Android's own prompt (ADR-0112).
  'ScreenKeeper.kt: a foreground service': (2, 'Keep the screen, asked for'),
};

/// The comment lines of a Kotlin, Java or XML file, which may name any of
/// the above to say why it is not used.
bool _comment(String line) {
  final String t = line.trimLeft();
  return t.startsWith('//') ||
      t.startsWith('*') ||
      t.startsWith('/*') ||
      t.startsWith('<!--');
}

void main() {
  test('everything that can wake the phone is listed, with its reason', () {
    final Directory android = Directory('android/app/src');
    expect(android.existsSync(), isTrue, reason: 'run from app/');
    final Map<String, int> found = <String, int>{};
    for (final FileSystemEntity f in android.listSync(recursive: true)) {
      if (f is! File) continue;
      if (!RegExp(r'\.(kt|java|xml)$').hasMatch(f.path)) continue;
      final String name = f.uri.pathSegments.last;
      for (final String line in f.readAsLinesSync()) {
        if (_comment(line)) continue;
        for (final MapEntry<String, String> wake in _wakes.entries) {
          final int n = RegExp(wake.value).allMatches(line).length;
          if (n == 0) continue;
          final String key = '$name: ${wake.key}';
          found[key] = (found[key] ?? 0) + n;
        }
      }
    }
    final Map<String, int> allowed = <String, int>{
      for (final MapEntry<String, (int, String)> e in _allowed.entries)
        e.key: e.value.$1,
    };
    final List<String> unlisted = <String>[
      for (final MapEntry<String, int> e in found.entries)
        if (allowed[e.key] != e.value)
          '${e.key} - ${e.value} found, ${allowed[e.key] ?? 0} listed',
      for (final String key in allowed.keys)
        if (!found.containsKey(key)) '$key - listed, none found',
    ];
    expect(
      unlisted,
      isEmpty,
      reason:
          'a way to wake the phone, keep it awake or work in the background '
          'came or went. If the reader asked for it, list it here with the '
          'ADR that decided it; if not, it needs one first (I-92).',
    );
  });

  test('the app declares no wake lock', () {
    final String manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, isNot(contains('android.permission.WAKE_LOCK')));
  });

  test('nothing in the app repeats on its own but the Moving light', () {
    // A clock on screen follows a `Beat` (ADR-0200), which stops unseen; a
    // `Timer.periodic` does not. The one endless animation is the Moving
    // light's drift, which runs only when the reader turned it on, stops
    // when covered, under Reduce Motion and in Battery Saver (ADR-0162).
    final List<String> found = <String>[];
    for (final FileSystemEntity f in Directory(
      'lib',
    ).listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final List<String> lines = f.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        final String line = lines[i];
        if (line.trimLeft().startsWith('//')) continue;
        if (line.contains('Timer.periodic(') || line.contains('.repeat(')) {
          found.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(found, <String>['lib/design/light.dart:104']);
  });
}

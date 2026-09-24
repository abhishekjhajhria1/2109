// The guard that turns a crash loop into one safe start (ADR-0084).
//
// Pure Dart over a real file in a temp directory: the counter is the whole
// mechanism, and every branch of it is a number in `launch.json`.

import 'dart:io';

import 'package:constellation/core/launches.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  late File file;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('launches');
    file = File('${dir.path}${Platform.pathSeparator}launch.json');
  });

  tearDown(() => dir.deleteSync(recursive: true));

  test('a first launch never starts safe', () {
    expect(Launches(file).begin(), isFalse);
  });

  test('one early death is not enough to start safe', () {
    // A single death is as likely to be the OS reclaiming memory at a bad
    // moment as a bug.
    Launches(file).begin();
    expect(Launches(file).begin(), isFalse);
  });

  test('two early deaths in a row start the next launch safe', () {
    Launches(file).begin(); // died
    Launches(file).begin(); // died again
    expect(Launches(file).begin(), isTrue);
  });

  test('a launch that survived forgets the deaths before it', () {
    Launches(file).begin(); // died
    Launches(file).begin(); // died again
    Launches(file).begin(); // started safe, and lived
    Launches(file).survived();
    expect(Launches(file).begin(), isFalse);
  });

  test('surviving in between means two deaths are never counted as a row', () {
    Launches(file).begin();
    Launches(file).survived();
    Launches(file).begin();
    expect(Launches(file).begin(), isFalse);
  });

  test('an unreadable file reads as no deaths, never as a crash', () {
    // A guard that could crash the launch it guards would be the worst line
    // in the app. A torn or foreign file is not evidence of anything.
    file.writeAsStringSync('{"pend');
    expect(Launches(file).begin(), isFalse);
    file.writeAsStringSync('[1, 2, 3]');
    expect(Launches(file).begin(), isFalse);
  });

  test('a directory that cannot be written to fails open', () {
    // The failure mode of the guard is the app as it was before the guard.
    final File nowhere = File(
      '${dir.path}${Platform.pathSeparator}missing${Platform.pathSeparator}launch.json',
    );
    final Launches launches = Launches(nowhere);
    expect(launches.begin(), isFalse);
    expect(launches.survived, returnsNormally);
  });
}

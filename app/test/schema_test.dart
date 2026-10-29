/// The app's schema guard matches the core it ships with.
///
/// `expectedSchema` is the one check between a schema bump in `crates/` and
/// an app that refuses its own core at launch - and on 25 Oct 2026 the core
/// went to 23 while this stayed at 22, so the app built from it would not
/// open. Nothing else in `flutter test` reads the Rust side; this does.
library;

import 'dart:io';

import 'package:constellation/core/brain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('expectedSchema is the core\'s SCHEMA_VERSION', () {
    final String lib = File('../crates/core/src/lib.rs').readAsStringSync();
    final RegExpMatch? m = RegExp(
      r'pub const SCHEMA_VERSION: u32 = (\d+);',
    ).firstMatch(lib);
    expect(m, isNotNull, reason: 'SCHEMA_VERSION is where it always was');
    expect(expectedSchema, int.parse(m!.group(1)!));
  });
}

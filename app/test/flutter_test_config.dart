/// Run before every test in this folder (Flutter's own hook).
///
/// **The moving light holds still under test** (ADR-0159): a drift that
/// never ends never lets `pumpAndSettle` settle, and the camera would take a
/// different photograph each run. `light_test.dart` turns it back on to prove
/// the drift starts and stops when it should.
library;

import 'dart:async';

import 'package:constellation/design/light.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  lightMayMove = false;
  await testMain();
}

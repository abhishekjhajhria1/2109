/// Whether the phone is saving battery (ADR-0162).
///
/// The reader turned battery saver on to make the phone last; a background
/// that redraws every frame for looks works against that. The moving light
/// that held still for it went in M5 (ADR-0205), so nothing reads this
/// today; it stays for the next thing that should rest. Asked at launch
/// and each time the app comes back to the front - turning battery saver on
/// means leaving the app or pulling the shade down, and both bring the app
/// back through *resumed*. Nothing is recorded and nothing else changes.
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The phone's battery saver, as this app last heard it.
class Power with WidgetsBindingObserver {
  Power._();

  static final Power _one = Power._();
  static const MethodChannel _channel = MethodChannel('constellation/power');

  /// True while battery saver is on. False where the phone cannot say.
  static final ValueNotifier<bool> saving = ValueNotifier<bool>(false);

  static bool _watching = false;

  /// Asks now, and again whenever the app returns to the front. Safe to
  /// call twice.
  static void watch() {
    if (_watching) return;
    _watching = true;
    WidgetsBinding.instance.addObserver(_one);
    read();
  }

  /// Asks the phone once.
  static Future<void> read() async {
    try {
      saving.value = await _channel.invokeMethod<bool>('saving') ?? false;
    } on Object {
      // No answer here (a test, another platform): not saving.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) read();
  }
}

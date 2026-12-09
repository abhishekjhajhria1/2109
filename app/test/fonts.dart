/// Loads the shipped faces into the test binding.
///
/// **`flutter test` measures a font the app does not ship** unless the real
/// faces are loaded — every glyph falls back to a default test font with
/// different metrics. Every measurement assertion and every photograph is
/// meaningless without this, and it fails *quietly*: the layout is simply wrong
/// in a way that never reproduces on a device.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads Newsreader, Geist, IBM Plex Mono, and the redo's Bricolage and IBM
/// Plex Sans (ADR-0191), under the family names the app asks for in
/// `pubspec.yaml`.
Future<void> loadShippedFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await _load('Newsreader', [
    'fonts/Newsreader.ttf',
    'fonts/Newsreader-Italic.ttf',
  ]);
  await _load('Geist', ['fonts/Geist.ttf']);
  await _load('Bricolage', ['fonts/BricolageGrotesque.ttf']);
  await _load('IBMPlexSans', ['fonts/IBMPlexSans.ttf']);
  await _load('IBMPlexMono', [
    'fonts/IBMPlexMono-Regular.ttf',
    'fonts/IBMPlexMono-Medium.ttf',
  ]);
}

Future<void> _load(String family, List<String> paths) async {
  final FontLoader loader = FontLoader(family);
  for (final String path in paths) {
    final File file = File(path);
    if (!file.existsSync()) {
      throw StateError(
        'missing $path — run the camera from the app/ directory, since the '
        'font paths are the ones pubspec.yaml declares',
      );
    }
    loader.addFont(
      Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())),
    );
  }
  await loader.load();
}

// The Sky widget's picture (ADR-0078; the landscape since ADR-0095): painted
// by the painter Today uses, and actually a PNG of the size the two widgets expect.
//
// What this cannot see is how the picture *looks* - that is the camera's job
// and, for a widget, a device's. What it holds is the contract the native
// halves rely on: bytes that decode, at 2:1, at three times the logical size,
// for a reader with stars and for one with none yet.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:constellation/core/answers.dart';
import 'package:constellation/design/scene.dart';
import 'package:constellation/design/sky.dart';
import 'package:constellation/design/tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Width and height from a PNG's IHDR chunk: big-endian, bytes 16-23.
(int, int) _dimensions(Uint8List png) {
  final ByteData data = ByteData.sublistView(png);
  return (data.getUint32(16), data.getUint32(20));
}

const List<int> _signature = <int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
];

void main() {
  final List<MapNode> sky = MapNode.parseAll(
    '[{"id":"quant/arithmetic/fractions","state":"mastered","recall":0.95},'
    '{"id":"quant/arithmetic/integers","state":"encoded","recall":0.8},'
    '{"id":"quant/arithmetic/decimals","state":"unlit","recall":0}]',
  );

  testWidgets('the picture is a PNG at three times its logical size', (
    WidgetTester tester,
  ) async {
    final Uint8List? png = await tester.runAsync<Uint8List?>(
      () => paintSkyPng(
        nodes: sky,
        palette: Palette.dark,
        size: const Size(360, 180),
      ),
    );

    expect(png, isNotNull);
    expect(png!.sublist(0, 8), _signature, reason: 'not a PNG');
    expect(_dimensions(png), (1080, 540));
  });

  testWidgets('both themes paint, and they are two different pictures', (
    WidgetTester tester,
  ) async {
    // One per theme, because the home screen switches while the app is not
    // running to repaint it. The same bytes twice would mean the palette never
    // reached the painter.
    final Uint8List? light = await tester.runAsync<Uint8List?>(
      () => paintSkyPng(
        nodes: sky,
        palette: Palette.light,
        size: const Size(360, 180),
      ),
    );
    final Uint8List? dark = await tester.runAsync<Uint8List?>(
      () => paintSkyPng(
        nodes: sky,
        palette: Palette.dark,
        size: const Size(360, 180),
      ),
    );

    expect(light, isNotNull);
    expect(dark, isNotNull);
    expect(light, isNot(equals(dark)));
  });

  testWidgets('a reader with no stars yet still gets a picture', (
    WidgetTester tester,
  ) async {
    // Day one: the dust is the bed, not only the empty state (see the
    // painter), so the widget shows ground to stand on rather than a hole.
    final Uint8List? png = await tester.runAsync<Uint8List?>(
      () => paintSkyPng(
        nodes: const <MapNode>[],
        palette: Palette.light,
        size: const Size(360, 180),
        pixelRatio: 1,
      ),
    );

    expect(png, isNotNull);
    expect(_dimensions(png!), (360, 180));
  });

  testWidgets(
    'with a path it is the landscape, noon on light and night on dark',
    (WidgetTester tester) async {
      // ADR-0095: the same landscape Today paints, in the home screen's own
      // light because a kept picture cannot know the hour.
      final Map<String, dynamic> land =
          jsonDecode(File('test/fixtures/landscape.json').readAsStringSync())
              as Map<String, dynamic>;
      final SceneView scene = SceneView.parse(jsonEncode(land['scene']));
      Future<Uint8List?> paint(Palette palette) => paintScenePng(
        scene: scene,
        recall: 0.45,
        palette: palette,
        size: const Size(360, 180),
      );
      final Uint8List? light = await tester.runAsync<Uint8List?>(
        () => paint(Palette.light),
      );
      final Uint8List? dark = await tester.runAsync<Uint8List?>(
        () => paint(Palette.dark),
      );
      expect(light!.sublist(0, 8), _signature);
      expect(_dimensions(light), (1080, 540));
      expect(light, isNot(equals(dark)));
    },
  );

  test('a kept picture leaves out what belongs to one moment', () {
    final Map<String, dynamic> land =
        jsonDecode(File('test/fixtures/landscape.json').readAsStringSync())
            as Map<String, dynamic>;
    final SceneView scene = SceneView.parse(jsonEncode(land['scene']));
    expect(scene.lanterns, greaterThan(0));
    expect(scene.clouds, greaterThan(0));
    final SceneView kept = scene.still(SceneLight.midnight);
    expect(kept.lanterns, 0, reason: "tomorrow, today's lanterns are false");
    expect(kept.clouds, 0, reason: 'what is due moves on without the app');
    expect(kept.trees, same(scene.trees));
    expect(kept.light.phase, SkyPhase.night);
  });
}

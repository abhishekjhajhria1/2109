/// The landscape (ADR-0094): the scene's answer and its drawing. The
/// picture of the path that framed it went on 7 Dec 2026 (ADR-0195), with
/// the tests that pumped it.
///
/// What the camera cannot check: that the core's answer is read as it is sent
/// and a malformed one is an empty scene rather than a grey screen; that every
/// stored element draws in both themes; that a lantern is only ever a lit one;
/// that trees stand on the land; and that the census ruler steps aside only
/// when there is a landscape to take its place.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:constellation/core/answers.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/scene.dart';
import 'package:constellation/design/tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// A real core's answer: `cargo run -p brain-wire --example landscape`.
Map<String, dynamic> _landscape() =>
    jsonDecode(File('test/fixtures/landscape.json').readAsStringSync())
        as Map<String, dynamic>;

SceneView _scene() => SceneView.parse(jsonEncode(_landscape()['scene']));

void main() {
  setUpAll(loadShippedFonts);

  group('the answer', () {
    test('is read as the core sends it', () {
      final SceneView scene = _scene();
      expect(scene.season, 'autumn');
      expect(scene.peaks.map((ScenePeak p) => p.exam), <String>[
        'frontend',
        'gmat',
      ]);
      expect(scene.trees, hasLength(50));
      final Map<Heat, int> stages = <Heat, int>{};
      for (final SceneTree t in scene.trees) {
        stages[t.stage] = (stages[t.stage] ?? 0) + 1;
      }
      // The same counts the census answers, because they are the same facts.
      expect(stages[Heat.mastered], 8);
      expect(stages[Heat.encoded], 11);
      expect(stages[Heat.cooling], 3);
      expect(stages[Heat.seen], 3);
      expect(stages[Heat.unlit], 25);
      expect(scene.lanterns, 4);
      expect(scene.work.answered, 6);
      expect(scene.mist, greaterThan(0));
      expect(
        scene.trees.map((SceneTree t) => t.depth).toList(),
        orderedEquals(
          (scene.trees.map((SceneTree t) => t.depth).toList())..sort(),
        ),
        reason: 'farthest first, the order they are painted',
      );
    });

    test("the light and the clouds are the core's, read as sent", () {
      final SceneView scene = _scene();
      // Saturday 26 Sep 2026, 10:30 in Delhi: a morning sky, the sun east of
      // south, and thirteen cards due under three clouds.
      expect(scene.light.phase, SkyPhase.day);
      expect(scene.light.hour, closeTo(10.5, 1e-9));
      expect(scene.light.across, lessThan(0.5));
      expect(scene.due, 13);
      expect(scene.clouds, 3);
      final List<SkyPhase> day = <SkyPhase>[
        for (final Object? light in _landscape()['hours'] as List<Object?>)
          SceneView.parse(
            jsonEncode(<String, Object?>{'light': light}),
          ).light.phase,
      ];
      expect(day, <SkyPhase>[
        SkyPhase.dawn,
        SkyPhase.golden,
        SkyPhase.day,
        SkyPhase.dusk,
        SkyPhase.night,
      ]);
    });

    test('a scene without a clock is noon, and a strange word is day', () {
      expect(SceneView.parse('{}').light, SceneLight.noon);
      final SceneView odd = SceneView.parse(
        '{"light":{"phase":"teatime","sun":400,"across":-2},"clouds":40,"due":-1}',
      );
      expect(odd.light.phase, SkyPhase.day);
      expect(odd.light.sun, 90);
      expect(odd.light.across, 0);
      expect(odd.clouds, 6, reason: 'overcast is the most there is');
      expect(odd.due, 0);
    });

    test('anything malformed is the empty scene, never a thrown cast', () {
      expect(SceneView.parse('[]').isEmpty, isTrue);
      expect(SceneView.parse('null').isEmpty, isTrue);
      final SceneView odd = SceneView.parse(
        '{"peaks":[{"exam":1,"x":"far"}],"trees":[7],"lanterns":99,"mist":-3}',
      );
      expect(odd.lanterns, 5, reason: 'held to the most there can be');
      expect(odd.mist, 0);
      expect(odd.trees, isEmpty);
    });
  });

  group('the drawing', () {
    const Size size = Size(390, 148);

    test('every stored element draws, in both themes and every season', () {
      final SceneView base = _scene();
      for (final Palette palette in <Palette>[Palette.light, Palette.dark]) {
        for (final String? season in <String?>[
          'spring',
          'summer',
          'autumn',
          'winter',
          null,
        ]) {
          for (final double sun in <double>[-40, -8, -1, 6, 16, 50]) {
            final SceneView scene = SceneView(
              light: SceneLight(
                phase: SkyPhase.day,
                sun: sun,
                across: 0.3,
                hour: 9,
              ),
              clouds: 6,
              due: 30,
              season: season,
              peaks: <ScenePeak>[
                for (int form = 0; form < 3; form++)
                  ScenePeak(
                    exam: 'p$form',
                    x: 0.15 + form * 0.3,
                    height: 0.6 + form * 0.2,
                    recall: form / 2,
                    form: form,
                  ),
              ],
              trees: base.trees,
              mist: 0.4,
              lanterns: 5,
            );
            final ui.PictureRecorder recorder = ui.PictureRecorder();
            ScenePainter(
              scene: scene,
              palette: palette,
              moon: const Moon(lit: 0.3, centre: Offset(340, 30), radius: 23),
            ).paint(Canvas(recorder), size);
            recorder.endRecording().dispose();
          }
        }
      }
    });

    test("the hour's colours move smoothly and the dark is the night", () {
      // No jump at a key: a hair either side of one is the same sky.
      for (final double key in <double>[-8, -1, 6, 16]) {
        final SkyLook below = SkyLook.at(key - 0.01);
        final SkyLook above = SkyLook.at(key + 0.01);
        expect(
          (below.zenith.r - above.zenith.r).abs() +
              (below.zenith.g - above.zenith.g).abs() +
              (below.zenith.b - above.zenith.b).abs(),
          lessThan(0.01),
        );
      }
      double last = 2;
      for (double sun = -30; sun <= 60; sun += 2) {
        final double night = SkyLook.at(sun).night;
        expect(night, lessThanOrEqualTo(last), reason: 'it only lightens');
        last = night;
      }
      expect(SkyLook.at(-30).night, 1);
      expect(SkyLook.at(40).night, 0);
    });

    test('a lantern is only ever a lit one', () {
      for (int n = 0; n <= 5; n++) {
        final ScenePainter painter = ScenePainter(
          scene: SceneView(lanterns: n),
          palette: Palette.light,
        );
        expect(painter.lanternRoots(size), hasLength(n));
      }
    });

    test('trees stand on the land, the far ones behind the near ones', () {
      final SceneView scene = _scene();
      final ScenePainter painter = ScenePainter(
        scene: scene,
        palette: Palette.light,
      );
      for (final SceneTree t in scene.trees) {
        final ({Offset root, double scale}) at = painter.placeTree(t, size);
        expect(at.root.dx, inInclusiveRange(0, size.width), reason: t.concept);
        expect(at.root.dy, lessThanOrEqualTo(size.height - Land.rulerRoom));
        final double ridge = painter.ridgeAt(
          at.root.dx,
          size,
          far: t.depth < 0.5,
        );
        expect(
          at.root.dy,
          greaterThanOrEqualTo(ridge),
          reason: '${t.concept} floats above its hill',
        );
      }
    });
  });

  group('what moves', () {
    Future<void> canvas(
      WidgetTester tester, {
      required bool ambient,
      bool still = false,
    }) async {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Chrome(
              palette: Palette.light,
              child: Ambient(
                on: ambient,
                child: SizedBox(
                  width: 390,
                  height: 200,
                  child: SceneCanvas(scene: _scene(), stageTop: 30),
                ),
              ),
            ),
          ),
        ),
      );
    }

    int painters(WidgetTester tester) => tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byType(SceneCanvas),
            matching: find.byType(CustomPaint),
          ),
        )
        .length;

    testWidgets('nothing moves unless the app says it may', (
      WidgetTester tester,
    ) async {
      await canvas(tester, ambient: false);
      expect(painters(tester), 1, reason: 'one still picture');
      await tester.pumpAndSettle();
    });

    testWidgets('on a phone the clouds and the air move, in their own layers', (
      WidgetTester tester,
    ) async {
      await canvas(tester, ambient: true);
      expect(painters(tester), 4, reason: 'sky, clouds, land, air');
      await tester.pump(const Duration(seconds: 2));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('under Reduce Motion it is still, whatever the app says', (
      WidgetTester tester,
    ) async {
      await canvas(tester, ambient: true, still: true);
      expect(painters(tester), 1);
      await tester.pumpAndSettle();
    });
  });
}

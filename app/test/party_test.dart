/// Studying with somebody, from the phone (ADR-0096).
///
/// `party/test/host.cjs` drives the host with the real core; this drives the
/// phone's half against a host that answers like it, and holds what only the
/// phone decides: that the roster in the log follows who the host links, that
/// nothing changes when the host cannot be reached, that a box goes only to
/// somebody this reader shares with, that sharing nothing takes every box
/// back, and that a partner's day reads as a day and nothing finer.
library;

import 'dart:io';

import 'package:constellation/core/ai.dart' show Secrets;
import 'package:constellation/core/answers.dart';
import 'package:constellation/core/party.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/qr.dart';
import 'package:constellation/design/scene.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/partner.dart';
import 'package:constellation/sheets/party.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/party.dart';
import 'fonts.dart';

final DateTime now = DateTime(2026, 9, 26, 10, 30);

Future<(Party, FakeWire)> signedIn(FakeCore core) async {
  final Directory dir = Directory.systemTemp.createTempSync('party-');
  addTearDown(() => dir.deleteSync(recursive: true));
  final FakeWire wire = FakeWire();
  final Party party = await Party.load(
    await Secrets.open(dir),
    host: 'https://party.example',
    wire: wire,
  );
  expect(await party.requestCode('Me@Example.test'), isNull);
  expect(await party.signIn(core, 'Me@Example.test', '123456', now), isNull);
  return (party, wire);
}

void main() {
  setUpAll(loadShippedFonts);

  group('signing in', () {
    test('a code, then the key, and nothing of anybody else', () async {
      final FakeCore core = FakeCore();
      final (Party party, FakeWire wire) = await signedIn(core);
      expect(party.signedIn, isTrue);
      expect(party.email, 'me@example.test');
      expect(
        wire.asked,
        containsAllInOrder(<String>['PUT /v1/key', 'GET /v1/party']),
      );
      final Map<String, dynamic> key =
          wire.bodies[wire.asked.indexOf('PUT /v1/key')]!
              as Map<String, dynamic>;
      expect(key['public'], startsWith('pub-'), reason: 'the public half only');
    });

    test('a wrong code is said, and nothing is kept', () async {
      final Directory dir = Directory.systemTemp.createTempSync('party-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final Party party = await Party.load(
        await Secrets.open(dir),
        host: 'https://party.example',
        wire: FakeWire(),
      );
      final String? said = await party.signIn(
        FakeCore(),
        'a@b.test',
        '000000',
        now,
      );
      expect(said, contains('not the code'));
      expect(party.signedIn, isFalse);
    });

    test(
      'a build with no party server offers nothing and sends nothing',
      () async {
        final Directory dir = Directory.systemTemp.createTempSync('party-');
        addTearDown(() => dir.deleteSync(recursive: true));
        final FakeWire wire = FakeWire();
        final Party party = await Party.load(
          await Secrets.open(dir),
          host: '',
          wire: wire,
        );
        expect(party.configured, isFalse);
        expect(
          await party.requestCode('a@b.test'),
          contains('no party server'),
        );
        expect(wire.asked, isEmpty);
      },
    );
  });

  group('the roster follows the host', () {
    test(
      'somebody newly linked is pinned under the name they offered',
      () async {
        final FakeCore core = FakeCore();
        final (Party party, FakeWire wire) = await signedIn(core);
        wire.people = <Map<String, Object?>>[ashaAnswer()];
        await party.sync(core, now);
        expect(core.pinned, <String, String>{'asha': 'Asha'});
        expect(party.people.single.name, 'Asha');
      },
    );

    test('somebody the host no longer links is released', () async {
      final FakeCore core = FakeCore()..pinned['bilal'] = 'Bilal';
      final (Party party, FakeWire _) = await signedIn(core);
      await party.sync(core, now);
      expect(core.released, <String>['bilal']);
    });

    test('a host that cannot be reached changes nothing', () async {
      final FakeCore core = FakeCore()..pinned['bilal'] = 'Bilal';
      final (Party party, FakeWire wire) = await signedIn(core);
      core.released.clear();
      core.pinned['bilal'] = 'Bilal';
      wire.down = true;
      await party.sync(core, now);
      expect(core.pinned, <String, String>{'bilal': 'Bilal'});
      expect(core.released, isEmpty);
      expect(
        await party.requestCode('a@b.test'),
        contains('could not be reached'),
      );
    });
  });

  group('boxes', () {
    test('sharing nothing takes every box back', () async {
      final FakeCore core = FakeCore();
      final (Party party, FakeWire wire) = await signedIn(core);
      wire.asked.clear();
      await party.sync(core, now);
      expect(wire.asked, contains('DELETE /v1/boxes'));
      expect(wire.asked, isNot(contains('PUT /v1/boxes')));
    });

    test(
      'a box is sealed for each partner this reader shares with, dated today',
      () async {
        final FakeCore core = FakeCore()..grain = 'shape';
        final (Party party, FakeWire wire) = await signedIn(core);
        wire.people = <Map<String, Object?>>[
          ashaAnswer(),
          <String, Object?>{
            'id': 'gita',
            'name': 'Gita',
            'public': 'pub-gita',
            'sharesWithMe': true,
            'iShareWith': false,
            'seen': null,
            'circles': <Object>[],
          },
        ];
        wire.asked.clear();
        wire.bodies.clear();
        await party.sync(core, now);
        final Map<String, dynamic> put =
            wire.bodies[wire.asked.indexOf('PUT /v1/boxes')]!
                as Map<String, dynamic>;
        expect(put['day'], '2026-09-26');
        final List<dynamic> boxes = put['boxes'] as List<dynamic>;
        expect(
          boxes,
          hasLength(1),
          reason: 'not to the guardian who looks after them',
        );
        expect(
          (boxes.single as Map<String, dynamic>)['sealed'],
          startsWith('box(pub-asha)'),
        );
      },
    );

    test(
      'what a partner shared is opened here, and one that will not open says nothing',
      () async {
        final FakeCore core = FakeCore();
        final (Party party, FakeWire wire) = await signedIn(core);
        wire.people = <Map<String, Object?>>[ashaAnswer(seen: '2026-09-26')];
        wire.boxes = <Map<String, Object?>>[
          <String, Object?>{
            'from': 'asha',
            'sealed': 'box(pub-me):{"grain":"shape"}',
            'day': '2026-09-26',
          },
        ];
        await party.sync(core, now);
        expect(party.openedFrom('asha')?.shared, '{"grain":"shape"}');
        wire.boxes = <Map<String, Object?>>[
          <String, Object?>{
            'from': 'asha',
            'sealed': 'tampered',
            'day': '2026-09-26',
          },
        ];
        await party.sync(core, now);
        expect(party.openedFrom('asha'), isNull);
      },
    );
  });

  group('codes', () {
    test('a typo is caught on the phone, before the host is asked', () async {
      final FakeCore core = FakeCore();
      final (Party party, FakeWire wire) = await signedIn(core);
      wire.asked.clear();
      final ({Preview? preview, String? said}) got = await party.preview(
        core,
        '7K2M-9QXX',
      );
      expect(got.said, startsWith('That code has a typo'));
      expect(wire.asked, isEmpty);
    });

    test('saying yes pins them and exchanges at once', () async {
      final FakeCore core = FakeCore();
      final (Party party, FakeWire wire) = await signedIn(core);
      final ({Preview? preview, String? said}) got = await party.preview(
        core,
        '7k2m-9qxd',
      );
      expect(got.preview?.name, 'Asha');
      expect(await party.accept(core, got.preview!.code, 'Bilal', now), isNull);
      expect(core.pinned['asha'], 'Asha');
      expect(party.lastName, 'Bilal', reason: 'offered again next time');
    });
  });

  group('a day and nothing finer', () {
    test('today, yesterday, a weekday, then not this week', () {
      final DateTime at = DateTime(2026, 9, 26, 23, 50);
      expect(presence('2026-09-26', at), 'Here today');
      expect(presence('2026-09-25', at), 'Here yesterday');
      expect(presence('2026-09-22', at), 'Last here Tuesday');
      expect(presence('2026-09-10', at), 'Not here this week');
      expect(presence(null, at), '');
    });
  });

  group('the sheets', () {
    testWidgets('signed out, it asks for an email and says who never sees it', (
      WidgetTester tester,
    ) async {
      final Directory dir = Directory.systemTemp.createTempSync('party-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final Party party =
          await tester.runAsync(
                () async => Party.load(
                  await Secrets.open(dir),
                  host: 'https://party.example',
                  wire: FakeWire(),
                ),
              )
              as Party;
      await _pump(tester, PartySheet(party: party, core: FakeCore(), now: now));
      expect(find.text('Send me a code'), findsOneWidget);
      expect(
        find.textContaining('Nobody you study with ever sees your email'),
        findsOneWidget,
      );
      expect(find.textContaining('Never a number, a streak'), findsOneWidget);
    });

    testWidgets('a code for one person is a QR and eight characters', (
      WidgetTester tester,
    ) async {
      final FakeCore core = FakeCore();
      final (Party party, FakeWire _) = (await tester.runAsync(
        () => signedIn(core),
      ))!;
      await _pump(
        tester,
        PartySheet(
          party: party,
          core: core,
          grain: 'shape',
          now: now,
          qr: (String link) => <String>['1010', '0101', '1010', '0101'],
        ),
      );
      expect(find.text('Your shape'), findsOneWidget);
      expect(find.text('ON'), findsOneWidget, reason: 'on the grain in force');
      await tester.enterText(find.byType(EditableText).first, 'Bilal');
      // The keyring writes a real file, which only finishes in real time.
      await tester.runAsync(() async {
        await tester.tap(find.text('For one person'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(find.text('7K2M-9QXD'), findsOneWidget);
      expect(find.byType(QrCode), findsOneWidget);
    });

    testWidgets('a partner who shares their shape is drawn in ink, and said so', (
      WidgetTester tester,
    ) async {
      final SceneView scene = SceneView.parse(
        '{"peaks":[{"exam":"gmat","x":0.3,"height":0.8,"recall":0.35,"form":0}],'
        '"trees":[{"concept":"a","x":0.4,"depth":0.7,"stage":null}],'
        '"mist":0,"lanterns":0,"light":{"phase":"day","sun":50,"across":0.5,"hour":12}}',
      );
      expect(
        scene.trees.single.known,
        isFalse,
        reason: 'no temperature travelled',
      );
      await _pump(
        tester,
        PartnerSheet(
          partner: 'asha',
          name: 'Asha',
          person: Person.parse(ashaAnswer(seen: '2026-09-26')),
          scene: scene,
          grain: 'shape',
          theirGrain: 'shape',
          now: now,
          onRelease: () async => null,
        ),
      );
      expect(find.text('Here today'), findsOneWidget);
      expect(
        find.textContaining('They share which, not how well'),
        findsOneWidget,
      );
      expect(find.byType(SceneCanvas), findsOneWidget);
      final String heard = tester
          .getSemantics(find.bySemanticsLabel(RegExp("Asha's landscape")))
          .label;
      expect(heard, isNot(matches(RegExp(r'\d'))), reason: 'never how many');
    });

    testWidgets('stopping asks twice', (WidgetTester tester) async {
      int stopped = 0;
      await _pump(
        tester,
        PartnerSheet(
          partner: 'asha',
          name: 'Asha',
          person: Person.parse(ashaAnswer()),
          grain: 'shape',
          now: now,
          onRelease: () async {
            stopped++;
            return 'The server could not be reached, so nothing changed.';
          },
        ),
      );
      await tester.tap(find.text('Stop studying with Asha'));
      await tester.pumpAndSettle();
      expect(stopped, 0);
      await tester.tap(find.text('Tap again to stop'));
      await tester.pumpAndSettle();
      expect(stopped, 1);
      expect(find.textContaining('nothing changed'), findsOneWidget);
    });
  });
}

Future<void> _pump(WidgetTester tester, Widget sheet) async {
  const Size phone = Size(390, 1600);
  await tester.binding.setSurfaceSize(phone);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: phone),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.light,
          child: SingleChildScrollView(child: sheet),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

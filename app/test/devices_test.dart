/// Your devices, on two screens at once (ADR-0069, link v2): one device shows
/// its code, the other types it, and **both** say that the two records become
/// one before either reader taps They match. Two real cores over a real
/// loopback socket, so this needs the host core and is skipped loudly without
/// it: `cargo build -p brain-ffi`, then `LD_LIBRARY_PATH` at `target/debug`.
library;

import 'dart:io';

import 'package:constellation/core/brain.dart';
import 'package:constellation/core/link.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/devices.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';
import 'walk.dart' show hostCore;

/// One device: a folder, a core, a key, and both sides of the link.
class _Device {
  _Device(String name)
    : dir = Directory.systemTemp.createTempSync('saekhi-devices-$name') {
    brain = Brain.open('${dir.path}/ops.jsonl');
    keeper = LinkKeeper(File('${dir.path}/link.json'), kind: 'phone')..load();
    listener = LinkListener(
      keeper: keeper,
      brain: brain,
      address: () async => '127.0.0.1',
    );
    caller = LinkCaller(keeper: keeper, brain: brain);
  }

  final Directory dir;
  late final Brain brain;
  late final LinkKeeper keeper;
  late final LinkListener listener;
  late final LinkCaller caller;

  Future<void> close() async {
    caller.stop();
    await listener.stop();
    brain.close();
    dir.deleteSync(recursive: true);
  }
}

const Key _showing = ValueKey<String>('showing');
const Key _joining = ValueKey<String>('joining');

Finder _on(Key side, Finder f) =>
    find.descendant(of: find.byKey(side), matching: f);

void main() {
  setUpAll(loadShippedFonts);

  testWidgets(
    'both screens say the two records become one before They match',
    (WidgetTester tester) async {
      // Real sockets: the binding's stand-in client answers 400 to everything,
      // and these two cores have to reach each other.
      final HttpOverrides? standIn = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = standIn);

      final DateTime now = DateTime(2026, 12, 5, 10);
      final _Device phone = _Device('phone');
      final _Device other = _Device('other');
      addTearDown(() async {
        await tester.runAsync(() async {
          await other.close();
          await phone.close();
        });
      });
      phone.brain.setTask(title: 'Lab report', at: now);
      other.brain.noteMood('good', at: now);

      const Size surface = Size(390, 2400);
      await tester.binding.setSurfaceSize(surface);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: surface),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Chrome(
              palette: Palette.light,
              child: SingleChildScrollView(
                child: Column(
                  children: <Widget>[
                    DevicesSheet(
                      key: _showing,
                      link: phone.listener,
                      caller: phone.caller,
                    ),
                    const SizedBox(height: 40),
                    DevicesSheet(
                      key: _joining,
                      link: other.listener,
                      caller: other.caller,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(_on(_showing, find.text('Your devices')), findsOneWidget);

      // The phone shows its code; the listener comes up in real time.
      await tester.runAsync(() async {
        await tester.tap(_on(_showing, find.text('Show my code')));
        for (int i = 0; i < 50 && !phone.listener.listening; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pump();
      final String code = phone.listener.state.code!;
      expect(_on(_showing, find.text(code)), findsOneWidget);
      expect(_on(_showing, find.text('Hide my code')), findsOneWidget);

      // The other types it and finds it, over the socket.
      await tester.tap(_on(_joining, find.text('Join a device')));
      await tester.pump();
      await tester.enterText(_on(_joining, find.byType(EditableText)), code);
      await tester.runAsync(() async {
        await tester.tap(_on(_joining, find.text('Find it')));
        for (int i = 0; i < 100 && phone.listener.state.digits == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();

      final String digits = phone.listener.state.digits!;
      expect(_on(_showing, find.text(digits)), findsOneWidget);
      expect(_on(_joining, find.text(digits)), findsOneWidget);
      // **Both** screens, before either reader has said anything.
      expect(_on(_showing, find.text(joinedForGood)), findsOneWidget);
      expect(_on(_joining, find.text(joinedForGood)), findsOneWidget);
      expect(phone.keeper.peers, isEmpty);
      expect(other.keeper.peers, isEmpty);

      // The phone's reader first, then the other's - whose tap catches up once.
      await tester.tap(_on(_showing, find.text('They match')));
      await tester.pump();
      expect(phone.keeper.peers.single.kind, 'phone');
      expect(phone.keeper.peers.single.role, ownRole);
      // The code is put away once paired, so nothing else can ask.
      expect(phone.listener.pairing, isFalse);
      expect(_on(_showing, find.text('Hide my code')), findsNothing);
      expect(
        _on(_showing, find.textContaining('Paired with the phone')),
        findsOneWidget,
      );
      await tester.runAsync(() async {
        await tester.tap(_on(_joining, find.text('They match')));
        for (
          int i = 0;
          i < 100 && other.keeper.peers.firstOrNull?.reachedAt == null;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();

      expect(other.keeper.peers.single.reachedAt, isNotNull);
      expect(
        _on(_joining, find.textContaining('Sent 1 and took 1')),
        findsOneWidget,
      );
      expect(_on(_joining, find.text('Catch up')), findsOneWidget);
      expect(_on(_joining, find.text('Forget it')), findsOneWidget);
      // The phone was called, never calls: it knows the other's key and not
      // where it is, so it offers to type its code rather than Catch up.
      expect(_on(_showing, find.text('Catch up')), findsNothing);
      expect(_on(_showing, find.text('Type its code')), findsOneWidget);
    },
    skip: !hostCore,
  ); // noHostCore says how to build it.
}

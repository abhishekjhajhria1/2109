/// What the core costs in the real app on a year of a busy student's log
/// (ADR-0160) - the measurement the budget stands on.
///
/// **Needs a host core and a year's log**, and is skipped without either:
///
/// ```text
/// cargo build -p brain-ffi --release
/// cargo run -p brain-ffi --release --example year -- /tmp/year/ops.jsonl 300
/// SAEKHI_YEAR=/tmp/year/ops.jsonl LD_LIBRARY_PATH=../target/release \
///   flutter test test/cost_test.dart
/// ```
///
/// It opens the app on that log, moves through the four tabs, makes a write,
/// and prints the meter: the replay, each answer a refresh asks for, and what
/// a whole refresh cost end to end (the core's work plus reading it in Dart).
/// A host is several times faster than a cheap phone; the table says where
/// the time goes, and the phone's own table (Settings) says how much.
library;

import 'dart:io';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';
import 'walk.dart';

/// What a refresh should cost on this host, in milliseconds: a cheap phone
/// is taken as five times slower, and a tap should be answered inside about
/// 100 ms. Met on two months of ops (18 ms); **not yet on a year** -
/// ADR-0160 says what is left.
const int refreshTargetMs = 20;

/// What a refresh must not exceed on this host on the year's log. It was
/// 347 ms before ADR-0160, 57 ms after it, and about 50 ms since ADR-0162
/// stopped re-reading answers that had not changed; this is the line that says the
/// work has not been undone, with room for a slower machine.
const int refreshCeilingMs = 120;

void main() {
  setUpAll(loadShippedFonts);

  final String? year = Platform.environment['SAEKHI_YEAR'];
  final bool ready = hostCore && year != null && File(year).existsSync();

  testWidgets('a refresh on a year of ops stays under its ceiling', (
    WidgetTester tester,
  ) async {
    final Directory dir = Directory.systemTemp.createTempSync('saekhi-cost');
    addTearDown(() => dir.deleteSync(recursive: true));
    File(year!).copySync('${dir.path}/ops.jsonl');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall call) async => dir.path,
        );
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final Walk walk = Walk(tester);
    await tester.pumpWidget(const ConstellationApp());
    await walk.waitFor('Today');
    await walk.settle(40);

    final CoreHostState host = tester.state<CoreHostState>(
      find.byType(CoreHost),
    );
    final List<CoreCost> boot = host.costs();
    final CoreCost open = boot.firstWhere(
      (CoreCost c) => c.call == 'open',
      orElse: () =>
          const CoreCost(call: 'open', calls: 0, totalUs: 0, maxUs: 0),
    );

    // Steady state: the launch is over, so what follows is what a tap pays.
    host.resetCosts();
    for (final String tab in <String>['Path', 'You', 'Ask', 'Today']) {
      await walk.tap(tab);
    }
    // A write, then the refresh every write is followed by - five times,
    // so one slow run does not stand for all of them.
    final List<int> refreshes = <int>[];
    for (int i = 0; i < 5; i++) {
      host.act((brain) => brain.setTask(title: 'Cost $i', at: DateTime.now()));
      refreshes.add(host.lastRefreshUs);
      await walk.settle(2);
    }
    refreshes.sort();
    final int median = refreshes[refreshes.length ~/ 2];

    final List<CoreCost> costs = host.costs();
    final StringBuffer out = StringBuffer()
      ..writeln('')
      ..writeln('The core on a year of ops (${File(year).lengthSync()} bytes)')
      ..writeln('  opening (the replay)      ${_ms(open.totalUs)} ms')
      ..writeln('  a refresh, median of 5    ${_ms(median)} ms')
      ..writeln('  a refresh, worst          ${_ms(host.worstRefreshUs)} ms')
      ..writeln('')
      ..writeln('  call                          calls   each ms  worst ms');
    for (final CoreCost c in costs.take(24)) {
      out.writeln(
        '  ${c.call.padRight(28)} ${c.calls.toString().padLeft(6)} '
        '${_ms(c.calls == 0 ? 0 : c.totalUs ~/ c.calls).padLeft(9)} '
        '${_ms(c.maxUs).padLeft(9)}',
      );
    }
    // ignore: avoid_print
    print(out);

    expect(
      median,
      lessThan(refreshCeilingMs * 1000),
      reason:
          'a refresh took ${_ms(median)} ms here; it was 57 ms on a year of '
          'ops when the ceiling was set, and the target is '
          '$refreshTargetMs ms (a cheap phone is about five times slower)',
    );
  }, skip: !ready);

  if (!ready) {
    test(
      'the cost test needs a host core and a year of ops',
      () {},
      skip:
          'set SAEKHI_YEAR to a log written by the year example, and '
          'LD_LIBRARY_PATH to a built core',
    );
  }
}

String _ms(int micros) => (micros / 1000).toStringAsFixed(2);

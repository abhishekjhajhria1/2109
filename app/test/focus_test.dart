/// Study mode on the phone (ADR-0128): the core's answer decides whether a
/// block offers it, the host's answers are read checked, and the start row
/// says until when - or that Android's access comes first.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/focus.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/focus.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Phone extends FocusHost {
  _Phone({required this.access});

  final bool access;
  DateTime? started;

  @override
  Future<FocusState> state() async =>
      FocusState(access: access, running: false);

  @override
  Future<bool> start(DateTime until) async {
    started = until;
    return true;
  }
}

/// 18:00-18:40 today, a block of study, as the core sends it.
DayBlock _block({bool focus = true}) {
  final DateTime now = DateTime.now();
  final DateTime ends = now.add(const Duration(minutes: 40));
  return DayBlock.from(<String, dynamic>{
    'kind': 'learn',
    'starts_ms': now.millisecondsSinceEpoch,
    'ends_ms': ends.millisecondsSinceEpoch,
    'minutes': 40,
    'title': 'Ratios',
    'why': 'Next on your path',
    'chosen': false,
    'focus': focus,
  });
}

void main() {
  test('the core\'s answer is read, and a missing key is no', () {
    expect(DayView.parse('{"blocks":[]}').focus, isFalse);
    expect(DayView.parse('{"focus":true,"blocks":[]}').focus, isTrue);
    expect(_block().focus, isTrue);
    expect(_block().ends, isNotNull);
    expect(FocusState.from('junk').access, isFalse);
  });

  testWidgets('with Android\'s access, Start quiets the phone until the end', (
    WidgetTester tester,
  ) async {
    final _Phone phone = _Phone(access: true);
    final DayBlock block = _block();
    await _pump(tester, FocusStartRow(block: block, host: phone));
    await tester.pump();
    expect(find.text('Start Study mode'), findsOneWidget);
    expect(find.textContaining('A quiet phone until'), findsOneWidget);
    await tester.tap(find.text('Start Study mode'));
    await tester.pump();
    expect(
      phone.started,
      block.ends,
      reason: 'the reader\'s tap, until the block ends',
    );
  });

  testWidgets('without it, the row says Android comes first', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      FocusStartRow(block: _block(), host: _Phone(access: false)),
    );
    await tester.pump();
    expect(find.textContaining('Do Not Disturb'), findsOneWidget);
  });
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view
    ..physicalSize = const Size(412, 900)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(412, 900)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SettingsHost(
          child: Chrome(
            palette: Palette.dark,
            child: ShellScope(
              go: (Dest _) {},
              pushSheet: (WidgetBuilder _) {},
              dismissTop: () => false,
              claimBack: (bool Function() _) {},
              releaseBack: (bool Function() _) {},
              child: SingleChildScrollView(child: child),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

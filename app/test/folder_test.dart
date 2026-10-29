/// The linked folder (ADR-0126): nothing is listed without the core's yes,
/// even with Android's grant; what is new is said by count and opened only
/// on *Look*; *Not now* moves the mark; and the host's answers are read
/// checked, never cast.
library;

import 'package:constellation/core/folder.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/folder.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A folder with three new pictures in it, counting what is asked.
class _Folder extends FolderHost {
  _Folder();

  int listed = 0;
  int marked = 0;

  @override
  Future<List<String>> fresh() async {
    listed += 1;
    return <String>['content://a', 'content://b', 'content://c'];
  }

  @override
  Future<void> seen() async => marked += 1;
}

void main() {
  test('the host is read checked', () {
    expect(FolderState.from(null).linked, isFalse);
    final FolderState linked = FolderState.from(<String, Object?>{
      'linked': true,
      'name': 'Screenshots',
      'gone': false,
    });
    expect(linked.linked, isTrue);
    expect(linked.name, 'Screenshots');
    expect(
      FolderState.from(<String, Object?>{'linked': false, 'gone': true}).gone,
      isTrue,
    );
  });

  testWidgets('a grant without the op lists nothing', (
    WidgetTester tester,
  ) async {
    final _Folder folder = _Folder();
    await _pump(tester, FolderTray(host: folder, allowed: false));
    expect(folder.listed, 0, reason: 'the core said no, so nothing is asked');
    expect(find.textContaining('new screenshot'), findsNothing);
  });

  testWidgets('with the yes, new ones are counted and Not now moves on', (
    WidgetTester tester,
  ) async {
    final _Folder folder = _Folder();
    await _pump(tester, FolderTray(host: folder, allowed: true));
    await tester.pump();
    expect(find.text('3 new screenshots'), findsOneWidget);

    await tester.tap(find.text('Not now'));
    await tester.pump();
    expect(folder.marked, 1);
    expect(find.text('3 new screenshots'), findsNothing);
  });
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view
    ..physicalSize = const Size(412, 1000)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(412, 1000)),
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

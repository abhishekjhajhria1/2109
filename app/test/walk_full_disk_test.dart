/// A full disk, met in the real app with the **real core** (ADR-0084).
///
/// A write that fails stops the core's handle, and the app opens a new one
/// over the log. Before 5 Dec 2026 that counted as a panic: the tap that hit
/// the full disk was dropped without a word, and the second one ended the run
/// on the failure screen, which spoke of the core rather than the disk. This
/// fills the disk under the open log twice, through day one's first question,
/// and frees it once.
///
/// **Its own file** because the walk boots the app once per process. Run it
/// as `walk_test.dart` is run: `cargo build -p brain-ffi`, then
/// `LD_LIBRARY_PATH=../target/debug flutter test
/// test/walk_full_disk_test.dart`. Linux only, for `/dev/full`.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';

import 'fonts.dart';
import 'full_disk.dart';
import 'walk.dart';

/// The lines of the log on disk that answer how the days are filled - what
/// the core wrote through, not what it held in memory.
List<String> _days(File log) => <String>[
  for (final String line in log.readAsLinesSync())
    if (line.contains('"days"')) line,
];

void main() {
  setUpAll(loadShippedFonts);

  testWidgets(
    'a write a full disk refuses is said to be not kept, and the app goes on '
    'each time rather than stopping',
    (WidgetTester tester) async {
      final Walk walk = await Walk.begin(tester);
      final File log = File(
        '${(await getApplicationSupportDirectory()).path}/ops.jsonl',
      );
      final List<String> before = _days(log);
      final Finder unkept = find.textContaining(
        'is out of space, so what you just did was not kept',
      );
      final Finder stopped = find.textContaining('The core stopped');

      fillTheDiskUnder(log.path);
      await walk.tap('Working');
      await walk.settle();
      expect(unkept, findsOneWidget, reason: 'the reader is told');
      expect(stopped, findsNothing);
      expect(_days(log), before, reason: 'nothing reached the file');

      // Still full, under the handle that replaced the first: told again, and
      // still not the failure screen - a disk is not a log that panics.
      await walk.settle(70);
      expect(unkept, findsNothing, reason: 'the first has gone');
      fillTheDiskUnder(log.path);
      await walk.tap('Studying');
      await walk.settle();
      expect(unkept, findsOneWidget);
      expect(stopped, findsNothing);
      expect(_days(log), before);

      // Space again: the next tap is kept, by the third handle.
      await walk.settle(70);
      await walk.tap('Working');
      await walk.settle();
      expect(stopped, findsNothing);
      expect(_days(log), hasLength(before.length + 1));
    },
    skip: !hostCore || !fullDisk,
  );

  if (!hostCore) {
    test('the walk needs a host core', () {}, skip: noHostCore);
  } else if (!fullDisk) {
    test('the walk needs a disk that can be filled', () {}, skip: noFullDisk);
  }
}

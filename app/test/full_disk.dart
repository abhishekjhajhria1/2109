/// A full disk, met part way through a run, for tests through the real core.
///
/// The core's own tests do this in Rust (`fill_the_disk_under` in
/// `crates/ffi`): the one descriptor the process holds on the log is swapped
/// for one on `/dev/full`, whose every write fails with ENOSPC, so the core's
/// next write fails exactly as it would on a phone with no space left.
/// Linux only; [fullDisk] says whether it can run here.
library;

import 'dart:ffi';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Whether a full disk can be made here.
final bool fullDisk = Platform.isLinux && File('/dev/full').existsSync();

/// Why a full-disk test is skipped where it cannot run.
const String noFullDisk = 'needs Linux, for /dev/full and /proc/self/fd';

final int Function(int, int) _dup2 = DynamicLibrary.process()
    .lookupFunction<Int32 Function(Int32, Int32), int Function(int, int)>(
      'dup2',
    );

/// Makes every write from now on to the log at [path] fail as a full disk's
/// would, for the core that has it open.
void fillTheDiskUnder(String path) {
  final String wanted = File(path).resolveSymbolicLinksSync();
  final List<int> before = _open('/dev/full');
  final RandomAccessFile full = File(
    '/dev/full',
  ).openSync(mode: FileMode.writeOnlyAppend);
  try {
    final int spare = _open(
      '/dev/full',
    ).firstWhere((int fd) => !before.contains(fd));
    final List<int> log = _open(wanted);
    expect(log, hasLength(1), reason: 'one descriptor on $path, found $log');
    // dup2 swaps what the second number refers to in one step, so nothing
    // else can be handed it in between.
    expect(_dup2(spare, log.single), log.single, reason: 'not swapped');
  } finally {
    // The swapped descriptor keeps /dev/full open on its own.
    full.closeSync();
  }
}

/// The descriptors this process holds on [target].
List<int> _open(String target) => <int>[
  for (final FileSystemEntity entry in Directory(
    '/proc/self/fd',
  ).listSync(followLinks: false))
    if (int.tryParse(entry.path.split('/').last) case final int fd)
      if (_target(entry.path) == target) fd,
];

String? _target(String link) {
  try {
    return Link(link).targetSync();
  } on FileSystemException {
    // The descriptor the listing itself used, closed by now.
    return null;
  }
}

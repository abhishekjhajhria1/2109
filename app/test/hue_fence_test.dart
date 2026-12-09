// No purple, violet, indigo or lilac (rule-no-purple, ADR-0191).
//
// The owner, 28 Nov 2026, of a drawing's purple accents: "ai slop pro max".
// The core holds its tokens to the fence; this holds the app's colour
// literals to it too. Old files that still fail are listed by name and must
// keep failing to stay listed, so the list only shrinks: R3 is finished when
// it is empty.

import 'dart:io';

import 'package:constellation/design/paper/tokens.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_test/flutter_test.dart';

import 'oklch.dart';

/// Files that held a fenced colour on 6 Dec 2026, before the redo reached
/// them. Each goes when its screen converts.
const Set<String> _legacy = <String>{
  'lib/design/atmosphere.dart',
  'lib/design/hue.dart',
  'lib/design/scene.dart',
  // tokens.dart left on 8 Dec 2026: its indigo accent became ink (ADR-0205).
};

Map<String, List<String>> _fencedLiterals() {
  final Map<String, List<String>> out = <String, List<String>>{};
  final RegExp literal = RegExp(r'Color\(0x([0-9A-Fa-f]{8})\)');
  for (final FileSystemEntity f in Directory('lib').listSync(recursive: true)) {
    if (f is! File || !f.path.endsWith('.dart')) continue;
    final String path = f.path.replaceAll(r'\', '/');
    for (final Match m in literal.allMatches(f.readAsStringSync())) {
      final int argb = int.parse(m.group(1)!, radix: 16);
      if (!passesFence(argb)) {
        (out[path] ??= <String>[]).add('0x${m.group(1)}');
      }
    }
  }
  return out;
}

void main() {
  test(
    'the fence refuses the purples AI tools reach for, as the core does',
    () {
      for (final int argb in <int>[
        0xFF6366F1,
        0xFF8B5CF6,
        0xFFA855F7,
        0xFFC8A2C8,
        0xFF3451C7,
      ]) {
        expect(passesFence(argb), isFalse, reason: argb.toRadixString(16));
      }
      expect(passesFence(0xFF808080), isTrue);
      final red = oklch(0xFFFF0000);
      expect(red.l, closeTo(0.628, 0.002));
      expect(red.h, closeTo(29.2, 0.5));
    },
  );

  test('every paper colour stays out of the fence', () {
    for (final Paper paper in <Paper>[Paper.light, Paper.dark]) {
      paper.named.forEach((String name, Color c) {
        expect(passesFence(argbOf(c)), isTrue, reason: name);
      });
    }
  });

  test('no new file holds a fenced colour, and the old ones only leave', () {
    final Map<String, List<String>> fenced = _fencedLiterals();
    final Set<String> newOffenders = fenced.keys.toSet().difference(_legacy);
    expect(
      newOffenders,
      isEmpty,
      reason:
          'fenced colours in ${{for (final f in newOffenders) f: fenced[f]}}',
    );
    final Set<String> healed = _legacy.difference(fenced.keys.toSet());
    expect(
      healed,
      isEmpty,
      reason: 'these no longer hold a fenced colour; take them off the list',
    );
  });
}

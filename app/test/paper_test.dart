// The app's copy of the redo's tokens equals the core's (ADR-0191).
//
// The app paints before the core opens, so it keeps a copy of
// `crates/core/src/design/paper.rs`; this test parses that file and fails
// when any colour, number or spring differs, either way round - a token the
// core gained that the app never copied fails as surely as a changed value.

import 'dart:io';

import 'package:constellation/design/paper/tokens.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

final String _rust = File(
  '../crates/core/src/design/paper.rs',
).readAsStringSync();

Map<String, int> _colours(String theme) {
  final Match block = RegExp(
    'pub const $theme: Colours = Colours \\{([\\s\\S]*?)\\};',
  ).firstMatch(_rust)!;
  return <String, int>{
    for (final Match m in RegExp(
      r'(\w+): 0x([0-9A-Fa-f_]+),',
    ).allMatches(block.group(1)!))
      m.group(1)!: int.parse(m.group(2)!.replaceAll('_', ''), radix: 16),
  };
}

Map<String, num> _numbers() {
  final Map<String, num> out = <String, num>{};
  for (final Match module in RegExp(
    r'pub mod (\w+) \{([\s\S]*?)\n\}',
  ).allMatches(_rust)) {
    for (final Match m in RegExp(
      r'pub const (\w+): (?:f64|u32) = (-?[0-9._]+);',
    ).allMatches(module.group(2)!)) {
      out['${module.group(1)}.${m.group(1)}'] = num.parse(
        m.group(2)!.replaceAll('_', ''),
      );
    }
  }
  return out;
}

Map<String, (double, double)> _springs() => <String, (double, double)>{
  for (final Match m in RegExp(
    r'pub const (\w+): Spring = Spring \{ response: ([0-9.]+), damping: ([0-9.]+) \};',
  ).allMatches(_rust))
    m.group(1)!: (double.parse(m.group(2)!), double.parse(m.group(3)!)),
};

String _hex(int v) => '0x${v.toRadixString(16).toUpperCase().padLeft(8, '0')}';

void main() {
  test('the parser finds the core tokens at all', () {
    expect(_colours('LIGHT'), hasLength(16));
    expect(_colours('DARK'), hasLength(16));
    expect(_numbers().length, greaterThan(50));
    expect(_springs(), hasLength(12));
  });

  for (final (String theme, Paper paper) in <(String, Paper)>[
    ('LIGHT', Paper.light),
    ('DARK', Paper.dark),
  ]) {
    test('every $theme colour in the app is the core\'s', () {
      final Map<String, int> core = _colours(theme);
      final Map<String, int> app = <String, int>{
        for (final MapEntry<String, Color> e in paper.named.entries)
          e.key: e.value.toARGB32(),
      };
      expect(app.keys.toSet(), core.keys.toSet());
      for (final String name in core.keys) {
        expect(
          _hex(app[name]!),
          _hex(core[name]!),
          reason: '$theme $name differs from paper.rs',
        );
      }
    });
  }

  test('every number in the app is the core\'s', () {
    final Map<String, num> core = _numbers();
    expect(PaperNumbers.named.keys.toSet(), core.keys.toSet());
    for (final String name in core.keys) {
      expect(
        PaperNumbers.named[name]!.toDouble(),
        closeTo(core[name]!.toDouble(), 1e-9),
        reason: '$name differs from paper.rs',
      );
    }
  });

  test('every spring in the app is the core\'s', () {
    final Map<String, (double, double)> core = _springs();
    expect(PaperSprings.named.keys.toSet(), core.keys.toSet());
    for (final String name in core.keys) {
      final PaperSpring app = PaperSprings.named[name]!;
      expect((app.response, app.damping), core[name], reason: name);
    }
  });

  test('a fill the core names has a colour and a plain row has none', () {
    for (final String name in <String>[
      'class',
      'study',
      'exercise',
      'personal',
      'deadline',
    ]) {
      expect(Paper.light.fill(name), isNotNull, reason: name);
      expect(Paper.dark.fill(name), isNotNull, reason: name);
    }
    expect(Paper.light.fill(null), isNull);
    expect(Paper.light.fill('rest'), isNull);
  });
}

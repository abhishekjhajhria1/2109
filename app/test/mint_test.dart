// Op ids minted in one millisecond come out in the order they were minted.
//
// The phone's half of `extension/test/ulid.cjs`. Ops sharing a millisecond fold
// by id (ADR-0067), so an id with a fresh random tail per op let two ops made in
// one millisecond fold in either order.

import 'dart:math';

import 'package:constellation/core/brain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ids minted in one millisecond rise in the order they were minted', () {
    final OpIdMint mint = OpIdMint(Random(7));
    const int at = 1790000000000;
    final List<String> ids = <String>[
      for (int i = 0; i < 2000; i++) mint.next(at),
    ];

    for (int i = 1; i < ids.length; i++) {
      expect(ids[i - 1].compareTo(ids[i]), lessThan(0), reason: 'at $i');
    }
    expect(ids.toSet().length, ids.length);
    expect(
      ids.every(
        (String id) => RegExp(r'^[0-9A-HJKMNP-TV-Z]{26}$').hasMatch(id),
      ),
      isTrue,
    );
    expect(mint.next(at + 1).compareTo(ids.last), greaterThan(0));
  });

  test('a new millisecond starts a fresh random tail', () {
    final OpIdMint mint = OpIdMint(Random(11));
    final String a = mint.next(1);
    final String b = mint.next(2);
    expect(a.substring(0, 10), isNot(b.substring(0, 10)));
    expect(a.compareTo(b), lessThan(0));
  });
}

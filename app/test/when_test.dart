// When "tonight", "tomorrow" and "the weekend" actually are — the phone's half.
//
// The browser's half is `extension/test/when.cjs`, and these are the same cases
// on purpose: a reminder set for "tonight" on either device has to be the same
// evening, and the awkward hours are where two implementations drift apart.

import 'package:constellation/core/when.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime _on(int y, int m, int d, int hh, [int mm = 0]) =>
    DateTime(y, m, d, hh, mm);

DateTime _pick(List<WhenChoice> choices, String label) =>
    choices.firstWhere((WhenChoice c) => c.label == label).when;

void main() {
  test(
    'a Wednesday afternoon offers tonight, tomorrow morning and Saturday',
    () {
      final DateTime now = _on(2026, 9, 16, 14);
      final List<WhenChoice> choices = whenChoices(now);

      expect(choices.map((WhenChoice c) => c.label), <String>[
        'Tonight',
        'Tomorrow',
        'Weekend',
      ]);
      expect(_pick(choices, 'Tonight'), _on(2026, 9, 16, 20));
      expect(_pick(choices, 'Tomorrow'), _on(2026, 9, 17, 9));
      expect(_pick(choices, 'Weekend'), _on(2026, 9, 19, 10));
      expect(choices.every((WhenChoice c) => c.when.isAfter(now)), isTrue);
    },
  );

  test('each choice says what it sets', () {
    final List<WhenChoice> choices = whenChoices(_on(2026, 9, 16, 14));
    expect(choices.map((WhenChoice c) => c.says), <String>[
      'Wednesday at 8 pm',
      'Thursday at 9 am',
      'Saturday at 10 am',
    ]);
  });

  test('at nine at night, tonight has gone and rolls to the next evening', () {
    expect(
      _pick(whenChoices(_on(2026, 9, 16, 21)), 'Tonight'),
      _on(2026, 9, 17, 20),
    );
  });

  test('at exactly eight it rolls rather than firing on the spot', () {
    expect(
      _pick(whenChoices(_on(2026, 9, 16, 20)), 'Tonight'),
      _on(2026, 9, 17, 20),
    );
  });

  test('on a Saturday morning the weekend is today at ten', () {
    expect(
      _pick(whenChoices(_on(2026, 9, 19, 8)), 'Weekend'),
      _on(2026, 9, 19, 10),
    );
  });

  test('on a Saturday afternoon it is the next Saturday', () {
    expect(
      _pick(whenChoices(_on(2026, 9, 19, 15)), 'Weekend'),
      _on(2026, 9, 26, 10),
    );
  });

  test('on a Sunday it is the Saturday ahead, not yesterday', () {
    expect(
      _pick(whenChoices(_on(2026, 9, 20, 11)), 'Weekend'),
      _on(2026, 9, 26, 10),
    );
  });

  test('the last evening of a month and of a year roll over', () {
    expect(
      _pick(whenChoices(_on(2026, 9, 30, 22)), 'Tonight'),
      _on(2026, 10, 1, 20),
    );
    expect(
      _pick(whenChoices(_on(2026, 12, 31, 22)), 'Tomorrow'),
      _on(2027, 1, 1, 9),
    );
  });

  test('across every hour of a week, nothing offered is already past', () {
    int offences = 0;
    for (int day = 14; day <= 20; day++) {
      for (int hour = 0; hour < 24; hour++) {
        final DateTime now = _on(2026, 9, day, hour, 30);
        for (final WhenChoice choice in whenChoices(now)) {
          if (!choice.when.isAfter(now)) offences++;
        }
      }
    }
    expect(offences, 0);
  });

  test('a reminder is said from where the reader is standing', () {
    final DateTime now = _on(2026, 9, 16, 14);
    expect(backWhen(_on(2026, 9, 16, 20), now), 'back today at 8 pm');
    expect(backWhen(_on(2026, 9, 19, 9, 30), now), 'back Saturday at 9:30 am');
    expect(backWhen(_on(2026, 9, 16, 12), now), 'you asked for this back');
    expect(whenSaid(_on(2026, 9, 21, 0)), 'Monday at 12 am');
    expect(whenSaid(_on(2026, 9, 21, 12)), 'Monday at 12 pm');
  });
}

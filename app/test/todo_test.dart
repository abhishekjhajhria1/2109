// What is waiting on the reader, as the phone reads the core's answer.
//
// The rows arrive worded and ordered (ADR-0068); these tests hold the parse to
// that, and to the one absence that matters most — an empty list says nothing.

import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the rows arrive in the order the core put them, worded', () {
    final ToDoView view = ToDoView.parse(
      jsonEncode(<String, Object?>{
        'said': 'Today: one thing you asked to come back to and 14 cards due.',
        'more_waiting': 2,
        'items': <Object?>[
          <String, Object?>{
            'kind': 'asked',
            'title': 'Ratios, properly',
            'said': 'You asked to come back to this today',
            'capture': 'cap-1',
            'url': 'https://example.test/1',
            'concept': null,
            'minutes': 6,
            'since': 1790000000000,
            'count': 1,
          },
          <String, Object?>{
            'kind': 'review',
            'title': '14 cards are due',
            'said': 'About 7 minutes',
            'capture': null,
            'url': null,
            'concept': null,
            'minutes': 7,
            'since': null,
            'count': 14,
          },
        ],
      }),
    );

    expect(view.rows.map((ToDoRow r) => r.kind), <String>['asked', 'review']);
    expect(view.moreWaiting, 2);
    expect(view.said, startsWith('Today:'));

    final ToDoRow asked = view.asked.single;
    expect(asked.title, 'Ratios, properly');
    expect(asked.capture, 'cap-1');
    expect(asked.minutes, 6);
    expect(asked.since, DateTime.fromMillisecondsSinceEpoch(1790000000000));

    final ToDoRow review = view.rows.last;
    expect(review.capture, isNull, reason: 'a count row is about no capture');
    expect(review.count, 14);
  });

  test('an empty list is empty and has nothing to say', () {
    final ToDoView view = ToDoView.parse(
      '{"said": null, "more_waiting": 0, "items": []}',
    );
    expect(view.rows, isEmpty);
    expect(view.asked, isEmpty);
    expect(view.said, isNull);
    expect(ToDoView.none.rows, isEmpty);
  });

  test(
    'a saved thing carries when it comes back, and nothing when it does not',
    () {
      final List<Item> items = Item.parseAll(<Object?>[
        <String, Object?>{
          'id': 'cap-1',
          'title': 'One',
          'url': 'https://example.test/1',
          'kind': 'article',
          'minutes': 3,
          'highlights': 0,
          'state': 'seen',
          'remind_at': 1790000000000,
        },
        <String, Object?>{
          'id': 'cap-2',
          'title': 'Two',
          'url': 'https://example.test/2',
          'kind': 'video',
          'minutes': 45,
          'highlights': 0,
          'state': 'seen',
        },
      ]);

      expect(
        items[0].remindAt,
        DateTime.fromMillisecondsSinceEpoch(1790000000000),
      );
      expect(items[1].remindAt, isNull);
    },
  );
}

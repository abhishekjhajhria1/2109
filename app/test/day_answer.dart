/// Today's literal core answer (ADR-0191), in the shape `brain_day` and
/// `brain_week_ahead` send it, shared by `your_day_test.dart` and the
/// camera so both look at the same day: Thursday 10 December 2026 at 10:20,
/// a review on now, Physics at 11, a DBMS assignment due at 3 with a free
/// stretch before it, and the morning's gym, an unmarked Maths class and a
/// call to the bank already held.
library;

import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';

/// Thursday 10 December 2026, 10:20 in the morning.
final DateTime dayNow = DateTime(2026, 12, 10, 10, 20);

int dayAt(int h, [int m = 0]) =>
    DateTime(2026, 12, 10, h, m).millisecondsSinceEpoch;

Map<String, Object?> dayBlock({
  required String kind,
  required int h,
  int m = 0,
  required int minutes,
  required String title,
  String why = '',
  String? task,
  String? course,
  String? fill,
  String? fillWord,
  String? tick,
}) => <String, Object?>{
  'kind': kind,
  'starts_ms': dayAt(h, m),
  'ends_ms': dayAt(h, m) + minutes * 60000,
  'minutes': minutes,
  'title': title,
  'why': why,
  'task': task,
  'skill': null,
  'concept': null,
  'chosen': false,
  'focus': false,
  'from': null,
  'course': course,
  'fill': fill,
  'fill_word': fillWord,
  'tick': tick,
};

/// `brain_day` at 10:20, in its own field names.
String dayAnswer({List<Map<String, Object?>>? earlier}) =>
    jsonEncode(<String, Object?>{
      'wake': 420,
      'bed': 1380,
      'focus': false,
      'said': '3 things today, about 2 hours.',
      'quiet': false,
      'minutes': 80,
      'can_wait': <Object?>[],
      'can_wait_said': null,
      'rule_said': null,
      'nudges': <Object?>[],
      'blocks': <Object?>[
        dayBlock(
          kind: 'review',
          h: 10,
          m: 15,
          minutes: 20,
          title: 'Ratios review',
          why: '5 cards, about 8 minutes.',
          fill: 'study',
          fillWord: 'Study',
        ),
        // Not begun at 10:20, so the core gives it no tick yet: a class is
        // marked once it has begun.
        dayBlock(
          kind: 'class',
          h: 11,
          minutes: 60,
          title: 'Physics',
          course: 'phys',
          fill: 'class',
          fillWord: 'Class',
        ),
        dayBlock(
          kind: 'task',
          h: 15,
          minutes: 60,
          title: 'DBMS assignment',
          task: 't-dbms',
          fill: 'deadline',
          fillWord: 'Due today',
          tick: 'task_done',
        ),
      ],
      'said_from': <Object?>[
        <String, Object?>{
          'from_ms': dayAt(10, 15),
          'said': 'Ratios review now, then Physics at 11.',
        },
        <String, Object?>{
          'from_ms': dayAt(10, 35),
          'said': 'Physics at 11, then the DBMS assignment.',
        },
      ],
      'free': <Object?>[
        <String, Object?>{
          'from_ms': dayAt(12),
          'until_ms': dayAt(15),
          'said': 'Free until 3:00',
        },
      ],
      'earlier':
          earlier ??
          <Object?>[
            <String, Object?>{
              ...dayBlock(
                kind: 'exercise',
                h: 7,
                minutes: 45,
                title: 'Gym',
                fill: 'exercise',
                fillWord: 'Exercise',
                tick: 'exercise_logged',
              ),
              'mark': 'done',
              'untick': false,
            },
            <String, Object?>{
              ...dayBlock(
                kind: 'class',
                h: 8,
                minutes: 60,
                title: 'Maths',
                course: 'maths',
                fill: 'class',
                fillWord: 'Class',
                tick: 'class_marked',
              ),
              'mark': 'asked',
              'untick': false,
            },
            <String, Object?>{
              ...dayBlock(
                kind: 'task',
                h: 9,
                minutes: 15,
                title: 'Call the bank',
                task: 't-bank',
                fill: 'personal',
                fillWord: 'Personal',
                tick: 'task_done',
              ),
              'mark': 'done',
              'untick': true,
            },
          ],
    });

/// `brain_week_ahead`, the first two days.
final WeekAhead weekAhead = WeekAhead.parse(
  '{"said":"Saturday, Mock CAT. Monday, Physics test.","days":['
  '{"weekday":"Thu","date":10,"today":true,"line":"Physics at 11, DBMS due at 3",'
  '"due":[],"load":140,"stretches":[]},'
  '{"weekday":"Fri","date":11,"today":false,"line":"A light day. Call the bank.",'
  '"due":[],"load":30,"stretches":[]}]}',
);

CoreView dayView(
  String day, {
  int due = 0,
  String headline = 'Nothing due.',
}) => CoreView(
  today: TodayView.parse(
    '{"headline":"$headline","due_cards":$due,"due_minutes":0,'
    '"inbox_count":0,"inbox_minutes":0,"slipping":0,"next_to_learn":[],'
    '"census":{"unlit":4},"exams":[],"offer":null,"concepts_known":0,'
    '"mastered":0}',
  ),
  exams: const <ExamStanding>[],
  nodes: const <MapNode>[],
  roadmap: RoadmapView.parse('{"slipping":[],"ready":[],"blocked":[]}'),
  ladder: const <LadderRung>[],
  titles: const <String, String>{},
  routine: RoutineView.parse('{}'),
  kept: null,
  checkIn: null,
  outlook: null,
  opCount: 0,
  library: LibraryView.parse('{}'),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
  day: DayView.parse(day),
  ahead: weekAhead,
  ward: WardView.parse(
    '{"name":"Saekhi","setting":null,"part":"morning","hello":"Good morning",'
    '"date":"Thursday 10 December","you":"",'
    '"morning":{"said":null,"lines":[],"body":null},'
    '"look_back":{"said":"","done":[],"reviewed":[],"reviewed_more":false,'
    '"moves":[],"ask_mood":false},"paused":[],"helpful":1}',
  ),
);

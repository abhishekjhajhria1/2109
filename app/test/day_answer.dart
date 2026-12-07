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

/// The week ahead's deadlines (feat-deadlines), as the real core words them
/// on Thursday at 10:20 - the drawing's list: a lab report late since last
/// night, an essay due tomorrow by the end of the day, the exam on Saturday
/// with no tick, and the hostel fee on Monday at 10. The DBMS assignment,
/// placed today, says its own due time on its row and is not here.
List<Map<String, Object?>> dueSoonAnswer() => <Map<String, Object?>>[
  <String, Object?>{
    'task': 't-lab',
    'title': 'Lab report',
    'due_ms': DateTime(2026, 12, 9, 23, 59).millisecondsSinceEpoch,
    'when': 'Yesterday',
    'said': 'Was due yesterday',
    'overdue': true,
    'fill': 'deadline',
    'fill_word': 'Deadline',
    'long': 'Was due yesterday',
    'from': 'Your list',
    'reminds': null,
  },
  <String, Object?>{
    'task': 't-essay',
    'title': 'Essay draft',
    'due_ms': DateTime(2026, 12, 11, 23, 59).millisecondsSinceEpoch,
    'when': 'Tomorrow',
    'said': 'By the end of the day',
    'overdue': false,
    'fill': 'deadline',
    'fill_word': 'Deadline',
    'long': 'Due tomorrow, by the end of the day',
    'from': 'From a note',
    'reminds': 'Reminders tonight at 8:00 pm and tomorrow at 9:00 am',
  },
  <String, Object?>{
    'task': null,
    'title': 'GMAT',
    'due_ms': DateTime(2026, 12, 12).millisecondsSinceEpoch,
    'when': 'Sat',
    'said': 'Your exam',
    'overdue': false,
    'fill': 'deadline',
    'fill_word': 'Deadline',
    'long': 'Your exam is on Saturday',
    'from': null,
    'reminds': null,
  },
  <String, Object?>{
    'task': 't-fee',
    'title': 'Pay the hostel fee',
    'due_ms': DateTime(2026, 12, 14, 10).millisecondsSinceEpoch,
    'when': 'Mon 10:00',
    'said': 'Due 10:00 am',
    'overdue': false,
    'fill': 'deadline',
    'fill_word': 'Deadline',
    'long': 'Due Monday at 10:00 am',
    'from': 'Your list',
    'reminds': 'Reminders Sunday at 8:00 pm and Monday at 9:00 am',
  },
];

/// The people to get back to (ADR-0194), as the real core words them on
/// Thursday at 10:20 with Physics at 11 to 12: Aman wrote on WhatsApp in a
/// busy stretch and was added at 10:15, so his ring is an hour on, moved to
/// when Physics ends; Mom was told the reader would reply later; Riya's
/// message was shared in last night and her ring has gone. The one who has
/// waited longest first.
List<Map<String, Object?>> getBackAnswer() => <Map<String, Object?>>[
  <String, Object?>{
    'task': 't-riya',
    'person': 'Riya',
    'title': 'Get back to Riya',
    'own': null,
    'at_ms': DateTime(2026, 12, 9, 18, 40).millisecondsSinceEpoch,
    'when': 'Yesterday',
    'said': 'A message you shared',
    'wrote': 'From a message you shared yesterday at 6:40 pm',
    'reminds': 'Nothing left to ring. It stays here until you tick it',
    'ring_ms': null,
    'app': null,
    'open': null,
    'via': 'shared',
    'fill': 'personal',
    'fill_word': 'Personal',
  },
  <String, Object?>{
    'task': 't-aman',
    'person': 'Aman',
    'title': 'Get back to Aman',
    'own': null,
    'at_ms': DateTime(2026, 12, 10, 9, 12).millisecondsSinceEpoch,
    'when': '9:12',
    'said': 'WhatsApp, while you were busy',
    'wrote': 'Wrote on WhatsApp at 9:12 am, while you were busy',
    'reminds': 'Reminder at 12:00 pm, when class ends',
    'ring_ms': DateTime(2026, 12, 10, 12).millisecondsSinceEpoch,
    'app': 'WhatsApp',
    'open': 'Open WhatsApp',
    'via': 'busy',
    'fill': 'personal',
    'fill_word': 'Personal',
  },
  <String, Object?>{
    'task': 't-mom',
    'person': 'Mom',
    'title': 'Get back to Mom about the match',
    'own': 'Get back to Mom about the match',
    'at_ms': DateTime(2026, 12, 10, 9, 40).millisecondsSinceEpoch,
    'when': '9:40',
    'said': "WhatsApp, told you'd reply later",
    'wrote': "Wrote on WhatsApp at 9:40 am. Told you'd reply later",
    'reminds': 'Reminder at 12:00 pm, when class ends',
    'ring_ms': DateTime(2026, 12, 10, 12).millisecondsSinceEpoch,
    'app': 'WhatsApp',
    'open': 'Open WhatsApp',
    'via': 'told',
    'fill': 'personal',
    'fill_word': 'Personal',
  },
];

/// `brain_day` at 10:20, in its own field names.
String dayAnswer({
  List<Map<String, Object?>>? earlier,
  List<Map<String, Object?>>? dueSoon,
  List<Map<String, Object?>> getBackTo = const <Map<String, Object?>>[],
}) => jsonEncode(<String, Object?>{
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
  'due_soon': dueSoon ?? dueSoonAnswer(),
  'get_back_to': getBackTo,
});

/// `brain_day_with` for a working day at 10:20 (ADR-0192), as the real core
/// answered it on 6 Dec 2026: work hours Thursday 9 to 6, the calendar and
/// meeting names allowed, and the phone's calendar holding *Design review*
/// at 2 and a time with no name at 4. Kept apart from [dayAnswer] so a
/// student's Today stays as it was; the rows keep the Personal fill, as the
/// owner chose on the drawing (q-work-day-look).
String workDayAnswer() => jsonEncode(<String, Object?>{
  'wake': 420,
  'bed': 1380,
  'focus': false,
  'said': null,
  'quiet': false,
  'minutes': 0,
  'can_wait': <Object?>[],
  'can_wait_said': null,
  'rule_said': null,
  'nudges': <Object?>[],
  'blocks': <Object?>[
    dayBlock(
      kind: 'busy',
      h: 14,
      minutes: 60,
      title: 'Design review',
      why: 'In your calendar',
      fill: 'personal',
      fillWord: 'Personal',
    ),
    dayBlock(
      kind: 'busy',
      h: 16,
      minutes: 30,
      title: 'Busy',
      why: 'In your calendar',
      fill: 'personal',
      fillWord: 'Personal',
    ),
  ],
  'said_from': <Object?>[
    <String, Object?>{'from_ms': dayAt(10, 20), 'said': 'Design review at 2.'},
    <String, Object?>{
      'from_ms': dayAt(14),
      'said': 'Design review now, then Busy at 4.',
    },
    <String, Object?>{'from_ms': dayAt(15), 'said': 'Busy at 4.'},
    <String, Object?>{'from_ms': dayAt(16), 'said': 'Busy now.'},
    <String, Object?>{'from_ms': dayAt(16, 30), 'said': 'At work until 6:00.'},
  ],
  'free': <Object?>[],
  'work_hours': <Object?>[
    <String, Object?>{
      'from_ms': dayAt(9),
      'until_ms': dayAt(18),
      'said': 'At work until 6:00',
    },
  ],
  'earlier': <Object?>[],
});

/// `brain_week_ahead` for the same working day: its line, its load (the
/// meetings, never the work) and its work hours in local minutes.
final WeekAhead workWeekAhead = WeekAhead.parse(
  '{"said":"Today is the fullest day; the rest of the week is lighter.","days":['
  '{"weekday":"Thu","date":10,"today":true,'
  '"line":"Work 9 to 6 · a meeting · busy in your calendar","due":[],"load":90,'
  '"stretches":[{"kind":"busy","start":840,"minutes":60},'
  '{"kind":"busy","start":960,"minutes":30}],'
  '"work":[{"start":540,"minutes":540}]}]}',
);

/// A working week as the week view draws it, each line in the words
/// `ahead::line` writes: work, then meetings counted (names shown) or busy
/// times (none), then the rest. Only the line is drawn, so only the line is
/// here; the camera's work week.
final WeekAhead workWeek = WeekAhead.parse(
  '{"said":"Today is the fullest day; the rest of the week is lighter.","days":['
  '{"weekday":"Thu","date":10,"today":true,'
  '"line":"Work 9 to 6 · a meeting · busy in your calendar"},'
  '{"weekday":"Fri","date":11,"today":false,'
  '"line":"Work 9 to 6 · 3 meetings · the gym"},'
  '{"weekday":"Sat","date":12,"today":false,"line":"The gym · a task"},'
  '{"weekday":"Sun","date":13,"today":false,"line":"Nothing planned"},'
  '{"weekday":"Mon","date":14,"today":false,'
  '"line":"Work 9 to 6 · 2 meetings · study"},'
  '{"weekday":"Tue","date":15,"today":false,'
  '"line":"Work 9 to 6 · a meeting · the gym"},'
  '{"weekday":"Wed","date":16,"today":false,"line":"Work 9 to 6 · study"}]}',
);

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
  WeekAhead? ahead,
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
  ahead: ahead ?? weekAhead,
  ward: WardView.parse(
    '{"name":"Saekhi","setting":null,"part":"morning","hello":"Good morning",'
    '"date":"Thursday 10 December","you":"",'
    '"morning":{"said":null,"lines":[],"body":null},'
    '"look_back":{"said":"","done":[],"reviewed":[],"reviewed_more":false,'
    '"moves":[],"ask_mood":false},"paused":[],"helpful":1}',
  ),
);

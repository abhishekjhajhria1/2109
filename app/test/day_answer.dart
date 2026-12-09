/// Today's literal core answer (ADR-0191), in the shape `brain_day` and
/// `brain_week_ahead` send it, shared by `your_day_test.dart` and the
/// camera so both look at the same day: Thursday 10 December 2026 at 10:20,
/// a review on now, Physics at 11, a DBMS assignment due at 3 with a free
/// stretch before it, and the morning's gym, an unmarked Maths class and a
/// call to the bank already held.
library;

import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/life.dart' show LifeView;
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
    'from': 'To do',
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
    'from': 'To do',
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
///
/// [sections] is what the core sends for the reader's Today (ADR-0195).
/// Left out, it is what the core answers a reader who never chose and never
/// said what fills their days - *Just the day*: *Get back to*, then *Due
/// soon*, each only when it holds anything. The core leaves an empty one
/// out, and so does this.
String dayAnswer({
  List<Map<String, Object?>>? earlier,
  List<Map<String, Object?>>? dueSoon,
  List<Map<String, Object?>> getBackTo = const <Map<String, Object?>>[],
  List<Map<String, Object?>>? sections,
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
  // The widget's next, by index into `blocks`: the review until it ends,
  // then the assignment (Physics is gone to, not pressed), then nothing.
  'next_from': <Object?>[
    <String, Object?>{'from_ms': dayAt(10, 20), 'block': 0},
    <String, Object?>{'from_ms': dayAt(10, 35), 'block': 2},
    <String, Object?>{'from_ms': dayAt(16), 'block': null},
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
  'sections':
      sections ??
      <Map<String, Object?>>[
        if (getBackTo.isNotEmpty) section('get_back_to', 'Get back to'),
        if ((dueSoon ?? dueSoonAnswer()).isNotEmpty)
          section('due_soon', 'Due soon'),
      ],
});

/// One section of the day as the core sends it (ADR-0195): its word, its
/// name and its lines - and, given [tile], drawn as that tile (§6). *Get
/// back to* and *Due soon* as rows carry no lines; their rows are the
/// day's own.
Map<String, Object?> section(
  String key,
  String name, [
  List<Map<String, Object?>> lines = const <Map<String, Object?>>[],
  Map<String, Object?>? tile,
]) => <String, Object?>{
  'key': key,
  'name': name,
  'look': tile == null ? 'rows' : 'tile',
  'tile': ?tile,
  'lines': lines,
};

/// A section's tile, as the core words it.
Map<String, Object?> dayTile(
  String figure,
  String open, {
  bool words = false,
  String? line,
  String? id,
  Map<String, Object?>? button,
  int? progress,
  List<bool> days = const <bool>[],
  String? fill,
}) => <String, Object?>{
  'figure': figure,
  'words': words,
  'line': line,
  'open': open,
  'id': id,
  'button': button,
  'progress': progress,
  'days': days,
  'fill': fill,
};

/// A tile's button: [said], drawn as a plus or as the word, and what it
/// does (`open` or `glass`).
Map<String, Object?> tileButton(
  String said, {
  bool plus = false,
  String does = 'open',
}) => <String, Object?>{'said': said, 'plus': plus, 'does': does};

/// One line of a section, as the core words it.
Map<String, Object?> sectionLine(
  String title,
  String open, {
  String? sub,
  String? id,
  String? action,
}) => <String, Object?>{
  'title': title,
  'sub': sub,
  'open': open,
  'id': id,
  'action': action,
};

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
  List<Offer> ready = const <Offer>[],
  LifeView life = LifeView.none,
  Resurfaced? resurfaced,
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
  ready: ready,
  life: life,
  resurfaced: resurfaced,
  ward: WardView.parse(
    '{"name":"Saekhi","setting":null,"part":"morning","hello":"Good morning",'
    '"date":"Thursday 10 December","you":"",'
    '"morning":{"said":null,"lines":[],"body":null},'
    '"look_back":{"said":"","done":[],"reviewed":[],"reviewed_more":false,'
    '"moves":[],"ask_mood":false},"paused":[],"helpful":1}',
  ),
);

/// Every section's name and line, as the core's `today::named` words them,
/// in the core's own order (ADR-0195).
const List<(String, String, String)> sectionNames = <(String, String, String)>[
  ('get_back_to', 'Get back to', "People you said you'd reply to"),
  ('due_soon', 'Due soon', 'Deadlines this week, and your exam'),
  ('timetable', 'Timetable', 'Attendance, marks, a crowded week'),
  ('review', 'Review', 'Cards due, and how long they take'),
  ('goals', 'Goals', "How this week's goals stand"),
  ('money', 'Money', 'What you spent today'),
  ('food_water', 'Food and water', 'Water and meals today'),
  ('practice', 'Practice', 'Hours on the skills you practise'),
  ('come_back', 'Come back to', 'Your own notes and saves, when they matter'),
  ('notes', 'Notes', 'Your pinned notes, then the newest'),
  ('next', 'Next', 'What to learn next on your path'),
];

/// The four setups and their own sections, as the core sends them.
const Map<String, (String, List<String>)> setupSections =
    <String, (String, List<String>)>{
      'student': (
        'Student',
        <String>['due_soon', 'timetable', 'get_back_to', 'review', 'money'],
      ),
      'work': ('Work', <String>['get_back_to', 'due_soon', 'goals', 'money']),
      'learner': (
        'Learner',
        <String>[
          'review',
          'next',
          'practice',
          'due_soon',
          'come_back',
          'notes',
          'goals',
        ],
      ),
      'just_the_day': ('Just the day', <String>['get_back_to', 'due_soon']),
    };

/// The sections that are a tile until the reader says otherwise (ADR-0195
/// §6): one number or one thing to do. A list to tick is rows.
const Set<String> tileByDefault = <String>{
  'timetable',
  'review',
  'goals',
  'money',
  'food_water',
  'practice',
  'next',
};

/// `brain_composition` (ADR-0195) for a reader in [setup] with [on] on
/// Today, in that order - the setup's own sections when left out - and
/// [tiles] shown as tiles - each on section's default look when left out.
/// Shaped as the core answers it: the ones on first, the rest in the
/// core's order.
String compositionAnswer({
  String setup = 'just_the_day',
  List<String>? on,
  List<String>? tiles,
  bool chosen = false,
}) {
  final (String name, List<String> own) = setupSections[setup]!;
  final List<String> wanted = on ?? own;
  final Set<String> tiled =
      (tiles ??
              <String>[
                for (final String k in wanted)
                  if (tileByDefault.contains(k)) k,
              ])
          .toSet();
  final bool changed =
      !_same(wanted, own) ||
      !_same(
        <String>[
          for (final String k in wanted)
            if (tiled.contains(k)) k,
        ],
        <String>[
          for (final String k in own)
            if (tileByDefault.contains(k)) k,
        ],
      );
  return jsonEncode(<String, Object?>{
    'setup': setup,
    'said': changed ? '$name, changed' : name,
    'chosen': chosen,
    'changed': changed,
    'setups': <Object?>[
      for (final MapEntry<String, (String, List<String>)> s
          in setupSections.entries)
        <String, Object?>{
          'key': s.key,
          'name': s.value.$1,
          // Its first three sections by name (ADR-0209).
          'said': <String>[
            for (final String k in s.value.$2.take(3))
              sectionNames
                  .firstWhere(((String, String, String) n) => n.$1 == k)
                  .$2,
          ].join(', '),
          'sections': s.value.$2,
          'tiles': <String>[
            for (final String k in s.value.$2)
              if (tileByDefault.contains(k)) k,
          ],
        },
    ],
    'sections': <Object?>[
      for (final String key in wanted) _choice(key, true, tiled.contains(key)),
      for (final (String key, _, _) in sectionNames)
        if (!wanted.contains(key))
          _choice(key, false, tileByDefault.contains(key)),
    ],
  });
}

Map<String, Object?> _choice(String key, bool on, bool tile) {
  final (_, String name, String about) = sectionNames.firstWhere(
    ((String, String, String) s) => s.$1 == key,
  );
  return <String, Object?>{
    'key': key,
    'name': name,
    'about': about,
    'on': on,
    'tile': tile,
  };
}

bool _same(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Today's sections for [setup] on [dayAnswer]'s Thursday, each in the look
/// the setup gives it (ADR-0195 §6), worded as the core words them: the
/// camera's Student, Work and Learner. *Just the day* is [dayAnswer] itself.
List<Map<String, Object?>> setupDay(String setup) {
  final Map<String, Object?> timetable = section(
    'timetable',
    'Timetable',
    <Map<String, Object?>>[
      sectionLine(
        'Maths',
        'timetable',
        sub: '9 of 11 attended. You can miss 1 more class.',
      ),
    ],
    dayTile(
      '82%',
      'timetable',
      line: 'Maths: 9 of 11 attended. You can miss 1 more class.',
      progress: 82,
      fill: 'class',
    ),
  );
  final Map<String, Object?> review = section(
    'review',
    'Review',
    <Map<String, Object?>>[
      sectionLine('12 cards · about 6 min', 'review', action: 'Start'),
    ],
    dayTile(
      '12 cards',
      'review',
      line: 'About 6 min',
      button: tileButton('Start'),
      fill: 'study',
    ),
  );
  final Map<String, Object?> money = section(
    'money',
    'Money',
    <Map<String, Object?>>[
      sectionLine('₹240 spent today', 'money', sub: '₹1,120 this week.'),
    ],
    dayTile(
      '₹240',
      'money',
      line: 'spent today',
      button: tileButton('Add what you spent', plus: true),
      fill: 'personal',
    ),
  );
  final Map<String, Object?> goals = section(
    'goals',
    'Goals',
    <Map<String, Object?>>[
      sectionLine('Run 3 times', 'goals', sub: '2 of 3 this week.'),
    ],
    dayTile(
      '1 of 2',
      'goals',
      line: 'met this week',
      progress: 50,
      fill: 'personal',
    ),
  );
  final Map<String, Object?> next = section(
    'next',
    'Next',
    <Map<String, Object?>>[
      sectionLine(
        'Percentages',
        'concept',
        id: 'percentages',
        sub: '3 other topics build on it',
      ),
    ],
    dayTile(
      'Percentages',
      'concept',
      words: true,
      id: 'percentages',
      line: '3 other topics build on it',
      fill: 'study',
    ),
  );
  final Map<String, Object?> practice = section(
    'practice',
    'Practice',
    <Map<String, Object?>>[
      sectionLine('Guitar', 'skill', id: 'guitar', sub: '2h 30m this week'),
    ],
    dayTile(
      '2h 30m',
      'skill',
      id: 'guitar',
      line: 'Guitar, this week',
      button: tileButton('Start'),
      days: const <bool>[true, false, true, true, false, true, false],
      fill: 'study',
    ),
  );
  final Map<String, Object?> comeBack =
      section('come_back', 'Come back to', <Map<String, Object?>>[
        sectionLine(
          'Notes on ratios',
          'come_back',
          sub: 'Ratios is on your review today.',
        ),
      ]);
  final Map<String, Object?> notes =
      section('notes', 'Notes', <Map<String, Object?>>[
        sectionLine('Essay outline', 'note', id: 'n-essay'),
        sectionLine('Interview questions', 'note', id: 'n-interview'),
      ]);
  return switch (setup) {
    'student' => <Map<String, Object?>>[
      section('due_soon', 'Due soon'),
      timetable,
      section('get_back_to', 'Get back to'),
      review,
      money,
    ],
    'work' => <Map<String, Object?>>[
      section('get_back_to', 'Get back to'),
      section('due_soon', 'Due soon'),
      goals,
      money,
    ],
    'learner' => <Map<String, Object?>>[
      review,
      next,
      practice,
      section('due_soon', 'Due soon'),
      comeBack,
      notes,
      goals,
    ],
    _ => throw ArgumentError.value(setup, 'setup'),
  };
}

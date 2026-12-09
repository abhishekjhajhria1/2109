/// Life around the studying, as the core answers it (ADR-0145).
///
/// This week's exercise, the courses with attendance and marks, what cannot be
/// missed, what keeps moving, the weeks ahead that are too full, today's size
/// and the stop sign. Every sentence here is the core's; the surface draws.
library;

import 'dart:convert';

Map<String, Object?> _map(Object? v) =>
    v is Map<String, Object?> ? v : const <String, Object?>{};
List<Object?> _list(Object? v) => v is List<Object?> ? v : const <Object?>[];
String _str(Object? v) => v is String ? v : '';
String? _maybe(Object? v) => v is String && v.isNotEmpty ? v : null;
int _int(Object? v) => (v as num?)?.toInt() ?? 0;
int? _maybeInt(Object? v) => (v as num?)?.toInt();

/// Everything about life around the studying, for this moment.
class LifeView {
  const LifeView({
    this.exercise,
    this.courses = const <CourseLine>[],
    this.sgpa,
    this.cantMiss = const <CantMissLine>[],
    this.ask = const <AskLine>[],
    this.fixes = const <FixLine>[],
    this.crunch = const <String>[],
    this.size = SizeLine.none,
    this.stop,
    this.lightDay,
    this.workHours,
  });

  /// Before the first answer.
  static const LifeView none = LifeView();

  final ExerciseWeek? exercise;
  final List<CourseLine> courses;
  final String? sgpa;
  final List<CantMissLine> cantMiss;
  final List<AskLine> ask;
  final List<FixLine> fixes;
  final List<String> crunch;
  final SizeLine size;
  final String? stop;
  final String? lightDay;

  /// The work hours the reader said (ADR-0192), or null when never asked.
  /// No slots is an answer too: *no fixed hours*.
  final WorkHours? workHours;

  /// Courses whose attendance is at or under the line.
  List<CourseLine> get atRisk =>
      courses.where((CourseLine c) => c.atRisk).toList(growable: false);

  /// Whether anything at all is set up.
  bool get started => exercise != null || courses.isNotEmpty;

  factory LifeView.parse(String json) {
    final Map<String, Object?> m;
    try {
      m = _map(jsonDecode(json));
    } on FormatException {
      return none;
    }
    final Object? exercise = m['exercise'];
    return LifeView(
      exercise: exercise is Map<String, Object?>
          ? ExerciseWeek.parse(exercise)
          : null,
      courses: _list(
        m['courses'],
      ).map((Object? c) => CourseLine.parse(_map(c))).toList(growable: false),
      sgpa: _maybe(m['sgpa']),
      cantMiss: _list(m['cant_miss'])
          .map((Object? c) => CantMissLine.parse(_map(c)))
          .toList(growable: false),
      ask: _list(
        m['ask'],
      ).map((Object? a) => AskLine.parse(_map(a))).toList(growable: false),
      fixes: _list(
        m['fixes'],
      ).map((Object? f) => FixLine.parse(_map(f))).toList(growable: false),
      crunch: _list(m['crunch']).map(_str).where((String s) => s.isNotEmpty).toList(growable: false),
      size: SizeLine.parse(_map(m['size'])),
      stop: _maybe(m['stop']),
      lightDay: _maybe(m['light_day']),
      workHours: m['work_hours'] is Map<String, Object?>
          ? WorkHours.parse(_map(m['work_hours']))
          : null,
    );
  }
}

/// When the reader works, as they said it (ADR-0192): each stretch as the
/// work-hours sheet edits it, and the week in the core's line.
class WorkHours {
  const WorkHours({required this.slots, required this.said});

  final List<WorkSlot> slots;

  /// *Mon to Fri, 9 to 6*, or *No fixed hours*. The core's.
  final String said;

  factory WorkHours.parse(Map<String, Object?> m) => WorkHours(
    slots: _list(
      m['slots'],
    ).map((Object? s) => WorkSlot.parse(_map(s))).toList(growable: false),
    said: _str(m['said']),
  );
}

/// One stretch of work: a weekday (`mon`), and its start and end in minutes
/// past midnight. An end at or before the start is the next morning.
class WorkSlot {
  const WorkSlot({required this.day, required this.start, required this.end});

  final String day;
  final int start;
  final int end;

  factory WorkSlot.parse(Map<String, Object?> m) => WorkSlot(
    day: _str(m['day']),
    start: _int(m['start']),
    end: _int(m['end']),
  );
}

/// This week's exercise.
class ExerciseWeek {
  const ExerciseWeek({
    required this.kind,
    required this.target,
    required this.done,
    required this.minutes,
    required this.days,
    required this.today,
    required this.said,
  });

  final String kind;
  final int target;
  final int done;
  final int minutes;
  final List<ExerciseDay> days;
  final ExerciseToday? today;
  final String said;

  factory ExerciseWeek.parse(Map<String, Object?> m) {
    final Object? today = m['today'];
    return ExerciseWeek(
      kind: _str(m['kind']),
      target: _int(m['target']),
      done: _int(m['done']),
      minutes: _int(m['minutes']),
      days: _list(
        m['days'],
      ).map((Object? d) => ExerciseDay.parse(_map(d))).toList(growable: false),
      today: today is Map<String, Object?> ? ExerciseToday.parse(today) : null,
      said: _str(m['said']),
    );
  }
}

/// One day of the exercise week.
class ExerciseDay {
  const ExerciseDay({
    required this.day,
    required this.state,
    required this.start,
    required this.today,
  });

  final String day;

  /// `done`, `planned`, `skipped` or `rest`.
  final String state;
  final String? start;
  final bool today;

  factory ExerciseDay.parse(Map<String, Object?> m) => ExerciseDay(
    day: _str(m['day']),
    state: _str(m['state']),
    start: _maybe(m['start']),
    today: m['today'] == true,
  );
}

/// Today's session.
class ExerciseToday {
  const ExerciseToday({
    required this.start,
    required this.minutes,
    required this.walkInstead,
  });

  final String start;
  final int minutes;
  final bool walkInstead;

  factory ExerciseToday.parse(Map<String, Object?> m) => ExerciseToday(
    start: _str(m['start']),
    minutes: _int(m['minutes']),
    walkInstead: m['walk_instead'] == true,
  );
}

/// One course, standing.
class CourseLine {
  const CourseLine({
    required this.id,
    required this.name,
    required this.credits,
    required this.attended,
    required this.held,
    required this.percent,
    required this.minAttendance,
    required this.safeMisses,
    required this.atRisk,
    required this.attendance,
    required this.marks,
    required this.target,
    required this.points,
    this.slots = const <ClassSlot>[],
    this.kind = 'class',
  });

  final String id;
  final String name;
  final int credits;
  final int attended;
  final int held;
  final int? percent;
  final int minAttendance;
  final int? safeMisses;
  final bool atRisk;
  final String attendance;
  final String? marks;
  final int? target;
  final int? points;

  /// When its classes are in a week (ADR-0146).
  final List<ClassSlot> slots;

  /// `class` (attendance kept) or `weekly` (planned around, never marked).
  final String kind;

  /// Whether attendance is kept for it.
  bool get isClass => kind != 'weekly';

  factory CourseLine.parse(Map<String, Object?> m) => CourseLine(
    id: _str(m['id']),
    name: _str(m['name']),
    credits: _int(m['credits']),
    attended: _int(m['attended']),
    held: _int(m['held']),
    percent: _maybeInt(m['percent']),
    minAttendance: _int(m['min_attendance']),
    safeMisses: _maybeInt(m['safe_misses']),
    atRisk: m['at_risk'] == true,
    attendance: _str(m['attendance']),
    marks: _maybe(m['marks']),
    target: _maybeInt(m['target']),
    points: _maybeInt(m['points']),
    slots: _list(
      m['slots'],
    ).map((Object? x) => ClassSlot.parse(_map(x))).toList(growable: false),
    kind: _maybe(m['kind']) ?? 'class',
  );
}

/// One class in a course's week (ADR-0146).
class ClassSlot {
  const ClassSlot({
    required this.day,
    required this.start,
    required this.minutes,
    this.said = '',
  });

  /// `mon` .. `sun`.
  final String day;

  /// Local minutes past midnight.
  final int start;
  final int minutes;

  /// The core's words for it: `Mon 9:00 am - 10:00 am`.
  final String said;

  factory ClassSlot.parse(Map<String, Object?> m) => ClassSlot(
    day: _str(m['day']),
    start: _int(m['start']),
    minutes: _int(m['minutes']),
    said: _str(m['said']),
  );

  /// As the `course` op takes it.
  Map<String, Object?> toJson() => <String, Object?>{
    'day': day,
    'start': start,
    'minutes': minutes,
  };
}

/// What moved in today's plan since this part of the day began (ADR-0146).
class Moved {
  const Moved({this.said, this.kept = ''});

  static const Moved none = Moved();

  /// One line, or null when nothing the reader's life put in the day moved.
  final String? said;

  /// What to hand back next time, as the core gave it.
  final String kept;

  factory Moved.parse(String json) {
    try {
      final Map<String, Object?> m = _map(jsonDecode(json));
      return Moved(said: _maybe(m['said']), kept: jsonEncode(m['kept']));
    } on Object {
      return none;
    }
  }
}

/// The next three months from a calendar file, a chat export, a timetable or
/// a photo, read into a draft the reader looks over (ADR-0146). Nothing is
/// written until *Keep*.
class QuarterDraft {
  const QuarterDraft({
    required this.source,
    required this.weekly,
    required this.tasks,
    required this.said,
  });

  /// `calendar`, `chat` or `timetable`.
  final String source;
  final List<DraftWeekly> weekly;
  final List<DraftTask> tasks;
  final String said;

  bool get isEmpty => weekly.isEmpty && tasks.isEmpty;

  factory QuarterDraft.parse(String json) {
    Map<String, Object?> m;
    try {
      m = _map(jsonDecode(json));
    } on FormatException {
      m = const <String, Object?>{};
    }
    return QuarterDraft(
      source: _str(m['source']),
      weekly: _list(
        m['weekly'],
      ).map((Object? c) => DraftWeekly.parse(_map(c))).toList(growable: false),
      tasks: _list(
        m['tasks'],
      ).map((Object? t) => DraftTask.parse(_map(t))).toList(growable: false),
      said: _str(m['said']),
    );
  }
}

/// One thing found that happens every week.
class DraftWeekly {
  const DraftWeekly({
    required this.name,
    required this.slots,
    this.kind = 'class',
  });

  final String name;
  final List<ClassSlot> slots;

  /// The core's guess: `class` or `weekly`. The reader has the last word.
  final String kind;

  factory DraftWeekly.parse(Map<String, Object?> m) => DraftWeekly(
    name: _str(m['name']),
    slots: _list(
      m['slots'],
    ).map((Object? x) => ClassSlot.parse(_map(x))).toList(growable: false),
    kind: _maybe(m['kind']) ?? 'class',
  );
}

/// One dated thing found in a draft.
class DraftTask {
  const DraftTask({
    required this.title,
    required this.due,
    required this.timed,
    required this.when,
    required this.said,
  });

  final String title;
  final DateTime due;
  final bool timed;
  final String when;
  final String said;

  factory DraftTask.parse(Map<String, Object?> m) => DraftTask(
    title: _str(m['title']),
    due: DateTime.fromMillisecondsSinceEpoch(_int(m['due_ms'])),
    timed: m['timed'] == true,
    when: _str(m['when']),
    said: _str(m['said']),
  );
}

/// Something with a fixed date this week.
class CantMissLine {
  const CantMissLine({
    required this.task,
    required this.title,
    required this.when,
    required this.overdue,
  });

  final String task;
  final String title;
  final String when;
  final bool overdue;

  factory CantMissLine.parse(Map<String, Object?> m) => CantMissLine(
    task: _str(m['task']),
    title: _str(m['title']),
    when: _str(m['when']),
    overdue: m['overdue'] == true,
  );
}

/// A task that keeps moving.
class AskLine {
  const AskLine({
    required this.task,
    required this.title,
    required this.laters,
  });

  final String task;
  final String title;
  final int laters;

  factory AskLine.parse(Map<String, Object?> m) => AskLine(
    task: _str(m['task']),
    title: _str(m['title']),
    laters: _int(m['laters']),
  );
}

/// What the core does about an answer.
class FixLine {
  const FixLine({required this.task, required this.title, required this.said});

  final String task;
  final String title;
  final String said;

  factory FixLine.parse(Map<String, Object?> m) => FixLine(
    task: _str(m['task']),
    title: _str(m['title']),
    said: _str(m['said']),
  );
}

/// How big today is.
class SizeLine {
  const SizeLine({
    required this.routine,
    required this.proven,
    required this.doneToday,
    required this.said,
  });

  static const SizeLine none = SizeLine(
    routine: 0,
    proven: null,
    doneToday: 0,
    said: null,
  );

  final int routine;
  final int? proven;
  final int doneToday;
  final String? said;

  factory SizeLine.parse(Map<String, Object?> m) => SizeLine(
    routine: _int(m['routine']),
    proven: _maybeInt(m['proven']),
    doneToday: _int(m['done_today']),
    said: _maybe(m['said']),
  );
}

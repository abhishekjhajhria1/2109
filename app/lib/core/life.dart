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
    );
  }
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
  const AskLine({required this.task, required this.title, required this.laters});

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

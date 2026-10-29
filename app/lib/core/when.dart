/// When "tonight", "tomorrow" and "the weekend" actually are.
///
/// **The same three instants the browser offers** (`extension/src/lib/when.js`),
/// worked out the same way, so a reminder set for "tonight" on either device is
/// the same evening. The core holds no clock and knows nobody's timezone (I-4),
/// so the surface answers this — with real instants rather than offsets, because
/// the control that offers them has to say exactly what it sets (ADR-0044).
///
/// Pure, and `now` is a parameter, so nine at night, a Saturday afternoon and
/// the last evening of the year are assertions rather than hopes. See
/// `test/when_test.dart`.
library;

/// One of the three times a reminder can be set for.
class WhenChoice {
  const WhenChoice({
    required this.label,
    required this.when,
    required this.says,
  });

  /// The button's word: `Tonight`, `Tomorrow` or `Weekend`.
  final String label;

  /// The instant it sets.
  final DateTime when;

  /// That instant in words, so the control says what it will do.
  final String says;
}

/// Tonight at eight, tomorrow at nine, and the coming Saturday at ten.
///
/// Anything already past rolls on. Offering "tonight, 8 pm" at nine in the
/// evening would be offering a reminder that fires the moment it is set.
List<WhenChoice> whenChoices(DateTime now) {
  // The day overflows into the next month and year by itself, and a local
  // constructor keeps eight o'clock at eight across a clock change.
  DateTime at(int days, int hour) =>
      DateTime(now.year, now.month, now.day + days, hour);

  final DateTime tonight = now.hour < 20 ? at(0, 20) : at(1, 20);
  final DateTime tomorrow = at(1, 9);

  // The coming Saturday; today, if today is Saturday and ten has not gone.
  final int toSaturday = (DateTime.saturday - now.weekday + 7) % 7;
  final DateTime weekend = at(
    toSaturday == 0 && now.hour >= 10 ? 7 : toSaturday,
    10,
  );

  return <WhenChoice>[
    WhenChoice(label: 'Tonight', when: tonight, says: whenSaid(tonight)),
    WhenChoice(label: 'Tomorrow', when: tomorrow, says: whenSaid(tomorrow)),
    WhenChoice(label: 'Weekend', when: weekend, says: whenSaid(weekend)),
  ];
}

const List<String> _days = <String>[
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// `8 pm`, `9:30 am`. No minutes when there are none to say.
String _clock(DateTime at) {
  final int hour = at.hour % 12 == 0 ? 12 : at.hour % 12;
  final String minutes = at.minute == 0
      ? ''
      : ':${at.minute.toString().padLeft(2, '0')}';
  return '$hour$minutes ${at.hour < 12 ? 'am' : 'pm'}';
}

/// An instant as the day and the time: `Saturday at 10 am`.
String whenSaid(DateTime at) => '${_days[at.weekday - 1]} at ${_clock(at)}';

/// When a capture comes back, said from where the reader is standing.
///
/// A reminder already past is not "back" anything: it is due, and the row says
/// so rather than naming a time that has gone.
String backWhen(DateTime at, DateTime now) {
  if (!at.isAfter(now)) return 'you asked for this back';
  final bool today =
      at.year == now.year && at.month == now.month && at.day == now.day;
  return today ? 'back today at ${_clock(at)}' : 'back ${whenSaid(at)}';
}

/// `8 pm`, `9:30 am` — a time the core sent, as this reader reads one.
String clockSaid(DateTime at) => _clock(at);

/// An instant from where the reader is standing: `today at 8 pm`, `tomorrow
/// at 9 am`, or the weekday and the time.
String daySaid(DateTime at, DateTime now) {
  final DateTime today = DateTime(now.year, now.month, now.day);
  final int days = DateTime(
    at.year,
    at.month,
    at.day,
  ).difference(today).inDays;
  if (days == 0) return 'today at ${_clock(at)}';
  if (days == 1) return 'tomorrow at ${_clock(at)}';
  if (days == -1) return 'yesterday at ${_clock(at)}';
  return whenSaid(at);
}

/// A day alone, from where the reader is standing: `today`, `tomorrow`, the
/// weekday within the coming week, or the date - for a deadline said without
/// a time, whose last minute is not worth naming (ADR-0116).
String dayNamed(DateTime at, DateTime now) {
  final DateTime today = DateTime(now.year, now.month, now.day);
  final int days = DateTime(
    at.year,
    at.month,
    at.day,
  ).difference(today).inDays;
  if (days == 0) return 'today';
  if (days == 1) return 'tomorrow';
  if (days > 1 && days < 7) return _days[at.weekday - 1];
  return '${at.day} ${_months[at.month - 1]}';
}

/// When a line or a task should come back (ADR-0104): in an hour, then the
/// three times a reminder can always be set for.
///
/// **In an hour is on a five-minute mark**, as the core's own blocks are, so
/// the plan places it where the reader will expect it.
List<WhenChoice> comeBackChoices(DateTime now) {
  final DateTime inAnHour = now.add(const Duration(hours: 1));
  final int past = inAnHour.minute % 5;
  final DateTime marked = DateTime(
    inAnHour.year,
    inAnHour.month,
    inAnHour.day,
    inAnHour.hour,
    inAnHour.minute + (past == 0 ? 0 : 5 - past),
  );
  return <WhenChoice>[
    WhenChoice(
      label: 'In an hour',
      when: marked,
      says: daySaid(marked, now),
    ),
    ...whenChoices(now),
  ];
}

/// The deadlines a new task can be given, each the last minute of its day:
/// today, tomorrow, and the coming Sunday.
List<WhenChoice> dueChoices(DateTime now) {
  DateTime endOf(int days) =>
      DateTime(now.year, now.month, now.day + days, 23, 59);
  final int toSunday = (DateTime.sunday - now.weekday + 7) % 7;
  return <WhenChoice>[
    WhenChoice(label: 'Today', when: endOf(0), says: 'by tonight'),
    WhenChoice(label: 'Tomorrow', when: endOf(1), says: 'by tomorrow night'),
    WhenChoice(
      label: 'This week',
      when: endOf(toSunday),
      says: 'by Sunday night',
    ),
  ];
}

const List<String> _shortDays = <String>[
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

const List<String> _months = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// A date found in a note (ADR-0111), from where the reader is standing:
/// `Today · 6 pm`, `Tomorrow`, `Fri 23 Oct · 6 pm`, `Sat 24 – Mon 26 Oct`, and
/// the year only when it is not this one.
///
/// The core sent the instant; how a day is written is this reader's, so it is
/// said here and nowhere else.
String dateSaid(
  DateTime start, {
  required bool allDay,
  required DateTime now,
  int days = 1,
}) {
  final DateTime today = DateTime(now.year, now.month, now.day);
  final DateTime first = DateTime(start.year, start.month, start.day);
  String day(DateTime on, {bool month = true}) {
    final int away = on.difference(today).inDays;
    if (days == 1 && away == 0) return 'Today';
    if (days == 1 && away == 1) return 'Tomorrow';
    final String year = on.year == now.year ? '' : ' ${on.year}';
    final String named = '${_shortDays[on.weekday - 1]} ${on.day}';
    return month ? '$named ${_months[on.month - 1]}$year' : named;
  }

  if (days > 1) {
    final DateTime last = DateTime(
      first.year,
      first.month,
      first.day + days - 1,
    );
    return '${day(first, month: first.month != last.month)} – ${day(last)}';
  }
  return allDay ? day(first) : '${day(first)} · ${_clock(start)}';
}

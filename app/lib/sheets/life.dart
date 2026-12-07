/// Timetable: exercise, classes and marks (ADR-0145; the name is ADR-0197).
///
/// The one sentence: **what does my week around studying look like, and
/// what do I tap?** The exercise plan with this week's sessions placed by the
/// core, each course's attendance with how many classes can still be missed,
/// marks with what the rest needs, and the day kept light. Every sentence is
/// the core's; this sheet draws and records taps.
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/brain.dart';
import '../core/life.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'quarterly.dart';

/// Opens Timetable.
void showLife(BuildContext context) {
  showSheet(context, (BuildContext c) => const LifeSheet());
}

/// Asks what is in the way of a task that keeps moving.
void showWhatsInTheWay(BuildContext context, AskLine ask) {
  showSheet(context, (BuildContext c) => _InTheWay(ask: ask));
}

/// Records one of ADR-0145's ops and says so.
void lifeTap(
  BuildContext context,
  String kind,
  Map<String, Object?> fields, {
  String? said,
}) {
  CoreHost.actOn(context).act((Brain brain) => brain.lifeOp(kind, fields));
  Feel.captured();
  if (said != null) ShellScope.of(context).say?.call(said);
}

class LifeSheet extends StatelessWidget {
  const LifeSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final LifeView life = CoreHost.of(context).life;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading('Timetable'),
        _Exercise(week: life.exercise),
        const SizedBox(height: 28),
        _Courses(courses: life.courses, sgpa: life.sgpa),
        const SizedBox(height: 28),
        _LightDay(day: life.lightDay),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Small parts

/// A choice that is either on or off: a word in a pill.
class Choice extends StatelessWidget {
  const Choice({
    super.key,
    required this.label,
    required this.on,
    required this.onTap,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        builder: (BuildContext context, bool down, Duration follow) => Pressed(
          down: down,
          follow: follow,
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: on ? p.accent : p.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: on ? p.accent : p.rule, width: M.hair),
            ),
            child: Text(
              label,
              style: weighted(
                Typo.label,
                600,
              ).copyWith(color: on ? p.onAccent : p.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// A button that does one thing: filled for the main action, outlined
/// otherwise. Always at least 44 points tall.
class Act extends StatelessWidget {
  const Act({
    super.key,
    required this.label,
    required this.onTap,
    this.main = false,
    this.soft = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool main;

  /// The yes of a card that is not the screen's one action (ADR-0178): the
  /// accent's word on a wash of it, so it reads as the answer without being
  /// a second filled button.
  final bool soft;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        builder: (BuildContext context, bool down, Duration follow) => Pressed(
          down: down,
          follow: follow,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: main
                  ? p.accent
                  : soft
                  ? p.accent.withValues(alpha: p.isDark ? 0.22 : 0.10)
                  : p.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: main
                    ? p.accent
                    : soft
                    ? const Color(0x00000000)
                    : p.rule,
                width: M.hair,
              ),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: weighted(Typo.body, 600).copyWith(
                color: main
                    ? p.onAccent
                    : soft
                    ? (p.isDark ? p.ink : p.accent)
                    : p.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _wrap(List<Widget> children) =>
    Wrap(spacing: 8, runSpacing: 8, children: children);

String _id() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

int? _number(String text) => int.tryParse(text.trim());

// ---------------------------------------------------------------------------
// Exercise

const List<(String, String)> _kinds = <(String, String)>[
  ('gym', 'Gym'),
  ('run', 'Run'),
  ('sport', 'Sport'),
  ('yoga', 'Yoga'),
  ('home', 'Home workout'),
  ('walk', 'Walk'),
];

/// The windows offered, in local minutes.
const List<(String, int, int)> _windows = <(String, int, int)>[
  ('Morning, 6–9 am', 6 * 60, 9 * 60),
  ('Evening, 5–9:30 pm', 17 * 60, 21 * 60 + 30),
  ('Any time, 6 am–10 pm', 6 * 60, 22 * 60),
];

class _Exercise extends StatefulWidget {
  const _Exercise({required this.week});

  final ExerciseWeek? week;

  @override
  State<_Exercise> createState() => _ExerciseState();
}

class _ExerciseState extends State<_Exercise> {
  bool _editing = false;
  String _kind = 'gym';
  int _perWeek = 3;
  int _minutes = 60;
  int _window = 1;
  bool _hard = true;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final ExerciseWeek? week = widget.week;
    final bool form = _editing || week == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionLabel(
          'Exercise',
          trailing: week == null
              ? null
              : '${week.done} of ${week.target} this week',
        ),
        if (week != null && !_editing) ...<Widget>[
          _WeekStrip(days: week.days),
          const SizedBox(height: 12),
          Text(
            week.said,
            style: Typo.body.copyWith(color: p.ink, height: 1.45),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: Act(
                  label: 'Done today',
                  main: true,
                  onTap: () =>
                      lifeTap(context, 'exercise_logged', <String, Object?>{
                        'minutes': week.today?.minutes ?? week.minutes,
                      }, said: 'Logged. Nice.'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Act(
                  label: 'Skip today',
                  onTap: () => lifeTap(
                    context,
                    'exercise_skipped',
                    const <String, Object?>{},
                    said: 'Skipped. Saekhi moves it; nothing is owed.',
                  ),
                ),
              ),
            ],
          ),
          if (week.today?.walkInstead == true) ...<Widget>[
            const SizedBox(height: 10),
            Act(
              label: 'I walked instead',
              onTap: () => lifeTap(
                context,
                'exercise_logged',
                const <String, Object?>{'minutes': 20},
                said: 'A walk counts.',
              ),
            ),
          ],
          const SizedBox(height: 10),
          Pressable(
            onTap: () => setState(() => _editing = true),
            builder: (BuildContext context, bool down, Duration follow) =>
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Change the plan',
                    style: weighted(Typo.label, 600).copyWith(color: p.accent),
                  ),
                ),
          ),
        ],
        if (form) ...<Widget>[
          if (week == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Say how often you want to move. Saekhi places the sessions '
                'in your week, and moves a missed one to the next day that '
                'fits. A weekly target, never a streak.',
                style: Typo.sub.copyWith(color: p.inkSoft, height: 1.45),
              ),
            ),
          _wrap(<Widget>[
            for (final (String wire, String word) in _kinds)
              Choice(
                label: word,
                on: _kind == wire,
                onTap: () => setState(() {
                  _kind = wire;
                  _hard = wire == 'gym' || wire == 'run' || wire == 'sport';
                }),
              ),
          ]),
          const SizedBox(height: 14),
          Text('Sessions a week', style: Typo.sub.copyWith(color: p.inkSoft)),
          const SizedBox(height: 8),
          _wrap(<Widget>[
            for (int n = 1; n <= 6; n++)
              Choice(
                label: '$n',
                on: _perWeek == n,
                onTap: () => setState(() => _perWeek = n),
              ),
          ]),
          const SizedBox(height: 14),
          Text('Minutes each', style: Typo.sub.copyWith(color: p.inkSoft)),
          const SizedBox(height: 8),
          _wrap(<Widget>[
            for (final int m in <int>[20, 30, 45, 60, 90])
              Choice(
                label: '$m',
                on: _minutes == m,
                onTap: () => setState(() => _minutes = m),
              ),
          ]),
          const SizedBox(height: 14),
          Text('When', style: Typo.sub.copyWith(color: p.inkSoft)),
          const SizedBox(height: 8),
          _wrap(<Widget>[
            for (int i = 0; i < _windows.length; i++)
              Choice(
                label: _windows[i].$1,
                on: _window == i,
                onTap: () => setState(() => _window = i),
              ),
          ]),
          const SizedBox(height: 14),
          _wrap(<Widget>[
            Choice(
              label: _hard
                  ? 'Hard: strength or intense'
                  : 'Easy: light or moderate',
              on: _hard,
              onTap: () => setState(() => _hard = !_hard),
            ),
          ]),
          const SizedBox(height: 6),
          Text(
            'Hard sessions keep a rest day between them and end an hour '
            'before sleep.',
            style: Typo.sub.copyWith(color: p.inkFaint),
          ),
          const SizedBox(height: 14),
          Act(
            label: 'Save the plan',
            main: true,
            onTap: () {
              lifeTap(
                context,
                'exercise_plan',
                <String, Object?>{
                  'kind': _kind,
                  'per_week': _perWeek,
                  'minutes': _minutes,
                  'from': _windows[_window].$2,
                  'until': _windows[_window].$3,
                  'hard': _hard,
                },
                said: 'Plan saved. Your sessions are placed.',
              );
              setState(() => _editing = false);
            },
          ),
          if (week != null) ...<Widget>[
            const SizedBox(height: 10),
            Act(
              label: 'Stop the plan',
              onTap: () {
                lifeTap(context, 'exercise_plan', <String, Object?>{
                  'kind': _kind,
                  'per_week': 0,
                  'minutes': _minutes,
                  'from': _windows[_window].$2,
                  'until': _windows[_window].$3,
                  'hard': _hard,
                }, said: 'Plan stopped.');
                setState(() => _editing = false);
              },
            ),
          ],
        ],
      ],
    );
  }
}

/// Monday to Sunday, each day a small well: done, planned, skipped or rest.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.days});

  final List<ExerciseDay> days;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Row(
      children: <Widget>[
        for (final ExerciseDay d in days) ...<Widget>[
          Expanded(
            child: Semantics(
              label:
                  '${d.day}: ${d.state}${d.start == null ? '' : ' at ${d.start}'}',
              excludeSemantics: true,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: switch (d.state) {
                    'done' => p.accent,
                    'planned' => p.surface,
                    _ => p.surfaceSunk,
                  },
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: d.today
                        ? p.ink
                        : (d.state == 'planned' ? p.accent : p.rule),
                    width: d.today ? 1.6 : M.hair,
                  ),
                ),
                child: Column(
                  children: <Widget>[
                    Text(
                      d.day,
                      style: weighted(Typo.caption, 600).copyWith(
                        color: d.state == 'done' ? p.onAccent : p.inkSoft,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      switch (d.state) {
                        'done' => '✓',
                        'planned' => '●',
                        'skipped' => '–',
                        _ => ' ',
                      },
                      style: weighted(Typo.label, 700).copyWith(
                        color: d.state == 'done' ? p.onAccent : p.accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (d != days.last) const SizedBox(width: 4),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Courses

class _Courses extends StatefulWidget {
  const _Courses({required this.courses, required this.sgpa});

  final List<CourseLine> courses;
  final String? sgpa;

  @override
  State<_Courses> createState() => _CoursesState();
}

class _CoursesState extends State<_Courses> {
  bool _adding = false;
  String? _marking;
  String? _editing;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionLabel(
          'Every week',
          trailing: widget.sgpa == null ? null : 'SGPA ${widget.sgpa}',
        ),
        if (widget.courses.isEmpty && !_adding)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'Add what happens every week - classes, shifts, coaching, '
              'practice - and your days are planned around it. For a class, '
              'one tap after it keeps your attendance, and Saekhi tells you '
              'how many you can still miss and what the finals need.',
              style: Typo.sub.copyWith(color: p.inkSoft, height: 1.45),
            ),
          ),
        // The fastest way in (ADR-0146): a photo, a file, a link or a chat.
        Act(
          label: widget.courses.isEmpty
              ? 'Bring in your next three months'
              : 'Bring in more: timetable, calendar, chat',
          main: widget.courses.isEmpty,
          onTap: () => showQuarterly(context),
        ),
        const SizedBox(height: 12),
        for (final CourseLine c in widget.courses) ...<Widget>[
          _CourseCard(
            course: c,
            onMark: () =>
                setState(() => _marking = _marking == c.id ? null : c.id),
            onEdit: () =>
                setState(() => _editing = _editing == c.id ? null : c.id),
          ),
          if (_marking == c.id)
            _MarkForm(course: c, onDone: () => setState(() => _marking = null)),
          if (_editing == c.id)
            _CourseForm(
              course: c,
              onDone: () => setState(() => _editing = null),
            ),
          const SizedBox(height: 12),
        ],
        if (_adding)
          _CourseForm(onDone: () => setState(() => _adding = false))
        else
          Act(
            label: 'Add a class or weekly thing',
            onTap: () => setState(() => _adding = true),
          ),
      ],
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.course,
    required this.onMark,
    required this.onEdit,
  });

  final CourseLine course;
  final VoidCallback onMark;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final CourseLine c = course;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: c.atRisk ? p.cooling : p.rule,
          width: c.atRisk ? 1.4 : M.hair,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  c.name,
                  style: weighted(Typo.row, 600).copyWith(color: p.ink),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (c.percent != null)
                Text(
                  '${c.percent}%',
                  style: weighted(
                    Typo.numeral,
                    700,
                  ).copyWith(color: c.atRisk ? p.cooling : p.ink),
                ),
            ],
          ),
          if (c.slots.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              c.slots.map((ClassSlot s) => s.said).join('  ·  '),
              style: Typo.sub.copyWith(color: p.inkSoft, height: 1.4),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            c.attendance,
            style: Typo.sub.copyWith(
              color: c.atRisk ? p.ink : p.inkSoft,
              height: 1.4,
            ),
          ),
          if (c.marks != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              c.marks!,
              style: Typo.sub.copyWith(color: p.inkSoft, height: 1.4),
            ),
          ],
          const SizedBox(height: 12),
          if (c.isClass) ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Act(
                    label: 'Attended',
                    main: true,
                    onTap: () => lifeTap(
                      context,
                      'class_marked',
                      <String, Object?>{'course': c.id, 'attended': true},
                      said: '${c.name}: attended.',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Act(
                    label: 'Missed',
                    onTap: () => lifeTap(
                      context,
                      'class_marked',
                      <String, Object?>{'course': c.id, 'attended': false},
                      said: '${c.name}: missed.',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: <Widget>[
              if (c.isClass) ...<Widget>[
                Expanded(
                  child: Act(label: 'Add a mark', onTap: onMark),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Act(label: 'Edit', onTap: onEdit),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CourseForm extends StatefulWidget {
  const _CourseForm({this.course, required this.onDone});

  final CourseLine? course;
  final VoidCallback onDone;

  @override
  State<_CourseForm> createState() => _CourseFormState();
}

class _CourseFormState extends State<_CourseForm> {
  late final TextEditingController _name = TextEditingController(
    text: widget.course?.name ?? '',
  );
  late int _credits = widget.course?.credits ?? 3;
  late int _min = widget.course?.minAttendance ?? 75;
  late int? _target = widget.course?.target;
  late int? _points = widget.course?.points;

  /// A class, whose attendance is kept, or something else done every week
  /// (ADR-0146): a shift, a standup, coaching, practice.
  late bool _class = widget.course?.isClass ?? true;

  /// When its classes are (ADR-0146). Kept through an edit: a course is
  /// written whole, and leaving these out would clear its timetable.
  late final List<ClassSlot> _slots = <ClassSlot>[...?widget.course?.slots];
  final TextEditingController _when = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _when.dispose();
    super.dispose();
  }

  /// Reads what the reader typed - `Mon Wed 9-10` - through the core's
  /// timetable reader, and adds the classes it found.
  void _addTimes() {
    final String typed = _when.text.trim();
    if (typed.isEmpty) return;
    final String name = _name.text.trim().isEmpty ? 'Class' : _name.text.trim();
    final String? answer = CoreHost.actOn(
      context,
    ).query((Brain brain) => brain.quarterly('$typed $name', DateTime.now()));
    final QuarterDraft draft = QuarterDraft.parse(answer ?? '');
    final List<ClassSlot> found = draft.weekly.isEmpty
        ? const <ClassSlot>[]
        : draft.weekly.first.slots;
    if (found.isEmpty) {
      ShellScope.of(context).say?.call('Try it as: Mon Wed 9:00-10:00');
      return;
    }
    setState(() {
      for (final ClassSlot s in found) {
        if (!_slots.any(
          (ClassSlot o) => o.day == s.day && o.start == s.start,
        )) {
          _slots.add(s);
        }
      }
      _when.clear();
    });
  }

  List<Object?> get _slotsJson => <Object?>[
    for (final ClassSlot s in _slots) s.toJson(),
  ];

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final CourseLine? editing = widget.course;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _wrap(<Widget>[
            Choice(
              label: 'A class',
              on: _class,
              onTap: () => setState(() => _class = true),
            ),
            Choice(
              label: 'Something every week',
              on: !_class,
              onTap: () => setState(() => _class = false),
            ),
          ]),
          const SizedBox(height: 12),
          Writing(
            controller: _name,
            hint: _class
                ? 'Course name, e.g. Physics'
                : 'What it is, e.g. Team standup',
          ),
          if (_class) ...<Widget>[
            const SizedBox(height: 12),
            Text('Credits', style: Typo.sub.copyWith(color: p.inkSoft)),
            const SizedBox(height: 8),
            _wrap(<Widget>[
              for (final int n in <int>[1, 2, 3, 4, 5, 6])
                Choice(
                  label: '$n',
                  on: _credits == n,
                  onTap: () => setState(() => _credits = n),
                ),
            ]),
            const SizedBox(height: 12),
            Text(
              'Attendance needed',
              style: Typo.sub.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 8),
            _wrap(<Widget>[
              for (final int n in <int>[0, 65, 75, 80, 85])
                Choice(
                  label: n == 0 ? 'No rule' : '$n%',
                  on: _min == n,
                  onTap: () => setState(() => _min = n),
                ),
            ]),
            const SizedBox(height: 12),
            Text(
              'Final percent you aim for',
              style: Typo.sub.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 8),
            _wrap(<Widget>[
              Choice(
                label: 'None',
                on: _target == null,
                onTap: () => setState(() => _target = null),
              ),
              for (final int n in <int>[50, 60, 70, 80, 90])
                Choice(
                  label: '$n%',
                  on: _target == n,
                  onTap: () => setState(() => _target = n),
                ),
            ]),
          ],
          const SizedBox(height: 12),
          Text(
            _class ? 'When are its classes?' : 'When is it, each week?',
            style: Typo.sub.copyWith(color: p.inkSoft),
          ),
          const SizedBox(height: 8),
          if (_slots.isNotEmpty) ...<Widget>[
            _wrap(<Widget>[
              for (final ClassSlot s in _slots)
                Choice(
                  label:
                      '${s.said.isEmpty ? '${s.day} ${s.start ~/ 60}:${(s.start % 60).toString().padLeft(2, '0')}' : s.said}  ×',
                  on: true,
                  onTap: () => setState(() => _slots.remove(s)),
                ),
            ]),
            const SizedBox(height: 8),
          ],
          Row(
            children: <Widget>[
              Expanded(
                child: Writing(
                  controller: _when,
                  hint: 'Mon Wed 9:00-10:00',
                  capitalization: TextCapitalization.none,
                  onSubmitted: (_) => _addTimes(),
                ),
              ),
              const SizedBox(width: 8),
              Act(label: 'Add', onTap: _addTimes),
            ],
          ),
          if (editing != null && _class) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              'Grade point, once you have it',
              style: Typo.sub.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 8),
            _wrap(<Widget>[
              Choice(
                label: 'Not yet',
                on: _points == null,
                onTap: () => setState(() => _points = null),
              ),
              for (int n = 4; n <= 10; n++)
                Choice(
                  label: '$n',
                  on: _points == n,
                  onTap: () => setState(() => _points = n),
                ),
            ]),
          ],
          const SizedBox(height: 14),
          Act(
            label: editing == null
                ? (_class ? 'Add the class' : 'Add it')
                : 'Save',
            main: true,
            onTap: () {
              final String name = _name.text.trim();
              if (name.isEmpty) {
                ShellScope.of(context).say?.call('Give it a name first.');
                return;
              }
              lifeTap(
                context,
                'course',
                <String, Object?>{
                  'course': editing?.id ?? 'c${_id()}',
                  'name': name,
                  'credits': _class ? _credits : 0,
                  'min_attendance': _class ? _min : 0,
                  'target': _class ? _target : null,
                  'points': _class ? _points : null,
                  'dropped': false,
                  'slots': _slotsJson,
                  'kind': _class ? 'class' : 'weekly',
                },
                said: editing == null ? '$name added.' : '$name saved.',
              );
              widget.onDone();
            },
          ),
          if (editing != null) ...<Widget>[
            const SizedBox(height: 8),
            Act(
              label: _class ? 'Remove the class' : 'Remove it',
              onTap: () {
                lifeTap(
                  context,
                  'course',
                  <String, Object?>{
                    'course': editing.id,
                    'name': editing.name,
                    'credits': editing.credits,
                    'min_attendance': editing.minAttendance,
                    'target': editing.target,
                    'points': editing.points,
                    'dropped': true,
                    'slots': _slotsJson,
                    'kind': editing.kind,
                  },
                  said: '${editing.name} removed. Its record stays.',
                );
                widget.onDone();
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _MarkForm extends StatefulWidget {
  const _MarkForm({required this.course, required this.onDone});

  final CourseLine course;
  final VoidCallback onDone;

  @override
  State<_MarkForm> createState() => _MarkFormState();
}

class _MarkFormState extends State<_MarkForm> {
  final TextEditingController _label = TextEditingController();
  final TextEditingController _got = TextEditingController();
  final TextEditingController _outOf = TextEditingController();
  int _weight = 20;

  @override
  void dispose() {
    _label.dispose();
    _got.dispose();
    _outOf.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Writing(controller: _label, hint: 'What it was, e.g. Mid-sem'),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: Writing(
                  controller: _got,
                  hint: 'Got, e.g. 21',
                  capitalization: TextCapitalization.none,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Writing(
                  controller: _outOf,
                  hint: 'Out of, e.g. 30',
                  capitalization: TextCapitalization.none,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Its weight in the final percent',
            style: Typo.sub.copyWith(color: p.inkSoft),
          ),
          const SizedBox(height: 8),
          _wrap(<Widget>[
            for (final int n in <int>[5, 10, 20, 25, 30, 40, 50])
              Choice(
                label: '$n%',
                on: _weight == n,
                onTap: () => setState(() => _weight = n),
              ),
          ]),
          const SizedBox(height: 12),
          Act(
            label: 'Save the mark',
            main: true,
            onTap: () {
              final int? got = _number(_got.text);
              final int? outOf = _number(_outOf.text);
              if (got == null || outOf == null || outOf <= 0) {
                ShellScope.of(
                  context,
                ).say?.call('Type the mark as two numbers.');
                return;
              }
              lifeTap(context, 'mark', <String, Object?>{
                'course': widget.course.id,
                'label': _label.text.trim().isEmpty
                    ? 'A mark'
                    : _label.text.trim(),
                'got': got,
                'out_of': outOf,
                'weight': _weight,
              }, said: 'Mark saved.');
              widget.onDone();
            },
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// The light day

const List<(String, String)> _weekdays = <(String, String)>[
  ('mon', 'Mon'),
  ('tue', 'Tue'),
  ('wed', 'Wed'),
  ('thu', 'Thu'),
  ('fri', 'Fri'),
  ('sat', 'Sat'),
  ('sun', 'Sun'),
];

class _LightDay extends StatelessWidget {
  const _LightDay({required this.day});

  final String? day;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SectionLabel('A light day each week'),
        Text(
          'Half the usual and nothing new, so the week has room to breathe.',
          style: Typo.sub.copyWith(color: p.inkSoft, height: 1.45),
        ),
        const SizedBox(height: 10),
        _wrap(<Widget>[
          Choice(
            label: 'None',
            on: day == null,
            onTap: () => lifeTap(
              context,
              'light_day',
              const <String, Object?>{},
              said: 'No light day.',
            ),
          ),
          for (final (String wire, String word) in _weekdays)
            Choice(
              label: word,
              on: day == wire,
              onTap: () => lifeTap(context, 'light_day', <String, Object?>{
                'day': wire,
              }, said: '$word is your light day.'),
            ),
        ]),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// What's in the way?

class _InTheWay extends StatelessWidget {
  const _InTheWay({required this.ask});

  final AskLine ask;

  static const List<(String, String)> answers = <(String, String)>[
    ('too_big', 'It feels too big'),
    ('too_tired', "I'm too tired"),
    ('no_start', "I don't know where to start"),
    ('other', 'Something else'),
  ];

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading("What's in the way?"),
        Text(
          '“${ask.title}” has moved ${ask.laters} times. No judgement: '
          'the fix depends on why.',
          style: Typo.body.copyWith(color: p.ink, height: 1.5),
        ),
        const SizedBox(height: 16),
        for (final (String wire, String word) in answers) ...<Widget>[
          Act(
            label: word,
            onTap: () {
              lifeTap(context, 'obstacle', <String, Object?>{
                'task': ask.task,
                'obstacle': wire,
              }, said: 'Got it. The plan changes to fit.');
              ShellScope.of(context).dismissTop();
            },
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

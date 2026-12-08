/// Day one: a few questions, and then everything (ADR-0156, ADR-0185).
///
/// The one sentence: **what fills your days, and what is your week like?**
///
/// The owner, 9 Nov 2026: *"Ask them all certain questions what they are
/// studying what they'd like to study when they'd like to gym do they sleep
/// around a fixed time most of time or not if user skips questions other than
/// users goals then detect users schedule"*. So the first launch asks four
/// things, one to a page, and every answer is written the moment it is given
/// - an op the core already knows, nothing held on the screen to be lost:
///
/// 1. **What fills your days?** Studying, working, both, or something else
///    (`DaysSaid`, ADR-0185). The owner, 16 Nov 2026: *"let's not only keep
///    this for students let's build it for managers working in any
///    industry"*.
/// 2. **What are you studying?** Only when study fills some of them: college
///    courses (`CourseSet`), an exam or a roadmap (`ExamChosen`, through the
///    roadmaps sheet), or something of their own (`ConceptDeclared`).
/// 3. **What would you like to learn?** - or, for someone who does not
///    study, *anything you want to get better at?* A skill to practise
///    (`SkillSet`), a roadmap, or a topic of their own.
/// 4. **When do you go to the gym?** Days a week and a part of the day
///    (`ExercisePlanSet`).
/// 5. **Do you sleep around the same time?** Bed and waking (`SleepSet`), or
///    "not really", which asks the core to work it out from the nights.
///
/// **Only the first answer is required** - one tap, and "Something else" is
/// always there, so nobody is turned away (the core's `started`). Until
/// ADR-0185 a goal was required, and a working person with nothing to study
/// could not get in. Everything else can be skipped, and a skipped schedule
/// is offered to be learned from the phone (Health Connect's sleep, the
/// calendar's busy times), each behind its own consent as ever (rule 4).
///
/// Calm on purpose: one question, a few words under it, the choices as type
/// on the ground, one button at the foot.
library;

import 'dart:async' show unawaited;

import 'package:flutter/services.dart' show TextCapitalization, TextInputAction;
import 'package:flutter/widgets.dart';

import '../core/answers.dart' show Days;
import '../core/brain.dart';
import '../core/calendar.dart' show askToReadCalendar, calendarReadable;
import '../core/rest.dart';
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import '../sheets/life.dart' show Choice;
import '../sheets/roadmaps.dart';

/// The questions, and the offer that follows a skipped schedule.
enum BeginStep { days, studying, learning, gym, sleep, rhythm }

/// Writes one life op (`days`, `course`, `skill`, `exercise_plan`, `sleep`).
typedef LifeWrite = void Function(String kind, Map<String, Object?> fields);

/// The first launch.
class Begin extends StatefulWidget {
  const Begin({
    super.key,
    required this.view,
    required this.arrive,
    this.write,
    this.declare,
    this.openRoadmaps,
    this.learnSchedule,
  });

  /// Everything the core says, re-read after every answer.
  final CoreView view;

  /// Told `true` when the first answer is written - so the shell keeps this
  /// screen up while the questions go on - and `false` when they are done.
  final ValueChanged<bool> arrive;

  /// Writes a life op; the core by default. A test passes its own.
  final LifeWrite? write;

  /// Names a topic of the reader's own; the core by default.
  final ValueChanged<String>? declare;

  /// Opens the roadmaps to follow; the roadmaps sheet by default.
  final VoidCallback? openRoadmaps;

  /// Asks the phone for sleep and calendar busy times; the real grants by
  /// default.
  final Future<void> Function()? learnSchedule;

  @override
  State<Begin> createState() => _BeginState();
}

/// What the reader picked to add on the first two pages.
enum _Kind { courses, roadmap, own, skill }

class _BeginState extends State<Begin> {
  BeginStep _step = BeginStep.days;
  _Kind? _adding;

  /// What fills the reader's days, as tapped here: the core's answer arrives
  /// a moment later in the view, and a test has no core.
  String? _days;
  final TextEditingController _words = TextEditingController();

  // The gym page.
  int _gymDays = 0;
  String _gymWhen = 'evening';

  // The sleep page.
  bool? _fixed;
  int _bed = 23 * 60;
  int _wake = 7 * 60;

  /// Whether the schedule was left for the phone to work out.
  bool _scheduleSkipped = false;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  void _write(String kind, Map<String, Object?> fields) {
    widget.arrive(true);
    final LifeWrite? given = widget.write;
    if (given != null) {
      given(kind, fields);
      return;
    }
    CoreHost.maybeActOn(
      context,
    )?.act((Brain brain) => brain.lifeOp(kind, fields));
  }

  void _declare(String title) {
    widget.arrive(true);
    final ValueChanged<String>? given = widget.declare;
    if (given != null) {
      given(title);
      return;
    }
    CoreHost.maybeActOn(
      context,
    )?.act((Brain brain) => brain.declareConcept(title, DateTime.now()));
  }

  void _roadmaps() {
    widget.arrive(true);
    final VoidCallback? given = widget.openRoadmaps;
    if (given != null) {
      given();
      return;
    }
    showRoadmaps(context, widget.view, closeOnPick: true, rise: true);
  }

  String get _stamp => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  /// Adds what was typed, as the kind chosen: several course names at once,
  /// split on commas or lines.
  void _add() {
    final String text = _words.text.trim();
    if (text.isEmpty) return;
    final List<String> names = text
        .split(RegExp(r'[,\n]'))
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty)
        .toList();
    switch (_adding) {
      case _Kind.courses:
        for (int i = 0; i < names.length; i++) {
          _write('course', <String, Object?>{
            'course': 'c$_stamp$i',
            'name': names[i],
            'credits': 3,
            'min_attendance': 75,
            'dropped': false,
          });
        }
      case _Kind.skill:
        for (int i = 0; i < names.length; i++) {
          _write('skill', <String, Object?>{
            'skill': 's$_stamp$i',
            'name': names[i],
            'target_hours': 0,
            'per_week': 3,
            'minutes': 30,
            'dropped': false,
          });
        }
      case _Kind.own:
        names.forEach(_declare);
      case _Kind.roadmap || null:
        return;
    }
    setState(() => _words.clear());
  }

  void _pick(_Kind kind) {
    if (kind == _Kind.roadmap) {
      setState(() => _adding = null);
      _roadmaps();
      return;
    }
    setState(() => _adding = _adding == kind ? null : kind);
  }

  /// What fills the days: tapped here, else what the core holds.
  String? get _daysSaid => _days ?? widget.view.start.days;

  /// Whether the studying page is asked: study fills some of the days, or
  /// nothing was said.
  bool get _studies => _daysSaid != Days.working && _daysSaid != Days.other;

  /// The questions this reader is asked, in order: the studying page only
  /// when they study.
  List<BeginStep> get _asked => <BeginStep>[
    BeginStep.days,
    if (_studies) BeginStep.studying,
    BeginStep.learning,
    BeginStep.gym,
    BeginStep.sleep,
  ];

  void _pickDays(String days) {
    setState(() => _days = days);
    _write('days', <String, Object?>{'days': days});
  }

  void _next() {
    setState(() {
      _adding = null;
      _words.clear();
      _step = switch (_step) {
        BeginStep.days => _studies ? BeginStep.studying : BeginStep.learning,
        BeginStep.studying => BeginStep.learning,
        BeginStep.learning => BeginStep.gym,
        BeginStep.gym => BeginStep.sleep,
        BeginStep.sleep => BeginStep.rhythm,
        BeginStep.rhythm => BeginStep.rhythm,
      };
    });
    // Nothing was left for the phone to work out: day one is done.
    if (_step == BeginStep.rhythm && !_scheduleSkipped) widget.arrive(false);
  }

  void _back() => setState(() {
    _adding = null;
    _step = switch (_step) {
      BeginStep.days || BeginStep.studying => BeginStep.days,
      BeginStep.learning => _studies ? BeginStep.studying : BeginStep.days,
      BeginStep.gym => BeginStep.learning,
      BeginStep.sleep => BeginStep.gym,
      BeginStep.rhythm => BeginStep.sleep,
    };
  });

  void _keepGym() {
    if (_gymDays > 0) {
      final (int from, int until) = switch (_gymWhen) {
        'morning' => (6 * 60, 10 * 60),
        'afternoon' => (12 * 60, 16 * 60),
        _ => (17 * 60, 21 * 60),
      };
      _write('exercise_plan', <String, Object?>{
        'kind': 'gym',
        'per_week': _gymDays,
        'minutes': 60,
        'from': from,
        'until': until,
        'hard': true,
      });
    } else {
      _scheduleSkipped = true;
    }
    _next();
  }

  void _keepSleep() {
    final bool? fixed = _fixed;
    if (fixed == null) {
      _scheduleSkipped = true;
    } else {
      _write('sleep', <String, Object?>{
        'fixed': fixed,
        'bed': _bed % (24 * 60),
        'wake': _wake,
      });
      if (!fixed) _scheduleSkipped = true;
    }
    _next();
  }

  Future<void> _learn() async {
    final Future<void> Function()? given = widget.learnSchedule;
    if (given != null) {
      await given();
    } else {
      // Each behind its own grant, as in Settings: the op first, then the
      // phone's own prompt (rule 4).
      final CoreHostState? core = CoreHost.maybeActOn(context);
      core?.act((Brain brain) => brain.allowSignal('calendar', true));
      if (!await calendarReadable()) await askToReadCalendar();
      // The nights, for the sleeping hours: the reader's yes first
      // (ADR-0174), then Health Connect's prompt.
      core?.act((Brain brain) => brain.allowSignal('sleep', true));
      final Rest rest = Rest();
      await rest.look();
      if (rest.store == HealthStore.available && !rest.allowed) {
        await rest.ask();
      }
      rest.dispose();
      if (core != null) unawaited(core.sense());
    }
    widget.arrive(false);
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double top = MediaQuery.paddingOf(context).top;
    final double bottom = MediaQuery.paddingOf(context).bottom;
    final List<BeginStep> asked = _asked;
    final int number = asked.indexOf(_step) + 1;
    final bool studies = _studies;

    final (String question, String note) = switch (_step) {
      BeginStep.days => (
        'What fills your days?',
        'Saekhi plans around it and speaks of your day in its words. '
            'Change it later in Settings.',
      ),
      BeginStep.studying => (
        'What are you studying?',
        'Your courses, an exam you are preparing for, or something of your '
            'own. Add as many as you like.',
      ),
      BeginStep.learning when studies => (
        'What would you like to learn?',
        'A skill to practise, a roadmap to follow, or a topic of your own.',
      ),
      BeginStep.learning => (
        'Anything you want to get better at?',
        'A skill to practise, a roadmap to follow, or a topic of your own. '
            'Skip it and add one later.',
      ),
      BeginStep.gym => (
        'When do you go to the gym?',
        'Saekhi places your sessions around everything else, and moves a '
            'missed one.',
      ),
      BeginStep.sleep => (
        'Do you sleep around the same time most nights?',
        'Nothing is planned or rings while you sleep.',
      ),
      BeginStep.rhythm => (
        'Let your phone fill in the rest?',
        'Saekhi can learn when you usually sleep from Health Connect, and '
            'when you are busy from your calendar - only when each event '
            'starts and ends. Each can be turned off in Settings.',
      ),
    };

    final (String primary, VoidCallback? onPrimary) = switch (_step) {
      BeginStep.days => ('Continue', _daysSaid == null ? null : _next),
      BeginStep.studying => ('Continue', _next),
      BeginStep.learning => ('Continue', _next),
      BeginStep.gym => ('Continue', _keepGym),
      BeginStep.sleep => ('Continue', _keepSleep),
      BeginStep.rhythm => ('Learn it from my phone', () => unawaited(_learn())),
    };

    // No ground of its own since ADR-0159: day one stands on the shell's
    // paper ground (the moving light that was there went in M5).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            child: Measured(
              child: Padding(
                padding: EdgeInsets.fromLTRB(M.margin, top + 20, M.margin, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        if (_step != BeginStep.days)
                          _Quiet(label: 'Back', onTap: _back)
                        else
                          Text(
                            'Saekhi',
                            style: weighted(
                              Typo.label,
                              600,
                            ).copyWith(color: p.ink),
                          ),
                        const Spacer(),
                        Text(
                          _step == BeginStep.rhythm
                              ? ''
                              : '$number of ${asked.length}',
                          style: Typo.caption.copyWith(color: p.inkSoft),
                        ),
                      ],
                    ),
                    const SizedBox(height: 40),
                    Semantics(
                      header: true,
                      child: Text(
                        question,
                        style: Typo.hero(context).copyWith(color: p.ink),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(note, style: Typo.body.copyWith(color: p.inkSoft)),
                    const SizedBox(height: 28),
                    ..._body(context, p),
                  ],
                ),
              ),
            ),
          ),
        ),
        Measured(
          child: Padding(
            padding: EdgeInsets.fromLTRB(M.margin, 8, M.margin, bottom + 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (onPrimary != null)
                  Capsule(label: primary, onTap: onPrimary)
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Pick the one closest - "Something else" is fine.',
                      textAlign: TextAlign.center,
                      style: Typo.sub.copyWith(color: p.inkSoft),
                    ),
                  ),
                if (_step != BeginStep.days)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Center(
                      child: _Quiet(label: _skipWord, onTap: _skip),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String get _skipWord =>
      _step == BeginStep.rhythm ? 'Not now' : 'Skip this question';

  void _skip() {
    switch (_step) {
      case BeginStep.gym:
        _gymDays = 0;
        _scheduleSkipped = true;
        _next();
      case BeginStep.sleep:
        _fixed = null;
        _scheduleSkipped = true;
        _next();
      case BeginStep.rhythm:
        widget.arrive(false);
      case BeginStep.studying || BeginStep.learning:
        _next();
      case BeginStep.days:
        // Never offered: the one required answer.
        return;
    }
  }

  List<Widget> _body(BuildContext context, Palette p) {
    switch (_step) {
      case BeginStep.days:
        return <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final (String days, String label)
                  in const <(String, String)>[
                    (Days.studying, 'Studying'),
                    (Days.working, 'Working'),
                    (Days.both, 'Both'),
                    (Days.other, 'Something else'),
                  ])
                Choice(
                  label: label,
                  on: _daysSaid == days,
                  onTap: () => _pickDays(days),
                ),
            ],
          ),
        ];
      case BeginStep.studying:
      case BeginStep.learning:
        final bool studying = _step == BeginStep.studying;
        final List<(_Kind, String)> kinds = studying
            ? const <(_Kind, String)>[
                (_Kind.courses, 'College courses'),
                (_Kind.roadmap, 'An exam or roadmap'),
                (_Kind.own, 'Something else'),
              ]
            : const <(_Kind, String)>[
                (_Kind.skill, 'A skill'),
                (_Kind.roadmap, 'A roadmap'),
                (_Kind.own, 'A topic of my own'),
              ];
        return <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final (_Kind kind, String label) in kinds)
                Choice(
                  label: label,
                  on: _adding == kind,
                  onTap: () => _pick(kind),
                ),
            ],
          ),
          if (_adding != null) ...<Widget>[
            const SizedBox(height: 18),
            Writing(
              controller: _words,
              hint: switch (_adding!) {
                _Kind.courses => 'Course names, with commas between',
                _Kind.skill => 'Guitar, coding, public speaking',
                _ => 'What it is called',
              },
              action: TextInputAction.done,
              capitalization: TextCapitalization.words,
              autofocus: true,
              onSubmitted: (_) => _add(),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: _Quiet(label: 'Add', onTap: _add, strong: true),
            ),
          ],
          const SizedBox(height: 24),
          _Added(view: widget.view),
        ];
      case BeginStep.gym:
        return <Widget>[
          _Label('Days a week'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final int d in <int>[0, 2, 3, 4, 5, 6])
                Choice(
                  label: d == 0 ? "I don't go" : '$d',
                  on: _gymDays == d,
                  onTap: () => setState(() => _gymDays = d),
                ),
            ],
          ),
          if (_gymDays > 0) ...<Widget>[
            const SizedBox(height: 24),
            _Label('Usually in the'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final String w in <String>[
                  'morning',
                  'afternoon',
                  'evening',
                ])
                  Choice(
                    label: w[0].toUpperCase() + w.substring(1),
                    on: _gymWhen == w,
                    onTap: () => setState(() => _gymWhen = w),
                  ),
              ],
            ),
          ],
        ];
      case BeginStep.sleep:
        return <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              Choice(
                label: 'Yes',
                on: _fixed == true,
                onTap: () => setState(() => _fixed = true),
              ),
              Choice(
                label: 'Not really',
                on: _fixed == false,
                onTap: () => setState(() => _fixed = false),
              ),
            ],
          ),
          if (_fixed == true) ...<Widget>[
            const SizedBox(height: 24),
            _Label('To bed around'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final int m in <int>[
                  22 * 60,
                  23 * 60,
                  24 * 60,
                  25 * 60,
                  26 * 60,
                ])
                  Choice(
                    label: clock(m),
                    on: _bed == m,
                    onTap: () => setState(() => _bed = m),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            _Label('Up around'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final int m in <int>[
                  5 * 60,
                  6 * 60,
                  7 * 60,
                  8 * 60,
                  9 * 60,
                ])
                  Choice(
                    label: clock(m),
                    on: _wake == m,
                    onTap: () => setState(() => _wake = m),
                  ),
              ],
            ),
          ],
          if (_fixed == false) ...<Widget>[
            const SizedBox(height: 20),
            Text(
              'Then Saekhi works it out from your phone, on the next page.',
              style: Typo.sub.copyWith(color: p.inkSoft),
            ),
          ],
        ];
      case BeginStep.rhythm:
        return const <Widget>[];
    }
  }
}

/// A local minute as a clock reads it: 1500 is "01:00".
String clock(int minutes) {
  final int m = minutes % (24 * 60);
  final String h = (m ~/ 60).toString().padLeft(2, '0');
  final String mm = (m % 60).toString().padLeft(2, '0');
  return '$h:$mm';
}

/// What the first two pages have added, from the core: courses, roadmaps,
/// skills and topics, a hairline under each. Absent while there is none.
class _Added extends StatelessWidget {
  const _Added({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final List<(String, String)> rows = <(String, String)>[
      for (final String e in view.today.exams) (view.examName(e), 'Roadmap'),
      for (final c in view.life.courses) (c.name, 'Course'),
      for (final s in view.practice.skills) (s.name, 'Skill'),
      for (final t in view.yours) (t.title, 'Your topic'),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Label('Added'),
        Ledger(
          children: <Widget>[
            for (final (String name, String kind) in rows)
              AppRow(flat: true, title: name, subtitle: kind, chevron: false),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Change any of these later, in Grow.',
          style: Typo.caption.copyWith(color: p.inkSoft),
        ),
      ],
    );
  }
}

/// A small heading over a group of choices.
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: weighted(Typo.sub, 600).copyWith(color: Skin.of(context).inkSoft),
    ),
  );
}

/// A word that acts: Back, Skip, Add. At least 44 points tall.
class _Quiet extends StatelessWidget {
  const _Quiet({required this.label, required this.onTap, this.strong = false});

  final String label;
  final VoidCallback onTap;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: M.touch * drawScale(context)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: weighted(
                  Typo.body,
                  strong ? 600 : 500,
                ).copyWith(color: strong ? p.accent : p.inkSoft),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

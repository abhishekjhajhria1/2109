/// Day one, in four pages (ADR-0209).
///
/// The owner said yes to the drawing on 9 Dec 2026 - *"Yes, four pages"*,
/// *"Keep it in day one"*, *"Keep them as written"* - and this is that
/// drawing, built. Every answer is written the moment it is given, as an op
/// the core already knows, so nothing is held on the screen to be lost:
///
/// 1. **What fills your days?** Studying, working, both, or something else
///    (`DaysSaid`, ADR-0185). The one required answer: a tap, and
///    "Something else" is always there, so nobody is turned away.
/// 2. **What are you studying?** Courses (`CourseSet`) and an exam or a
///    roadmap (`ExamChosen`, through the roadmaps sheet), then *anything you
///    want to get better at?* - a skill (`SkillSet`). Someone who does not
///    study is asked only the second, with a roadmap beside it. Whatever was
///    added has a × that writes its take-back.
/// 3. **When do you sleep, and train?** Bed and waking (`SleepSet`) and the
///    gym (`ExercisePlanSet`), written on Continue. While sleep is not
///    "around the same time" the phone can learn it instead: the nights from
///    Health Connect and the busy hours from the calendar, each behind its
///    own Allow and its own consent op (rule 4).
/// 4. **Here's your Today.** The setup picked from the first answer, any of
///    the four a tap away (`TodayComposed`, written as Edit Today writes
///    it), and three lines of what Saekhi will do - the core's words, from
///    what was answered (`start::lines`).
///
/// It replaces the page-per-question day one of ADR-0156 and ADR-0185, in
/// the paper look (M7): one big sentence a page, a body that scrolls and a
/// foot that stays put, so at 200% nothing is pushed off the screen.
library;

import 'dart:async' show unawaited;

import 'package:flutter/services.dart' show TextCapitalization, TextInputAction;
import 'package:flutter/widgets.dart';

import '../core/answers.dart' show Days, SetupChoice, SkillStanding;
import '../core/brain.dart';
import '../core/calendar.dart' show askToReadCalendar, calendarReadable;
import '../core/life.dart' show CourseLine;
import '../core/rest.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/glyph.dart';
import '../design/kit.dart' show bottomRoom, drawScale;
import '../design/paper/glass.dart' show TileBand, TileFace;
import '../design/paper/kit.dart';
import '../design/paper/pict.dart' show PenMarks, PenView;
import '../design/paper/tile.dart' show PaperBlock, PaperTiles;
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../design/zone.dart' show Measured;
import '../sheets/edit_today.dart' show TodayWrite, writeToday;
import '../sheets/roadmaps.dart';

/// The four pages.
enum BeginStep { days, things, rhythm, today }

/// Writes one life op (`days`, `course`, `skill`, `exercise_plan`, `sleep`).
typedef LifeWrite = void Function(String kind, Map<String, Object?> fields);

/// The first launch.
class Begin extends StatefulWidget {
  const Begin({
    super.key,
    required this.view,
    required this.arrive,
    this.write,
    this.openRoadmaps,
    this.dropExam,
    this.allowSleep,
    this.allowCalendar,
    this.today,
    @visibleForTesting this.at,
  });

  /// Everything the core says, re-read after every answer.
  final CoreView view;

  /// Told `true` when the first answer is written - so the shell keeps this
  /// screen up while the pages go on - and `false` on *Open Today*.
  final ValueChanged<bool> arrive;

  /// Writes a life op; the core by default. A test passes its own.
  final LifeWrite? write;

  /// Opens the roadmaps to follow; the roadmaps sheet by default.
  final VoidCallback? openRoadmaps;

  /// Takes back an exam or roadmap; the core by default.
  final ValueChanged<String>? dropExam;

  /// Lets the phone read the nights: the consent op, then Health Connect's
  /// own prompt. The real grant by default.
  final Future<void> Function()? allowSleep;

  /// Lets the phone read when each event starts and ends: the consent op,
  /// then the calendar's own prompt. The real grant by default.
  final Future<void> Function()? allowCalendar;

  /// Writes the setup chosen on the last page; the core by default.
  final TodayWrite? today;

  /// The page to open on, for a test or the camera; the first by default.
  final BeginStep? at;

  @override
  State<Begin> createState() => _BeginState();
}

class _BeginState extends State<Begin> {
  late BeginStep _step = widget.at ?? BeginStep.days;

  /// What fills the reader's days, as tapped here: the core's answer arrives
  /// a moment later in the view, and a test has no core.
  String? _days;

  final TextEditingController _courses = TextEditingController();
  final TextEditingController _skills = TextEditingController();

  // The third page.
  bool? _fixed;
  int _bed = 23 * 60;
  int _wake = 7 * 60;
  int _gymDays = 0;
  String _gymWhen = 'evening';
  bool _sleepAllowed = false;
  bool _calendarAllowed = false;

  /// The setup tapped on the last page: the core's answer arrives a moment
  /// later, and a test has no core.
  String? _setup;

  @override
  void dispose() {
    _courses.dispose();
    _skills.dispose();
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

  /// What was typed in [field], split on commas or lines.
  static List<String> _names(TextEditingController field) => field.text
      .split(RegExp(r'[,\n]'))
      .map((String s) => s.trim())
      .where((String s) => s.isNotEmpty)
      .toList();

  void _addCourses() {
    final List<String> names = _names(_courses);
    if (names.isEmpty) return;
    final String stamp = _stamp;
    for (int i = 0; i < names.length; i++) {
      _write('course', <String, Object?>{
        'course': 'c$stamp$i',
        'name': names[i],
        'credits': 3,
        'min_attendance': 75,
        'dropped': false,
      });
    }
    setState(_courses.clear);
  }

  void _addSkills() {
    final List<String> names = _names(_skills);
    if (names.isEmpty) return;
    final String stamp = _stamp;
    for (int i = 0; i < names.length; i++) {
      _write('skill', <String, Object?>{
        'skill': 's$stamp$i',
        'name': names[i],
        'target_hours': 0,
        'per_week': 3,
        'minutes': 30,
        'dropped': false,
      });
    }
    setState(_skills.clear);
  }

  /// The take-backs: the same op with `dropped`, and an exam dropped.
  void _dropCourse(CourseLine c) => _write('course', <String, Object?>{
    'course': c.id,
    'name': c.name,
    'credits': c.credits,
    'min_attendance': c.minAttendance,
    'dropped': true,
  });

  void _dropSkill(SkillStanding s) => _write('skill', <String, Object?>{
    'skill': s.skill,
    'name': s.name,
    'target_hours': s.targetHours,
    'per_week': s.perWeek,
    'minutes': s.sessionMinutes,
    'dropped': true,
  });

  void _dropExam(String exam) {
    final ValueChanged<String>? given = widget.dropExam;
    if (given != null) {
      given(exam);
      return;
    }
    CoreHost.maybeActOn(
      context,
    )?.act((Brain brain) => brain.dropExam(exam, DateTime.now()));
  }

  /// What fills the days: tapped here, else what the core holds.
  String? get _daysSaid => _days ?? widget.view.start.days;

  /// Whether study fills some of the days - or nothing was said.
  bool get _studies => _daysSaid != Days.working && _daysSaid != Days.other;

  void _pickDays(String days) {
    Feel.step();
    setState(() => _days = days);
    _write('days', <String, Object?>{'days': days});
  }

  void _go(BeginStep step) => setState(() => _step = step);

  void _back() => _go(switch (_step) {
    BeginStep.days || BeginStep.things => BeginStep.days,
    BeginStep.rhythm => BeginStep.things,
    BeginStep.today => BeginStep.rhythm,
  });

  /// Continue on the second page: whatever is still in a field is added,
  /// so nothing typed is lost to a Continue.
  void _keepThings() {
    if (_studies) _addCourses();
    _addSkills();
    _go(BeginStep.rhythm);
  }

  /// Continue on the third page: the gym when it has days, sleep when it
  /// was answered. Skip writes neither.
  void _keepRhythm() {
    if (_gymDays >= 2) {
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
    }
    final bool? fixed = _fixed;
    if (fixed != null) {
      _write('sleep', <String, Object?>{
        'fixed': fixed,
        'bed': _bed % (24 * 60),
        'wake': _wake,
      });
    }
    _go(BeginStep.today);
  }

  /// The nights, for the sleeping hours: the reader's yes first
  /// (ADR-0174), then Health Connect's prompt.
  Future<void> _allowSleep() async {
    widget.arrive(true);
    final Future<void> Function()? given = widget.allowSleep;
    if (given != null) {
      await given();
    } else {
      final CoreHostState? core = CoreHost.maybeActOn(context);
      core?.act((Brain brain) => brain.allowSignal('sleep', true));
      final Rest rest = Rest();
      await rest.look();
      if (rest.store == HealthStore.available && !rest.allowed) {
        await rest.ask();
      }
      rest.dispose();
      if (core != null) unawaited(core.sense());
    }
    if (mounted) setState(() => _sleepAllowed = true);
  }

  /// The busy hours: the op first, then the phone's own prompt (rule 4).
  Future<void> _allowCalendar() async {
    widget.arrive(true);
    final Future<void> Function()? given = widget.allowCalendar;
    if (given != null) {
      await given();
    } else {
      final CoreHostState? core = CoreHost.maybeActOn(context);
      core?.act((Brain brain) => brain.allowSignal('calendar', true));
      if (!await calendarReadable()) await askToReadCalendar();
      if (core != null) unawaited(core.sense());
    }
    if (mounted) setState(() => _calendarAllowed = true);
  }

  void _choose(SetupChoice s) {
    widget.arrive(true);
    setState(() => _setup = s.key);
    writeToday(
      context,
      s.key,
      s.sections,
      s.tiles,
      felt: Feel.step,
      write: widget.today,
    );
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final double gutter = PaperSpace.gutterFor(width);

    final String sentence = switch (_step) {
      BeginStep.days => 'What fills your days?',
      BeginStep.things when _studies => 'What are you studying?',
      BeginStep.things => 'Anything you want to get better at?',
      BeginStep.rhythm => 'When do you sleep, and train?',
      BeginStep.today => "Here's your Today.",
    };
    final (String? sub, TextStyle subStyle) = switch (_step) {
      BeginStep.days => (
        'Saekhi plans around it and speaks of your day in its words. '
            'Change it later in Settings.',
        PaperType.body,
      ),
      BeginStep.today => (
        'Picked from your first answer. Choose another here, or any time '
            'in Edit Today.',
        PaperType.small,
      ),
      _ => (null, PaperType.body),
    };

    return PaperGround(
      child: SafeArea(
        bottom: false,
        child: Measured(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: SingleChildScrollView(
                  // A page starts at its top, wherever the last one was.
                  key: ValueKey<BeginStep>(_step),
                  padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _Head(
                        page: _step.index + 1,
                        onBack: _step == BeginStep.days ? null : _back,
                      ),
                      SizedBox(height: _step == BeginStep.days ? 40 : 24),
                      Semantics(
                        header: true,
                        child: Text(
                          sentence,
                          style: PaperType.say(
                            context,
                            width: width,
                          ).copyWith(color: p.ink),
                        ),
                      ),
                      if (sub != null) ...<Widget>[
                        SizedBox(height: _step == BeginStep.days ? 16 : 12),
                        Text(sub, style: subStyle.copyWith(color: p.inkSoft)),
                      ],
                      SizedBox(
                        height: switch (_step) {
                          BeginStep.days => 32,
                          BeginStep.today => 20,
                          _ => 28,
                        },
                      ),
                      ...switch (_step) {
                        BeginStep.days => _daysPage(),
                        BeginStep.things => _thingsPage(p),
                        BeginStep.rhythm => _rhythmPage(p),
                        BeginStep.today => _todayPage(context, p),
                      },
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  10,
                  gutter,
                  bottomRoom(context),
                ),
                child: _foot(p),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _foot(Paper p) {
    final (
      String label,
      VoidCallback? onTap,
      VoidCallback? skip,
    ) = switch (_step) {
      BeginStep.days => (
        'Continue',
        _daysSaid == null ? null : () => _go(BeginStep.things),
        null,
      ),
      BeginStep.things => (
        'Continue',
        _keepThings,
        () => _go(BeginStep.rhythm),
      ),
      BeginStep.rhythm => ('Continue', _keepRhythm, () => _go(BeginStep.today)),
      BeginStep.today => ('Open Today', () => widget.arrive(false), null),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_step == BeginStep.days && onTap == null)
          Padding(
            padding: const EdgeInsets.only(bottom: PaperSpace.s3),
            child: Text(
              'Pick the one closest - "Something else" is fine.',
              textAlign: TextAlign.center,
              style: PaperType.small.copyWith(color: p.inkFaint),
            ),
          ),
        InkButton(label: label, onTap: onTap, wide: true),
        if (skip != null) ...<Widget>[
          const SizedBox(height: PaperSpace.s1),
          Center(
            child: WordButton(label: 'Skip', onTap: skip),
          ),
        ],
      ],
    );
  }

  List<Widget> _daysPage() => <Widget>[
    Semantics(
      container: true,
      label: 'What fills your days',
      child: TileBand(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final (String days, String label) in const <(String, String)>[
              (Days.studying, 'Studying'),
              (Days.working, 'Working'),
              (Days.both, 'Both'),
              (Days.other, 'Something else'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: PaperSpace.tileGap),
                child: _DayTile(
                  label: label,
                  chosen: _daysSaid == days,
                  onTap: () => _pickDays(days),
                ),
              ),
          ],
        ),
      ),
    ),
  ];

  List<Widget> _thingsPage(Paper p) {
    final CoreView view = widget.view;
    final List<Widget> exams = <Widget>[
      for (final String e in view.today.exams)
        _Added(
          title: view.examName(e),
          sub: 'Roadmap',
          onRemove: () => _dropExam(e),
        ),
    ];
    final List<Widget> skills = <Widget>[
      for (final SkillStanding s in view.practice.skills)
        _Added(title: s.name, sub: _plan(s), onRemove: () => _dropSkill(s)),
    ];
    final Widget skillField = PaperField(
      controller: _skills,
      hint: 'Guitar, coding, public speaking',
      action: TextInputAction.done,
      capitalization: TextCapitalization.words,
      onSubmitted: (_) => _addSkills(),
    );
    if (!_studies) {
      return <Widget>[
        ...exams,
        ...skills,
        if (exams.isNotEmpty || skills.isNotEmpty)
          const SizedBox(height: PaperSpace.s3),
        skillField,
        const SizedBox(height: PaperSpace.s3),
        Align(
          alignment: Alignment.centerLeft,
          child: QuietButton(label: 'A roadmap', onTap: _roadmaps),
        ),
      ];
    }
    return <Widget>[
      const FieldLabel('Your courses'),
      ...exams,
      for (final CourseLine c in view.life.courses)
        _Added(title: c.name, onRemove: () => _dropCourse(c)),
      const SizedBox(height: PaperSpace.s3),
      // *Add* once there is something to add, as the field's own *Clear*
      // is: the empty field keeps its whole hint.
      Row(
        children: <Widget>[
          Expanded(
            child: PaperField(
              controller: _courses,
              hint: 'Course names, with commas between',
              action: TextInputAction.done,
              capitalization: TextCapitalization.words,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _addCourses(),
            ),
          ),
          if (_courses.text.trim().isNotEmpty) ...<Widget>[
            const SizedBox(width: PaperSpace.s1),
            WordButton(label: 'Add', onTap: _addCourses),
          ],
        ],
      ),
      const SizedBox(height: PaperSpace.s3),
      Align(
        alignment: Alignment.centerLeft,
        child: QuietButton(label: 'An exam or roadmap', onTap: _roadmaps),
      ),
      const SizedBox(height: PaperSpace.s6),
      Semantics(
        header: true,
        child: Text(
          'Anything you want to get better at?',
          style: PaperType.sheet.copyWith(color: p.ink),
        ),
      ),
      const SizedBox(height: PaperSpace.s3),
      ...skills,
      if (skills.isNotEmpty) const SizedBox(height: PaperSpace.s3),
      skillField,
    ];
  }

  /// A skill's plan, as day one adds it: *Half an hour, three times a
  /// week*.
  static String _plan(SkillStanding s) {
    final int m = s.sessionMinutes;
    final String long = switch (m) {
      0 => '',
      30 => 'Half an hour',
      60 => 'An hour',
      _ when m % 60 == 0 => '${m ~/ 60} hours',
      _ => '$m minutes',
    };
    final String often = switch (s.perWeek) {
      0 => 'whenever you can',
      1 => 'once a week',
      2 => 'twice a week',
      3 => 'three times a week',
      final int n => '$n times a week',
    };
    if (long.isEmpty) return often[0].toUpperCase() + often.substring(1);
    return '$long, $often';
  }

  List<Widget> _rhythmPage(Paper p) {
    Widget heading(String words) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        header: true,
        child: Text(words, style: PaperType.sheet.copyWith(color: p.ink)),
      ),
    );
    return <Widget>[
      heading('Sleep'),
      PaperChoice<bool>(
        heard: 'Sleep',
        options: const <(bool, String)>[
          (true, 'Around the same time'),
          (false, 'It varies'),
        ],
        chosen: _fixed,
        onChoose: (bool fixed) => setState(() => _fixed = fixed),
      ),
      if (_fixed == true) ...<Widget>[
        const SizedBox(height: 14),
        PaperChoice<int>(
          label: 'To bed around',
          options: <(int, String)>[
            for (final int h in <int>[22, 23, 24, 25, 26])
              (h * 60, _clock(h * 60)),
          ],
          chosen: _bed,
          onChoose: (int m) => setState(() => _bed = m),
        ),
        const SizedBox(height: PaperSpace.s3),
        PaperChoice<int>(
          label: 'Up around',
          options: <(int, String)>[
            for (final int h in <int>[5, 6, 7, 8, 9]) (h * 60, _clock(h * 60)),
          ],
          chosen: _wake,
          onChoose: (int m) => setState(() => _wake = m),
        ),
      ],
      const SizedBox(height: 28),
      heading('The gym'),
      PaperChoice<int>(
        label: 'Days a week',
        options: <(int, String)>[
          for (final int d in <int>[0, 2, 3, 4, 5, 6])
            (d, d == 0 ? "I don't go" : '$d'),
        ],
        chosen: _gymDays,
        onChoose: (int d) => setState(() => _gymDays = d),
      ),
      if (_gymDays >= 2) ...<Widget>[
        const SizedBox(height: PaperSpace.s3),
        PaperChoice<String>(
          heard: 'Part of the day',
          options: const <(String, String)>[
            ('morning', 'Morning'),
            ('afternoon', 'Afternoon'),
            ('evening', 'Evening'),
          ],
          chosen: _gymWhen,
          onChoose: (String w) => setState(() => _gymWhen = w),
        ),
      ],
      if (_fixed != true) ...<Widget>[
        const SizedBox(height: PaperSpace.s5),
        PaperBlock(
          pad: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(
                  'Let my phone learn it',
                  style: PaperType.body.copyWith(
                    color: p.ink,
                    fontWeight: FontWeight.w600,
                    fontVariations: const <FontVariation>[
                      FontVariation('wght', 600),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: PaperSpace.s1),
              Text(
                'Each can be turned off in Settings.',
                style: PaperType.small.copyWith(color: p.inkSoft),
              ),
              const SizedBox(height: PaperSpace.s1),
              PaperRow(
                title: 'Your sleep',
                sub: 'From Health Connect',
                trailing: _Grant(
                  allowed: _sleepAllowed,
                  what: 'your sleep',
                  onTap: () => unawaited(_allowSleep()),
                ),
              ),
              PaperRow(
                title: 'Your calendar',
                sub: 'Only when each event starts and ends',
                subLines: 2,
                rule: false,
                trailing: _Grant(
                  allowed: _calendarAllowed,
                  what: 'your calendar',
                  onTap: () => unawaited(_allowCalendar()),
                ),
              ),
            ],
          ),
        ),
      ],
    ];
  }

  List<Widget> _todayPage(BuildContext context, Paper p) {
    final CoreView view = widget.view;
    final String chosen = _setup ?? view.composition.setup;
    final List<String> lines = view.start.lines;
    final double ds = drawScale(context);
    // The drawing's marks: the plan, the reminder, the keeping going.
    final List<GlyphSpec> glyphs = <GlyphSpec>[
      Glyphs.list,
      Glyphs.bell,
      Glyphs.bars,
    ];
    return <Widget>[
      if (view.composition.setups.isNotEmpty)
        Semantics(
          container: true,
          label: 'Setup',
          child: PaperTiles(
            tiles: <Widget>[
              for (final SetupChoice s in view.composition.setups)
                _SetupTile(
                  setup: s,
                  chosen: s.key == chosen,
                  onTap: s.key == chosen ? null : () => _choose(s),
                ),
            ],
          ),
        ),
      if (lines.isNotEmpty) ...<Widget>[
        const SizedBox(height: 28),
        Semantics(
          header: true,
          child: Text(
            'What Saekhi will do',
            style: PaperType.label.copyWith(color: p.inkSoft),
          ),
        ),
        const SizedBox(height: PaperSpace.s3),
        for (int i = 0; i < lines.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: EdgeInsets.only(top: 2 * ds),
                  child: ExcludeSemantics(
                    child: Glyph(
                      glyphs[i % glyphs.length],
                      size: 20 * ds,
                      color: p.ink,
                    ),
                  ),
                ),
                const SizedBox(width: PaperSpace.s3),
                Expanded(
                  child: Text(
                    lines[i],
                    style: PaperType.body.copyWith(color: p.ink),
                  ),
                ),
              ],
            ),
          ),
      ],
    ];
  }
}

/// A local minute as a clock reads it: 1500 is "01:00".
String _clock(int minutes) {
  final int m = minutes % (24 * 60);
  final String h = (m ~/ 60).toString().padLeft(2, '0');
  final String mm = (m % 60).toString().padLeft(2, '0');
  return '$h:$mm';
}

/// The row at the top: the wordmark on the first page, the way back on the
/// others, and how far along.
class _Head extends StatelessWidget {
  const _Head({required this.page, required this.onBack});

  final int page;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final VoidCallback? back = onBack;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: <Widget>[
          if (back == null)
            // The wordmark gives way before the count does, at 200%.
            Expanded(
              child: Text(
                'Saekhi',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PaperType.sheet.copyWith(color: p.ink),
              ),
            )
          else
            // The arrow's own room hangs into the margin, as the drawing
            // has it, so the glyph lines up with the words below.
            Transform.translate(
              offset: const Offset(-12, 0),
              child: Semantics(
                container: true,
                button: true,
                label: 'Back',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: back,
                  // Grows with the count beside it, at 200% too.
                  child: SizedBox.square(
                    dimension: 44 * drawScale(context),
                    child: Center(
                      child: Transform.flip(
                        flipX: true,
                        child: Glyph(
                          Glyphs.arrow,
                          size: 20 * drawScale(context),
                          color: p.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (back == null)
            const SizedBox(width: PaperSpace.s3)
          else
            const Spacer(),
          Semantics(
            label: 'Page $page of 4',
            excludeSemantics: true,
            child: Text(
              '$page of 4',
              style: PaperType.time.copyWith(color: p.inkFaint),
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the four answers to the first page: a tile the width of the
/// column, in ink with a check once chosen.
class _DayTile extends StatelessWidget {
  const _DayTile({
    required this.label,
    required this.chosen,
    required this.onTap,
  });

  final String label;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double ds = drawScale(context);
    return _Pick(
      chosen: chosen,
      onTap: chosen ? null : onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: PaperType.focus.copyWith(
                    color: chosen ? p.onInk : p.ink,
                  ),
                ),
              ),
              if (chosen)
                PenView(
                  PenMarks.check,
                  box: 24,
                  size: 24 * ds,
                  stroke: 2.2,
                  color: p.onInk,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One of the four setups on the last page: its name, and the core's line
/// of its first three sections.
class _SetupTile extends StatelessWidget {
  const _SetupTile({
    required this.setup,
    required this.chosen,
    required this.onTap,
  });

  final SetupChoice setup;
  final bool chosen;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return _Pick(
      chosen: chosen,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 96),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                setup.name,
                style: PaperType.body.copyWith(
                  color: chosen ? p.onInk : p.ink,
                  fontWeight: FontWeight.w600,
                  fontVariations: const <FontVariation>[
                    FontVariation('wght', 600),
                  ],
                ),
              ),
              if (setup.said.isNotEmpty) ...<Widget>[
                const SizedBox(height: PaperSpace.s1),
                Text(
                  setup.said,
                  style: PaperType.small.copyWith(
                    // The rule reads on ink in both themes: light on the
                    // light theme's dark ink, dark on the dark theme's light.
                    color: chosen ? p.rule : p.inkFaint,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A tile that is one of a few: the tile's own face, or ink once chosen.
class _Pick extends StatelessWidget {
  const _Pick({required this.chosen, required this.onTap, required this.child});

  final bool chosen;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final Widget face = chosen
        ? DecoratedBox(
            decoration: BoxDecoration(
              color: p.ink,
              borderRadius: BorderRadius.circular(PaperRadius.tile),
              border: Border.all(color: p.ink),
            ),
            child: child,
          )
        : TileFace(child: child);
    return MergeSemantics(
      child: Semantics(
        selected: chosen,
        inMutuallyExclusiveGroup: true,
        child: PaperPress(squish: true, onTap: onTap, child: face),
      ),
    );
  }
}

/// Something added on the second page, with a × that takes it back.
class _Added extends StatelessWidget {
  const _Added({required this.title, required this.onRemove, this.sub});

  final String title;
  final String? sub;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double ds = drawScale(context);
    return PaperRow(
      title: title,
      sub: sub,
      trailing: Transform.translate(
        offset: const Offset(12, 0),
        child: PaperPress(
          onTap: onRemove,
          label: 'Remove $title',
          child: ExcludeSemantics(
            child: SizedBox.square(
              dimension: 44 * ds,
              child: Center(
                child: Glyph(Glyphs.close, size: 18 * ds, color: p.inkSoft),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// *Allow* on the third page, and *Allowed* once the reader has.
class _Grant extends StatelessWidget {
  const _Grant({
    required this.allowed,
    required this.what,
    required this.onTap,
  });

  final bool allowed;

  /// What a screen reader hears it allow: *your sleep*.
  final String what;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    if (allowed) {
      return Padding(
        padding: const EdgeInsets.only(left: PaperSpace.s3),
        child: Text(
          'Allowed',
          style: PaperType.control.copyWith(color: p.inkSoft),
        ),
      );
    }
    return Transform.translate(
      offset: const Offset(12, 0),
      child: Semantics(
        label: 'Allow $what',
        excludeSemantics: true,
        child: WordButton(label: 'Allow', onTap: onTap),
      ),
    );
  }
}

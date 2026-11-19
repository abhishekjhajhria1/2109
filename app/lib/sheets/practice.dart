/// Practice towards a skill (ADR-0153): the skills on Path, a skill's own
/// sheet, and the sheet that adds or changes one.
///
/// The one sentence: **how much have I put into this, and is it warm?** Hours
/// that only ever add up, a level read from them, a heat that cools a little
/// each day the skill is left and warms with every session - **nothing that
/// breaks** (the owner, 5 Nov 2026: "streak don't break") - and a calendar of
/// the last 26 weeks, one square a day, like the one on a GitHub profile.
///
/// Every number and every word about a skill is the core's
/// (`brain_practice`); this file draws them and records two taps: a skill
/// set, and a session practised. A session running now is a start time in a
/// file (`core/practice_clock.dart`), recorded only when it is stopped.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/practice_clock.dart';
import '../core/view.dart';
import '../design/atmosphere.dart';
import '../design/feel.dart';
import '../design/glyph.dart';
import '../design/hue.dart';
import '../design/instrument.dart' show Ledger;
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/prefs.dart' show Segmented;
import '../shell/shell.dart';
import 'life.dart' show Act, Choice;

/// Opens a skill's own sheet.
void showSkill(BuildContext context, String skill) {
  showSheet(context, (BuildContext c) => SkillSheet(skill: skill));
}

/// Opens the sheet that adds a skill, or changes [editing].
void showSkillForm(BuildContext context, {SkillStanding? editing}) {
  showSheet(context, (BuildContext c) => SkillForm(editing: editing));
}

/// Writes one of ADR-0153's ops: its kind, its fields, and when.
typedef Record =
    void Function(String kind, Map<String, Object?> fields, DateTime at);

// ---------------------------------------------------------------------------
// Words

/// "45 min", "2 h", "2 h 10 min".
String spanOf(int minutes) {
  if (minutes < 60) return '$minutes min';
  final int h = minutes ~/ 60;
  final int m = minutes % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}

/// 10000 as "10,000".
String thousands(int n) {
  final String digits = n.toString();
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}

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

String _date(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// The colour a heat is drawn in, always beside its word (I-35).
Color heatTint(BuildContext context, String heat) {
  final Palette p = Skin.of(context);
  final bool dark = p.isDark;
  return switch (heat) {
    'cool' => dark ? const Color(0xFF7FB2F0) : const Color(0xFF2F6FC2),
    'warm' => kindTint(context, 'practice') ?? p.accent,
    'hot' => dark ? const Color(0xFFF29B6B) : const Color(0xFFB4501C),
    'glowing' => dark ? const Color(0xFFFF8A80) : const Color(0xFFC0322B),
    _ => p.inkFaint,
  };
}

/// What a heat means, in a few words.
String heatSaid(String heat) => switch (heat) {
  'glowing' => 'Glowing - practised a lot, lately',
  'hot' => 'Hot - practised often this week',
  'warm' => 'Warm - kept up',
  'cool' => 'Cool - a while since',
  _ => 'Cold - waiting for a session',
};

// ---------------------------------------------------------------------------
// On Path

/// "Your skills" on Path: each skill on a pane, with its level, hours and
/// heat, and the way to start a session; then the way to add one.
class SkillsBlock extends StatelessWidget {
  const SkillsBlock({super.key, required this.practice});

  final PracticeView practice;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 22),
        const Heading('Your skills'),
        for (final SkillStanding s in practice.skills) ...<Widget>[
          _SkillPane(standing: s),
          const SizedBox(height: 10),
        ],
        if (practice.skills.isEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 2),
            child: Text(
              'Guitar, code, drawing, a language - count the hours and watch '
              'it warm up.',
              style: Typo.sub.copyWith(color: p.inkSoft),
            ),
          ),
        _AddSkill(onTap: () => showSkillForm(context)),
      ],
    );
  }
}

class _SkillPane extends StatelessWidget {
  const _SkillPane({required this.standing});

  final SkillStanding standing;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final SkillStanding s = standing;
    return ValueListenableBuilder<Running?>(
      valueListenable: PracticeClock.running,
      builder: (BuildContext context, Running? running, _) {
        final bool mine = running?.skill == s.skill;
        final String line = mine
            ? 'Practising now'
            : '${s.level} · ${s.hours} h';
        return Semantics(
          button: true,
          label: '${s.name}. $line. ${s.heat}. Open',
          excludeSemantics: true,
          child: Pressable(
            onTap: () => showSkill(context, s.skill),
            builder: (BuildContext context, bool down, Duration follow) =>
                Pressed(
                  down: down,
                  follow: follow,
                  child: Frost(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    child: Row(
                      children: <Widget>[
                        // The skill's door, in its own soft tint (ADR-0155).
                        HueTile(hue: Hue.orange, glyph: Glyphs.flame, size: 40),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                s.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: weighted(
                                  Typo.row,
                                  600,
                                ).copyWith(color: p.ink),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: <Widget>[
                                  Text(
                                    line,
                                    style: Typo.sub.copyWith(
                                      color: mine ? p.accent : p.inkSoft,
                                    ),
                                  ),
                                  _HeatMark(heat: s.heat),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        if (mine)
                          _Small(
                            label: 'Stop',
                            onTap: () => showSkill(context, s.skill),
                          )
                        else if (running == null)
                          _Small(
                            label: 'Start',
                            onTap: () {
                              PracticeClock.start(s.skill, s.name);
                              Feel.captured();
                              ShellScope.maybeOf(
                                context,
                              )?.say?.call('${s.name} - the clock is running');
                            },
                          ),
                      ],
                    ),
                  ),
                ),
          ),
        );
      },
    );
  }
}

/// A heat's word in its colour, with a small mark of the same colour.
class _HeatMark extends StatelessWidget {
  const _HeatMark({required this.heat});

  final String heat;

  @override
  Widget build(BuildContext context) {
    final Color tint = heatTint(context, heat);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          heat.isEmpty ? '' : '${heat[0].toUpperCase()}${heat.substring(1)}',
          style: weighted(Typo.label, 600).copyWith(color: tint),
        ),
      ],
    );
  }
}

/// A small button inside a pane.
class _Small extends StatelessWidget {
  const _Small({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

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
            constraints: const BoxConstraints(minHeight: M.touch, minWidth: 64),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: p.accent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              style: weighted(Typo.label, 600).copyWith(color: p.onAccent),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddSkill extends StatelessWidget {
  const _AddSkill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    return Semantics(
      button: true,
      label: 'Add a skill',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: M.touch * k),
          alignment: Alignment.centerLeft,
          child: Text(
            '+  Add a skill',
            style: weighted(Typo.body, 600).copyWith(color: p.accent),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// A skill's own sheet

/// One skill: where it stands, the clock, the calendar, what it earned.
class SkillSheet extends StatelessWidget {
  const SkillSheet({
    super.key,
    required this.skill,
    this.practice,
    this.record,
  });

  final String skill;

  /// The reading to draw, for a photograph or a test with no core; the
  /// core's own otherwise.
  final PracticeView? practice;

  /// Where a session is written, for a test with no core; the core's log
  /// otherwise.
  final Record? record;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final PracticeView practice =
        this.practice ?? CoreHost.of(context).practice;
    final SkillStanding? s = practice.find(skill);
    if (s == null) {
      // Dropped from another device, or not yet read: say so rather than
      // drawing a skill with no name.
      return Text(
        'This skill is no longer on your list.',
        style: Typo.body.copyWith(color: p.inkSoft),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(s.name, style: Typo.title(context).copyWith(color: p.ink)),
        const SizedBox(height: 14),
        _Standing(standing: s),
        const SizedBox(height: 22),
        _Clock(standing: s, record: record),
        const SizedBox(height: 26),
        const Heading('The last 26 weeks'),
        Heatmap(calendar: s.calendar, practice: practice, now: DateTime.now()),
        if (s.achievements.isNotEmpty) ...<Widget>[
          const SizedBox(height: 26),
          const Heading('Earned'),
          _Earned(achievements: s.achievements),
        ],
        // **The skill's journal** (ADR-0159, from Goated): each session's own
        // words - what it worked on, what is next - and a saved lesson that
        // was counted as the practice.
        if (s.journal.isNotEmpty) ...<Widget>[
          const SizedBox(height: 26),
          const Heading('Journal'),
          _Journal(entries: s.journal),
        ],
        const SizedBox(height: 26),
        const Heading('Your plan'),
        Text(
          '${s.perWeek == 0 ? 'Whenever you can' : '${s.perWeek} '
                    '${s.perWeek == 1 ? 'day' : 'days'} a week'}'
          '${s.sessionMinutes == 0 ? '' : ', ${spanOf(s.sessionMinutes)} a session'}'
          ' · aiming for ${thousands(s.targetHours)} hours',
          style: Typo.body.copyWith(color: p.ink),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: Act(
            label: 'Change the plan',
            onTap: () => showSkillForm(context, editing: s),
          ),
        ),
      ],
    );
  }
}

/// The hours, the level, the next level, the heat, the pace.
class _Standing extends StatelessWidget {
  const _Standing({required this.standing});

  final SkillStanding standing;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final SkillStanding s = standing;
    final Color tint = heatTint(context, s.heat);
    return Frost(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 18,
            runSpacing: 10,
            children: <Widget>[
              Figure(value: s.hours, label: 'hours'),
              Figure(value: s.level, label: 'level'),
              Figure(value: spanOf(s.weekMinutes), label: 'this week'),
            ],
          ),
          const SizedBox(height: 14),
          // Towards the reader's goal: a thin line, the figure above says it.
          Semantics(
            label:
                '${s.hours} of ${thousands(s.targetHours)} hours towards your goal',
            excludeSemantics: true,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 6,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    ColoredBox(color: p.ruleSoft),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      // At least a sliver once anything is practised, so the
                      // first hour of ten thousand is not drawn as nothing.
                      widthFactor: s.minutes == 0
                          ? 0
                          : math.max(0.015, s.towardGoal),
                      child: ColoredBox(color: tint),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            s.nextLevel == null
                ? '${thousands(s.targetHours)} hours is the goal'
                : '${spanOf(s.nextLevelMinutes)} to ${s.nextLevel} · '
                      'goal ${thousands(s.targetHours)} h',
            style: Typo.sub.copyWith(color: p.inkSoft),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              _HeatMark(heat: s.heat),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _capital(heatSaid(s.heat).split(' - ').last),
                  style: Typo.sub.copyWith(color: p.inkSoft),
                ),
              ),
            ],
          ),
          if (s.pace != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(s.pace!, style: Typo.sub.copyWith(color: p.inkSoft)),
          ],
          if (s.next != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              'Next time: ${s.next}',
              style: weighted(Typo.body, 600).copyWith(color: p.ink),
            ),
          ],
        ],
      ),
    );
  }
}

/// Start, the running clock, stop - or log time done without the clock.
class _Clock extends StatefulWidget {
  const _Clock({required this.standing, this.record});

  final SkillStanding standing;
  final Record? record;

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  Timer? _tick;

  /// Minutes waiting to be kept: from the clock just stopped, or chosen.
  int? _minutes;

  /// When the minutes being kept began.
  DateTime? _began;

  /// Logging time done without the clock.
  bool _logging = false;

  final TextEditingController _focus = TextEditingController();
  final TextEditingController _next = TextEditingController();

  SkillStanding get s => widget.standing;

  @override
  void initState() {
    super.initState();
    PracticeClock.running.addListener(_follow);
    _follow();
  }

  @override
  void dispose() {
    PracticeClock.running.removeListener(_follow);
    _tick?.cancel();
    _focus.dispose();
    _next.dispose();
    super.dispose();
  }

  /// Ticks once a second while this skill's clock runs, and not otherwise.
  void _follow() {
    final bool mine = PracticeClock.running.value?.skill == s.skill;
    if (mine && _tick == null) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!mine) {
      _tick?.cancel();
      _tick = null;
    }
    if (mounted) setState(() {});
  }

  void _start() {
    if (PracticeClock.start(s.skill, s.name)) Feel.captured();
  }

  void _stop() {
    final Running? was = PracticeClock.clear();
    if (was == null) return;
    setState(() {
      _minutes = was.minutesAt(DateTime.now());
      _began = was.since;
    });
  }

  void _keep() {
    final int? minutes = _minutes;
    if (minutes == null || minutes <= 0) return;
    final DateTime at = _began ?? DateTime.now();
    final Map<String, Object?> fields = <String, Object?>{
      'skill': s.skill,
      'minutes': minutes,
      if (_focus.text.trim().isNotEmpty) 'focus': _focus.text.trim(),
      if (_next.text.trim().isNotEmpty) 'next': _next.text.trim(),
    };
    final Record? record = widget.record;
    if (record != null) {
      record('practised', fields, at);
    } else {
      CoreHost.actOn(
        context,
      ).act((Brain brain) => brain.lifeOp('practised', fields, at: at));
    }
    Feel.done();
    ShellScope.maybeOf(
      context,
    )?.say?.call('${spanOf(minutes)} of ${s.name} kept');
    setState(() {
      _minutes = null;
      _began = null;
      _logging = false;
      _focus.clear();
      _next.clear();
    });
  }

  void _cancel() {
    setState(() {
      _minutes = null;
      _began = null;
      _logging = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Running? running = PracticeClock.running.value;
    final bool mine = running?.skill == s.skill;

    // Minutes chosen or stopped: what was worked on, then keep.
    if (_minutes != null) return _keepForm(context);

    if (mine) {
      final Duration so = DateTime.now().difference(running!.since);
      final String mm = (so.inMinutes % 60).toString().padLeft(2, '0');
      final String ss = (so.inSeconds % 60).toString().padLeft(2, '0');
      final String clock = so.inHours > 0
          ? '${so.inHours}:$mm:$ss'
          : '${so.inMinutes}:$ss';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            liveRegion: false,
            label:
                'Practising for ${spanOf(running.minutesAt(DateTime.now()))}',
            excludeSemantics: true,
            child: Text(
              clock,
              textAlign: TextAlign.center,
              style: Typo.readout.copyWith(color: p.ink, fontSize: 44),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Since ${_clockTime(running.since)}',
            textAlign: TextAlign.center,
            style: Typo.sub.copyWith(color: p.inkSoft),
          ),
          const SizedBox(height: 14),
          Act(label: 'Stop', main: true, onTap: _stop),
          const SizedBox(height: 8),
          Act(
            label: 'Cancel - keep nothing',
            onTap: () {
              PracticeClock.clear();
              ShellScope.maybeOf(context)?.say?.call('Nothing kept');
            },
          ),
        ],
      );
    }

    if (_logging) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'How long did you practise?',
            style: Typo.sub.copyWith(color: p.inkSoft),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final int n in <int>[15, 30, 45, 60, 90, 120])
                Choice(
                  label: spanOf(n),
                  on: false,
                  onTap: () => setState(() {
                    _minutes = n;
                    _began = DateTime.now().subtract(Duration(minutes: n));
                  }),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: Act(label: 'Cancel', onTap: _cancel),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (running != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              '${running.name.isEmpty ? 'Another skill' : running.name} is '
              'running. Stop it first.',
              style: Typo.sub.copyWith(color: p.inkSoft),
            ),
          )
        else
          Act(label: 'Start practising', main: true, onTap: _start),
        const SizedBox(height: 8),
        Act(
          label: 'Log time you already did',
          onTap: () => setState(() => _logging = true),
        ),
      ],
    );
  }

  Widget _keepForm(BuildContext context) {
    final Palette p = Skin.of(context);
    final int minutes = _minutes!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          spanOf(minutes),
          style: Typo.title(context).copyWith(color: p.ink),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            Choice(
              label: '- 5 min',
              on: false,
              onTap: () => setState(() => _minutes = math.max(1, minutes - 5)),
            ),
            Choice(
              label: '+ 5 min',
              on: false,
              onTap: () =>
                  setState(() => _minutes = math.min(960, minutes + 5)),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Writing(controller: _focus, hint: 'What did you work on? (optional)'),
        const SizedBox(height: 10),
        Writing(controller: _next, hint: 'Next time, work on… (optional)'),
        const SizedBox(height: 14),
        Act(label: 'Keep ${spanOf(minutes)}', main: true, onTap: _keep),
        const SizedBox(height: 8),
        Act(label: 'Keep nothing', onTap: _cancel),
      ],
    );
  }
}

String _capital(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

String _clockTime(DateTime t) {
  final int h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final String m = t.minute.toString().padLeft(2, '0');
  return '$h:$m ${t.hour < 12 ? 'am' : 'pm'}';
}

class _Earned extends StatelessWidget {
  const _Earned({required this.achievements});

  final List<Achievement> achievements;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Color tint = kindTint(context, 'practice') ?? p.accent;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        // Newest first: what was just earned is what the reader came to see.
        for (final Achievement a in achievements.reversed)
          Semantics(
            label: '${a.name}${a.at == null ? '' : ', ${_date(a.at!)}'}',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: tint.withAlpha(p.isDark ? 40 : 28),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tint.withAlpha(90), width: M.hair),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    a.name,
                    style: weighted(Typo.label, 600).copyWith(color: p.ink),
                  ),
                  if (a.at != null)
                    Text(
                      _date(a.at!),
                      style: Typo.caption.copyWith(color: p.inkSoft),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// The calendar

/// The last 26 weeks, one square a day, a column a week, Monday at the top:
/// the deeper the colour, the more minutes. Days still to come this week are
/// left out rather than drawn empty, so an empty square always means a day
/// that passed without practice.
class Heatmap extends StatelessWidget {
  const Heatmap({
    super.key,
    required this.calendar,
    required this.practice,
    required this.now,
  });

  final List<int> calendar;
  final PracticeView practice;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Color tint = kindTint(context, 'practice') ?? p.accent;
    final int today = practice.todayIndex(now);
    final int total = calendar.fold(0, (int a, int b) => a + b);
    final int days = calendar.where((int m) => m > 0).length;
    final int weeks = (calendar.length / 7).ceil();
    final List<(int, String)> months = <(int, String)>[
      for (int w = 0; w < weeks; w++)
        if (w * 7 < calendar.length &&
            (w == 0 ||
                practice.dayOf(w * 7).month != practice.dayOf(w * 7 - 7).month))
          (w, _months[practice.dayOf(w * 7).month - 1]),
    ];
    return Semantics(
      label: total == 0
          ? 'No practice in the last 26 weeks yet'
          : '${spanOf(total)} over $days ${days == 1 ? 'day' : 'days'} in '
                'the last 26 weeks',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final double gap = box.maxWidth < 300 ? 2 : 3;
          final double cell = math.max(
            4,
            (box.maxWidth - gap * (weeks - 1)) / math.max(1, weeks),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                height: 16,
                width: box.maxWidth,
                child: Stack(
                  children: <Widget>[
                    for (final (int w, String name) in months)
                      // A month label needs room for three letters; a
                      // label that would collide with the next, or run off
                      // the right edge, is left out.
                      if (!months.any(
                            ((int, String) o) => o.$1 > w && o.$1 - w < 3,
                          ) &&
                          w * (cell + gap) + 26 <= box.maxWidth)
                        Positioned(
                          left: w * (cell + gap),
                          top: 0,
                          child: Text(
                            name,
                            textScaler: TextScaler.noScaling,
                            style: Typo.caption.copyWith(
                              color: p.inkFaint,
                              fontSize: 11,
                            ),
                          ),
                        ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              CustomPaint(
                size: Size(box.maxWidth, cell * 7 + gap * 6),
                painter: _HeatPainter(
                  calendar: calendar,
                  today: today,
                  cell: cell,
                  gap: gap,
                  empty: p.isDark
                      ? const Color(0x1AFFFFFF)
                      : p.ink.withAlpha(16),
                  tint: tint,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      total == 0
                          ? 'Each square is a day.'
                          : '${spanOf(total)} on $days '
                                '${days == 1 ? 'day' : 'days'}',
                      style: Typo.caption.copyWith(color: p.inkSoft),
                    ),
                  ),
                  Text(
                    'Less ',
                    style: Typo.caption.copyWith(color: p.inkFaint),
                  ),
                  for (final int level in <int>[0, 1, 2, 3, 4])
                    Container(
                      width: 10,
                      height: 10,
                      margin: const EdgeInsets.only(left: 2),
                      decoration: BoxDecoration(
                        color: level == 0
                            ? (p.isDark
                                  ? const Color(0x1AFFFFFF)
                                  : p.ink.withAlpha(16))
                            : tint.withAlpha(_alphaFor(level)),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  Text(
                    ' More',
                    style: Typo.caption.copyWith(color: p.inkFaint),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Four depths: a few minutes, a short session, a real one, a long day.
int _levelFor(int minutes) => switch (minutes) {
  <= 0 => 0,
  < 15 => 1,
  < 45 => 2,
  < 90 => 3,
  _ => 4,
};

int _alphaFor(int level) => switch (level) {
  1 => 80,
  2 => 140,
  3 => 200,
  _ => 255,
};

class _HeatPainter extends CustomPainter {
  _HeatPainter({
    required this.calendar,
    required this.today,
    required this.cell,
    required this.gap,
    required this.empty,
    required this.tint,
  });

  final List<int> calendar;
  final int today;
  final double cell;
  final double gap;
  final Color empty;
  final Color tint;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint();
    final Radius corner = Radius.circular(math.min(3, cell / 4));
    for (int i = 0; i < calendar.length; i++) {
      if (i > today) break;
      final int level = _levelFor(calendar[i]);
      paint.color = level == 0 ? empty : tint.withAlpha(_alphaFor(level));
      final double x = (i ~/ 7) * (cell + gap);
      final double y = (i % 7) * (cell + gap);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, cell, cell), corner),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_HeatPainter old) =>
      old.today != today ||
      old.cell != cell ||
      old.tint != tint ||
      old.empty != empty ||
      !_same(old.calendar, calendar);

  static bool _same(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

// ---------------------------------------------------------------------------
// Adding or changing a skill

/// What the skill is, the goal in hours, and how often - or, for a skill
/// already on the list, the same three to change, and the way to stop.
class SkillForm extends StatefulWidget {
  const SkillForm({super.key, this.editing, this.record});

  final SkillStanding? editing;

  /// Where the skill is written, for a test with no core.
  final Record? record;

  @override
  State<SkillForm> createState() => _SkillFormState();
}

class _SkillFormState extends State<SkillForm> {
  late final TextEditingController _name = TextEditingController(
    text: widget.editing?.name ?? '',
  );
  late int _goal = widget.editing?.targetHours ?? 10000;
  late int _days = widget.editing?.perWeek ?? 3;
  late int _minutes = widget.editing?.sessionMinutes ?? 30;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save({bool drop = false}) {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      ShellScope.maybeOf(context)?.say?.call('Give the skill a name first');
      return;
    }
    final String skill =
        widget.editing?.skill ??
        DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final Map<String, Object?> fields = <String, Object?>{
      'skill': skill,
      'name': name,
      'target_hours': _goal,
      'per_week': _days,
      'minutes': _minutes,
      'dropped': drop,
    };
    final Record? record = widget.record;
    if (record != null) {
      record('skill', fields, DateTime.now());
    } else {
      CoreHost.actOn(
        context,
      ).act((Brain brain) => brain.lifeOp('skill', fields));
    }
    if (drop && PracticeClock.running.value?.skill == skill) {
      PracticeClock.clear();
    }
    Feel.captured();
    final ShellScope? shell = ShellScope.maybeOf(context);
    shell?.say?.call(
      drop
          ? '$name is off your list - its hours stay in your history'
          : widget.editing == null
          ? '$name added'
          : 'Plan changed',
    );
    shell?.dismissTop();
    // Dropped from its own sheet: that sheet has nothing left to show.
    if (drop) shell?.dismissTop();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final bool editing = widget.editing != null;
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(text, style: Typo.sub.copyWith(color: p.inkSoft)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Heading(editing ? 'Change the plan' : 'Add a skill'),
        Writing(
          controller: _name,
          hint: 'What you practise, e.g. Guitar',
          autofocus: !editing,
        ),
        label('Your goal'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final int h in <int>[100, 1000, 10000])
              Choice(
                label: '${thousands(h)} hours',
                on: _goal == h,
                onTap: () => setState(() => _goal = h),
              ),
          ],
        ),
        label('Days a week'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final int n in <int>[1, 2, 3, 4, 5, 6, 7])
              Choice(
                label: '$n',
                on: _days == n,
                onTap: () => setState(() => _days = n),
              ),
          ],
        ),
        label('A session'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final int n in <int>[15, 30, 45, 60, 90, 120])
              Choice(
                label: spanOf(n),
                on: _minutes == n,
                onTap: () => setState(() => _minutes = n),
              ),
          ],
        ),
        const SizedBox(height: 22),
        Act(
          label: editing ? 'Save' : 'Add the skill',
          main: true,
          onTap: _save,
        ),
        if (editing) ...<Widget>[
          const SizedBox(height: 8),
          Act(label: 'Stop tracking it', onTap: () => _save(drop: true)),
        ],
      ],
    );
  }
}

/// A skill's journal (ADR-0159): the latest sessions, newest first, each
/// with the reader's own words and the lesson it was spent on.
class _Journal extends StatelessWidget {
  const _Journal({required this.entries});

  final List<JournalEntry> entries;

  static const List<String> _days = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Frost(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < entries.length; i++) ...<Widget>[
            if (i > 0) Container(height: M.hair * 2, color: p.rim),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          entries[i].focus ??
                              entries[i].lessonTitle ??
                              'A session',
                          style: Typo.row.copyWith(color: p.ink),
                        ),
                      ),
                      Text(
                        '${_days[entries[i].at.weekday - 1]} · '
                        '${spanOf(entries[i].minutes)}',
                        style: Typo.sub.copyWith(color: p.inkSoft),
                      ),
                    ],
                  ),
                  if (entries[i].next case final String next)
                    Text(
                      'Next time: $next',
                      style: Typo.sub.copyWith(color: p.inkFaint),
                    ),
                  if (entries[i].lessonTitle case final String lesson)
                    if (entries[i].focus != null)
                      Text(
                        'Counted from a lesson: $lesson',
                        style: Typo.sub.copyWith(color: p.inkFaint),
                      ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Counts a saved lesson - a video, a Reel, a page - as practice towards a
/// skill (ADR-0159, from Goated): the reader picks the skill and how long,
/// and the session is written with the lesson beside it, so the skill's
/// journal says what it was spent on.
void showCountAsPractice(
  BuildContext context, {
  required String capture,
  required String title,
}) {
  showSheet(
    context,
    (BuildContext _) => CountAsPractice(capture: capture, title: title),
  );
}

/// The chooser behind [showCountAsPractice].
class CountAsPractice extends StatefulWidget {
  const CountAsPractice({
    super.key,
    required this.capture,
    required this.title,
    this.practice,
    this.record,
  });

  final String capture;
  final String title;

  /// For a test with no core.
  final PracticeView? practice;
  final Record? record;

  @override
  State<CountAsPractice> createState() => _CountAsPracticeState();
}

class _CountAsPracticeState extends State<CountAsPractice> {
  static const List<int> _lengths = <int>[10, 15, 30, 45];
  int _minutes = 15;

  void _count(SkillStanding s) {
    final DateTime at = DateTime.now();
    final Map<String, Object?> fields = <String, Object?>{
      'skill': s.skill,
      'minutes': _minutes,
      'lesson': widget.capture,
      if (widget.title.trim().isNotEmpty) 'focus': widget.title.trim(),
    };
    final Record? record = widget.record;
    if (record != null) {
      record('practised', fields, at);
    } else {
      CoreHost.actOn(
        context,
      ).act((Brain brain) => brain.lifeOp('practised', fields, at: at));
    }
    Feel.done();
    final ShellScope? shell = ShellScope.maybeOf(context);
    shell?.dismissTop();
    shell?.say?.call('Counted ${spanOf(_minutes)} of ${s.name}.');
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final PracticeView practice =
        widget.practice ?? CoreHost.of(context).practice;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading('Count as practice'),
        Text(
          widget.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: weighted(Typo.body, 600).copyWith(color: p.ink),
        ),
        const SizedBox(height: 14),
        Segmented<int>(
          options: _lengths,
          selected: _minutes,
          label: (int m) => '$m min',
          onChanged: (int m) => setState(() => _minutes = m),
        ),
        const SizedBox(height: 14),
        Ledger(
          children: <Widget>[
            for (final SkillStanding s in practice.skills)
              AppRow(
                flat: true,
                title: s.name,
                subtitle: '${s.level} · ${spanOf(s.minutes)} so far',
                onTap: () => _count(s),
              ),
          ],
        ),
      ],
    );
  }
}

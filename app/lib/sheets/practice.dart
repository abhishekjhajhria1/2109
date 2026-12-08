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
///
/// Drawn in paper since 8 Dec 2026 (ADR-0205): the heat and the calendar are
/// ink at four depths, as a pencil shades, beside their words.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/beat.dart';
import '../core/brain.dart';
import '../core/practice_clock.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/kit.dart' show Heading, drawScale;
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';
import '../shell/shell.dart';
import 'life.dart' show Choice;
import 'skill_form.dart' show showSkillForm;

/// Opens a skill's own sheet, grown out of [origin], under the skill's name.
void showSkill(BuildContext origin, String skill) {
  showGrown(
    origin,
    title: CoreHost.maybeOf(origin)?.practice.find(skill)?.name ?? 'Your skill',
    body: (BuildContext c) => SkillSheet(skill: skill),
  );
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

/// How deep a heat is drawn, from an empty ring (0) to solid ink (1). Ink,
/// not colour: colour means a learning temperature and a day's kind, and a
/// skill's heat is neither, so its word always travels beside the mark (I-35).
double heatDepth(String heat) => switch (heat) {
  'glowing' => 1,
  'hot' => 0.78,
  'warm' => 0.55,
  'cool' => 0.32,
  _ => 0,
};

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

/// "Your skills" on Path: each skill on a card, with its level, hours and
/// heat, and the way to start a session; then the way to add one.
class SkillsBlock extends StatelessWidget {
  const SkillsBlock({super.key, required this.practice});

  final PracticeView practice;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 22),
        // Path's own section heading, until Path itself is redrawn (M5).
        const Heading('Your skills'),
        for (final SkillStanding s in practice.skills) ...<Widget>[
          _SkillCard(standing: s),
          const SizedBox(height: PaperSpace.tileGap),
        ],
        if (practice.skills.isEmpty)
          Padding(
            // Under Path's heading, on its 2 pt inset.
            padding: const EdgeInsets.only(left: 2, bottom: PaperSpace.s1),
            child: Text(
              'Guitar, code, drawing, a language - count the hours and watch '
              'it warm up.',
              style: PaperType.small.copyWith(color: p.inkSoft),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: Transform.translate(
            // The word's own edge lines up with the cards', not its pad's.
            offset: const Offset(-12, 0),
            child: Builder(
              builder: (BuildContext word) => WordButton(
                label: '+  Add a skill',
                onTap: () => showSkillForm(word),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SkillCard extends StatelessWidget {
  const _SkillCard({required this.standing});

  final SkillStanding standing;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final SkillStanding s = standing;
    return ValueListenableBuilder<Running?>(
      valueListenable: PracticeClock.running,
      builder: (BuildContext context, Running? running, _) {
        final bool mine = running?.skill == s.skill;
        final String line = mine
            ? 'Practising now'
            : '${s.level} · ${s.hours} h';
        // The card opens the skill; Start is its own button beside the
        // words, so a screen reader reaches both.
        return Semantics(
          container: true,
          child: PaperPress(
            squish: true,
            label: '${s.name}. $line. ${_capital(s.heat)}. Open',
            onTap: () => showSkill(context, s.skill),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.sheet,
                borderRadius: BorderRadius.circular(PaperRadius.tile),
                border: Border.all(color: p.hairline),
              ),
              child: Padding(
                padding: const EdgeInsets.all(PaperSpace.tilePad),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: ExcludeSemantics(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              s.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: PaperType.focus.copyWith(color: p.ink),
                            ),
                            const SizedBox(height: PaperSpace.s1),
                            Wrap(
                              spacing: PaperSpace.s2,
                              runSpacing: PaperSpace.s1,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                Text(
                                  line,
                                  style:
                                      (mine ? PaperType.label : PaperType.small)
                                          .copyWith(
                                            color: mine ? p.ink : p.inkSoft,
                                          ),
                                ),
                                _HeatMark(heat: s.heat),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: PaperSpace.s3),
                    if (mine)
                      InkButton(
                        label: 'Stop',
                        onTap: () => showSkill(context, s.skill),
                      )
                    else if (running == null)
                      InkButton(
                        label: 'Start',
                        onTap: () {
                          PracticeClock.start(s.skill, s.name);
                          Feel.done();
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

/// A heat's word, with a small mark shaded to its depth.
class _HeatMark extends StatelessWidget {
  const _HeatMark({required this.heat});

  final String heat;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double size = 8 * drawScale(context);
    final double depth = heatDepth(heat);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: depth == 0 ? null : p.ink.withValues(alpha: depth),
            border: depth == 0 ? Border.all(color: p.rule, width: 1.5) : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(_capital(heat), style: PaperType.label.copyWith(color: p.ink)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// A skill's own sheet

/// One skill: where it stands, the clock, the calendar, what it earned. Its
/// name is the grown sheet's title.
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
    final Paper p = Paper.of(context);
    final PracticeView practice =
        this.practice ?? CoreHost.of(context).practice;
    final SkillStanding? s = practice.find(skill);
    if (s == null) {
      // Dropped from another device, or not yet read: say so rather than
      // drawing a skill with no name.
      return Text(
        'This skill is no longer here.',
        style: PaperType.body.copyWith(color: p.inkSoft),
      );
    }
    Widget label(String words) => Padding(
      padding: const EdgeInsets.only(bottom: PaperSpace.s3),
      child: PaperLabel(words, gutter: 0),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _Standing(standing: s),
        const SizedBox(height: PaperSpace.s5),
        _Clock(standing: s, record: record),
        const SizedBox(height: PaperSpace.s6),
        label('The last 26 weeks'),
        Heatmap(calendar: s.calendar, practice: practice, now: DateTime.now()),
        if (s.achievements.isNotEmpty) ...<Widget>[
          const SizedBox(height: PaperSpace.s6),
          label('Earned'),
          _Earned(achievements: s.achievements),
        ],
        // **The skill's journal** (ADR-0159, from Goated): each session's own
        // words - what it worked on, what is next - and a saved lesson that
        // was counted as the practice.
        if (s.journal.isNotEmpty) ...<Widget>[
          const SizedBox(height: PaperSpace.s6),
          label('Journal'),
          _Journal(entries: s.journal),
        ],
        const SizedBox(height: PaperSpace.s6),
        label('Your plan'),
        Text(
          '${s.perWeek == 0 ? 'Whenever you can' : '${s.perWeek} '
                    '${s.perWeek == 1 ? 'day' : 'days'} a week'}'
          '${s.sessionMinutes == 0 ? '' : ', ${spanOf(s.sessionMinutes)} a session'}'
          ' · aiming for ${thousands(s.targetHours)} hours',
          style: PaperType.body.copyWith(color: p.ink),
        ),
        const SizedBox(height: PaperSpace.s3),
        Align(
          alignment: Alignment.centerLeft,
          child: Builder(
            builder: (BuildContext button) => QuietButton(
              label: 'Change the plan',
              onTap: () => showSkillForm(
                button,
                editing: s,
                // Stopped from its own sheet, that sheet has nothing left
                // to show: it goes too, once the form has.
                onRemoved: () => Grown.close(context),
              ),
            ),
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
    final Paper p = Paper.of(context);
    final SkillStanding s = standing;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.sunk,
        borderRadius: BorderRadius.circular(PaperRadius.field),
      ),
      child: Padding(
        padding: const EdgeInsets.all(PaperSpace.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Wrap(
              spacing: PaperSpace.s5,
              runSpacing: PaperSpace.s3,
              children: <Widget>[
                _Figure(value: s.hours, label: 'hours'),
                _Figure(value: s.level, label: 'level'),
                _Figure(value: spanOf(s.weekMinutes), label: 'this week'),
              ],
            ),
            const SizedBox(height: PaperSpace.s4),
            // Towards the reader's goal: a thin line, the figure above says it.
            Semantics(
              label:
                  '${s.hours} of ${thousands(s.targetHours)} hours towards your goal',
              excludeSemantics: true,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(PaperRadius.action),
                child: SizedBox(
                  height: 6,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      ColoredBox(color: p.hairline),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        // At least a sliver once anything is practised, so
                        // the first hour of ten thousand is not drawn as
                        // nothing.
                        widthFactor: s.minutes == 0
                            ? 0
                            : math.max(0.015, s.towardGoal),
                        child: ColoredBox(color: p.ink),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: PaperSpace.s2),
            Text(
              s.nextLevel == null
                  ? '${thousands(s.targetHours)} hours is the goal'
                  : '${spanOf(s.nextLevelMinutes)} to ${s.nextLevel} · '
                        'goal ${thousands(s.targetHours)} h',
              style: PaperType.small.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: PaperSpace.s4),
            Row(
              children: <Widget>[
                _HeatMark(heat: s.heat),
                const SizedBox(width: PaperSpace.s2),
                Flexible(
                  child: Text(
                    _capital(heatSaid(s.heat).split(' - ').last),
                    style: PaperType.small.copyWith(color: p.inkSoft),
                  ),
                ),
              ],
            ),
            if (s.pace != null) ...<Widget>[
              const SizedBox(height: PaperSpace.s2),
              Text(s.pace!, style: PaperType.small.copyWith(color: p.inkSoft)),
            ],
            if (s.next != null) ...<Widget>[
              const SizedBox(height: PaperSpace.s3),
              Text(
                'Next time: ${s.next}',
                style: PaperType.body.copyWith(
                  color: p.ink,
                  fontWeight: FontWeight.w600,
                  fontVariations: const <FontVariation>[
                    FontVariation('wght', 600),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A figure and what it counts.
class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            value,
            style: PaperType.sheet.copyWith(
              color: p.ink,
              fontSize: PaperSize.figure,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          Text(label, style: PaperType.small.copyWith(color: p.inkSoft)),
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
  Beat? _tick;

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
    _tick?.dispose();
    _focus.dispose();
    _next.dispose();
    super.dispose();
  }

  /// Ticks once a second while this skill's clock runs, and not otherwise.
  void _follow() {
    final bool mine = PracticeClock.running.value?.skill == s.skill;
    if (mine && _tick == null) {
      // On the second, and only while the app is in front (ADR-0200).
      _tick = Beat(
        every: const Duration(seconds: 1),
        onBeat: () {
          if (mounted) setState(() {});
        },
      );
    } else if (!mine) {
      _tick?.dispose();
      _tick = null;
    }
    if (mounted) setState(() {});
  }

  void _start() {
    if (PracticeClock.start(s.skill, s.name)) Feel.done();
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
    final Paper p = Paper.of(context);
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
              style: PaperType.sheet.copyWith(
                color: p.ink,
                fontSize: 44,
                height: 1.1,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: PaperSpace.s1),
          Text(
            'Since ${_clockTime(running.since)}',
            textAlign: TextAlign.center,
            style: PaperType.small.copyWith(color: p.inkSoft),
          ),
          const SizedBox(height: PaperSpace.s4),
          InkButton(label: 'Stop', wide: true, onTap: _stop),
          const SizedBox(height: PaperSpace.s2),
          QuietButton(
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
            style: PaperType.small.copyWith(color: p.inkSoft),
          ),
          const SizedBox(height: PaperSpace.s2),
          Wrap(
            spacing: PaperSpace.s2,
            runSpacing: PaperSpace.s2,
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
          const SizedBox(height: PaperSpace.s3),
          Align(
            alignment: Alignment.centerLeft,
            child: QuietButton(label: 'Cancel', onTap: _cancel),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (running != null)
          Padding(
            padding: const EdgeInsets.only(bottom: PaperSpace.s3),
            child: Text(
              '${running.name.isEmpty ? 'Another skill' : running.name} is '
              'running. Stop it first.',
              style: PaperType.small.copyWith(color: p.inkSoft),
            ),
          )
        else
          InkButton(label: 'Start practising', wide: true, onTap: _start),
        const SizedBox(height: PaperSpace.s2),
        QuietButton(
          label: 'Log time you already did',
          onTap: () => setState(() => _logging = true),
        ),
      ],
    );
  }

  Widget _keepForm(BuildContext context) {
    final Paper p = Paper.of(context);
    final int minutes = _minutes!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(spanOf(minutes), style: PaperType.sheet.copyWith(color: p.ink)),
        const SizedBox(height: PaperSpace.s2),
        Wrap(
          spacing: PaperSpace.s2,
          runSpacing: PaperSpace.s2,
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
        const SizedBox(height: PaperSpace.s4),
        PaperField(
          controller: _focus,
          hint: 'What did you work on? (optional)',
        ),
        const SizedBox(height: PaperSpace.s3),
        PaperField(controller: _next, hint: 'Next time, work on… (optional)'),
        const SizedBox(height: PaperSpace.s4),
        InkButton(label: 'Keep ${spanOf(minutes)}', wide: true, onTap: _keep),
        const SizedBox(height: PaperSpace.s2),
        QuietButton(label: 'Keep nothing', onTap: _cancel),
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
    final Paper p = Paper.of(context);
    return Wrap(
      spacing: PaperSpace.s2,
      runSpacing: PaperSpace.s2,
      children: <Widget>[
        // Newest first: what was just earned is what the reader came to see.
        for (final Achievement a in achievements.reversed)
          Semantics(
            label: '${a.name}${a.at == null ? '' : ', ${_date(a.at!)}'}',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: PaperSpace.s3,
                vertical: PaperSpace.s2,
              ),
              decoration: BoxDecoration(
                color: p.sunk,
                borderRadius: BorderRadius.circular(PaperRadius.press),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(a.name, style: PaperType.label.copyWith(color: p.ink)),
                  if (a.at != null)
                    Text(
                      _date(a.at!),
                      style: PaperType.small.copyWith(color: p.inkSoft),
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
/// the deeper the ink, the more minutes. Days still to come this week are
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
    final Paper p = Paper.of(context);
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
    // The calendar's axis is part of the picture: like the squares, it keeps
    // its size whatever the reader's text size is.
    final TextStyle axis = PaperType.small.copyWith(
      color: p.inkFaint,
      fontSize: 12,
      height: 1.2,
    );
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
                            style: axis,
                          ),
                        ),
                  ],
                ),
              ),
              const SizedBox(height: PaperSpace.s1),
              CustomPaint(
                size: Size(box.maxWidth, cell * 7 + gap * 6),
                painter: _HeatPainter(
                  calendar: calendar,
                  today: today,
                  cell: cell,
                  gap: gap,
                  empty: p.sunk,
                  ink: p.ink,
                ),
              ),
              const SizedBox(height: PaperSpace.s2),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      total == 0
                          ? 'Each square is a day.'
                          : '${spanOf(total)} on $days '
                                '${days == 1 ? 'day' : 'days'}',
                      style: PaperType.small.copyWith(color: p.inkSoft),
                    ),
                  ),
                  Text('Less ', textScaler: TextScaler.noScaling, style: axis),
                  for (final int level in <int>[0, 1, 2, 3, 4])
                    Container(
                      width: 10,
                      height: 10,
                      margin: const EdgeInsets.only(left: 2),
                      decoration: BoxDecoration(
                        color: level == 0
                            ? p.sunk
                            : p.ink.withValues(alpha: _depthFor(level)),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  Text(' More', textScaler: TextScaler.noScaling, style: axis),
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

double _depthFor(int level) => switch (level) {
  1 => 0.28,
  2 => 0.5,
  3 => 0.75,
  _ => 1,
};

class _HeatPainter extends CustomPainter {
  _HeatPainter({
    required this.calendar,
    required this.today,
    required this.cell,
    required this.gap,
    required this.empty,
    required this.ink,
  });

  final List<int> calendar;
  final int today;
  final double cell;
  final double gap;
  final Color empty;
  final Color ink;

  final Paint _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final Radius corner = Radius.circular(math.min(3, cell / 4));
    for (int i = 0; i < calendar.length; i++) {
      if (i > today) break;
      final int level = _levelFor(calendar[i]);
      _paint.color = level == 0
          ? empty
          : ink.withValues(alpha: _depthFor(level));
      final double x = (i ~/ 7) * (cell + gap);
      final double y = (i % 7) * (cell + gap);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, cell, cell), corner),
        _paint,
      );
    }
  }

  @override
  bool shouldRepaint(_HeatPainter old) =>
      old.today != today ||
      old.cell != cell ||
      old.ink != ink ||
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
    final Paper p = Paper.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < entries.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: PaperSpace.s3),
            decoration: BoxDecoration(
              border: i == entries.length - 1
                  ? null
                  : Border(bottom: BorderSide(color: p.hairline)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        entries[i].focus ??
                            entries[i].lessonTitle ??
                            'A session',
                        style: PaperType.body.copyWith(color: p.ink),
                      ),
                    ),
                    const SizedBox(width: PaperSpace.s3),
                    Text(
                      '${_days[entries[i].at.weekday - 1]} · '
                      '${spanOf(entries[i].minutes)}',
                      style: PaperType.small.copyWith(color: p.inkSoft),
                    ),
                  ],
                ),
                if (entries[i].next case final String next)
                  Text(
                    'Next time: $next',
                    style: PaperType.small.copyWith(color: p.inkFaint),
                  ),
                if (entries[i].lessonTitle case final String lesson)
                  if (entries[i].focus != null)
                    Text(
                      'Counted from a lesson: $lesson',
                      style: PaperType.small.copyWith(color: p.inkFaint),
                    ),
              ],
            ),
          ),
      ],
    );
  }
}

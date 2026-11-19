/// Goals, sized to the reader's real weeks (ADR-0167).
///
/// On Path, in the place the *Coming* card held: each goal this week in the
/// core's own sentence, a bar for how much of the week's size is done, the
/// check-in when the weeks behind it suggest another size, and - for a goal
/// of the reader's own - one button that counts it once. Every number and
/// sentence is the core's (`goals.rs`); this draws them.
///
/// The sheet adds a goal: what it is, what it is counted by, and how much a
/// week. Nothing is written until *Set the goal*.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/atmosphere.dart';
import '../design/feel.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'life.dart' show Act, Choice;
import 'practice.dart' show Record, spanOf;

/// Opens the sheet that sets a goal, or changes [editing].
void showGoalForm(BuildContext context, {GoalRow? editing}) {
  showSheet(context, (BuildContext c) => GoalForm(editing: editing));
}

/// Writes a goal whole (`WeeklyGoalSet`): what setting, changing, resizing
/// and stopping it all are.
Map<String, Object?> goalFields({
  required String goal,
  required String title,
  required String toward,
  String? skill,
  required int perWeek,
  DateTime? by,
  bool dropped = false,
}) => <String, Object?>{
  'goal': goal,
  'title': title,
  'toward': toward,
  'skill': ?skill,
  'per_week': perWeek,
  'by_ms': ?by?.millisecondsSinceEpoch,
  'dropped': dropped,
};

/// The goals on Path.
class GoalsBlock extends StatelessWidget {
  const GoalsBlock({super.key, required this.goals, this.record});

  final List<GoalRow> goals;

  /// Writes an op; the core by default. A test records the call instead.
  final Record? record;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 22),
        const Heading('Your goals'),
        for (final GoalRow g in goals) ...<Widget>[
          _GoalPane(goal: g, record: record),
          const SizedBox(height: 10),
        ],
        if (goals.isEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 2),
            child: Text(
              'Set how much a week - practice, the gym, study days, or '
              'anything of your own - and each week is counted for you, '
              'with the size checked against your real weeks.',
              style: Typo.sub.copyWith(color: p.inkSoft),
            ),
          ),
        _AddGoal(onTap: () => showGoalForm(context)),
      ],
    );
  }
}

class _GoalPane extends StatelessWidget {
  const _GoalPane({required this.goal, this.record});

  final GoalRow goal;
  final Record? record;

  void _write(BuildContext context, String kind, Map<String, Object?> fields) {
    final Record? given = record;
    if (given != null) {
      given(kind, fields, DateTime.now());
    } else {
      CoreHost.actOn(context).act((Brain brain) => brain.lifeOp(kind, fields));
    }
  }

  void _countOnce(BuildContext context) {
    _write(context, 'weekly_goal_logged', <String, Object?>{'goal': goal.goal});
    Feel.done();
    ShellScope.maybeOf(context)?.say?.call('Counted toward this week');
  }

  /// Takes the check-in's size: the goal written again with it.
  void _useSize(BuildContext context, int size) {
    _write(
      context,
      'weekly_goal',
      goalFields(
        goal: goal.goal,
        title: goal.title,
        toward: goal.toward,
        skill: goal.skill,
        perWeek: size,
        by: goal.by,
      ),
    );
    Feel.captured();
    ShellScope.maybeOf(context)?.say?.call('New size from next week');
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double share = goal.perWeek <= 0
        ? 0
        : (goal.done / goal.perWeek).clamp(0.0, 1.0);
    final bool met = goal.done >= goal.perWeek;
    return Frost(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(goal.title, style: Typo.row.copyWith(color: p.ink)),
              ),
              Semantics(
                button: true,
                label: 'Change ${goal.title}',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => showGoalForm(context, editing: goal),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: M.touch),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        'Change',
                        style: weighted(
                          Typo.sub,
                          600,
                        ).copyWith(color: p.accent),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(goal.said, style: Typo.sub.copyWith(color: p.inkSoft)),
          const SizedBox(height: 10),
          Semantics(
            label: met
                ? 'Done for the week'
                : '${(share * 100).round()} percent of this week',
            excludeSemantics: true,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 6,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    ColoredBox(color: p.inkFaint.withValues(alpha: 0.25)),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: share,
                      child: ColoredBox(color: p.accent),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (goal.checkIn case final String check) ...<Widget>[
            const SizedBox(height: 10),
            Text(check, style: Typo.sub.copyWith(color: p.ink)),
            if (goal.suggested case final int size) ...<Widget>[
              const SizedBox(height: 10),
              Act(
                label: 'Use ${sizeWords(goal.unit, size)} a week',
                onTap: () => _useSize(context, size),
              ),
            ],
          ],
          if (goal.own) ...<Widget>[
            const SizedBox(height: 12),
            Act(label: 'Done once', onTap: () => _countOnce(context)),
          ],
        ],
      ),
    );
  }
}

class _AddGoal extends StatelessWidget {
  const _AddGoal({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    return Semantics(
      button: true,
      label: 'Set a goal',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: M.touch * k),
          alignment: Alignment.centerLeft,
          child: Text(
            '+  Set a goal',
            style: weighted(Typo.body, 600).copyWith(color: p.accent),
          ),
        ),
      ),
    );
  }
}

/// An amount in a goal's unit, as the buttons say it.
String sizeWords(String unit, int n) => switch (unit) {
  'minutes' => spanOf(n),
  'sessions' => n == 1 ? '1 session' : '$n sessions',
  'days' => n == 1 ? '1 day' : '$n days',
  _ => n == 1 ? 'once' : '$n times',
};

/// What a goal is counted by, as the form offers it.
enum _By {
  skill('A skill', 'minutes'),
  exercise('The gym', 'sessions'),
  study('Study days', 'days'),
  own('My own', 'times');

  const _By(this.label, this.unit);
  final String label;
  final String unit;

  String get toward => switch (this) {
    _By.skill => 'skill',
    _By.exercise => 'exercise',
    _By.study => 'study',
    _By.own => 'own',
  };

  List<int> get sizes => switch (this) {
    _By.skill => const <int>[60, 120, 180, 300, 420],
    _By.exercise => const <int>[2, 3, 4, 5],
    _By.study => const <int>[3, 4, 5, 6],
    _By.own => const <int>[2, 3, 5, 7],
  };

  int get usual => switch (this) {
    _By.skill => 180,
    _By.exercise => 3,
    _By.study => 5,
    _By.own => 3,
  };

  String sizeLabel(int n) => sizeWords(unit, n);

  static _By of(String toward) => switch (toward) {
    'skill' => _By.skill,
    'exercise' => _By.exercise,
    'study' => _By.study,
    _ => _By.own,
  };
}

/// Sets a goal, or changes or stops [editing] (ADR-0167).
class GoalForm extends StatefulWidget {
  const GoalForm({super.key, this.record, this.editing});

  /// Writes the op; the core by default.
  final Record? record;

  /// The goal being changed, or null for a new one.
  final GoalRow? editing;

  @override
  State<GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<GoalForm> {
  late final TextEditingController _title = TextEditingController(
    text: widget.editing?.title ?? '',
  );
  late _By _by = _By.of(widget.editing?.toward ?? 'own');
  late int _size = widget.editing?.perWeek ?? _By.own.usual;
  late String? _skill = widget.editing?.skill;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _save(List<SkillStanding> skills, {bool drop = false}) {
    final String title = _title.text.trim();
    final ShellScope? shell = ShellScope.maybeOf(context);
    if (title.isEmpty) {
      shell?.say?.call('Give the goal a name first');
      return;
    }
    final String? skill = _by == _By.skill
        ? (_skill ?? (skills.isEmpty ? null : skills.first.skill))
        : null;
    if (_by == _By.skill && skill == null) {
      shell?.say?.call('Add a skill on Path first, then count a goal by it');
      return;
    }
    final Map<String, Object?> fields = goalFields(
      goal:
          widget.editing?.goal ??
          DateTime.now().microsecondsSinceEpoch.toRadixString(36),
      title: title,
      toward: _by.toward,
      skill: skill,
      perWeek: _size,
      by: widget.editing?.by,
      dropped: drop,
    );
    final Record? record = widget.record;
    if (record != null) {
      record('weekly_goal', fields, DateTime.now());
    } else {
      CoreHost.actOn(
        context,
      ).act((Brain brain) => brain.lifeOp('weekly_goal', fields));
    }
    Feel.captured();
    shell?.say?.call(
      drop
          ? '$title stopped - what you did stays in your history'
          : widget.editing == null
          ? '$title set - counted each week'
          : 'Goal changed',
    );
    shell?.dismissTop();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final List<SkillStanding> skills =
        CoreHost.maybeOf(context)?.practice.skills ?? const <SkillStanding>[];
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(text, style: Typo.sub.copyWith(color: p.inkSoft)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Heading(widget.editing == null ? 'Set a goal' : 'Change the goal'),
        Writing(
          controller: _title,
          hint: 'Your goal, e.g. Read 20 pages',
          autofocus: widget.editing == null,
        ),
        label('Counted by'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final _By by in _By.values)
              Choice(
                label: by.label,
                on: _by == by,
                onTap: () => setState(() {
                  _by = by;
                  _size = by.usual;
                }),
              ),
          ],
        ),
        if (_by == _By.skill) ...<Widget>[
          label('Which skill'),
          if (skills.isEmpty)
            Text(
              'No skill yet. Add one on Path, and its practice counts here.',
              style: Typo.sub.copyWith(color: p.inkSoft),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final SkillStanding s in skills)
                  Choice(
                    label: s.name,
                    on: (_skill ?? skills.first.skill) == s.skill,
                    onTap: () => setState(() => _skill = s.skill),
                  ),
              ],
            ),
        ],
        label('A week'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final int n in _by.sizes)
              Choice(
                label: _by.sizeLabel(n),
                on: _size == n,
                onTap: () => setState(() => _size = n),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Each Sunday the size is checked against what you really did, and '
          'a better one is offered if it fits. Nothing breaks if a week is '
          'quiet.',
          style: Typo.sub.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 22),
        Act(
          label: widget.editing == null ? 'Set the goal' : 'Save',
          main: true,
          onTap: () => _save(skills),
        ),
        if (widget.editing != null) ...<Widget>[
          const SizedBox(height: 8),
          Act(label: 'Stop this goal', onTap: () => _save(skills, drop: true)),
        ],
      ],
    );
  }
}

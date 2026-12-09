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
import '../design/feel.dart';
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/shell.dart';
import 'practice.dart' show Record, spanOf;

/// Opens the sheet that sets a goal, or changes [editing], grown out of
/// [origin].
void showGoalForm(BuildContext origin, {GoalRow? editing}) {
  showFormSheet(
    origin,
    title: editing == null ? 'Set a goal' : 'Change the goal',
    form: (BuildContext c) => GoalForm(editing: editing),
  );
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
    final Paper p = Paper.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: PaperSpace.s5),
        const PaperLabel('Your goals', gutter: 0),
        const SizedBox(height: PaperSpace.s3),
        for (final GoalRow g in goals) ...<Widget>[
          _GoalCard(goal: g, record: record),
          const SizedBox(height: PaperSpace.tileGap),
        ],
        if (goals.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: PaperSpace.s1),
            child: Text(
              'Set how much a week - practice, the gym, study days, or '
              'anything of your own - and each week is counted for you, '
              'with the size checked against your real weeks.',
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
                label: '+  Set a goal',
                onTap: () => showGoalForm(word),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One goal: its name, the core's sentence, how much of the week is done,
/// and the check-in's offer. On a sheet card, as a skill is (ADR-0198).
class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.goal, this.record});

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
    Feel.done();
    ShellScope.maybeOf(context)?.say?.call('New size from next week');
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double share = goal.perWeek <= 0
        ? 0
        : (goal.done / goal.perWeek).clamp(0.0, 1.0);
    final bool met = goal.done >= goal.perWeek;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.sheet,
        borderRadius: BorderRadius.circular(PaperRadius.tile),
        border: Border.all(color: p.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          PaperSpace.tilePad,
          PaperSpace.s1,
          PaperSpace.s1,
          PaperSpace.tilePad,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // On one baseline: centred, the larger title sat lower than its
            // Change.
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Expanded(
                  child: Text(
                    goal.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: PaperType.focus.copyWith(color: p.ink),
                  ),
                ),
                Builder(
                  builder: (BuildContext word) => Semantics(
                    label: 'Change ${goal.title}',
                    excludeSemantics: true,
                    button: true,
                    child: WordButton(
                      label: 'Change',
                      onTap: () => showGoalForm(word, editing: goal),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: PaperSpace.s3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    goal.said,
                    style: PaperType.small.copyWith(color: p.inkSoft),
                  ),
                  const SizedBox(height: PaperSpace.s3),
                  Semantics(
                    label: met
                        ? 'Done for the week'
                        : '${(share * 100).round()} percent of this week',
                    excludeSemantics: true,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(PaperRadius.action),
                      child: SizedBox(
                        height: 6,
                        child: Stack(
                          fit: StackFit.expand,
                          children: <Widget>[
                            ColoredBox(color: p.sunk),
                            FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: share,
                              child: ColoredBox(color: p.ink),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (goal.checkIn case final String check) ...<Widget>[
                    const SizedBox(height: PaperSpace.s3),
                    Text(check, style: PaperType.small.copyWith(color: p.ink)),
                    if (goal.suggested case final int size) ...<Widget>[
                      const SizedBox(height: PaperSpace.s3),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: QuietButton(
                          label: 'Use ${sizeWords(goal.unit, size)} a week',
                          onTap: () => _useSize(context, size),
                        ),
                      ),
                    ],
                  ],
                  if (goal.own) ...<Widget>[
                    const SizedBox(height: PaperSpace.s3),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: QuietButton(
                        label: 'Done once',
                        onTap: () => _countOnce(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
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

  void _typed() => setState(() {});

  @override
  void initState() {
    super.initState();
    _title.addListener(_typed);
  }

  /// The skill a goal counted by skill is counted by: the one picked, or
  /// the first there is.
  String? _skillOf(List<SkillStanding> skills) => _by == _By.skill
      ? (_skill ?? (skills.isEmpty ? null : skills.first.skill))
      : null;

  /// A name, and a skill when it is counted by one.
  bool _ready(List<SkillStanding> skills) =>
      _title.text.trim().isNotEmpty &&
      (_by != _By.skill || _skillOf(skills) != null);

  void _save(List<SkillStanding> skills, {bool drop = false}) {
    if (!drop && !_ready(skills)) return;
    final String title = _title.text.trim();
    final Map<String, Object?> fields = goalFields(
      goal:
          widget.editing?.goal ??
          DateTime.now().microsecondsSinceEpoch.toRadixString(36),
      title: title,
      toward: _by.toward,
      skill: _skillOf(skills),
      perWeek: _size,
      by: widget.editing?.by,
      dropped: drop,
    );
    final Record? record = widget.record;
    if (record != null) {
      record('weekly_goal', fields, DateTime.now());
    } else if (!sheetWrite(
      CoreHost.maybeActOn(context),
      (Brain brain) => brain.lifeOp('weekly_goal', fields),
    )) {
      return;
    }
    sheetDone(
      context,
      drop
          ? '$title stopped - what you did stays in your history'
          : widget.editing == null
          ? '$title set - counted each week'
          : 'Goal changed',
    );
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final List<SkillStanding> skills =
        CoreHost.maybeOf(context)?.practice.skills ?? const <SkillStanding>[];
    final Widget soft = Text(
      'Each Sunday the size is checked against what you really did, and '
      'a better one is offered if it fits. Nothing breaks if a week is '
      'quiet.',
      style: PaperType.small.copyWith(color: p.inkSoft),
    );
    return FormSheet(
      foot: FormFoot(
        save: widget.editing == null ? 'Set the goal' : 'Save',
        onSave: _ready(skills) ? () => _save(skills) : null,
        also: widget.editing == null
            ? null
            : QuietButton(
                label: 'Stop this goal',
                onTap: () => _save(skills, drop: true),
              ),
      ),
      children: <Widget>[
        PaperField(
          controller: _title,
          label: 'Your goal',
          hint: 'e.g. Read 20 pages',
          autofocus: widget.editing == null,
        ),
        PaperChoice<_By>(
          label: 'Counted by',
          options: <(_By, String)>[
            for (final _By by in _By.values) (by, by.label),
          ],
          chosen: _by,
          onChoose: (_By by) => setState(() {
            _by = by;
            _size = by.usual;
          }),
        ),
        if (_by == _By.skill)
          if (skills.isEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const FieldLabel('Which skill'),
                Text(
                  'No skill yet. Add one on Path, and its practice counts '
                  'here.',
                  style: PaperType.small.copyWith(color: p.inkSoft),
                ),
              ],
            )
          else
            PaperChoice<String>(
              label: 'Which skill',
              options: <(String, String)>[
                for (final SkillStanding s in skills) (s.skill, s.name),
              ],
              chosen: _skill ?? skills.first.skill,
              onChoose: (String skill) => setState(() => _skill = skill),
            ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PaperChoice<int>(
              label: 'A week',
              options: <(int, String)>[
                for (final int n in _by.sizes) (n, _by.sizeLabel(n)),
              ],
              chosen: _size,
              onChoose: (int n) => setState(() => _size = n),
            ),
            const SizedBox(height: PaperSpace.s3),
            soft,
          ],
        ),
      ],
    );
  }
}

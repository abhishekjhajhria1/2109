/// A skill's own sheets (ADR-0153, ADR-0159): adding or changing a skill,
/// and counting a saved lesson as practice.
///
/// Moved out of `practice.dart` on 7 Dec 2026 (ADR-0198), where the skill
/// page itself stays.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/practice_clock.dart';
import '../core/view.dart';
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';
import 'practice.dart' show Record, spanOf, thousands;

/// Counts a saved lesson - a video, a Reel, a page - as practice towards a
/// skill (ADR-0159, from Goated): the reader picks how long and the skill,
/// and the session is written with the lesson beside it, so the skill's
/// journal says what it was spent on. Grows out of [origin].
void showCountAsPractice(
  BuildContext origin, {
  required String capture,
  required String title,
}) {
  showGrown(
    origin,
    title: 'Count as practice',
    body: (BuildContext _) => CountAsPractice(capture: capture, title: title),
  );
}

/// The chooser behind [showCountAsPractice]: how long, as a choice, then
/// the skills as a picker - a tap on a skill counts it.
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

  Pick? _count(SkillStanding s) {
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
    } else if (!sheetWrite(
      CoreHost.maybeActOn(context),
      (Brain brain) => brain.lifeOp('practised', fields, at: at),
    )) {
      return null;
    }
    return Pick('Counted ${spanOf(_minutes)} of ${s.name}.');
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final PracticeView practice =
        widget.practice ?? CoreHost.of(context).practice;
    return PickerSheet<SkillStanding>(
      lead: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            widget.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: PaperType.body.copyWith(
              color: p.ink,
              fontWeight: FontWeight.w600,
              fontVariations: const <FontVariation>[FontVariation('wght', 600)],
            ),
          ),
          const SizedBox(height: PaperSpace.s3),
          PaperChoice<int>(
            label: 'How long',
            options: <(int, String)>[
              for (final int m in _lengths) (m, '$m min'),
            ],
            chosen: _minutes,
            onChoose: (int m) => setState(() => _minutes = m),
          ),
        ],
      ),
      options: <PickerOption<SkillStanding>>[
        for (final SkillStanding s in practice.skills)
          PickerOption<SkillStanding>(
            s,
            s.name,
            sub: '${s.level} · ${spanOf(s.minutes)} so far',
          ),
      ],
      onPick: _count,
    );
  }
}

// ---------------------------------------------------------------------------
// Adding or changing a skill

/// Opens the sheet that adds a skill, or changes [editing], grown out of
/// [origin]. [onRemoved] runs once a stopped skill's form has gone home:
/// the skill's own sheet passes it to go too, as nothing is left to show.
void showSkillForm(
  BuildContext origin, {
  SkillStanding? editing,
  VoidCallback? onRemoved,
}) {
  showFormSheet(
    origin,
    title: editing == null ? 'Add a skill' : 'Change the plan',
    form: (BuildContext c) => SkillForm(editing: editing, onRemoved: onRemoved),
  );
}

/// What the skill is, the goal in hours, and how often - or, for a skill
/// already on the list, the same three to change, and the way to stop.
class SkillForm extends StatefulWidget {
  const SkillForm({super.key, this.editing, this.record, this.onRemoved});

  final SkillStanding? editing;

  /// Where the skill is written, for a test with no core.
  final Record? record;

  /// After a stopped skill's form has gone: what else should go with it.
  final VoidCallback? onRemoved;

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
  void initState() {
    super.initState();
    _name.addListener(_typed);
  }

  void _typed() => setState(() {});

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save({bool drop = false}) {
    final String name = _name.text.trim();
    if (name.isEmpty) return;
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
    } else if (!sheetWrite(
      CoreHost.maybeActOn(context),
      (Brain brain) => brain.lifeOp('skill', fields),
    )) {
      return;
    }
    if (drop && PracticeClock.running.value?.skill == skill) {
      PracticeClock.clear();
    }
    sheetDone(
      context,
      drop
          ? '$name is off your skills - its hours stay in your history'
          : widget.editing == null
          ? '$name added'
          : 'Plan changed',
      then: drop ? widget.onRemoved : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool editing = widget.editing != null;
    return FormSheet(
      foot: FormFoot(
        save: editing ? 'Save' : 'Add the skill',
        onSave: _name.text.trim().isEmpty ? null : _save,
        also: editing
            ? QuietButton(
                label: 'Stop tracking it',
                onTap: () => _save(drop: true),
              )
            : null,
      ),
      children: <Widget>[
        PaperField(
          controller: _name,
          label: 'What you practise',
          hint: 'e.g. Guitar',
          autofocus: !editing,
        ),
        PaperChoice<int>(
          label: 'Your goal',
          options: <(int, String)>[
            for (final int h in <int>[100, 1000, 10000])
              (h, '${thousands(h)} hours'),
          ],
          chosen: _goal,
          onChoose: (int h) => setState(() => _goal = h),
        ),
        PaperChoice<int>(
          label: 'Days a week',
          options: <(int, String)>[
            for (final int n in <int>[1, 2, 3, 4, 5, 6, 7]) (n, '$n'),
          ],
          chosen: _days,
          onChoose: (int n) => setState(() => _days = n),
        ),
        PaperChoice<int>(
          label: 'A session',
          options: <(int, String)>[
            for (final int n in <int>[15, 30, 45, 60, 90, 120]) (n, spanOf(n)),
          ],
          chosen: _minutes,
          onChoose: (int n) => setState(() => _minutes = n),
        ),
      ],
    );
  }
}

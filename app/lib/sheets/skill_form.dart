/// A skill's own sheets (ADR-0159): counting a saved lesson as practice.
///
/// Moved out of `practice.dart` on 7 Dec 2026 (ADR-0198), where the skill
/// page itself stays.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';
import 'practice.dart' show Record, spanOf;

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

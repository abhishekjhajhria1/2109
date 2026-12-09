/// What's in the way of a task that keeps moving (ADR-0145).
///
/// Asked only of a task moved to later again and again, and without
/// judgement: the fix depends on why. A picker (ADR-0198) - the four
/// answers are rows, and a tap writes the obstacle, closes and says the plan
/// changes to fit. Moved out of `life.dart` on 7 Dec 2026.
library;

import 'package:flutter/widgets.dart';

import '../core/life.dart' show AskLine;
import '../core/brain.dart';
import '../core/view.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';

/// Asks what is in the way of [ask]'s task, growing out of [origin].
void showWhatsInTheWay(BuildContext origin, AskLine ask) {
  showGrown(
    origin,
    title: "What's in the way?",
    body: (BuildContext c) => InTheWaySheet(ask: ask),
  );
}

class InTheWaySheet extends StatelessWidget {
  const InTheWaySheet({super.key, required this.ask, this.write});

  final AskLine ask;

  /// The obstacle's wire word, in place of the core, in a test.
  final ValueChanged<String>? write;

  static const List<(String, String)> answers = <(String, String)>[
    ('too_big', 'It feels too big'),
    ('too_tired', "I'm too tired"),
    ('no_start', "I don't know where to start"),
    ('other', 'Something else'),
  ];

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final CoreHostState? host = CoreHost.maybeActOn(context);
    return PickerSheet<String>(
      lead: Text(
        '“${ask.title}” has moved ${ask.laters} times. No judgement: '
        'the fix depends on why.',
        style: PaperType.body.copyWith(color: p.ink, height: 1.5),
      ),
      options: <PickerOption<String>>[
        for (final (String wire, String word) in answers)
          PickerOption<String>(wire, word),
      ],
      onPick: (String wire) {
        final ValueChanged<String>? given = write;
        if (given != null) {
          given(wire);
        } else if (!sheetWrite(
          host,
          (Brain brain) => brain.lifeOp('obstacle', <String, Object?>{
            'task': ask.task,
            'obstacle': wire,
          }),
        )) {
          return null;
        }
        return const Pick('Got it. The plan changes to fit.');
      },
    );
  }
}

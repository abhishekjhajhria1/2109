/// What can wait, when the day holds more than it has room for (ADR-0169,
/// plan step M36).
///
/// In *Needs you* (ADR-0184), under what else waits: the core's sentence (*"2
/// things can wait, so today fits."*), then each task with why - *"Due Friday,
/// and today is full"* - and **Bring back** where today still has a free time
/// for it. The tap writes the task again with that time, so it is placed there
/// and the rest of the day flows around it. Nothing due today or overdue is
/// ever here: the core never says those can wait.
///
/// Every word and every time is the core's; this draws them. Absent on a
/// day that fits, which is most days.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../core/when.dart';
import '../design/feel.dart';
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/shell.dart';

/// Brings a waiting task back to its free time; the core by default. A test
/// records the call instead.
typedef BringBack = void Function(Waiting waiting);

/// The section's rows: the core's sentence, what it means, and each task
/// that can wait. Nothing at all on a day that fits.
class CanWait extends StatelessWidget {
  const CanWait({super.key, required this.day, this.onBringBack});

  final DayView day;
  final BringBack? onBringBack;

  void _bringBack(BuildContext context, Waiting w) {
    final DateTime? back = w.back;
    if (back == null) return;
    final BringBack? given = onBringBack;
    if (given != null) {
      given(w);
    } else if (!sheetWrite(CoreHost.maybeActOn(context), (Brain brain) {
      final String op = brain.bringBack(w.task, back, DateTime.now());
      if (op != 'null') brain.append(op);
    })) {
      return;
    }
    Feel.done();
    ShellScope.maybeOf(context)?.say?.call('Back today at ${clockSaid(back)}');
  }

  @override
  Widget build(BuildContext context) {
    final String? said = day.canWaitSaid;
    if (day.canWait.isEmpty || said == null) return const SizedBox.shrink();
    final Paper p = Paper.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SizedBox(height: PaperSpace.s3),
        Text(said, style: PaperType.body.copyWith(color: p.ink)),
        Text(
          'Moved out of today so the rest fits. Nothing due today is here.',
          style: PaperType.small.copyWith(color: p.inkSoft),
        ),
        for (final Waiting w in day.canWait)
          PaperRow(
            title: w.title,
            sub: w.why,
            subLines: 2,
            trailing: w.back == null
                ? null
                : Semantics(
                    button: true,
                    label: 'Bring ${w.title} back to today',
                    excludeSemantics: true,
                    child: WordButton(
                      label: 'Bring back',
                      onTap: () => _bringBack(context, w),
                    ),
                  ),
          ),
      ],
    );
  }
}

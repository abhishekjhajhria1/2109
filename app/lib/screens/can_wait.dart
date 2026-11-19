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
import '../design/atmosphere.dart';
import '../design/feel.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/shell.dart';

/// Brings a waiting task back to its free time; the core by default. A test
/// records the call instead.
typedef BringBack = void Function(Waiting waiting);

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
    } else {
      CoreHost.actOn(context).act((Brain brain) {
        final String op = brain.bringBack(w.task, back, DateTime.now());
        if (op != 'null') brain.append(op);
      });
    }
    Feel.captured();
    ShellScope.maybeOf(context)?.say?.call('Back today at ${clockSaid(back)}');
  }

  @override
  Widget build(BuildContext context) {
    final String? said = day.canWaitSaid;
    if (day.canWait.isEmpty || said == null) return const SizedBox.shrink();
    final Palette p = Skin.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Frost(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(said, style: weighted(Typo.row, 600).copyWith(color: p.ink)),
            const SizedBox(height: 2),
            Text(
              'Moved out of today so the rest fits. Nothing due today is here.',
              style: Typo.sub.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 6),
            Ledger(
              top: false,
              children: <Widget>[
                for (final Waiting w in day.canWait)
                  AppRow(
                    flat: true,
                    chevron: false,
                    title: w.title,
                    subtitle: w.why,
                    subtitleLines: 2,
                    trailing: w.back == null
                        ? null
                        : Semantics(
                            button: true,
                            label: 'Bring ${w.title} back to today',
                            excludeSemantics: true,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _bringBack(context, w),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: M.touch,
                                  minWidth: 72,
                                ),
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    'Bring back',
                                    style: weighted(
                                      Typo.sub,
                                      600,
                                    ).copyWith(color: p.accent),
                                  ),
                                ),
                              ),
                            ),
                          ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// What happens to a saved thing next: back later, or done with.
///
/// **The same three times the browser offers**, worked out the same way
/// (`core/when.dart`), each saying the moment it sets (ADR-0044). Then the two
/// other honest answers — done with it, and no reminder after all — and none of
/// them louder than the rest, because which one is right is the reader's to say
/// (ADR-0068). One tap writes the op and closes the sheet; there is no Save to
/// forget and no half-made choice to leave behind.
///
/// A picker (ADR-0198). The *What is this about?* block above the answers is
/// still the old look's (`ask.dart`), shared with the concept sheet and the
/// desk, until they convert.
library;

import 'package:flutter/widgets.dart';

import '../core/brain.dart';
import '../core/view.dart';
import '../core/when.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';
import 'ask.dart';

/// Opens the choice for [capture], called [title] on screen, growing out of
/// [origin].
///
/// [current] is when it already comes back, if it does, so the sheet can say
/// so and offer to stop asking.
void showRemind(
  BuildContext origin, {
  required String capture,
  required String title,
  DateTime? current,
}) {
  showGrown(
    origin,
    title: 'What happens to it',
    body: (BuildContext c) =>
        RemindSheet(capture: capture, title: title, current: current),
  );
}

/// Which answer: a time to come back, done with it, or no reminder.
typedef RemindAnswer = (String, DateTime?);

/// Five answers, one tap each.
class RemindSheet extends StatelessWidget {
  const RemindSheet({
    super.key,
    required this.capture,
    required this.title,
    this.current,
    this.write,
  });

  /// The capture the answer is about.
  final String capture;

  /// What it is called, so the reader knows which one they are deciding.
  final String title;

  /// When it already comes back, if it does.
  final DateTime? current;

  /// The answer - `remind` with its time, `archived` or `clear` - in place
  /// of the core, in a test.
  final void Function(String answer, DateTime? when)? write;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final DateTime now = DateTime.now();
    final DateTime? back = current;
    final CoreHostState? host = CoreHost.maybeActOn(context);

    return PickerSheet<RemindAnswer>(
      lead: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: PaperType.body.copyWith(color: p.ink),
          ),
          if (back != null)
            Text(
              backWhen(back, now),
              style: PaperType.small.copyWith(color: p.inkSoft),
            ),
          // What this actually is. Not remembering why a thing was saved is
          // most of how a saved thing goes stale, and the title alone rarely
          // says (ADR-0070).
          const SizedBox(height: PaperSpace.s4),
          AiSaid(
            about: Asking.capture,
            subject: capture,
            offer: 'What is this about?',
          ),
        ],
      ),
      options: <PickerOption<RemindAnswer>>[
        for (final WhenChoice choice in whenChoices(now))
          PickerOption<RemindAnswer>(
            ('remind', choice.when),
            choice.label,
            sub: choice.says,
          ),
        const PickerOption<RemindAnswer>(
          ('archived', null),
          'Done with it',
          sub: 'Archive it. Done with is a real answer.',
        ),
        if (back != null)
          const PickerOption<RemindAnswer>(
            ('clear', null),
            'No reminder',
            sub: 'Stop asking about it',
          ),
      ],
      onPick: (RemindAnswer answer) {
        final (String kind, DateTime? time) = answer;
        final void Function(String, DateTime?)? given = write;
        if (given != null) {
          given(kind, time);
        } else if (!sheetWrite(host, (Brain brain) {
          final DateTime at = DateTime.now();
          switch (kind) {
            case 'remind':
              brain.remind(capture, when: time!, at: at);
            case 'archived':
              brain.triage(capture, 'archived', at);
            default:
              brain.clearReminder(capture, at);
          }
        })) {
          return null;
        }
        return Pick(switch (kind) {
          'remind' => 'Back ${daySaid(time!, DateTime.now())}',
          'archived' => 'Archived',
          _ => 'Reminder off',
        });
      },
    );
  }
}

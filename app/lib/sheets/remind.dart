/// What happens to a saved thing next: back later, or done with.
///
/// **The same three times the browser offers**, worked out the same way
/// (`core/when.dart`), each saying the moment it sets (ADR-0044). Then the two
/// other honest answers — done with it, and no reminder after all — and none of
/// them louder than the rest, because which one is right is the reader's to say
/// (ADR-0068). One tap writes the op and closes the sheet; there is no Save to
/// forget and no half-made choice to leave behind.
library;

import 'package:flutter/widgets.dart';

import '../core/brain.dart';
import '../core/view.dart';
import '../core/when.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'ask.dart';

/// Opens the choice for [capture], called [title] on screen.
///
/// [current] is when it already comes back, if it does, so the sheet can say
/// so and offer to stop asking.
void showRemind(
  BuildContext context, {
  required String capture,
  required String title,
  DateTime? current,
}) {
  showSheet(
    context,
    (BuildContext c) =>
        RemindSheet(capture: capture, title: title, current: current),
  );
}

/// Five answers, one tap each.
class RemindSheet extends StatelessWidget {
  const RemindSheet({
    super.key,
    required this.capture,
    required this.title,
    this.current,
  });

  /// The capture the answer is about.
  final String capture;

  /// What it is called, so the reader knows which one they are deciding.
  final String title;

  /// When it already comes back, if it does.
  final DateTime? current;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final DateTime now = DateTime.now();
    final DateTime? back = current;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading('What happens to it'),
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Typo.body.copyWith(color: p.ink),
        ),
        if (back != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              backWhen(back, now),
              style: Typo.body.copyWith(color: p.inkSoft),
            ),
          ),
        // What this actually is. Not remembering why a thing was saved is most
        // of how a saved thing goes stale, and the title alone rarely says
        // (ADR-0070).
        const SizedBox(height: 16),
        AiSaid(
          about: Asking.capture,
          subject: capture,
          offer: 'What is this about?',
        ),
        const SizedBox(height: 16),
        Ledger(
          children: <Widget>[
            for (final WhenChoice choice in whenChoices(now))
              AppRow(
                flat: true,
                chevron: false,
                title: choice.label,
                subtitle: choice.says,
                onTap: () => _answer(
                  context,
                  (Brain brain) => brain.remind(
                    capture,
                    when: choice.when,
                    at: DateTime.now(),
                  ),
                ),
              ),
            AppRow(
              flat: true,
              chevron: false,
              title: 'Done with it',
              subtitle: 'Archive it. Done with is a real answer.',
              onTap: () => _answer(
                context,
                (Brain brain) =>
                    brain.triage(capture, 'archived', DateTime.now()),
              ),
            ),
            if (back != null)
              AppRow(
                flat: true,
                chevron: false,
                title: 'No reminder',
                subtitle: 'Stop asking about it',
                onTap: () => _answer(
                  context,
                  (Brain brain) => brain.clearReminder(capture, DateTime.now()),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Writes the answer through the one write path, then closes.
  static void _answer(BuildContext context, void Function(Brain) op) {
    CoreHost.actOn(context).act(op);
    ShellScope.of(context).dismissTop();
  }
}

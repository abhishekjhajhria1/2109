/// Panes on the page, and the colour of a kind of block in the day.
///
/// ADR-0152 put first light and frosted glass here; ADR-0156 took them out
/// again at the owner's word ("minimal and cool, inspired from earlier
/// design"), leaving glass to the bar alone. What stays:
///
/// - [Frost]: a plain pane - surface, hairline, no glow, no blur.
/// - [kindTint]: the colour of a kind of thing in the day - a class, study,
///   the gym, practice, the reader's own - always beside the word that says
///   it, never alone (I-35).
library;


import 'package:flutter/widgets.dart';

import 'metrics.dart';
import 'skin.dart';
import 'tokens.dart';

/// A pane on the page (ADR-0156): the surface, a hairline round it, no
/// glow and no blur.
///
/// It was frost over first light (ADR-0152); the owner asked for the app to
/// be minimal and calm again, "inspired from earlier design", with glass left
/// to the bar. The name stays so every pane changed at once.
class Frost extends StatelessWidget {
  const Frost({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = R.card,
    this.blur = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// Kept for callers; a pane is never blurred now.
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: MediaQuery.highContrastOf(context) ? p.rule : p.ruleSoft,
          width: M.hair * 2,
        ),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// The colour of a kind of block in the day, or null for a kind with none
/// (a rest, a break, a review, which keep the ground). Always drawn beside
/// the block's own words (I-35).
Color? kindTint(BuildContext context, String kind) {
  final bool dark = Skin.of(context).isDark;
  return switch (kind) {
    'class' => dark ? const Color(0xFF7FB2F0) : const Color(0xFF2F6FC2),
    'learn' ||
    'study' => dark ? const Color(0xFFB9A2F2) : const Color(0xFF6A4BC4),
    'exercise' => dark ? const Color(0xFF6FD3C4) : const Color(0xFF1C7F72),
    'practice' => dark ? const Color(0xFFF0C26B) : const Color(0xFF9A6200),
    'task' => dark ? const Color(0xFFEFA3BE) : const Color(0xFFB0416C),
    'busy' => dark ? const Color(0xFF8C91A8) : const Color(0xFF7A7F8C),
    _ => null,
  };
}

/// The word for a kind, when its colour is drawn: what the tint means.
String? kindWord(String kind) => switch (kind) {
  'class' => 'Class',
  'learn' || 'study' => 'Study',
  'exercise' => 'Exercise',
  'practice' => 'Practice',
  'task' => 'Task',
  'busy' => 'Busy',
  _ => null,
};

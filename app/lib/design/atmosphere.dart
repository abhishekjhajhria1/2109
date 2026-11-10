/// Panes on the frost, and the colour of a kind of block in the day.
///
/// ADR-0152 put first light and frosted glass here; ADR-0156 took them out;
/// ADR-0159 brought frost back over a moving light (`light.dart`), the look
/// the owner chose on the design canvas. What is here:
///
/// - [Frost]: a translucent pane with a rim - no blur of its own, because
///   the light under it is already frosted.
/// - [kindTint]: the colour of a kind of thing in the day - a class, study,
///   the gym, practice, the reader's own - always beside the word that says
///   it, never alone (I-35).
library;

import 'package:flutter/widgets.dart';

import '../shell/prefs.dart';

import 'metrics.dart';
import 'skin.dart';
import 'tokens.dart';

/// A pane on the frost (ADR-0159): translucent, so the moving light shows
/// through it, with a rim lighter than the pane.
///
/// ADR-0152 made panes frost over first light, ADR-0156 made them solid
/// paper; the owner chose frost over moving light on the design canvas.
/// [strong] is the pane that leads a screen - the Now card - a step more
/// opaque. **High contrast turns every pane solid**, with a rule round it:
/// translucency is the first thing a reader who asked for contrast loses.
/// Whether panes are drawn solid rather than as glass: under high contrast,
/// and on Paper - the earlier look's cards (ADR-0161).
bool solidPanes(BuildContext context) =>
    MediaQuery.highContrastOf(context) ||
    SettingsHost.maybeOf(context)?.backdrop == Backdrop.paper;

class Frost extends StatelessWidget {
  const Frost({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = R.card,
    this.strong = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// The pane that leads the screen.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final bool solid = solidPanes(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: solid
            ? p.surface
            : strong
            ? p.paneStrong
            : p.pane,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: solid ? p.rule : p.rim, width: M.hair * 2),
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

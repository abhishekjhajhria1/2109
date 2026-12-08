/// The colour of a kind of block in the day.
///
/// ADR-0152 put first light and frosted glass here; ADR-0156 took them out;
/// ADR-0159 brought frost back over a moving light. The frost, its painter
/// and the light went in M5 of the simple-first plan (ADR-0205): one paper
/// look, light and dark. What is left is [kindTint]: the colour of a kind of
/// thing in the day - a class, study, the gym, practice, the reader's own -
/// always beside the word that says it, never alone (I-35).
library;

import 'package:flutter/widgets.dart';

import 'skin.dart';

/// The colour of a kind of block in the day, or null for a kind with none
/// (a rest, a break, a review, which keep the ground). Always drawn beside
/// the block's own words (I-35).
Color? kindTint(BuildContext context, String kind) {
  final bool dark = Skin.of(context).isDark;
  return switch (kind) {
    'class' => dark ? const Color(0xFF7FB2F0) : const Color(0xFF2F6FC2),
    'learn' ||
    'study' ||
    'revise' => dark ? const Color(0xFFB9A2F2) : const Color(0xFF6A4BC4),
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
  'learn' || 'study' || 'revise' => 'Study',
  'exercise' => 'Exercise',
  'practice' => 'Practice',
  'task' => 'Task',
  'busy' => 'Busy',
  _ => null,
};

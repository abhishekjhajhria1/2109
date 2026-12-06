/// The three peers the bar moves between (ADR-0191; four since ADR-0159).
///
/// **Today, Path, You.** Ask was the first of four until 6 Dec 2026, when
/// the founder chose "+ Ask key, as drawn": Ask is a key on the bar that
/// opens a sheet over the screen you are on (`shell/bar.dart`), not a place
/// you leave the day for. Today is the day; Path is where the reader is
/// going - roadmaps, review, skills, courses, the gym; You is the reader's
/// things first, then their people and Settings. The app opens on Today.
///
/// **Library is deliberately not here.** An inbox tab with a zero on it is a
/// chore you were given. What the reader kept lives on You, under Your
/// things.
///
/// The floating glass bar that lived here (ADR-0154/0155) was replaced by
/// `PaperBar`, solid ground and a hairline (ADR-0191).
library;

import '../design/glyph.dart';

/// One of the three peers.
enum Dest {
  today('Today'),
  path('Path'),
  you('You');

  const Dest(this.label);

  /// The word on the bar. **The labels are not optional** — an icon with no
  /// word is mystery meat, and "labels clutter" is how a navbar becomes a quiz.
  final String label;

  /// The mark above the word on the wide window's rail.
  GlyphSpec get glyph => switch (this) {
    Dest.today => Glyphs.today,
    Dest.path => Glyphs.path,
    Dest.you => Glyphs.you,
  };
}

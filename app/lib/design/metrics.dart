/// Every number the surface draws with, in one file.
///
/// ## Where these belong, and where they are
///
/// By the architecture (Part 4) a threshold, a breakpoint or a measurement is a
/// decision, and decisions live in `crates/core/src/design/`. **That module does
/// not exist yet**, so these live in Dart for now. This is a stated debt, not an
/// oversight: the moment a second surface needs the same ruler, the numbers move
/// to Rust and this file becomes a thin read of the boundary.
///
/// Until then the rule that matters most is Part 19, item 7: *do not let a
/// design document be the source of truth for a number*. Fourteen real visual
/// bugs in the previous build were all the same mistake — a number transcribed
/// without the rule that produced it. So where a number is a consequence of
/// another number, it is written here as the expression and never as the
/// answer. The hairline inset on a row is not 58; it is what a tile plus its
/// gutter comes to at this reader's text size, and it travels when the tile
/// does.
library;

import 'dart:ui' show Size;

/// Numbers that do not move.
///
/// Anything depending on the reader's text size is a function further down, not
/// a constant here.
abstract final class M {
  /// The base unit. Everything is a multiple of 4, preferring 8.
  static const double unit = 4;

  /// The design frame, and the only place these two numbers appear. 390x844 is
  /// the reference phone; nothing may branch on it.
  static const Size frame = Size(390, 844);

  /// The margin from the edge of the window to the content.
  static const double margin = 20;

  /// The gap between two blocks on a screen.
  static const double blockGap = 18;

  /// The gap between two *sections* — a labelled block and the one before it.
  ///
  /// **Space is the separator, not another edge.** A screen that fences every
  /// group in its own filled card reads as a stack of competing objects, and
  /// the fix is not a quieter card: it is enough empty ground that no fence is
  /// needed. Twice the block gap is the smallest distance at which two panels
  /// stop being read as one list with a seam in it.
  static const double sectionGap = 36;

  /// Clear space under a scroll view that sits behind the navbar.
  ///
  /// **Never used alone.** The padding is this plus
  /// `MediaQuery.paddingOf(context).bottom`; the constant by itself puts the
  /// last row of every list under the bar by exactly the height of the gesture
  /// bar — invisible on a phone with buttons, obvious on one without.
  static const double navRoom = 96;

  /// Clear space under a scroll view on a screen with no navbar — review, and
  /// any sheet. Still added to the safe-area inset.
  static const double bareRoom = 28;

  /// The smallest a row may be before its text is given more.
  ///
  /// A minimum, never a height. A fixed height around text is the third most
  /// common failure in this app.
  static const double rowMin = 60;

  /// The leading tile on a row, at default text size. Grows with the text.
  static const double tile = 32;

  /// The glyph inside a tile, at default text size.
  static const double glyph = 18;

  /// Glyph stroke weight, on the 24-unit grid every glyph is drawn on.
  static const double stroke = 2.0;

  /// A temperature dot beside a label.
  static const double pip = 8;

  /// The height of the census bar.
  static const double censusBar = 8;

  /// The smallest touch target, on everything.
  ///
  /// Reached with padding inside the gesture detector, never by drawing
  /// something bigger. A chevron is never a target — it is an affordance drawn
  /// on one, and the target is the whole row.
  static const double touch = 44;

  /// A hairline. Physical-pixel thin, not 1.0 logical.
  static const double hair = 0.5;
}

/// Corner radii, and the rule that binds them.
///
/// **Concentric radii: inner = outer minus padding**, binding at insets of 8pt
/// or less. A 16pt panel with 12pt of padding holds a 4pt inner radius, not
/// another 16. Nested corners that do not agree is the most common tell of a
/// build that was assembled rather than designed, and almost nobody can name
/// it — they only feel that something is off.
abstract final class R {
  /// The floating navigation bar.
  static const double navbar = 24;

  /// The selected pill inside it — 24 outer minus 5 of inset.
  static const double navPill = 19;

  /// A grouped panel, and the rows inside it.
  static const double panel = 16;

  /// The review card.
  static const double card = 22;

  /// A sheet. Top corners only — the bottom runs off the screen.
  static const double sheet = 26;

  /// The tile at the leading edge of a row, at 32pt square.
  static const double tile = 9;

  /// A button.
  static const double button = 14;

  /// A chip. Large enough to always be a capsule.
  static const double chip = 99;

  /// A text field.
  static const double field = 12;

  /// The sky drawn inline on Today: zero. It is full-bleed and never a card.
  static const double skyInline = 0;

  /// The sky in the Map tab, where it is a panel.
  static const double skyPanel = 18;

  /// The inner radius for a child inset by [padding] inside an [outer] corner.
  ///
  /// Binding at insets of 8 or less; past that the relationship stops being
  /// visible and the child is simply its own shape.
  static double inner(double outer, double padding) =>
      padding <= 8 ? (outer - padding).clamp(0.0, outer) : outer;
}

/// One sky, tuned for the place it is drawn.
///
/// The sky is the same picture at five sizes. What changes is how much of it is
/// visible ([density]), how large a star draws ([scale]), and how tall the box
/// is — never the position of any star, which always comes from the hash.
class SkyTuning {
  const SkyTuning({
    required this.height,
    required this.scale,
    required this.density,
  });

  /// A sliver on Today: ten percent of an 844pt frame, full-bleed, fading into
  /// the ground over its last quarter. At this size it cannot be the map, and
  /// the size decides the interaction — one gesture, a tap, which opens the Map
  /// tab. That deletes the focus state, the hairline, the gesture capture, the
  /// scroll lock and every tap-to-explore hint at once.
  static const SkyTuning todayBand = SkyTuning(
    height: 84,
    scale: 0.95,
    density: 900,
  );

  /// Today's opening since ADR-0054: the reader's own sky as the top of the
  /// screen, with the census standing on its horizon. Tall enough to be a
  /// picture rather than a strip, short enough that the finding under it is in
  /// the first viewport on the smallest phone.
  static const SkyTuning todayHero = SkyTuning(
    height: 216,
    scale: 1.0,
    density: 1600,
  );

  /// The Map tab, where the sky fills what the navbar leaves.
  static const SkyTuning mapTab = SkyTuning(
    height: double.infinity,
    scale: 1.40,
    density: 5200,
  );

  /// You, where the sky is a **portrait of the reader** rather than a map or a
  /// mood. Denser threads than the Today band and a larger star, because it is
  /// being looked at directly and at length — which is the one place in the app
  /// where that is true of the sky.
  static const SkyTuning portrait = SkyTuning(
    height: double.infinity,
    scale: 1.15,
    density: 3400,
  );

  /// The end of a review session, where the stars that moved ignite.
  static const SkyTuning sessionClose = SkyTuning(
    height: 196,
    scale: 1.05,
    density: 2900,
  );

  /// The home-screen widget.
  static const SkyTuning widget = SkyTuning(
    height: 170,
    scale: 1.00,
    density: 2600,
  );

  /// A partner's sky on the roster row — 62x34.
  static const SkyTuning partyRow = SkyTuning(
    height: 34,
    scale: 0.55,
    density: 900,
  );

  /// How tall the box is. [double.infinity] means it fills its parent.
  final double height;

  /// Multiplies every star's radius. Never its position.
  final double scale;

  /// The **squared** distance under which two stars get a thread between them.
  ///
  /// Not a star count, which is what the name suggests and what this comment
  /// originally claimed. 900 is a 30pt neighbourhood and 5200 is about 72pt —
  /// which is why the Today band, at a tenth of the height, uses the smaller
  /// number and still reads as a web rather than as a scribble.
  final double density;
}

/// The three sizes a star comes in.
///
/// Deliberately coarser than the five temperatures: unlit, seen and cooling all
/// draw at one radius and differ only in hue, because size is a claim about how
/// well something is held, and cooling is not *smaller* than seen — it is
/// fading, which is what the colour says.
enum Temp { mastered, encoded, other }

/// How large one star draws.
///
/// `scale * (1.8 + state) * (0.72 + 0.28 * recall)` — the whole formula in one
/// place, because a star's size is a claim about knowing something and a
/// transcribed constant would be a claim nothing produced.
///
/// [recall] is the probability of recall now, in 0..1, straight from the core.
double starRadius({
  required Temp state,
  required double recall,
  required double scale,
}) {
  final double bump = switch (state) {
    Temp.mastered => 2.4,
    Temp.encoded => 1.5,
    Temp.other => 0.7,
  };
  return scale * (1.8 + bump) * (0.72 + 0.28 * recall.clamp(0.0, 1.0));
}

/// A star draws between 2.6 and 4.8pt and hit-tests at 22, nearest wins.
///
/// The gap between the two is not slack. A 3pt target is unhittable, and
/// growing the drawing to meet the finger would make the map lie about what is
/// known. Drawing and touching are allowed to be different sizes; only one of
/// them is information.
const double starHit = 22;

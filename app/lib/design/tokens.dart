/// The palette, and the one rule it exists to enforce.
///
/// **Colour means a learning temperature and nothing else.** There is no brand
/// accent in this product, and that absence is the reason the app is not a
/// `MaterialApp` — Material arrives carrying a seed colour and paints buttons,
/// selection and focus with it. On a screen whose whole job is to show what a
/// person knows, the data should be the only thing on it with colour.
///
/// If you are adding a colour and it does not mean a temperature, use ink.
///
/// Values are transcribed from `extension/src/popup.css`, which is the palette
/// as it actually ships on the surface that exists today. Two surfaces reading
/// two hex tables is how they drift.
library;

import 'dart:ui' show Color;

/// What is known about one concept, as the five values the product recognises.
///
/// The enum carries the **word** as well as the colour, and that pairing is
/// I-35: colour is never the only thing carrying a meaning. Eight percent of
/// men have a colour vision deficiency, and teal against amber four points
/// across on a phone in daylight may be the same dot twice. Every place that
/// draws a temperature reads [word] from here rather than writing its own, so
/// the label cannot fall out of step with the fill.
enum Temperature {
  /// Never touched. The rim of the map, and most of it on day one.
  unlit('Unlit'),

  /// Exposure without effort — read, watched, met in passing.
  seen('Seen'),

  /// Learned: encoded well enough to have been recalled once.
  encoded('Encoded'),

  /// Held. The top of the scale (ADR-0025 — teal, not blue-white).
  mastered('Mastered'),

  /// Forgetting. Known once, and slipping now.
  cooling('Cooling');

  const Temperature(this.word);

  /// The word that travels with the colour. See I-35.
  final String word;
}

/// One theme's worth of colour. Two const instances, [light] and [dark].
///
/// Dark is **the sky**; light is **the chart of the sky**, not an inversion of
/// it. The sky renders the sequence as emitted light and the chart renders it
/// as ink on paper — a bright mark drawn on paper is a *deep* one, which is why
/// [mastered] is pale in dark and saturated in light rather than being one
/// value shown twice.
class Palette {
  const Palette({
    required this.ground,
    required this.surface,
    required this.surfaceSunk,
    required this.surfaceHover,
    required this.rule,
    required this.ruleSoft,
    required this.ink,
    required this.inkSoft,
    required this.inkFaint,
    required this.unlit,
    required this.seen,
    required this.encoded,
    required this.mastered,
    required this.cooling,
    required this.link,
    required this.land,
    required this.landRise,
    required this.glass,
    required this.glassEdge,
    required this.glow,
    required this.isDark,
  });

  /// Ink on paper. Neutrals carry a slight blue bias so the ground reads as
  /// paper under a night sky rather than as unconsidered grey.
  static const Palette light = Palette(
    ground: Color(0xFFF1F3F7),
    surface: Color(0xFFFFFFFF),
    surfaceSunk: Color(0xFFE8EBF1),
    surfaceHover: Color(0xFFF6F8FB),
    rule: Color(0xFFDBDFE8),
    ruleSoft: Color(0xFFE9ECF2),
    ink: Color(0xFF171A22),
    inkSoft: Color(0xFF5B6274),
    inkFaint: Color(0xFF8B91A2),
    unlit: Color(0xFFC8CCD8),
    seen: Color(0xFFA85436),
    encoded: Color(0xFF9D711F),
    mastered: Color(0xFF157F6B),
    cooling: Color(0xFF8A4A63),
    link: Color(0x21171A22),
    land: Color(0xFFE4E8F0),
    landRise: Color(0xFFFFFFFF),
    glass: Color(0xC7FFFFFF),
    glassEdge: Color(0x17171A22),
    glow: 0,
    isDark: false,
  );

  /// Deep space rather than dark grey. The ground went down and the panel went
  /// up: at `#0b0d14` against `#14161f` a surface separated on nine points of
  /// luminance and read as a faint box drawn on a flat page.
  static const Palette dark = Palette(
    ground: Color(0xFF06070E),
    surface: Color(0xFF10131E),
    surfaceSunk: Color(0xFF0A0C15),
    surfaceHover: Color(0xFF161A27),
    rule: Color(0xFF232838),
    ruleSoft: Color(0xFF1A1E2B),
    ink: Color(0xFFE9EAF3),
    inkSoft: Color(0xFF8E94A9),
    inkFaint: Color(0xFF666C84),
    unlit: Color(0xFF2A2E3B),
    seen: Color(0xFFBF6D4F),
    encoded: Color(0xFFDDA45C),
    mastered: Color(0xFF6FE0C8),
    cooling: Color(0xFF9A5C78),
    link: Color(0x1CE9EAF3),
    land: Color(0xFF0E1119),
    landRise: Color(0xFF1B1F2C),
    glass: Color(0xB8161923),
    glassEdge: Color(0x17FFFFFF),
    glow: 1,
    isDark: true,
  );

  /// The page. Everything sits on this.
  final Color ground;

  /// A panel: lighter than the ground in light, and separated from it by fill
  /// rather than by a stroke.
  final Color surface;

  /// A well — a field, or a track a bar fills.
  final Color surfaceSunk;

  /// A row under the finger.
  final Color surfaceHover;

  /// A hairline that divides two rows.
  final Color rule;

  /// A hairline that separates two groups, where [rule] would be too loud.
  final Color ruleSoft;

  /// Body copy and headlines. Never anything softer for a sentence a person is
  /// meant to read — contrast starvation is not a style.
  final Color ink;

  /// A subline: true, secondary, still comfortably legible.
  final Color inkSoft;

  /// A caption or a unit. Never a sentence.
  final Color inkFaint;

  /// Never touched.
  final Color unlit;

  /// Exposure without effort.
  final Color seen;

  /// Learned.
  final Color encoded;

  /// Held.
  final Color mastered;

  /// Forgetting.
  final Color cooling;

  /// Threads between stars, which must recede behind them.
  final Color link;

  /// The map's ground, the first of its two tones.
  ///
  /// **The Atlas draws the world in two tones and nothing else**, so that every
  /// hue on that screen is a learning temperature. [ground] is the void — space
  /// the content has nothing in — [land] is a region, and [landRise] is a
  /// district inside it. They are tokens rather than alphas over a surface for
  /// one reason found the hard way: `surface` at two opacities over a near-black
  /// ground is the same near-black twice, and the map drew as an empty screen
  /// with labels on it.
  ///
  /// The direction reverses between the themes and that is not an inversion. In
  /// dark the land rises out of the void towards the light; on paper there is
  /// nothing brighter than the page, so the region is *sunk* and the district is
  /// the paper itself.
  final Color land;

  /// The second tone: a district, the brighter ground inside a region.
  final Color landRise;

  /// The fill of the one layer that outranks content — the navbar, a sheet.
  /// Never a content panel: glass with nothing moving behind it is a grey box
  /// with a GPU bill.
  final Color glass;

  /// The hairline that keeps a glass layer from bleeding into what it covers.
  final Color glassEdge;

  /// 1 in dark, 0 in light. **Stars glow in the sky and do not glow on paper** —
  /// a glow on paper is a smudge. Read as a multiplier, so the drawing code
  /// stays one branch-free expression.
  final double glow;

  /// Whether this is the sky. Used only where the two themes genuinely differ
  /// in kind rather than in value — a glow, a ring on a near-black panel.
  final bool isDark;

  /// The fill for one temperature.
  ///
  /// The single place a temperature becomes a colour. Anything that needs the
  /// word beside it reads [Temperature.word], from the same call site, so the
  /// two can never disagree.
  Color of(Temperature t) => switch (t) {
    Temperature.unlit => unlit,
    Temperature.seen => seen,
    Temperature.encoded => encoded,
    Temperature.mastered => mastered,
    Temperature.cooling => cooling,
  };
}

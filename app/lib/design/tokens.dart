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
/// Light and dark are transcribed from `extension/src/popup.css`, which is the
/// palette as it actually ships in the browser. Two surfaces reading two hex
/// tables is how they drift. Dusk (ADR-0098) is the phone's alone: the popup
/// follows the OS and has no toggle to choose it from.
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

/// One theme's worth of colour. Three const instances, [light], [dusk] and
/// [dark].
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

  /// Graphite on paper (ADR-0054).
  ///
  /// **Neutrals with almost no hue.** The previous neutrals leaned blue so the
  /// ground read as "paper under a night sky"; the reader asked for slate grey
  /// and black instead, and it is the better answer for this rule in
  /// particular — the less colour the ground carries, the more unmistakably the
  /// five temperatures are the only colour on the screen.
  static const Palette light = Palette(
    ground: Color(0xFFF0F1F2),
    surface: Color(0xFFFFFFFF),
    surfaceSunk: Color(0xFFE6E7E9),
    surfaceHover: Color(0xFFF5F6F7),
    rule: Color(0xFFD9DADD),
    ruleSoft: Color(0xFFE8E9EB),
    ink: Color(0xFF111214),
    inkSoft: Color(0xFF54565C),
    inkFaint: Color(0xFF85878E),
    unlit: Color(0xFFB9BBC1),
    // A step deeper than before, so each reads as ink on paper against a
    // ground that no longer tints them.
    seen: Color(0xFFA8502F),
    encoded: Color(0xFF946A17),
    mastered: Color(0xFF0F7A66),
    cooling: Color(0xFF874566),
    link: Color(0x21111214),
    land: Color(0xFFE4E5E8),
    landRise: Color(0xFFFFFFFF),
    glass: Color(0xCCFFFFFF),
    glassEdge: Color(0x17111214),
    glow: 0,
    isDark: false,
  );

  /// Graphite on black (ADR-0054).
  ///
  /// Near-black ground and graphite panels rather than blue space. The panel
  /// still separates from the ground by value — `#141518` against `#050506` is
  /// the same gap the old deep-space pair was widened to — and the temperatures
  /// are a step brighter, so on a black ground they read as emitted light.
  static const Palette dark = Palette(
    ground: Color(0xFF050506),
    surface: Color(0xFF141518),
    surfaceSunk: Color(0xFF0B0B0D),
    surfaceHover: Color(0xFF1B1C20),
    rule: Color(0xFF26282C),
    ruleSoft: Color(0xFF1A1B1E),
    ink: Color(0xFFECEDEF),
    inkSoft: Color(0xFF9B9DA4),
    inkFaint: Color(0xFF6C6E76),
    unlit: Color(0xFF3A3C42),
    seen: Color(0xFFD27A57),
    encoded: Color(0xFFE6B566),
    mastered: Color(0xFF7EE8D2),
    cooling: Color(0xFFB27394),
    link: Color(0x1CECEDEF),
    land: Color(0xFF0E0F11),
    landRise: Color(0xFF1B1C20),
    glass: Color(0xBD16171A),
    glassEdge: Color(0x14FFFFFF),
    glow: 1,
    isDark: true,
  );

  /// Graphite at dusk (ADR-0098): the in-between the design book names *Dusk*.
  ///
  /// **Not dark turned down.** Pure black is harsh at night and paper is
  /// punishing in a dim room; this is a ground lifted well off black with the
  /// contrast range narrowed at both ends - ink is never pure white - where the
  /// stars have begun to glow ([glow] 0.5) but have not taken over. The design
  /// book drew it in blue slate before ADR-0054 took the hue out of every
  /// neutral, so the neutrals here are graphite like the other two and the
  /// temperatures sit between Light's ink and Dark's light.
  static const Palette dusk = Palette(
    ground: Color(0xFF1C1D20),
    surface: Color(0xFF26282C),
    surfaceSunk: Color(0xFF151618),
    surfaceHover: Color(0xFF2D2F34),
    rule: Color(0xFF36383D),
    ruleSoft: Color(0xFF2A2C30),
    ink: Color(0xFFE0E1E4),
    inkSoft: Color(0xFFA4A6AC),
    inkFaint: Color(0xFF7C7E85),
    unlit: Color(0xFF46484E),
    seen: Color(0xFFC4704E),
    encoded: Color(0xFFD09A4F),
    mastered: Color(0xFF4DBA9D),
    cooling: Color(0xFFA8698A),
    link: Color(0x1FE0E1E4),
    land: Color(0xFF222327),
    landRise: Color(0xFF2B2D31),
    glass: Color(0xC7212225),
    glassEdge: Color(0x17FFFFFF),
    glow: 0.5,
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

  /// 1 in dark, 0.5 at dusk, 0 in light. **Stars glow in the sky and do not
  /// glow on paper** — a glow on paper is a smudge. Read as a multiplier, so the drawing code
  /// stays one branch-free expression.
  final double glow;

  /// Whether this is the sky. Used only where the themes genuinely differ in
  /// kind rather than in value — a glow, a ring on a near-black panel. Dusk is
  /// the sky too: its ground is dark, so it wants light status-bar icons and a
  /// rule round its panels exactly as night does.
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

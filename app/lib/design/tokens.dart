/// The palette, and the two meanings colour may carry.
///
/// **Colour means a learning temperature, or that something can be acted on,
/// and nothing else** (ADR-0118, narrowing ADR-0053). The temperatures are the
/// data; [Palette.accent] is the one calm blue on a button, a switch that is
/// on, a link or the chosen option. There is still no brand colour and no
/// decoration, which is why the app is not a `MaterialApp` - Material arrives
/// carrying a seed colour and paints everything with it.
///
/// **Since ADR-0152, one more meaning, in one place**: the kind of a block in
/// the day - a class, study, exercise, practice, a task, busy - drawn beside
/// its word, from `atmosphere.dart`'s `kindTint`, never from here. The light
/// the app sits in (first light, frost) lives there too.
///
/// If you are adding a colour and it means none of these, use ink.
///
/// **The browser carries this palette too** (since 25 Oct 2026):
/// `extension/src/popup.css` and `content.js` repeat it, held to it by
/// `extension/test/palette.cjs`. Dusk is the phone's alone: the popup follows
/// the OS.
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

  /// Held. The top of the scale (ADR-0100 §4 — teal, not blue-white).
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
    required this.accent,
    required this.onAccent,
    required this.link,
    required this.land,
    required this.landRise,
    required this.glass,
    required this.glassEdge,
    required this.glow,
    required this.isDark,
    required this.base,
    required this.orbs,
    required this.frost,
    required this.pane,
    required this.paneStrong,
    required this.rim,
  });

  /// Dawn: cool morning light (ADR-0154, after ADR-0118's warm paper).
  ///
  /// The ground the site's first light falls on - a few points cool of white,
  /// so frost and the coloured tiles read as light rather than as stickers on
  /// cream. Kept from the paper: ink a little off black, every grey raised
  /// until it reads (the faint grey was 2.85:1 and is now 5.2), and the four
  /// temperatures ordered by depth - on paper more known is deeper ink, so a
  /// reader who cannot tell the hues apart still gets the order.
  static const Palette light = Palette(
    ground: Color(0xFFF0F1F8),
    surface: Color(0xFFFFFFFF),
    surfaceSunk: Color(0xFFE8EAF4),
    surfaceHover: Color(0xFFEEF0F8),
    rule: Color(0xFFC2C6D6),
    ruleSoft: Color(0xFFDEE1EC),
    ink: Color(0xFF1F2328),
    inkSoft: Color(0xFF4A5059),
    inkFaint: Color(0xFF646973),
    unlit: Color(0xFF83868E),
    seen: Color(0xFFC8641F),
    encoded: Color(0xFF896600),
    mastered: Color(0xFF05542E),
    cooling: Color(0xFFA24174),
    accent: Color(0xFF3451C7),
    onAccent: Color(0xFFFFFFFF),
    link: Color(0x241F2328),
    land: Color(0xFFE8EAF4),
    landRise: Color(0xFFFFFFFF),
    glass: Color(0xD9FFFFFF),
    glassEdge: Color(0x1A1F2328),
    glow: 0,
    isDark: false,
    base: Color(0xFFECEEF6),
    orbs: <Color>[
      Color(0xF28E9BFF),
      Color(0xF2C9A6FF),
      Color(0xF27EDFEE),
      Color(0xF2FFB6CC),
      Color(0xF2A6EFCD),
    ],
    frost: Color(0x4DF6F7FC),
    pane: Color(0x8CFFFFFF),
    paneStrong: Color(0xC7FFFFFF),
    rim: Color(0xCCFFFFFF),
  );

  /// Night (ADR-0152, after ADR-0118's warm charcoal).
  ///
  /// **Deep blue, not black**, the night of saekhi.com: pure black behind
  /// light text smears for readers with astigmatism, and a blue this deep
  /// still reads as night on an OLED screen while letting the dawn's aurora
  /// and the frosted panes over it be seen. The temperatures are the warm
  /// charcoal's, light on it and brighter the more is known.
  static const Palette dark = Palette(
    ground: Color(0xFF0A0C18),
    surface: Color(0xFF151830),
    surfaceSunk: Color(0xFF070815),
    surfaceHover: Color(0xFF1C2038),
    rule: Color(0xFF3A3F5C),
    ruleSoft: Color(0xFF232740),
    ink: Color(0xFFF1F2F8),
    inkSoft: Color(0xFFC3C7D9),
    inkFaint: Color(0xFFA3A8BE),
    unlit: Color(0xFF7A7F96),
    seen: Color(0xFFC57444),
    encoded: Color(0xFFDDB458),
    mastered: Color(0xFF9DEFBA),
    cooling: Color(0xFFD187AA),
    accent: Color(0xFFADBEFF),
    onAccent: Color(0xFF14214F),
    link: Color(0x21F1F2F8),
    land: Color(0xFF12152A),
    landRise: Color(0xFF1C2038),
    glass: Color(0xD9141730),
    glassEdge: Color(0x1AFFFFFF),
    glow: 1,
    isDark: true,
    base: Color(0xFF070912),
    orbs: <Color>[
      Color(0x8C4F5BFF),
      Color(0x8C9B5CFF),
      Color(0x8C1FC8E0),
      Color(0x8CFF5C9A),
      Color(0x8C2FD38E),
    ],
    frost: Color(0x61080A16),
    pane: Color(0x14FFFFFF),
    paneStrong: Color(0x1FFFFFFF),
    rim: Color(0x24FFFFFF),
  );

  /// Warm dusk (ADR-0118, after ADR-0098): the in-between, a ground lifted
  /// further off night with the contrast range narrowed at both ends - ink is
  /// never white - and the stars half glowing.
  static const Palette dusk = Palette(
    ground: Color(0xFF24221F),
    surface: Color(0xFF2E2C28),
    surfaceSunk: Color(0xFF1C1B18),
    surfaceHover: Color(0xFF35332E),
    rule: Color(0xFF55504A),
    ruleSoft: Color(0xFF3A3733),
    ink: Color(0xFFE6E2DB),
    inkSoft: Color(0xFFBDB7AD),
    inkFaint: Color(0xFF9F998F),
    unlit: Color(0xFF7A746B),
    seen: Color(0xFFC9784A),
    encoded: Color(0xFFD2A955),
    mastered: Color(0xFF7BD3A2),
    cooling: Color(0xFFC98AAA),
    accent: Color(0xFFA8B9F7),
    onAccent: Color(0xFF14214F),
    link: Color(0x24E6E2DB),
    land: Color(0xFF2A2825),
    landRise: Color(0xFF33302C),
    glass: Color(0xD9282623),
    glassEdge: Color(0x1FFFFFFF),
    glow: 0.5,
    isDark: true,
    base: Color(0xFF1E1C1A),
    orbs: <Color>[
      Color(0x80C98A5A),
      Color(0x80B07FB8),
      Color(0x806FA8B0),
      Color(0x80D9A15B),
      Color(0x8077B38A),
    ],
    frost: Color(0x5C24221F),
    pane: Color(0x14FFFFFF),
    paneStrong: Color(0x1FFFFFFF),
    rim: Color(0x24FFFFFF),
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

  /// **What can be acted on, and nothing else** (ADR-0118): a primary button's
  /// fill, a switch that is on, a link, the selected choice. One calm blue, kept
  /// clear of every temperature hue so an action can never be read as a state.
  /// Never a heading, never a decoration, never a panel.
  final Color accent;

  /// Words and glyphs drawn on [accent].
  final Color onAccent;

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

  /// What the moving light stands on (ADR-0159): the colour under the orbs.
  final Color base;

  /// The orbs of colour that drift behind the frost, each with its own alpha.
  /// Never a meaning - the light the app sits in, as the sky was.
  final List<Color> orbs;

  /// The frost painted over the orbs. A fill, not a blur: the orbs are soft
  /// gradients by construction, so sampling them each frame would buy nothing
  /// and cost every frame.
  final Color frost;

  /// A pane on the frost: translucent, so the light shows through it.
  final Color pane;

  /// A pane that leads - the Now card, the bar.
  final Color paneStrong;

  /// The hairline round a pane, lighter than the pane itself.
  final Color rim;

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

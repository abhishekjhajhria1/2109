/// The type scale. Three families, each with one job (ADR-0159).
///
/// - **Newsreader** is the voice: headlines, and the question on a review
///   card - anything the reader is meant to *consider* rather than scan. Set
///   light and tight, as on saekhi.com, so the app and the site read as one.
/// - **Geist** is the interface: rows, sublines, labels, running copy.
/// - **IBM Plex Mono** is for figures that must line up in a column, and
///   nothing else since ADR-0118 - labels are words, in the interface face.
///
/// ## The trap in the variable faces
///
/// A variable face renders at its `fvar` defaults when no variation is named,
/// and a default that is not the weight you meant survives review because it
/// looks like a choice. Every style below therefore names its axes, and
/// [_newsreader] is the only place the serif's are named.
///
/// `opsz` tracks the actual point size, which is the entire purpose of an
/// optical-size axis: the same outline at 12pt and at 34pt is wrong at one of
/// them. It is fed the *scaled* size, so a reader at 200% gets the display
/// drawing rather than a magnified caption drawing. Newsreader's axis runs
/// from 6 to 72.
///
/// Fraunces and IBM Plex Sans were the voice and the interface until
/// ADR-0159; the owner chose the site's faces with the frost look.
///
/// ## Scaling
///
/// **Every screen must survive 85% and 200%** (clamped in the shell). Which
/// means, everywhere below this file: `minHeight` and never `height` around
/// text; row titles and sublines are one line then ellipsis; headlines and
/// questions wrap freely, because they are the content.
library;

import 'package:flutter/widgets.dart';

/// The serif's family name, for the tests that count serif blocks on a
/// screen (one voice per screen).
const String serifFamily = 'Newsreader';

/// The interface family.
const String sansFamily = 'Geist';

List<FontVariation> _newsreader(double weight, double opticalSize) => [
  FontVariation('opsz', opticalSize.clamp(6.0, 72.0)),
  FontVariation('wght', weight),
];

/// The scale.
///
/// Sizes are unscaled logical points; Flutter applies the reader's text scale on
/// top. The one place that needs the *scaled* number is `opsz`, so each display
/// style is a function of the context rather than a constant.
abstract final class Typo {
  /// The single headline on a screen. Wraps freely — it is the content.
  static TextStyle hero(BuildContext context) =>
      _serif(context, 34, 320, -0.6, 1.1);

  /// A section or screen title.
  static TextStyle title(BuildContext context) =>
      _serif(context, 24, 400, -0.3, 1.22);

  /// The question on a review card. Wraps freely, and is the reason the card has
  /// a minimum height rather than a height.
  static TextStyle question(BuildContext context) =>
      _serif(context, 28, 400, -0.3, 1.25);

  /// A row title. One line, then ellipsis.
  static const TextStyle row = TextStyle(
    fontFamily: sansFamily,
    fontSize: 16,
    height: 1.3,
    letterSpacing: -0.1,
    fontWeight: FontWeight.w500,
    fontVariations: [FontVariation('wght', 500)],
  );

  /// Running copy. The only style allowed to be a paragraph.
  static const TextStyle body = TextStyle(
    fontFamily: sansFamily,
    fontSize: 16,
    height: 1.45,
    fontWeight: FontWeight.w400,
    fontVariations: [FontVariation('wght', 400)],
  );

  /// The line under a row title. One line, then ellipsis.
  static const TextStyle sub = TextStyle(
    fontFamily: sansFamily,
    fontSize: 14,
    height: 1.35,
    fontWeight: FontWeight.w400,
    fontVariations: [FontVariation('wght', 400)],
  );

  /// A navbar word, a chip, a button. Never a sentence.
  static const TextStyle label = TextStyle(
    fontFamily: sansFamily,
    fontSize: 13,
    height: 1.2,
    letterSpacing: 0.1,
    fontWeight: FontWeight.w500,
    fontVariations: [FontVariation('wght', 500)],
  );

  /// The label above a block of rows. Never a sentence, never a serif.
  ///
  /// **One serif voice per screen**, and it belongs to the finding. A section
  /// label is a signpost, not a statement: small, quiet and plain is what lets
  /// the one loud thing on the screen be the loud thing.
  ///
  /// **Sentence case in the interface face since ADR-0118.** ADR-0054 set it
  /// in Plex Mono capitals, tracked wide, as an instrument's label; a tester
  /// found the result "nice but hard", and the measurements agreed - capitals
  /// are slower to read in running text, and `NOTES` at 11pt in the faint grey
  /// failed contrast. "Notes" at 14pt semibold in the soft ink reads at a
  /// glance and still sits below a row title in the hierarchy.
  static const TextStyle section = TextStyle(
    fontFamily: sansFamily,
    fontSize: 14,
    height: 1.3,
    letterSpacing: 0.1,
    fontWeight: FontWeight.w600,
    fontVariations: [FontVariation('wght', 600)],
  );

  /// A readout's own label or unit: text that sits *inside* a figure or a
  /// capsule. The interface face at the 13pt floor (ADR-0118), one step
  /// quieter than [section].
  static const TextStyle instrument = TextStyle(
    fontFamily: sansFamily,
    fontSize: 13,
    height: 1.3,
    letterSpacing: 0.1,
    fontWeight: FontWeight.w500,
    fontVariations: [FontVariation('wght', 500)],
  );

  /// A figure read at a glance — "03" over "of 52 held". Mono, so a count that
  /// changes never makes the line beside it jump (ADR-0054).
  static const TextStyle readout = TextStyle(
    fontFamily: 'IBMPlexMono',
    fontSize: 30,
    height: 1.05,
    letterSpacing: -1.2,
    fontWeight: FontWeight.w400,
  );

  /// A unit, a timestamp, a count's caption. Never a sentence. 13pt, the floor
  /// nothing in the interface goes under (ADR-0118).
  static const TextStyle caption = TextStyle(
    fontFamily: sansFamily,
    fontSize: 13,
    height: 1.25,
    letterSpacing: 0.2,
    fontWeight: FontWeight.w500,
    fontVariations: [FontVariation('wght', 450)],
  );

  /// A figure that has to line up with the figure under it. Tabular by virtue of
  /// being monospaced, which is cheaper and more reliable than a `tnum` feature
  /// that a face may not carry.
  static const TextStyle numeral = TextStyle(
    fontFamily: 'IBMPlexMono',
    fontSize: 15,
    height: 1.2,
    fontWeight: FontWeight.w500,
  );

  static TextStyle _serif(
    BuildContext context,
    double size,
    double weight,
    double tracking,
    double lineHeight,
  ) {
    final double scaled = MediaQuery.textScalerOf(context).scale(size);
    return TextStyle(
      fontFamily: serifFamily,
      fontSize: size,
      height: lineHeight,
      letterSpacing: tracking,
      fontWeight: FontWeight.w400,
      fontVariations: _newsreader(weight, scaled),
      // A line box tighter than the face's ascenders clips the first line
      // against whatever is above it - invisible at 100% and severe at 200%,
      // the class of bug the camera exists to catch. Even leading puts the
      // slack above and below rather than all below.
      leadingDistribution: TextLeadingDistribution.even,
    );
  }
}

/// Applies a weight to an interface style.
///
/// `copyWith(fontWeight:)` alone does nothing to a variable face - the `wght`
/// variation wins, and the style silently keeps the weight it had. This is the
/// second variable-font trap in this file and it is invisible in a screenshot
/// taken at one weight.
TextStyle weighted(TextStyle base, double weight) => base.copyWith(
  fontWeight: FontWeight.values[((weight / 100).round() - 1).clamp(0, 8)],
  fontVariations: [FontVariation('wght', weight)],
);

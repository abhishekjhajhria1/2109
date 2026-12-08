/// The old type scale, drawn in the paper look's two faces (ADR-0205).
///
/// **This file is a bridge.** The paper look (ADR-0191, `paper/type.dart`)
/// has two faces, each with one job, and since 8 Dec 2026 every role below
/// draws in them, so a screen not yet converted to paper reads in the same
/// type as one that is:
///
/// - **Bricolage Grotesque** says the one sentence a screen: [Typo.hero], at
///   width 80 and weight 700 as the paper's sentence is.
/// - **IBM Plex Sans** is everything else: titles, the question on a review
///   card, rows, labels, running copy, and the figures, with tabular figures
///   so a count that changes never makes the line beside it jump.
///
/// Newsreader, Geist and IBM Plex Mono were the voice, the interface and the
/// figures from ADR-0159 until ADR-0205. Their files stay in `fonts/` until
/// the last old screen is converted (M7 of the simple-first plan), when this
/// file is deleted.
///
/// ## The trap in the variable faces
///
/// A variable face renders at its `fvar` defaults when no variation is named,
/// and a default that is not the weight you meant survives review because it
/// looks like a choice. Every style below therefore names its axes.
///
/// `opsz` tracks the actual point size, which is the entire purpose of an
/// optical-size axis. It is fed the *scaled* size, so a reader at 200% gets
/// the display drawing rather than a magnified caption drawing.
///
/// ## Scaling
///
/// **Every screen must survive 85% and 200%** (clamped in the shell). Which
/// means, everywhere below this file: `minHeight` and never `height` around
/// text; row titles and sublines are one line then ellipsis; headlines and
/// questions wrap freely, because they are the content.
library;

import 'package:flutter/widgets.dart';

import 'paper/type.dart' show plexFamily, sayFamily;

/// The interface family: IBM Plex Sans since ADR-0205.
const String sansFamily = plexFamily;

const List<FontFeature> _tabular = <FontFeature>[FontFeature.tabularFigures()];

/// The scale.
///
/// Sizes are unscaled logical points; Flutter applies the reader's text scale on
/// top. The one place that needs the *scaled* number is `opsz`, so the sentence
/// style is a function of the context rather than a constant.
abstract final class Typo {
  /// The single headline on a screen: the screen's one sentence, in
  /// Bricolage as the paper's is. Wraps freely — it is the content.
  static TextStyle hero(BuildContext context) {
    const double size = 34;
    final double scaled = MediaQuery.textScalerOf(context).scale(size);
    return TextStyle(
      fontFamily: sayFamily,
      fontSize: size,
      height: 1.08,
      letterSpacing: -0.024 * size,
      fontWeight: FontWeight.w700,
      fontVariations: <FontVariation>[
        FontVariation('opsz', scaled.clamp(12.0, 96.0)),
        const FontVariation('wdth', 80),
        const FontVariation('wght', 700),
      ],
      // A line box tighter than the face's ascenders clips the first line
      // against whatever is above it - invisible at 100% and severe at 200%,
      // the class of bug the camera exists to catch. Even leading puts the
      // slack above and below rather than all below.
      leadingDistribution: TextLeadingDistribution.even,
    );
  }

  /// A section or screen title: Plex 600 at 22, the paper's sheet title.
  static TextStyle title(BuildContext context) => _plexDisplay(22, 600, 1.25);

  /// The question on a review card: Plex 500 at 26, the paper's prompt. Wraps
  /// freely, and is the reason the card has a minimum height rather than a
  /// height.
  static TextStyle question(BuildContext context) =>
      _plexDisplay(26, 500, 1.28);

  /// A row title. One line, then ellipsis.
  static const TextStyle row = TextStyle(
    fontFamily: sansFamily,
    fontSize: 16,
    height: 1.3,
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
    fontWeight: FontWeight.w500,
    fontVariations: [FontVariation('wght', 500)],
  );

  /// The label above a block of rows. Never a sentence.
  ///
  /// A section label is a signpost, not a statement: small, quiet and plain is
  /// what lets the one loud thing on the screen be the loud thing.
  ///
  /// **Sentence case in the interface face since ADR-0118.** ADR-0054 set it
  /// in Plex Mono capitals, tracked wide, as an instrument's label; a tester
  /// found the result "nice but hard", and the measurements agreed - capitals
  /// are slower to read in running text. "Notes" at 14pt semibold in the soft
  /// ink reads at a glance and still sits below a row title in the hierarchy.
  static const TextStyle section = TextStyle(
    fontFamily: sansFamily,
    fontSize: 14,
    height: 1.3,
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
    fontWeight: FontWeight.w500,
    fontVariations: [FontVariation('wght', 500)],
  );

  /// A figure read at a glance — "03" over "of 52 held". Tabular figures, so
  /// a count that changes never makes the line beside it jump (ADR-0054).
  static const TextStyle readout = TextStyle(
    fontFamily: sansFamily,
    fontSize: 30,
    height: 1.05,
    letterSpacing: -0.6,
    fontWeight: FontWeight.w500,
    fontVariations: [FontVariation('wght', 500)],
    fontFeatures: _tabular,
  );

  /// A unit, a timestamp, a count's caption. Never a sentence. 13pt, the floor
  /// nothing in the interface goes under (ADR-0118).
  static const TextStyle caption = TextStyle(
    fontFamily: sansFamily,
    fontSize: 13,
    height: 1.25,
    fontWeight: FontWeight.w500,
    fontVariations: [FontVariation('wght', 450)],
  );

  /// A figure that has to line up with the figure under it: Plex with
  /// tabular figures, which the face carries.
  static const TextStyle numeral = TextStyle(
    fontFamily: sansFamily,
    fontSize: 15,
    height: 1.2,
    fontWeight: FontWeight.w500,
    fontVariations: [FontVariation('wght', 500)],
    fontFeatures: _tabular,
  );

  static TextStyle _plexDisplay(double size, double weight, double height) =>
      TextStyle(
        fontFamily: sansFamily,
        fontSize: size,
        height: height,
        letterSpacing: -0.01 * size,
        fontWeight: weight >= 600 ? FontWeight.w600 : FontWeight.w500,
        fontVariations: <FontVariation>[FontVariation('wght', weight)],
        leadingDistribution: TextLeadingDistribution.even,
      );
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

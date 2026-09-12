/// The type scale. Three families, each with one job.
///
/// - **Fraunces** is the voice: headlines, and the question on a review card.
///   Anything the reader is meant to *consider* rather than scan.
/// - **IBM Plex Sans** is the interface: rows, sublines, labels, running copy.
/// - **IBM Plex Mono** is for figures that must line up in a column.
///
/// ## The trap in the variable faces
///
/// Fraunces' `fvar` defaults are **wght 900, opsz 9, WONK 1**. Set no variations
/// and every headline in this app renders ultra-black, at the *smallest* optical
/// size, with the quirky alternates switched on — which looks like a decorative
/// font chosen badly rather than like a mistake, so it survives review. Every
/// style below therefore names all four axes explicitly, and [_fraunces] is the
/// only place they are named.
///
/// `opsz` tracks the actual point size, which is the entire purpose of an
/// optical-size axis: the same outline at 12pt and at 30pt is wrong at one of
/// them. It is fed the *scaled* size, so a reader at 200% gets the display
/// drawing rather than a magnified caption drawing.
///
/// ## Scaling
///
/// **Every screen must survive 85% and 200%** (clamped in the shell). Which
/// means, everywhere below this file: `minHeight` and never `height` around
/// text; row titles and sublines are one line then ellipsis; headlines and
/// questions wrap freely, because they are the content.
library;

import 'package:flutter/widgets.dart';

/// WONK off. Fraunces' alternates are its charm and they are also a costume;
/// this app's voice states findings plainly, and the swash forms argue with
/// that at every size a row title is read. One decision, in one place, rather
/// than a per-style judgement call that will drift.
const double _wonk = 0;

/// SOFT off — crisper terminals, which hold up better at 12pt on a phone.
const double _soft = 0;

List<FontVariation> _fraunces(double weight, double opticalSize) => [
  FontVariation('opsz', opticalSize.clamp(9.0, 144.0)),
  FontVariation('wght', weight),
  FontVariation('SOFT', _soft),
  FontVariation('WONK', _wonk),
];

/// The scale.
///
/// Sizes are unscaled logical points; Flutter applies the reader's text scale on
/// top. The one place that needs the *scaled* number is `opsz`, so each display
/// style is a function of the context rather than a constant.
abstract final class Typo {
  /// The single headline on a screen. Wraps freely — it is the content.
  static TextStyle hero(BuildContext context) =>
      _serif(context, 30, 460, -0.4, 1.24);

  /// A section or screen title.
  static TextStyle title(BuildContext context) =>
      _serif(context, 22, 500, -0.2, 1.28);

  /// The question on a review card. Wraps freely, and is the reason the card has
  /// a minimum height rather than a height.
  static TextStyle question(BuildContext context) =>
      _serif(context, 26, 420, -0.3, 1.32);

  /// A row title. One line, then ellipsis.
  static const TextStyle row = TextStyle(
    fontFamily: 'IBMPlexSans',
    fontSize: 16,
    height: 1.3,
    letterSpacing: -0.1,
    fontWeight: FontWeight.w500,
    fontVariations: [FontVariation('wght', 500), FontVariation('wdth', 100)],
  );

  /// Running copy. The only style allowed to be a paragraph.
  static const TextStyle body = TextStyle(
    fontFamily: 'IBMPlexSans',
    fontSize: 16,
    height: 1.45,
    fontWeight: FontWeight.w400,
    fontVariations: [FontVariation('wght', 400), FontVariation('wdth', 100)],
  );

  /// The line under a row title. One line, then ellipsis.
  static const TextStyle sub = TextStyle(
    fontFamily: 'IBMPlexSans',
    fontSize: 14,
    height: 1.35,
    fontWeight: FontWeight.w400,
    fontVariations: [FontVariation('wght', 400), FontVariation('wdth', 100)],
  );

  /// A navbar word, a chip, a button. Never a sentence.
  static const TextStyle label = TextStyle(
    fontFamily: 'IBMPlexSans',
    fontSize: 13,
    height: 1.2,
    letterSpacing: 0.1,
    fontWeight: FontWeight.w500,
    fontVariations: [FontVariation('wght', 500), FontVariation('wdth', 100)],
  );

  /// The label above a block of rows. Never a sentence, never a serif.
  ///
  /// **One serif voice per screen**, and it belongs to the finding — the
  /// sentence the reader is meant to stop and consider. A section label is a
  /// signpost, not a statement, and setting it in Fraunces put three display
  /// faces in one viewport on Today: the headline, then *Next*, then *Notes*,
  /// each competing to be the thing you read first. Small, wide and quiet is
  /// what makes the one loud thing on the screen legible as the loud thing.
  ///
  /// **Set in capitals and tracked wide**, which is the form the Path, You and
  /// Atlas screens had already arrived at independently — three hand-rolled
  /// copies of one style, which is how a design system stops being one. This is
  /// now the only definition; those call sites read it.
  ///
  /// Capitals earn their place here and nowhere else in the app: a label at
  /// this size has no descenders to hang a shape on, and tracked capitals read
  /// as a signpost at a glance rather than as a sentence that got small. The
  /// tracking is not decoration — capitals set at normal tracking are a solid
  /// block, and 1.2 is what separates them back into words.
  ///
  /// **Monospaced since ADR-0054.** The instrument pass sets every label on a
  /// readout in one voice — Plex Mono capitals — so a section label, the unit
  /// under a figure and the words beside a tick ruler read as the same
  /// instrument rather than three styles that happen to be small.
  static const TextStyle section = TextStyle(
    fontFamily: 'IBMPlexMono',
    fontSize: 11,
    height: 1.3,
    letterSpacing: 1.3,
    fontWeight: FontWeight.w500,
  );

  /// A readout's own label or unit: the same voice as [section], one step
  /// quieter in weight, for text that sits *inside* a figure or a capsule.
  static const TextStyle instrument = TextStyle(
    fontFamily: 'IBMPlexMono',
    fontSize: 11,
    height: 1.3,
    letterSpacing: 1.0,
    fontWeight: FontWeight.w500,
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

  /// A unit, a timestamp, a count's caption. Never a sentence.
  static const TextStyle caption = TextStyle(
    fontFamily: 'IBMPlexSans',
    fontSize: 12,
    height: 1.25,
    letterSpacing: 0.2,
    fontWeight: FontWeight.w500,
    fontVariations: [FontVariation('wght', 450), FontVariation('wdth', 100)],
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
      fontFamily: 'Fraunces',
      fontSize: size,
      height: lineHeight,
      letterSpacing: tracking,
      fontWeight: FontWeight.w500,
      fontVariations: _fraunces(weight, scaled),
      // Fraunces has tall ascenders, and a line box tighter than they need
      // clips the first line against whatever is above it — a viewport edge, a
      // padding, another block. Invisible at 100% and severe at 200%, which is
      // exactly the class of bug the camera exists to catch. Even leading puts
      // the slack above and below rather than all below.
      leadingDistribution: TextLeadingDistribution.even,
    );
  }
}

/// Applies a weight to an IBM Plex Sans style without losing the width axis.
///
/// `copyWith(fontWeight:)` alone does nothing to a variable face — the `wght`
/// variation wins, and the style silently keeps the weight it had. This is the
/// second variable-font trap in this file and it is invisible in a screenshot
/// taken at one weight.
TextStyle weighted(TextStyle base, double weight) => base.copyWith(
  fontWeight: FontWeight.values[((weight / 100).round() - 1).clamp(0, 8)],
  fontVariations: [
    FontVariation('wght', weight),
    const FontVariation('wdth', 100),
  ],
);

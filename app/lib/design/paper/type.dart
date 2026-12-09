/// The redo's type (ADR-0191): two faces, each with one job.
///
/// - **Bricolage Grotesque** says the one sentence a screen - where things
///   stand - and nothing else. Width 80, weight 700, tracking -0.024em, line
///   height 1. Its `opsz` is fed the *scaled* size, as the old serif's was, so
///   a reader at 200% gets the display drawing.
/// - **IBM Plex Sans** is everything you read: rows, labels, buttons, sheets.
///   Weights 400, 500 and 600, with tabular figures for times and money.
///
/// Every style names its axes: a variable face left to its defaults renders a
/// weight nobody chose.
library;

import 'package:flutter/widgets.dart';

import 'tokens.dart';

/// The sentence face's family, for the tests that count it (one a screen).
const String sayFamily = 'Bricolage';

/// Everything else.
const String plexFamily = 'IBMPlexSans';

/// The styles. Colours are left to the caller, who reads [Paper.of].
abstract final class PaperType {
  /// The one sentence a screen, sized for the window: 42 at 390 wide, down to
  /// 36 at 360 and below. Wraps freely - it is the content.
  static TextStyle say(BuildContext context, {double? width}) {
    final double w = width ?? MediaQuery.sizeOf(context).width;
    final double t = ((w - 360) / 30).clamp(0.0, 1.0);
    final double size =
        PaperSize.sayMin + (PaperSize.say - PaperSize.sayMin) * t;
    final double scaled = MediaQuery.textScalerOf(context).scale(size);
    return TextStyle(
      fontFamily: sayFamily,
      fontSize: size,
      height: 1.0,
      letterSpacing: PaperSize.sayTrack * size,
      fontWeight: FontWeight.w700,
      fontVariations: <FontVariation>[
        FontVariation('opsz', scaled.clamp(12.0, 96.0)),
        const FontVariation('wdth', PaperSize.sayWidth),
        const FontVariation('wght', PaperSize.sayWeight),
      ],
    );
  }

  static TextStyle _plex(double size, double weight, {double height = 1.35}) =>
      TextStyle(
        fontFamily: plexFamily,
        fontSize: size,
        height: height,
        fontWeight: weight >= 600
            ? FontWeight.w600
            : weight >= 500
            ? FontWeight.w500
            : FontWeight.w400,
        fontVariations: <FontVariation>[FontVariation('wght', weight)],
      );

  /// What you read: a row's title.
  static final TextStyle body = _plex(PaperSize.body, 400);

  /// A row's title when it is the thing on now: Plex 600 at 20, never a
  /// second sentence line.
  static final TextStyle focus = _plex(PaperSize.focus, 600, height: 1.25);

  /// Sub-lines, the date, the free line: the smallest text anywhere.
  static final TextStyle small = _plex(PaperSize.small, 400);

  /// A section label: small, 600.
  static final TextStyle label = _plex(PaperSize.small, 600);

  /// A time in the time column: small with tabular figures.
  static final TextStyle time = _plex(
    PaperSize.small,
    400,
  ).copyWith(fontFeatures: const <FontFeature>[FontFeature.tabularFigures()]);

  /// Words on buttons, tabs and the + Ask key.
  static final TextStyle control = _plex(PaperSize.control, 500, height: 1.2);

  /// A sheet's title, a reading.
  static final TextStyle sheet = _plex(PaperSize.sheet, 600, height: 1.25);

  /// The Ask field.
  static final TextStyle field = _plex(PaperSize.field, 400, height: 1.35);
}

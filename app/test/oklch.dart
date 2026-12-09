/// OKLCH and the hue fence, for the tests (ADR-0191).
///
/// The rule lives in the core (`crates/core/src/design/fence.rs`); this is
/// the same arithmetic so a test can hold a Dart colour literal to it. Björn
/// Ottosson's OKLab, in polar form.
library;

import 'dart:math' as math;
import 'dart:ui' show Color;

/// Where the fence starts and ends, in degrees, and the chroma at which a
/// hue counts - the core's `FENCE_FROM`, `FENCE_TO` and `FENCE_CHROMA`.
const double fenceFrom = 262;
const double fenceTo = 335;
const double fenceChroma = 0.04;

double _linear(double v) =>
    v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();

double _cbrt(double v) =>
    v < 0 ? -math.pow(-v, 1 / 3).toDouble() : math.pow(v, 1 / 3).toDouble();

/// A colour's OKLCH, as `(l, c, h)`. Alpha is ignored.
({double l, double c, double h}) oklch(int argb) {
  final double r = _linear(((argb >> 16) & 0xFF) / 255);
  final double g = _linear(((argb >> 8) & 0xFF) / 255);
  final double b = _linear((argb & 0xFF) / 255);
  final double l = _cbrt(
    0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b,
  );
  final double m = _cbrt(
    0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b,
  );
  final double s = _cbrt(
    0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b,
  );
  final double okL = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s;
  final double okA = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s;
  final double okB = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s;
  final double c = math.sqrt(okA * okA + okB * okB);
  double h = math.atan2(okB, okA) * 180 / math.pi;
  if (h < 0) h += 360;
  return (l: okL, c: c, h: h);
}

/// Whether a colour stays out of the fence.
bool passesFence(int argb) {
  final o = oklch(argb);
  return !(o.c >= fenceChroma && o.h >= fenceFrom && o.h <= fenceTo);
}

/// A Flutter colour as `0xAARRGGBB`.
int argbOf(Color c) => c.toARGB32();

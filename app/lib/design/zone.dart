/// The layout ruler: **the window decides the layout, never the device** (I-36).
///
/// There is no `isTablet` in this app, no `Platform.isIOS` branch in any layout,
/// and there will not be one. A phone in a freeform window on a desktop is a
/// narrow window; a folded phone is a narrow window; a portrait tablet is a
/// medium window that keeps its bar at the thumb. Every one of those is the same
/// question — how wide is the window — and asking about the device instead gets
/// three of the four wrong.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// How much width there is to work with.
///
/// Four names rather than a raw number, so a screen states the situation it is
/// laying out for instead of re-deriving it from a threshold it half remembers.
enum Zone {
  /// A phone in portrait, a folded phone, a narrow window. One column, and the
  /// navigation is a bar at the bottom where a thumb is.
  compact,

  /// A large phone in landscape, a small tablet, a half-screen window. Still one
  /// column of content and still a bar — but a hinge here promotes to two panes,
  /// so a single column never runs across the seam.
  medium,

  /// A tablet or a desktop window. The bar becomes a rail at the leading edge.
  expanded,

  /// A wide desktop window. Same as [expanded] for navigation; more room beside
  /// the content, which stays capped at [measure].
  large;

  /// The zone for the window this context is in.
  ///
  /// `MediaQuery.sizeOf` rather than `MediaQuery.of` so a size change rebuilds
  /// only what actually reads the size.
  static Zone of(BuildContext context) =>
      forWidth(MediaQuery.sizeOf(context).width);

  /// The zone for a width. The whole ruler, and the only place these four
  /// numbers exist.
  static Zone forWidth(double width) {
    if (width < 600) return Zone.compact;
    if (width < 840) return Zone.medium;
    if (width < 1200) return Zone.expanded;
    return Zone.large;
  }

  /// Whether navigation is a rail at the leading edge rather than a bar at the
  /// bottom.
  ///
  /// **Width alone.** A fold keeps its bar at the thumb even though it is two
  /// panes wide, because the reach of a hand is not a function of pixels.
  bool get railed => this == Zone.expanded || this == Zone.large;

  /// Whether content splits into two panes.
  ///
  /// Width **and** hinge: a hinge promotes at [medium], where a single column
  /// would otherwise be drawn across the seam of the display.
  bool panes({required bool hinged}) =>
      railed || (hinged && this != Zone.compact);
}

/// The widest a column of running content may be, in logical pixels.
///
/// Not a stylistic preference. Past roughly 75 characters the eye loses the
/// start of the next line on the return sweep, and at the app's body size that
/// is about this many points. A screen that lets its column grow with the window
/// is unreadable on the one device where it had the most room to be good.
const double measure = 600;

/// Constrains a column to [measure] and centres it, and is a **no-op below the
/// cap** (I-37).
///
/// The no-op matters as much as the cap: a `Center` around a column that is
/// already narrower than the limit still changes how a full-bleed child behaves
/// inside it, and that is how a sky stops reaching the edge of a phone.
/// How wide a [Measured] column actually is in this window.
///
/// The cap and the window, in one expression, because two things need the
/// answer and they may not disagree: the column itself, and anything that has
/// to reserve room for something laid out inside it.
double measuredWidth(BuildContext context, {double width = measure}) =>
    math.min(MediaQuery.sizeOf(context).width, width);

class Measured extends StatelessWidget {
  const Measured({super.key, required this.child, this.width = measure});

  /// The column.
  final Widget child;

  /// The cap. Defaults to [measure]; a sheet may hold itself narrower.
  final double width;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width <= width) return child;
    return Align(
      alignment: Alignment.topCenter,
      child: SizedBox(
        width: measuredWidth(context, width: width),
        child: child,
      ),
    );
  }
}

import 'package:flutter/widgets.dart';

import 'tokens.dart';

/// Carries the [Palette] down the tree.
///
/// This is what `Theme.of` would be if this app had a `Theme`, and it does not:
/// `MaterialApp` arrives carrying a seed colour and paints selection, focus and
/// every default control with it, and in this product **colour means a learning
/// temperature and nothing else**. Removing Material is the only way to make
/// that rule enforceable rather than aspirational.
class Skin extends InheritedWidget {
  const Skin({super.key, required this.palette, required super.child});

  /// The palette for this subtree.
  final Palette palette;

  /// The palette in scope.
  ///
  /// `dependOnInheritedWidgetOfExactType` so a brightness change rebuilds
  /// everything that actually reads colour, and nothing that does not.
  static Palette of(BuildContext context) {
    final Skin? skin = context.dependOnInheritedWidgetOfExactType<Skin>();
    assert(
      skin != null,
      'No Skin in scope. The shell installs one at the root.',
    );
    return skin!.palette;
  }

  @override
  bool updateShouldNotify(Skin old) => old.palette != palette;
}

/// One scroll feel, and it is Apple's (ADR-0100 §3).
///
/// `BouncingScrollPhysics` on **every** platform, including Android and desktop.
/// Two surfaces that scroll differently are two products, and the rubber band at
/// the end of a list is also the cheapest way to say "this is the end" without
/// drawing anything that says it.
///
/// The overscroll glow is removed for the same reason: it is Android's answer to
/// the question the bounce already answers, and having both is having two.
class OneScroll extends ScrollBehavior {
  const OneScroll();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}

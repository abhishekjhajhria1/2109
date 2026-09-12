/// One concept, handed from any screen to the map.
///
/// ## Why this exists at all
///
/// The Atlas can fly to a concept, trace what it stands on and open a panel
/// about it. Until now the only way to ask it to was to already be on it and
/// tap the right star — so the screen that *knows* which concept matters
/// (Today, holding a diagnosis that names a missing foundation) had no way to
/// say so.
///
/// This is the channel for that, and it is deliberately the smallest thing that
/// works: one nullable id, set by whoever knows, consumed once by the map.
///
/// ## Why a notifier rather than a constructor argument
///
/// The shell builds each destination lazily and then **keeps it** — that is
/// what preserves scroll position and animation state across a switch. So the
/// Atlas may already be alive and mounted when Today decides where it should
/// go, and passing a value through `build` would only reach a destination being
/// constructed for the first time. A notifier reaches it either way.
///
/// ## Consumed, not read
///
/// The map clears the target as soon as it acts on it. Leaving it set would
/// mean every later visit to the Atlas re-flies to a concept the reader dealt
/// with days ago, which is a screen that will not let you go anywhere else.
library;

import 'package:flutter/widgets.dart';

/// Carries a pending map target down the tree.
class MapTarget extends InheritedNotifier<ValueNotifier<String?>> {
  const MapTarget({
    super.key,
    required ValueNotifier<String?> target,
    required super.child,
  }) : super(notifier: target);

  /// The channel in scope, or null where there is none.
  ///
  /// **Nullable, and every caller must handle it.** The camera photographs
  /// screens standing on their own and a `!` here would turn a photograph into
  /// a crash — the same reason `CoreHost.maybeActOn` exists.
  static ValueNotifier<String?>? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MapTarget>()?.notifier;

  /// Asks the map to open on [conceptId].
  ///
  /// Does nothing where there is no channel, rather than throwing: a screen
  /// offering to show something on a map that does not exist in this tree is a
  /// screen being photographed, not a bug.
  static void aim(BuildContext context, String conceptId) {
    of(context)?.value = conceptId;
  }
}

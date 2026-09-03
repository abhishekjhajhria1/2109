/// Surface preferences that are not the core's business.
///
/// The sky's **style** is the one real example: which arrangement the stars are
/// drawn in is a way of looking, not a fact about what is known, so there is no
/// op for it and never will be — position always comes from the hash, and a
/// style only decides what to do with it. But it must be the *same* way of
/// looking on the Map and in You, or the reader has two skies. So it is lifted
/// here, above both, rather than kept as private state on whichever screen was
/// opened first.
///
/// Ephemeral on purpose: it resets to Constellation on a cold start. Persisting
/// it is a real feature (`shared_preferences`, a new dependency) and would be an
/// ADR, not a line snuck in here.
library;

import 'package:flutter/widgets.dart';

import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/skin.dart';
import '../design/sky.dart';
import '../design/tokens.dart';
import '../design/type.dart';

/// Holds the sky style and hands it, plus a setter, down the tree.
class SkyStyleHost extends StatefulWidget {
  const SkyStyleHost({super.key, required this.child});

  final Widget child;

  /// The style in scope.
  static SkyStyle of(BuildContext context) => _scope(context).style;

  /// Change the style. Rebuilds everything that read [of] and nothing else.
  static void set(BuildContext context, SkyStyle style) =>
      _scope(context).set(style);

  static _SkyStyleScope _scope(BuildContext context) {
    final _SkyStyleScope? scope = context
        .dependOnInheritedWidgetOfExactType<_SkyStyleScope>();
    assert(scope != null, 'No SkyStyleHost in scope.');
    return scope!;
  }

  @override
  State<SkyStyleHost> createState() => _SkyStyleHostState();
}

class _SkyStyleHostState extends State<SkyStyleHost> {
  SkyStyle _style = SkyStyle.constellation;

  @override
  Widget build(BuildContext context) {
    return _SkyStyleScope(
      style: _style,
      set: (SkyStyle s) {
        if (s != _style) setState(() => _style = s);
      },
      child: widget.child,
    );
  }
}

class _SkyStyleScope extends InheritedWidget {
  const _SkyStyleScope({
    required this.style,
    required this.set,
    required super.child,
  });

  final SkyStyle style;
  final ValueChanged<SkyStyle> set;

  @override
  bool updateShouldNotify(_SkyStyleScope old) => old.style != style;
}

/// The control for how the stars are arranged, shared by the Map and by You.
///
/// **Solid, never glass.** It sits on the sky with the whole picture behind it,
/// and a blur over content that is already the content is the muddy rectangle
/// the glass rules forbid — the rail is solid for exactly the same reason. Reads
/// and writes the one shared [SkyStyleHost], so the two screens can never show
/// the sky two different ways.
class SkyStylePicker extends StatelessWidget {
  const SkyStylePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final SkyStyle current = SkyStyleHost.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(R.chip),
        border: p.isDark ? Border.all(color: p.rule, width: M.hair) : null,
        boxShadow: [
          BoxShadow(
            color: p.isDark ? const Color(0x66000000) : const Color(0x14171A22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          for (final SkyStyle s in SkyStyle.values)
            Expanded(
              child: _Segment(
                style: s,
                selected: s == current,
                onTap: () => SkyStyleHost.set(context, s),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final SkyStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Color tint = selected ? p.ink : p.inkSoft;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: travel(context, D.destination),
        curve: ease,
        alignment: Alignment.center,
        constraints: const BoxConstraints(minHeight: M.touch - 6),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: selected
              ? (p.isDark ? p.surfaceHover : p.surfaceSunk)
              : const Color(0x00000000),
          borderRadius: BorderRadius.circular(R.chip),
        ),
        child: Text(
          style.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: Typo.label.copyWith(color: tint),
        ),
      ),
    );
  }
}

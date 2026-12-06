/// The redo's small parts (ADR-0191): the press, the buttons, the section
/// label, the pen tick and strike, and the ink marker under a chosen word.
///
/// Every timing is a token from the core's `design/paper.rs`, through
/// `tokens.dart`; nothing here names a duration or a curve of its own. Under
/// Reduce Motion the squish, the pen's travel and the marker's glide go, and
/// what they say stays: a tick is still drawn, only at once.
library;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../motion.dart' show reduced;
import 'pict.dart';
import 'tokens.dart';
import 'type.dart';

/// Runs [c] to [target] on [spring], from where it visibly is.
void springTo(
  AnimationController c,
  double target,
  PaperSpring spring, {
  double velocity = 0,
}) {
  c.animateWith(
    SpringSimulation(spring.description, c.value, target, velocity),
  );
}

/// Something a finger presses: it answers on touch-down, not on lift.
///
/// [squish] scales a filled control - a button, the + Ask key - a little
/// under the finger, in on the quick spring and out on the one that gives.
/// [fill] lays the press tint behind a row, at once on touch-down and away
/// over [PaperMs.pressOut] - acknowledgement immediate, only the recovery
/// takes time.
class PaperPress extends StatefulWidget {
  const PaperPress({
    super.key,
    required this.child,
    this.onTap,
    this.squish = false,
    this.fill = false,
    this.label,
    this.button = true,
    this.radius = PaperRadius.fill,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool squish;
  final bool fill;

  /// What a screen reader says, when the child's own words are not enough.
  final String? label;

  final bool button;

  /// The press tint's corner, for [fill].
  final double radius;

  @override
  State<PaperPress> createState() => _PaperPressState();
}

class _PaperPressState extends State<PaperPress>
    with SingleTickerProviderStateMixin {
  // Made in initState, not lazily: a lazy controller first touched in
  // dispose() is created there, asking for a ticker from a tree that is
  // being taken down.
  late final AnimationController _c;
  bool _down = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController.unbounded(vsync: this);
  }

  void _press(bool down) {
    if (widget.onTap == null || down == _down) return;
    setState(() => _down = down);
    if (!widget.squish || reduced(context)) return;
    springTo(
      _c,
      down ? 1 : 0,
      down ? PaperSprings.pressIn : PaperSprings.pressOut,
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    Widget child = widget.child;
    if (widget.squish) {
      child = AnimatedBuilder(
        animation: _c,
        builder: (BuildContext context, Widget? child) =>
            Transform.scale(scale: 1 - 0.03 * _c.value, child: child),
        child: child,
      );
    }
    if (widget.fill) {
      child = Stack(
        children: <Widget>[
          Positioned.fill(
            left: PaperSpace.fillInset,
            right: PaperSpace.fillInset,
            top: PaperSpace.fillGap,
            bottom: PaperSpace.fillGap,
            child: AnimatedOpacity(
              opacity: _down ? 1 : 0,
              duration: _down ? Duration.zero : PaperMs.of(PaperMs.pressOut),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.press,
                  borderRadius: BorderRadius.circular(widget.radius),
                ),
              ),
            ),
          ),
          child,
        ],
      );
    }
    return Semantics(
      button: widget.button && widget.onTap != null,
      label: widget.label,
      child: Listener(
        onPointerDown: (_) => _press(true),
        onPointerUp: (_) => _press(false),
        onPointerCancel: (_) => _press(false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapCancel: () => _press(false),
          child: child,
        ),
      ),
    );
  }
}

/// The one filled button a place has: an ink pill, its words in on-ink.
class InkButton extends StatelessWidget {
  const InkButton({
    super.key,
    required this.label,
    required this.onTap,
    this.wide = false,
  });

  final String label;
  final VoidCallback? onTap;

  /// Full width and a little taller, at the foot of a sheet.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return PaperPress(
      squish: true,
      onTap: onTap,
      child: _Pill(
        wide: wide,
        color: p.ink,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style:
              (wide
                      ? PaperType.label.copyWith(fontSize: PaperSize.body)
                      : PaperType.control)
                  .copyWith(color: p.onInk, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// A second choice beside the ink one: outlined in the rule, never filled.
class QuietButton extends StatelessWidget {
  const QuietButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return PaperPress(
      squish: true,
      onTap: onTap,
      child: _Pill(
        border: p.rule,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: PaperType.control.copyWith(
            color: p.ink,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// A word that does something, with no edge at all: *Close*, *Later*.
class WordButton extends StatelessWidget {
  const WordButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return PaperPress(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              maxLines: 1,
              style: PaperType.control.copyWith(color: p.ink),
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.child,
    this.color,
    this.border,
    this.wide = false,
  });

  final Widget child;
  final Color? color;
  final Color? border;
  final bool wide;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      minHeight: wide ? 52 : 44,
      minWidth: wide ? double.infinity : 0,
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(PaperRadius.action),
        border: border == null ? null : Border.all(color: border!, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
        child: Center(
          widthFactor: wide ? null : 1,
          heightFactor: 1,
          child: child,
        ),
      ),
    ),
  );
}

/// A section's name: sentence case, soft ink, a hairline under it.
class PaperLabel extends StatelessWidget {
  const PaperLabel(this.text, {super.key, this.gutter = PaperSpace.gutter});

  final String text;
  final double gutter;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Semantics(
      header: true,
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: gutter),
        padding: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: p.hairline)),
        ),
        child: Text(text, style: PaperType.label.copyWith(color: p.inkSoft)),
      ),
    );
  }
}

/// The tick: a hand-drawn ring and a pen-stroke check, drawn on the tick
/// spring from the moment the finger lands.
class PenTick extends StatefulWidget {
  const PenTick({
    super.key,
    required this.done,
    required this.onTap,
    required this.label,
  });

  final bool done;

  /// Null draws the ring and takes no tap: a mark that stands as given.
  final VoidCallback? onTap;

  /// The row's title and what the tick does, for a screen reader. Not said
  /// when [onTap] is null: a tick that takes no tap merges into its row,
  /// which already says *done*, and only its checked state is kept.
  final String label;

  @override
  State<PenTick> createState() => _PenTickState();
}

class _PenTickState extends State<PenTick> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
    value: widget.done ? 1 : 0,
  );

  @override
  void didUpdateWidget(PenTick old) {
    super.didUpdateWidget(old);
    if (old.done != widget.done) _draw(widget.done);
  }

  void _draw(bool done) {
    if (reduced(context)) {
      _c.value = done ? 1 : 0;
    } else {
      springTo(_c, done ? 1 : 0, PaperSprings.tick);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Semantics(
      button: widget.onTap != null,
      checked: widget.done,
      label: widget.onTap == null ? null : widget.label,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: Listener(
        // The pen starts on touch-down: the stroke is already moving when
        // the finger lifts, so the tap feels answered, not processed.
        onPointerDown: (_) {
          if (widget.onTap != null && !widget.done) _draw(true);
        },
        onPointerCancel: (_) {
          if (!widget.done) _draw(false);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapCancel: () {
            if (!widget.done) _draw(false);
          },
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: SizedBox.square(
                dimension: 24,
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (BuildContext context, Widget? _) => CustomPaint(
                    painter: _TickPainter(
                      drawn: _c.value.clamp(0.0, 1.0),
                      ring: widget.done ? p.ink : p.inkFaint,
                      ink: p.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TickPainter extends CustomPainter {
  _TickPainter({required this.drawn, required this.ring, required this.ink});

  final double drawn;
  final Color ring;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24);
    canvas.drawPath(
      PenMarks.ring,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = ring,
    );
    if (drawn > 0) {
      canvas.drawPath(
        drawnPart(PenMarks.check, drawn),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.1
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = ink,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TickPainter old) =>
      old.drawn != drawn || old.ring != ring || old.ink != ink;
}

/// A title that a tick strikes through, the pen line drawn across it in
/// step with the check.
class StruckTitle extends StatefulWidget {
  const StruckTitle({
    super.key,
    required this.text,
    required this.struck,
    required this.style,
  });

  final String text;
  final bool struck;
  final TextStyle style;

  @override
  State<StruckTitle> createState() => _StruckTitleState();
}

class _StruckTitleState extends State<StruckTitle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
    value: widget.struck ? 1 : 0,
  );

  @override
  void didUpdateWidget(StruckTitle old) {
    super.didUpdateWidget(old);
    if (old.struck == widget.struck) return;
    if (reduced(context)) {
      _c.value = widget.struck ? 1 : 0;
    } else {
      springTo(_c, widget.struck ? 1 : 0, PaperSprings.tick);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (BuildContext context, Widget? text) => CustomPaint(
      foregroundPainter: _StrikePainter(
        _c.value.clamp(0.0, 1.0),
        widget.style.color ?? const Color(0xFF1F2328),
      ),
      child: text,
    ),
    child: Text(
      widget.text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: widget.style,
    ),
  );
}

class _StrikePainter extends CustomPainter {
  _StrikePainter(this.drawn, this.color);

  final double drawn;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (drawn <= 0) return;
    // The drawing's box: 100 x 10, 3 past each end, centred on the x-height.
    final double w = size.width + 6;
    canvas.save();
    canvas.translate(-3, size.height / 2 - 4);
    canvas.scale(w / 100, 1);
    canvas.drawPath(
      drawnPart(PenMarks.strike, drawn),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StrikePainter old) =>
      old.drawn != drawn || old.color != color;
}

/// Words side by side with one ink marker under the chosen one - the bar's
/// tabs, Day and Week. The marker's two ends travel on two springs, the end
/// in front quicker, so it stretches toward where it is going and catches
/// up (the drawing's marker; `PaperMarker`).
class MarkedWords extends StatefulWidget {
  const MarkedWords({
    super.key,
    required this.words,
    required this.chosen,
    required this.onChoose,
    required this.style,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
    this.markerFromBottom = 6,
    this.height = 48,
    this.firstFlush = false,
  });

  final List<String> words;
  final int chosen;
  final ValueChanged<int> onChoose;
  final TextStyle style;
  final EdgeInsets padding;
  final double markerFromBottom;
  final double height;

  /// No padding before the first word, so it lines up with the text above.
  final bool firstFlush;

  @override
  State<MarkedWords> createState() => _MarkedWordsState();
}

class _MarkedWordsState extends State<MarkedWords>
    with TickerProviderStateMixin {
  late final AnimationController _l = AnimationController.unbounded(
    vsync: this,
  );
  late final AnimationController _r = AnimationController.unbounded(
    vsync: this,
  );
  final GlobalKey _box = GlobalKey();
  late List<GlobalKey> _words = _keys();
  bool _placed = false;

  List<GlobalKey> _keys() => <GlobalKey>[
    for (final String _ in widget.words) GlobalKey(),
  ];

  static final SpringDescription _follow = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: PaperMarker.stiffness,
    ratio: PaperMarker.damping,
  );
  static final SpringDescription _lead = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: PaperMarker.leadStiffness,
    ratio: PaperMarker.leadDamping,
  );

  @override
  void didUpdateWidget(MarkedWords old) {
    super.didUpdateWidget(old);
    if (old.words.length != widget.words.length) _words = _keys();
    WidgetsBinding.instance.addPostFrameCallback((_) => _place());
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _place());
  }

  (double, double)? _edges(int i) {
    final RenderBox? box =
        _box.currentContext?.findRenderObject() as RenderBox?;
    final RenderBox? word =
        _words[i].currentContext?.findRenderObject() as RenderBox?;
    if (box == null || word == null || !box.hasSize || !word.hasSize) {
      return null;
    }
    final Offset at = word.localToGlobal(Offset.zero, ancestor: box);
    return (at.dx - 2, at.dx + word.size.width + 2);
  }

  void _place() {
    if (!mounted) return;
    final (double, double)? e = _edges(widget.chosen);
    if (e == null) return;
    final (double l, double r) = e;
    if (!_placed || reduced(context)) {
      _placed = true;
      _l.value = l;
      _r.value = r;
      setState(() {});
      return;
    }
    if (l == _l.value && r == _r.value) return;
    final bool right = l > _l.value;
    _l.animateWith(
      SpringSimulation(right ? _follow : _lead, _l.value, l, _l.velocity),
    );
    _r.animateWith(
      SpringSimulation(right ? _lead : _follow, _r.value, r, _r.velocity),
    );
  }

  @override
  void dispose() {
    _l.dispose();
    _r.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Stack(
      key: _box,
      clipBehavior: Clip.none,
      children: <Widget>[
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (int i = 0; i < widget.words.length; i++)
              Semantics(
                selected: i == widget.chosen,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => widget.onChoose(i),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: widget.height),
                    child: Padding(
                      padding: i == 0 && widget.firstFlush
                          ? widget.padding.copyWith(left: 0)
                          : widget.padding,
                      child: Center(
                        widthFactor: 1,
                        child: AnimatedDefaultTextStyle(
                          duration: PaperMs.of(PaperMs.fade),
                          style: widget.style.copyWith(
                            color: i == widget.chosen ? p.ink : p.inkFaint,
                            fontWeight: i == widget.chosen
                                ? FontWeight.w600
                                : FontWeight.w500,
                            fontVariations: <FontVariation>[
                              FontVariation(
                                'wght',
                                i == widget.chosen ? 600 : 500,
                              ),
                            ],
                          ),
                          child: Text(
                            widget.words[i],
                            key: _words[i],
                            maxLines: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (_placed)
          AnimatedBuilder(
            animation: Listenable.merge(<Listenable>[_l, _r]),
            builder: (BuildContext context, Widget? _) {
              final double l = _l.value;
              final double r = _r.value < l + 6 ? l + 6 : _r.value;
              return Positioned(
                left: l,
                width: r - l,
                bottom: widget.markerFromBottom,
                height: 2,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: p.ink,
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

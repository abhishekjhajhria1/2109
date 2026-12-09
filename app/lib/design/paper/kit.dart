/// The redo's small parts (ADR-0191): the press, the buttons, the section
/// label, the pen tick and strike, and the ink marker under a chosen word -
/// and, for the sheets (ADR-0198), the row, the field, the one-of choice,
/// the sunk value box and the empty line.
///
/// Every timing is a token from the core's `design/paper.rs`, through
/// `tokens.dart`; nothing here names a duration or a curve of its own. Under
/// Reduce Motion the squish, the pen's travel and the marker's glide go, and
/// what they say stays: a tick is still drawn, only at once.
library;

import 'package:flutter/cupertino.dart'
    show cupertinoTextSelectionHandleControls;
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart'
    show TextCapitalization, TextInputAction, TextInputType;
import 'package:flutter/widgets.dart';

import '../../shell/prefs.dart';
import '../feel.dart';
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
///
/// **A finger that moves past the touch slop lets go at once**, as the old
/// kit's `Pressable` did: in a list that moves under it, the drag is a
/// scroll, and a row left lit while the list slides is a row that seems
/// about to open.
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
    this.fillAt = const EdgeInsets.symmetric(
      horizontal: PaperSpace.fillInset,
      vertical: PaperSpace.fillGap,
    ),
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

  /// Where the press tint sits against the child, for [fill]. Inset on a
  /// row that runs the window's width; outset on a row inside a sheet's
  /// margins, so the tint reaches past the words.
  final EdgeInsets fillAt;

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

  /// Out at once rather than over [PaperMs.pressOut]: a scroll took the
  /// finger, and nothing was pressed.
  bool _taken = false;

  Offset? _from;

  @override
  void initState() {
    super.initState();
    _c = AnimationController.unbounded(vsync: this);
  }

  void _press(bool down, {bool taken = false}) {
    if (widget.onTap == null || down == _down) return;
    setState(() {
      _down = down;
      _taken = taken;
    });
    if (!widget.squish || reduced(context)) return;
    if (taken) {
      _c.value = 0;
      return;
    }
    springTo(
      _c,
      down ? 1 : 0,
      down ? PaperSprings.pressIn : PaperSprings.pressOut,
    );
  }

  void _move(PointerMoveEvent e) {
    final Offset? from = _from;
    if (from != null && (e.position - from).distance > kTouchSlop) {
      _from = null;
      _press(false, taken: true);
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
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned.fill(
            left: widget.fillAt.left,
            right: widget.fillAt.right,
            top: widget.fillAt.top,
            bottom: widget.fillAt.bottom,
            child: AnimatedOpacity(
              opacity: _down ? 1 : 0,
              duration: _down || _taken
                  ? Duration.zero
                  : PaperMs.of(PaperMs.pressOut),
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
        onPointerDown: (PointerDownEvent e) {
          _from = e.position;
          _press(true);
        },
        onPointerMove: _move,
        onPointerUp: (_) {
          _from = null;
          _press(false);
        },
        onPointerCancel: (_) {
          _from = null;
          _press(false, taken: true);
        },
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
/// With no [onTap] it is not ready yet - a *Save* with nothing typed - and
/// draws sunk, its words faint.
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

  /// How big a pill for [label] stands at the reader's size, for a head
  /// that has to know before it lays out (the Atlas list's Map).
  static Size sizeFor(BuildContext context, String label) {
    final TextPainter measure = TextPainter(
      text: TextSpan(text: label, style: _style),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final Size size = Size(
      measure.width + 44,
      measure.height + 22 > 44 ? measure.height + 22 : 44,
    );
    measure.dispose();
    return size;
  }

  static final TextStyle _style = PaperType.control.copyWith(
    fontWeight: FontWeight.w600,
    fontVariations: const <FontVariation>[FontVariation('wght', 600)],
  );

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final bool ready = onTap != null;
    return Semantics(
      enabled: ready,
      child: PaperPress(
        squish: true,
        onTap: onTap,
        child: _Pill(
          wide: wide,
          color: ready ? p.ink : p.sunk,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style:
                (wide
                        ? PaperType.label.copyWith(fontSize: PaperSize.body)
                        : PaperType.control)
                    .copyWith(
                      color: ready ? p.onInk : p.inkFaint,
                      // The axis too: `fontWeight` alone leaves a variable
                      // face at the weight its `wght` variation names.
                      fontWeight: FontWeight.w600,
                      fontVariations: const <FontVariation>[
                        FontVariation('wght', 600),
                      ],
                    ),
          ),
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
            fontVariations: const <FontVariation>[FontVariation('wght', 600)],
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

/// The paper's ground under the whole window, for a mode drawn over a live
/// destination (Review, Curious, a room): opaque, so two screens never show
/// at once. It took the moving light's place (M5, ADR-0205).
class PaperGround extends StatelessWidget {
  const PaperGround({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Paper.of(context).ground,
    child: SizedBox.expand(child: child),
  );
}

/// A section's name: sentence case, soft ink, a hairline under it.
class PaperLabel extends StatelessWidget {
  const PaperLabel(
    this.text, {
    super.key,
    this.gutter = PaperSpace.gutter,
    this.trailing,
  });

  final String text;
  final double gutter;

  /// At the label's far end, on its line: a count, or a word that adds to
  /// the section (*Add*).
  final Widget? trailing;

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
        child: trailing == null
            ? Text(text, style: PaperType.label.copyWith(color: p.inkSoft))
            : Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      text,
                      style: PaperType.label.copyWith(color: p.inkSoft),
                    ),
                  ),
                  trailing!,
                ],
              ),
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

/// How tightly this phone packs its rows (ADR-0195 §5): Roomy unless the
/// reader chose Compact. Today's rows and every sheet's rows read it.
PaperRows rowsOf(BuildContext context) =>
    SettingsHost.maybeOf(context)?.spacing == RowSpacing.compact
    ? PaperRows.compact
    : PaperRows.roomy;

/// A row in a sheet (ADR-0198): a title, a line under it, and at the far
/// end a value word, a mark or a chevron; a hairline under it.
///
/// It sits inside the sheet's margins, so its press tint reaches out past
/// the words rather than in from the window's edge. [onTap] is given the
/// row's own context: a sheet opened from the row grows out of it.
class PaperRow extends StatelessWidget {
  const PaperRow({
    super.key,
    required this.title,
    this.titleLines = 1,
    this.sub,
    this.subLines = 1,
    this.mark,
    this.value,
    this.trailing,
    this.leading,
    this.chevron = false,
    this.onTap,
    this.label,
    this.rule = true,
  });

  /// One line, then ellipsis, unless [titleLines] says otherwise.
  final String title;

  /// More than one only where the title is a sentence the reader answers -
  /// an offer from the assistant, a picker's option - rather than the name
  /// of a thing.
  final int titleLines;

  /// Under the title, soft; one line unless [subLines] says otherwise.
  final String? sub;

  /// More than one only where the line under the title is what a reader
  /// chooses on.
  final int subLines;

  /// A small mark before [sub], on its first line: a temperature's pip,
  /// whose word [sub] opens with (I-35).
  final Widget? mark;

  /// A short value at the far end, in soft ink: an amount, *Off*, a time.
  final String? value;

  /// A mark at the far end, after [value]: a `PenTick`.
  final Widget? trailing;

  /// A picture before the words.
  final Widget? leading;

  /// Whether a chevron says the row opens something. Ignored with no
  /// [onTap]: an affordance for nothing is a lie.
  final bool chevron;

  final void Function(BuildContext row)? onTap;

  /// What a screen reader says in place of the row's words.
  final String? label;

  /// The hairline under the row; off for the last row of a block that
  /// ends in its own edge.
  final bool rule;

  Widget _sub(Widget words) {
    final Widget? before = mark;
    if (before == null) return words;
    return Row(
      children: <Widget>[
        before,
        const SizedBox(width: PaperSpace.s1),
        Flexible(child: words),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final PaperRows m = rowsOf(context);
    final void Function(BuildContext row)? tap = onTap;
    final String? under = sub;
    final String? said = value;
    final Widget? lead = leading;
    final Widget? end = trailing;

    final Widget words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          title,
          maxLines: titleLines,
          overflow: TextOverflow.ellipsis,
          style: PaperType.body.copyWith(
            color: p.ink,
            fontWeight: FontWeight.w500,
            fontVariations: const <FontVariation>[FontVariation('wght', 500)],
          ),
        ),
        if (under != null && under.isNotEmpty)
          _sub(
            Text(
              under,
              maxLines: subLines,
              overflow: TextOverflow.ellipsis,
              style: PaperType.small.copyWith(color: p.inkSoft),
            ),
          ),
      ],
    );

    Widget row = DecoratedBox(
      decoration: BoxDecoration(
        border: rule ? Border(bottom: BorderSide(color: p.hairline)) : null,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: m.min),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: m.pad),
          child: Row(
            children: <Widget>[
              if (lead != null) ...<Widget>[
                lead,
                const SizedBox(width: PaperSpace.columnGap),
              ],
              Expanded(
                child: tap == null && end != null && label == null
                    ? MergeSemantics(child: words)
                    : words,
              ),
              if (said != null && said.isNotEmpty) ...<Widget>[
                const SizedBox(width: PaperSpace.s3),
                Text(
                  said,
                  maxLines: 1,
                  style: PaperType.control.copyWith(
                    color: p.inkSoft,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ],
              if (end != null) ...<Widget>[
                const SizedBox(width: PaperSpace.s1),
                end,
              ],
              if (chevron && tap != null) ...<Widget>[
                const SizedBox(width: PaperSpace.s2),
                PenView(PenMarks.chevron, size: 20, color: p.inkFaint),
              ],
            ],
          ),
        ),
      ),
    );
    if (label != null) row = ExcludeSemantics(child: row);
    if (tap == null) {
      if (label != null) return Semantics(label: label, child: row);
      // A control at the far end - *Take back* - is its own button, so only
      // the words are merged; merging the whole row would swallow it.
      return end == null ? MergeSemantics(child: row) : row;
    }
    return Builder(
      builder: (BuildContext at) => PaperPress(
        fill: true,
        radius: PaperRadius.press,
        fillAt: const EdgeInsets.symmetric(
          horizontal: -PaperSpace.s3,
          vertical: PaperSpace.fillGap,
        ),
        onTap: () => tap(at),
        label: label,
        child: row,
      ),
    );
  }
}

/// A row that holds more than a line: who wrote and what, with the replies
/// under it; an offer and its answers. Padded and ruled as a [PaperRow] is,
/// and never a button itself - the buttons in it are, so a tap on its words
/// does nothing a reader did not choose.
class PaperEntry extends StatelessWidget {
  const PaperEntry({
    super.key,
    required this.lines,
    this.actions = const <Widget>[],
    this.rule = true,
  });

  /// The words, top to bottom.
  final List<Widget> lines;

  /// Buttons under the words, side by side while they fit.
  final List<Widget> actions;

  final bool rule;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final PaperRows m = rowsOf(context);
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: rule ? Border(bottom: BorderSide(color: p.hairline)) : null,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: m.pad + PaperSpace.s1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ...lines,
              if (actions.isNotEmpty) ...<Widget>[
                const SizedBox(height: PaperSpace.s3),
                Wrap(
                  spacing: PaperSpace.s2,
                  runSpacing: PaperSpace.s2,
                  children: actions,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The field (ADR-0198): sunk, one line or several, its hint behind the
/// words and never swapped for them, so nothing moves when the first
/// letter lands.
///
/// **The whole box takes a tap, not only the line of text in it**: in an
/// empty field three rows high the text is one line at the top, and a tap
/// below it must still raise the keyboard (`known-traps.md`, a field that
/// would not take a tap below its first line).
class PaperField extends StatefulWidget {
  const PaperField({
    super.key,
    required this.controller,
    required this.hint,
    this.label,
    this.focus,
    this.rows = 1,
    this.maxRows,
    this.keyboard,
    this.action,
    this.capitalization = TextCapitalization.sentences,
    this.autofocus = false,
    this.clear = false,
    this.onChanged,
    this.onSubmitted,
    this.style,
  });

  /// Owned by the caller, so what was typed outlives a rebuild.
  final TextEditingController controller;

  /// Behind an empty field, faint.
  final String hint;

  /// Above the field, soft: what it is for. Also what a screen reader
  /// calls it; [hint] when there is none.
  final String? label;

  /// The caller's own, when it moves focus itself; otherwise the field's.
  final FocusNode? focus;

  /// The fewest lines of room.
  final int rows;

  /// The most lines before it scrolls inside; one when [rows] is one,
  /// otherwise as many as are typed.
  final int? maxRows;

  /// Words, unless an amount wants the number pad.
  final TextInputType? keyboard;

  /// What the action key says: *Done* on one line, a new line on several.
  final TextInputAction? action;

  /// Sentences for prose; none for a search or a name typed as given.
  final TextCapitalization capitalization;

  final bool autofocus;

  /// A *Clear* word at the far end once there is something to clear.
  final bool clear;

  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// The field size unless given.
  final TextStyle? style;

  @override
  State<PaperField> createState() => _PaperFieldState();
}

class _PaperFieldState extends State<PaperField> {
  /// Made here when the caller gives none, and disposed here.
  FocusNode? _own;

  FocusNode get _focus => widget.focus ?? (_own ??= FocusNode());

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_redraw);
  }

  @override
  void didUpdateWidget(PaperField old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_redraw);
      widget.controller.addListener(_redraw);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_redraw);
    _own?.dispose();
    super.dispose();
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  /// Focuses the field from a tap anywhere on it, the cursor at the end -
  /// where somebody tapping below what they wrote means to carry on.
  void _focusWell() {
    final TextEditingController c = widget.controller;
    if (!c.selection.isValid) {
      c.selection = TextSelection.collapsed(offset: c.text.length);
    }
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final bool empty = widget.controller.text.isEmpty;
    final TextStyle style = (widget.style ?? PaperType.field).copyWith(
      color: p.ink,
    );
    final int? maxLines = widget.maxRows ?? (widget.rows == 1 ? 1 : null);
    final bool multi = maxLines != 1;
    final bool overlaid = Overlay.maybeOf(context) != null;
    final String called = widget.label ?? widget.hint;
    final double line =
        MediaQuery.textScalerOf(context).scale(style.fontSize ?? 19) *
        (style.height ?? 1.35);

    final Widget box = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _focusWell,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.sunk,
          borderRadius: BorderRadius.circular(PaperRadius.field),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 13, widget.clear ? 8 : 16, 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 2, right: widget.clear ? 8 : 0),
                  child: ConstrainedBox(
                    // Room for [rows] lines from the start; one line is
                    // the words' own height, so a one-line field is as
                    // tall as what it holds.
                    constraints: BoxConstraints(
                      minHeight: widget.rows > 1 ? line * widget.rows : 0,
                    ),
                    child: Stack(
                      children: <Widget>[
                        if (empty)
                          IgnorePointer(
                            child: Text(
                              widget.hint,
                              maxLines: widget.rows > 1 ? 3 : 1,
                              overflow: TextOverflow.ellipsis,
                              style: style.copyWith(color: p.inkFaint),
                            ),
                          ),
                        Semantics(
                          label: called,
                          textField: true,
                          child: EditableText(
                            controller: widget.controller,
                            focusNode: _focus,
                            style: style,
                            cursorColor: p.ink,
                            backgroundCursorColor: p.inkFaint,
                            selectionColor: p.press,
                            keyboardType:
                                widget.keyboard ??
                                (multi
                                    ? TextInputType.multiline
                                    : TextInputType.text),
                            textInputAction:
                                widget.action ??
                                (multi
                                    ? TextInputAction.newline
                                    : TextInputAction.done),
                            textCapitalization: widget.capitalization,
                            minLines: 1,
                            maxLines: maxLines,
                            autofocus: widget.autofocus,
                            onChanged: widget.onChanged,
                            onSubmitted: widget.onSubmitted,
                            // Handles need an Overlay to draw in; a sheet
                            // mounted bare by a test has none, and gets a
                            // field without handles rather than a crash.
                            selectionControls: overlaid
                                ? cupertinoTextSelectionHandleControls
                                : null,
                            showSelectionHandles: overlaid,
                            enableInteractiveSelection: true,
                            rendererIgnoresPointer: false,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (widget.clear && !empty)
                WordButton(
                  label: 'Clear',
                  onTap: () {
                    widget.controller.clear();
                    widget.onChanged?.call('');
                    _focus.requestFocus();
                  },
                ),
            ],
          ),
        ),
      ),
    );
    final String? above = widget.label;
    if (above == null) return box;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[FieldLabel(above), box],
    );
  }
}

/// A field's or a choice's name, small and soft, just above it - no rule,
/// as a control's name is part of the control. A screen reader hears the
/// control called by it instead. [trailing] sits at its far end: *Remove*.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final Widget words = ExcludeSemantics(
      child: Text(text, style: PaperType.small.copyWith(color: p.inkSoft)),
    );
    final Widget? end = trailing;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: end == null
          ? words
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(child: words),
                end,
              ],
            ),
    );
  }
}

/// One of a few (ADR-0198): pills side by side, the chosen one in ink.
///
/// **One per line when any word does not fit beside the margin at the
/// reader's type size**, measured at that size rather than against the
/// column, so 200% stacks them rather than cutting a word. Every option the
/// core can answer with must be in [options] - the core's own default
/// above all - or the control shows nothing chosen, which reads as broken
/// (`known-traps.md`, a segmented control with nothing selected in it).
class PaperChoice<T> extends StatelessWidget {
  const PaperChoice({
    super.key,
    required this.options,
    required this.chosen,
    required this.onChoose,
    this.label,
    this.heard,
    this.again = false,
    this.feels = true,
    this.switches = false,
  });

  /// An On and an Off, written as `(true, 'On'), (false, 'Off')` - a switch
  /// with its two words showing, so it reads in greyscale (I-35) and needs
  /// no knob to be understood.
  static const List<(bool, String)> onOff = <(bool, String)>[
    (true, 'On'),
    (false, 'Off'),
  ];

  /// Each option's value and its word.
  final List<(T, String)> options;
  final T? chosen;
  final ValueChanged<T> onChoose;

  /// The group's name, drawn above it as a field's is, and what a screen
  /// reader calls it.
  final String? label;

  /// What a screen reader calls the group when nothing is drawn above it -
  /// Edit Today's setups, which the sheet's own line introduces.
  final String? heard;

  /// The chosen pill takes a tap too: Edit Today's setup, which puts back
  /// what was moved since it was chosen.
  final bool again;

  /// Plays the step (ADR-0197). False when [onChoose] writes, and plays its
  /// own once the core has the write - a refusal is felt as a refusal and
  /// nothing else.
  final bool feels;

  /// An on/off choice, felt as a switch (`Feel.toggle`) rather than a step
  /// (ADR-0197). Said by the caller: a choice of two names is a picker even
  /// when it is held as a bool.
  final bool switches;

  static const double _pad = 18;

  /// How wide [words] stand side by side at the reader's size: what a
  /// room's head measures to know whether a choice fits beside its title.
  static double rowWidth(BuildContext context, List<String> words) {
    double width = 0;
    for (final String word in words) {
      width += _pill(context, word).width;
    }
    return width + PaperSpace.s2 * (words.length - 1).clamp(0, words.length);
  }

  /// How tall the pills for [words] stand in [maxWidth] at the reader's
  /// size, laid out as [build] lays them: one row while they fit, more rows
  /// where they wrap, one pill to a row where a word alone does not fit.
  static double heightFor(
    BuildContext context,
    List<String> words,
    double maxWidth,
  ) {
    final List<Size> pills = <Size>[
      for (final String word in words) _pill(context, word),
    ];
    if (pills.any((Size s) => s.width > maxWidth)) {
      return pills.fold(0, (double sum, Size s) => sum + s.height);
    }
    double height = 0;
    double row = 0;
    double x = 0;
    for (final Size s in pills) {
      if (x > 0 && x + PaperSpace.s2 + s.width > maxWidth) {
        height += row;
        row = 0;
        x = 0;
      }
      x += (x > 0 ? PaperSpace.s2 : 0) + s.width;
      if (s.height > row) row = s.height;
    }
    return height + row;
  }

  /// One pill's size at the reader's size: the word, the padding either
  /// side, the border, and 40 high or the word's own height, with 2 above
  /// and below.
  static Size _pill(BuildContext context, String word) {
    final TextPainter measure = TextPainter(
      text: TextSpan(text: word, style: _style(Paper.of(context), false)),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final Size size = Size(
      measure.width + _pad * 2 + 3,
      (measure.height + 18 + 3 > 40 ? measure.height + 18 + 3 : 40) + 4,
    );
    measure.dispose();
    return size;
  }

  static TextStyle _style(Paper p, bool chosen) => PaperType.control.copyWith(
    color: chosen ? p.onInk : p.ink,
    fontWeight: FontWeight.w600,
    fontVariations: const <FontVariation>[FontVariation('wght', 600)],
  );

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final String? above = label;
    final Widget group = Semantics(
      container: true,
      label: above ?? heard,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          bool stack = false;
          for (final (T _, String word) in options) {
            final TextPainter measure = TextPainter(
              text: TextSpan(text: word, style: _style(p, false)),
              textScaler: scaler,
              textDirection: TextDirection.ltr,
              maxLines: 1,
            )..layout();
            final double w = measure.width + _pad * 2 + 3;
            measure.dispose();
            if (w > box.maxWidth) stack = true;
          }
          final List<Widget> pills = <Widget>[
            for (final (T value, String word) in options)
              _ChoicePill(
                word: word,
                chosen: value == chosen,
                stacked: stack,
                onTap: value == chosen && !again
                    ? null
                    : () {
                        if (feels) {
                          if (switches && value is bool) {
                            Feel.toggle(value);
                          } else {
                            Feel.step();
                          }
                        }
                        onChoose(value);
                      },
              ),
          ];
          if (stack) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: pills,
            );
          }
          return Wrap(spacing: PaperSpace.s2, children: pills);
        },
      ),
    );
    if (above == null) return group;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[FieldLabel(above), group],
    );
  }
}

/// One option: 40 high, with 2 above and below so the finger has 44.
class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.word,
    required this.chosen,
    required this.stacked,
    required this.onTap,
  });

  final String word;
  final bool chosen;
  final bool stacked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Semantics(
      selected: chosen,
      button: true,
      inMutuallyExclusiveGroup: true,
      child: PaperPress(
        squish: true,
        onTap: onTap,
        button: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: AnimatedContainer(
            duration: PaperMs.of(PaperMs.fade),
            constraints: BoxConstraints(
              minHeight: 40,
              minWidth: stacked ? double.infinity : 0,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: PaperChoice._pad,
              vertical: 9,
            ),
            decoration: BoxDecoration(
              color: chosen ? p.ink : p.sheet.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(PaperRadius.action),
              border: Border.all(color: chosen ? p.ink : p.rule, width: 1.5),
            ),
            child: Center(
              widthFactor: stacked ? null : 1,
              heightFactor: 1,
              child: Text(
                word,
                maxLines: stacked ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: PaperChoice._style(p, chosen),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A value in a sunk box (ADR-0198): a figure the core worked out, its
/// label above it - what is left of the month, the water so far.
class PaperBox extends StatelessWidget {
  const PaperBox({
    super.key,
    required this.label,
    required this.value,
    this.sub,
  });

  /// What it counts, in a few words.
  final String label;

  /// The figure, already formatted from a core number.
  final String value;

  /// One soft line under the figure.
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final String? under = sub;
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.sunk,
          borderRadius: BorderRadius.circular(PaperRadius.field),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PaperType.small.copyWith(color: p.inkSoft),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PaperType.body.copyWith(
                  color: p.ink,
                  fontSize: PaperSize.figure,
                  height: 1.15,
                  letterSpacing: -0.3,
                  fontWeight: FontWeight.w600,
                  fontVariations: const <FontVariation>[
                    FontVariation('wght', 600),
                  ],
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
              if (under != null && under.isNotEmpty)
                Text(
                  under,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PaperType.small.copyWith(color: p.inkFaint),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The line where a list has nothing: a clear mark and a faint sentence
/// saying what will come there.
class PaperEmpty extends StatelessWidget {
  const PaperEmpty(this.text, {super.key, this.gutter = 0});

  final String text;

  /// The margin either side; none inside a sheet, whose body has its own.
  final double gutter;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 16),
      child: Row(
        children: <Widget>[
          ExcludeSemantics(
            child: PictView(Picts.clear, size: 26, color: p.ink),
          ),
          const SizedBox(width: PaperSpace.columnGap),
          Expanded(
            child: Text(
              text,
              style: PaperType.small.copyWith(color: p.inkFaint),
            ),
          ),
        ],
      ),
    );
  }
}

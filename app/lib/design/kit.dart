/// The primitives every screen is assembled from.
///
/// Nothing here decides anything. A row is handed a title and a subline that
/// arrived already worded from the core; it chooses no text of its own, computes
/// no duration, and reads no field it was not given.
library;

import 'package:flutter/cupertino.dart'
    show cupertinoTextSelectionHandleControls;
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/services.dart'
    show TextCapitalization, TextInputAction, TextInputType;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import 'atmosphere.dart' show GlassPaint, solidPanes;
import 'glyph.dart';
import 'metrics.dart';
import 'motion.dart';
import 'skin.dart';
import 'tokens.dart';
import 'type.dart';

/// The palette token for a wire [Heat].
///
/// [Heat] is how the core names a temperature on the wire; [Temperature] is how
/// the palette draws one and carries its word. They are parallel by design —
/// the wire is not an enum ordinal — and this is the single place the two are
/// joined, so a new temperature is mapped once rather than in every screen that
/// draws a star, a pip or a tile.
Temperature heatToken(Heat h) => switch (h) {
  Heat.unlit => Temperature.unlit,
  Heat.seen => Temperature.seen,
  Heat.encoded => Temperature.encoded,
  Heat.mastered => Temperature.mastered,
  Heat.cooling => Temperature.cooling,
};

/// How much larger than default this reader's text is, as a multiplier.
///
/// **Anything drawn beside text must grow with the text.** At 200% a fixed 32pt
/// tile is smaller than the word next to it, and the row reads as a mistake. So
/// the tile, the glyph inside it and the hairline inset that follows the tile
/// are all this number times their base — one function, so they can never move
/// independently.
double drawScale(BuildContext context) =>
    (MediaQuery.textScalerOf(context).scale(M.tile) / M.tile).clamp(1.0, 2.0);

/// An Apple corner, not a circular one.
///
/// A circular radius meets the straight edge at a discontinuity of curvature,
/// and the eye reads the join even when it cannot name it. `RSuperellipse` is
/// the real squircle and it landed in the framework — there is no reason left to
/// use `ContinuousRectangleBorder`, which was only ever an approximation.
class Squircle extends StatelessWidget {
  const Squircle({
    super.key,
    required this.radius,
    required this.child,
    this.topOnly = false,
  });

  /// The outer radius. Children inset inside it use `R.inner`.
  final double radius;

  /// Rounded at the top only — a sheet, whose bottom runs off the screen.
  final bool topOnly;

  /// What is clipped.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Radius r = Radius.circular(radius);
    return ClipRSuperellipse(
      borderRadius: topOnly
          ? BorderRadius.only(topLeft: r, topRight: r)
          : BorderRadius.all(r),
      child: child,
    );
  }
}

/// A grouped-inset list: one filled surface on a slightly sunk ground, with
/// hairlines *inside* it.
///
/// Containment is fine; fencing is not. Six rounded rectangles with six outlines
/// read as six separate things competing for attention. One panel with rules
/// inside it reads as a list, which is what it is.
///
/// Three details do the work and all three are easy to get subtly wrong:
///
/// - **The panel has no outline.** It separates from the ground by its fill
///   being lighter, not by a stroke. Dark gets a whisper of a ring only because
///   two near-black fills cannot separate on value alone.
/// - **Dividers start where the text starts.** A rule running into the corner
///   radius makes the corner look broken, and a rule under the tile column makes
///   the tiles look like a table.
/// - **No row carries colour that is not a temperature.** Tiles are neutral and
///   the temperature is a pip on the subline, so a panel of five rows reads as
///   one list with five states rather than as five coloured buttons. See [Tile].
///   The one exception is a door (ADR-0154): a row that opens a place may lead
///   with that place's `HueTile`, the same colour it has wherever it is drawn.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.children});

  /// The rows. Hairlines are drawn between them, never above the first or below
  /// the last.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Widget rows = Column(
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
    if (solidPanes(context)) {
      // Solid with a rule under High contrast and on Paper.
      return Squircle(
        radius: R.panel,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: p.surface,
            border: Border.all(color: p.rule, width: M.hair * 2),
            borderRadius: BorderRadius.circular(R.panel),
          ),
          child: rows,
        ),
      );
    }
    // A pane of glass (ADR-0164), flat in the frost: a list casts no
    // shadow (ADR-0178), only the pane that leads a screen does.
    return CustomPaint(
      painter: GlassPaint(dark: p.isDark, radius: R.panel, lift: false),
      child: Squircle(radius: R.panel, child: rows),
    );
  }
}

/// The hairline between two rows in a [Panel].
///
/// [inset] is where the text above it starts, so the rule travels when the tile
/// grows with the reader's type size. Passing a literal 58 here is exactly the
/// bug that shipped: at 200% the tile moved and the hairline did not.
class RowRule extends StatelessWidget {
  const RowRule({super.key, required this.inset});

  /// Where the text starts on the row above.
  final double inset;

  /// A panel's inner horizontal padding.
  static const double padH = 15;

  /// The space between a tile and the text beside it.
  static const double gap = 11;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Padding(
      padding: EdgeInsets.only(left: inset),
      child: Container(height: M.hair, color: p.rule),
    );
  }
}

/// A temperature dot beside a label.
///
/// Never drawn without the word next to it (I-35). The widget takes the
/// [Temperature] rather than a colour so the two arrive together.
class Pip extends StatelessWidget {
  const Pip(this.temperature, {super.key, this.size = M.pip});

  /// Which temperature. Carries its own word.
  final Temperature temperature;

  /// The diameter.
  final double size;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.of(temperature),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

/// A tile at the leading edge of a row: a sunk square holding a glyph.
///
/// **The tile carries no colour, and that is the whole point of it.**
///
/// It used to be a saturated square filled with a temperature, which broke the
/// one rule the palette has in two directions at once. Rows that had no
/// temperature were given one anyway — *Review* drew in amber, the same amber
/// that means `encoded` on the row above it — so the screen made a claim about
/// a queue that the log could not source. And rows that genuinely had one spent
/// it on a 32pt block of fill, so five rows of five temperatures read as five
/// buttons rather than as five states, and the eye had nowhere quiet to land.
///
/// A temperature now travels as a [Pip] beside its word on the row's subline,
/// where the colour and the word arrive together (I-35) and where a saturated
/// 8pt dot against neutral ink is *more* legible than a 32pt square competing
/// with four others. See [AppRow.temperature].
class Tile extends StatelessWidget {
  const Tile({super.key, required this.spec});

  /// The mark.
  final GlyphSpec spec;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    final double side = M.tile * k;
    return Squircle(
      // 9 at 32pt square is a 0.28 ratio, and the ratio is what survives
      // scaling. A literal 9 on a 64pt tile is a rectangle with dented corners.
      radius: R.tile * k,
      child: Container(
        width: side,
        height: side,
        // Sunk, not raised: the tile is a recess in the row rather than an
        // object sitting on it, which is what keeps a column of them quiet.
        color: p.surfaceSunk,
        alignment: Alignment.center,
        child: Glyph(spec, size: M.glyph * k, color: p.inkSoft),
      ),
    );
  }
}

/// A row. The unit every list in this app is made of.
///
/// **The whole row is the target**, never the chevron inside it. A chevron is an
/// affordance drawn *on* a target, and at 8x13 it is less than a third of the
/// 44pt minimum in either direction.
/// A touch acknowledged the instant the finger lands (`apple-feel` section 1).
///
/// **Why not `onTapDown`.** A `GestureDetector` inside a scroll view holds
/// `onTapDown` back for `kPressTimeout` - about 100ms - while it finds out
/// whether the finger is starting a scroll, and a tap shorter than that
/// highlights only as the finger leaves. That delay is the first thing that
/// gives a build away (`apple-feel` section 13, number one).
///
/// So the highlight rides the raw pointer: on at `onPointerDown`, and off
/// **at once** - no 120ms release - the moment the finger travels further than
/// a touch slop, because that finger is scrolling and a row lit up under a
/// scroll is a row the reader did not touch. A real release fades over
/// [D.pressOut]. The tap itself is still a [GestureDetector]'s, so a scroll
/// still wins the arena and a tap the reader dragged away from never fires.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    required this.builder,
    this.behavior = HitTestBehavior.opaque,
  });

  /// What the touch does. Null draws the child and acknowledges nothing.
  final VoidCallback? onTap;

  /// The child, told whether a finger is down and how fast to follow it.
  final Widget Function(BuildContext context, bool down, Duration follow)
  builder;

  final HitTestBehavior behavior;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  /// How fast the highlight follows the next change: instant on, instant off
  /// when a scroll took the finger, [D.pressOut] on a real release.
  Duration _follow = D.pressIn;

  Offset? _origin;

  void _set(bool down, Duration follow) {
    if (!mounted || (_down == down && _follow == follow)) return;
    setState(() {
      _down = down;
      _follow = follow;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool live = widget.onTap != null;
    return Listener(
      behavior: widget.behavior,
      onPointerDown: live
          ? (PointerDownEvent e) {
              _origin = e.position;
              _set(true, D.pressIn);
            }
          : null,
      onPointerMove: live
          ? (PointerMoveEvent e) {
              final Offset? from = _origin;
              if (from != null && (e.position - from).distance > kTouchSlop) {
                _origin = null;
                _set(false, D.pressIn);
              }
            }
          : null,
      onPointerUp: live
          ? (PointerUpEvent _) {
              _origin = null;
              _set(false, D.pressOut);
            }
          : null,
      onPointerCancel: live
          ? (PointerCancelEvent _) {
              _origin = null;
              _set(false, D.pressIn);
            }
          : null,
      child: GestureDetector(
        behavior: widget.behavior,
        onTap: widget.onTap,
        child: widget.builder(context, _down, _follow),
      ),
    );
  }
}

/// A filled control under a finger: it dims and settles a little into the
/// glass, on the same instant-on, unhurried-off timing as a row.
///
/// The settle is travel, so Reduce Motion keeps the dim - which is the
/// acknowledgement - and drops the scale (`motion`: keep the state change,
/// drop the travel).
class Pressed extends StatelessWidget {
  const Pressed({
    super.key,
    required this.down,
    required this.follow,
    required this.child,
  });

  final bool down;
  final Duration follow;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: down && !reduced(context) ? D.pressScale : 1,
      duration: follow,
      curve: ease,
      child: AnimatedOpacity(
        opacity: down ? 0.78 : 1,
        duration: follow,
        curve: ease,
        child: child,
      ),
    );
  }
}

class AppRow extends StatefulWidget {
  const AppRow({
    super.key,
    required this.title,
    this.subtitle,
    this.temperature,
    this.leading,
    this.trailing,
    this.onTap,
    this.chevron = true,
    this.fill,
    this.fillDown,
    this.subtitleLines = 1,
    this.flat = false,
  });

  /// A row on the ground, inside a `Ledger`, rather than in a [Panel]
  /// (ADR-0054).
  ///
  /// No fill, no side padding — the ledger's hairlines are the only edge, and
  /// the words line up with the screen margin like every other block of type.
  /// It ends in an arrow rather than a chevron, because a chevron is a panel's
  /// affordance and there is no panel.
  final bool flat;

  /// What this row's concept is holding, when the row is about a concept.
  ///
  /// **Null on every row that is not.** A verb — *Review*, *Say it instead*,
  /// *All notes* — has no temperature, and giving one to a row so it looks
  /// furnished is how colour stopped meaning anything on Today the first time.
  ///
  /// Where it is set, [subtitle] must open with that temperature's own word:
  /// the pip is drawn immediately before the subline and the two are read as
  /// one phrase, which is what keeps colour from ever travelling alone (I-35).
  final Temperature? temperature;

  /// One line, then ellipsis. Already worded by the core.
  final String title;

  /// One line, then ellipsis — unless [subtitleLines] says otherwise.
  final String? subtitle;

  /// How many lines the subline may take before it truncates.
  ///
  /// **One, everywhere but the roadmap picker.** A subline is normally a
  /// secondary fact and a row is easier to scan when every one is the same
  /// height. The exception is a row whose subline *is* the content: on day one
  /// the curator's sentence about a roadmap is the thing somebody chooses on,
  /// and truncating it to keep the rows even would be tidiness beating the
  /// reason the screen exists.
  final int subtitleLines;

  /// A [Tile], usually.
  final Widget? leading;

  /// A count, a temperature word — anything at the trailing edge before the
  /// chevron.
  final Widget? trailing;

  /// What the row does. A row with no tap draws no chevron, whatever [chevron]
  /// says: an affordance for an action that does not exist is a lie.
  final VoidCallback? onTap;

  /// Whether to draw the chevron. Ignored when [onTap] is null.
  final bool chevron;

  /// The row's own background, when it is not the panel's surface.
  ///
  /// **Only one caller passes this and it passes transparent**: the Atlas
  /// toolbar, which is a glass group. A row that paints `surface` inside a
  /// glass panel fills the glass in with an opaque rectangle, and the blur
  /// underneath becomes a rectangle nobody can see through — which is the exact
  /// way a glass surface silently stops being one.
  final Color? fill;

  /// The same, under a finger.
  final Color? fillDown;

  @override
  State<AppRow> createState() => _AppRowState();
}

class _AppRowState extends State<AppRow> {
  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    final bool tappable = widget.onTap != null;
    final bool flat = widget.flat;

    return Pressable(
      onTap: widget.onTap,
      builder: (BuildContext context, bool down, Duration follow) =>
          _body(context, p, k, tappable, flat, down, follow),
    );
  }

  Widget _body(
    BuildContext context,
    Palette p,
    double k,
    bool tappable,
    bool flat,
    bool down,
    Duration follow,
  ) {
    return AnimatedContainer(
      // The asymmetry is the point: acknowledgement is immediate, and only
      // the recovery is allowed to take time.
      duration: follow,
      curve: ease,
      color: down
          ? (widget.fillDown ?? p.surfaceHover)
          : (widget.fill ?? (flat ? const Color(0x00000000) : p.surface)),
      constraints: BoxConstraints(minHeight: (flat ? 52 : M.rowMin) * k),
      padding: EdgeInsets.symmetric(
        horizontal: flat ? 0 : RowRule.padH,
        vertical: (flat ? 11 : 10) * k,
      ),
      child: Row(
        children: [
          if (widget.leading != null) ...[
            widget.leading!,
            SizedBox(width: RowRule.gap),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.title,
                  style: Typo.row.copyWith(color: p.ink),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (widget.subtitle != null) ...[
                  const SizedBox(height: 3),
                  _Subline(
                    text: widget.subtitle!,
                    temperature: widget.temperature,
                    lines: widget.subtitleLines,
                  ),
                ],
              ],
            ),
          ),
          if (widget.trailing != null) ...[
            const SizedBox(width: 10),
            widget.trailing!,
          ],
          if (tappable && widget.chevron && flat) ...[
            const SizedBox(width: 10),
            Glyph(Glyphs.arrow, size: 15 * k, color: p.inkFaint),
          ] else if (tappable && widget.chevron) ...[
            const SizedBox(width: 8),
            // Scaled by HEIGHT, not width. The chevron's box is 8x13, and
            // scaling a non-square glyph by width makes it 23% too big and
            // 23% too heavy — right for every square glyph, wrong for this
            // one. That was a real bug.
            Glyph(Glyphs.chevron, size: 13 * k, grid: 13, color: p.inkFaint),
          ],
        ],
      ),
    );
  }
}

/// The line under a row title, with its temperature pip where it has one.
///
/// **The pip is inside the text's own line box, not beside the column**, which
/// is what keeps it attached to the word it qualifies when the subline wraps or
/// the reader is at 200%. A `Row` of pip-then-text would have centred the dot
/// on a two-line block and left it floating in the gutter.
///
/// It is optically centred on the subline's cap height rather than on its line
/// box — a dot centred on the box sits visibly high next to a lowercase word,
/// and the error grows with the type size rather than staying put.
class _Subline extends StatelessWidget {
  const _Subline({
    required this.text,
    required this.temperature,
    required this.lines,
  });

  final String text;
  final Temperature? temperature;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Temperature? t = temperature;
    final TextStyle style = Typo.sub.copyWith(color: p.inkSoft);

    if (t == null) {
      return Text(
        text,
        style: style,
        maxLines: lines,
        overflow: TextOverflow.ellipsis,
      );
    }

    // Grows with the reader's text, like everything else drawn beside a word.
    final double k = drawScale(context);
    final double d = M.pip * k;

    return Text.rich(
      // **The announcement is the words alone.** A `WidgetSpan` puts an object
      // replacement character (U+FFFC) into the span's plain text, so without
      // this a screen reader is handed "\uFFFCEncoded · show on the map" and
      // the pip — which is decoration standing in for a word that is already
      // there — gets a moment of nothing said about it.
      semanticsLabel: text,
      TextSpan(
        children: <InlineSpan>[
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            // Half the gap between the subline's cap height and its line box,
            // which is where the middle of a lowercase word actually sits.
            baseline: TextBaseline.alphabetic,
            child: Padding(
              padding: EdgeInsets.only(right: 6 * k, bottom: 1 * k),
              child: Pip(t, size: d),
            ),
          ),
          TextSpan(text: text),
        ],
      ),
      style: style,
      maxLines: lines,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// A place to type.
///
/// **`EditableText` rather than `TextField`.** A `TextField` needs Material and
/// this app ships none (`uses-material-design: false`) — Material arrives
/// carrying a seed colour and would paint selection and focus with it, on a
/// screen whose whole rule is that colour means a learning temperature. So the
/// decoration is drawn here, which is thirty lines and keeps the dependency out.
///
/// This began as the roadmap search box, private to Arrival, with a note saying
/// a shared component with one caller is a guess about the second one. The
/// second is the notes editor, so here it is — and the guess it was avoiding
/// turned out to be the right one in exactly one respect: [rows] is the only
/// thing the two callers disagree about.
class Writing extends StatefulWidget {
  const Writing({
    super.key,
    required this.controller,
    required this.hint,
    this.rows = 1,
    this.style,
    this.action = TextInputAction.done,
    this.capitalization = TextCapitalization.sentences,
    this.autofocus = false,
    this.focusWhen,
    this.onChanged,
    this.onSubmitted,
    this.lead,
    this.keyboard,
  });

  /// A mark inside the well before the words - a search's lens. One-line
  /// fields only.
  final GlyphSpec? lead;

  /// The keyboard to raise, when not words - an amount's number pad.
  final TextInputType? keyboard;

  /// Owned by the caller, so what was typed outlives a rebuild.
  final TextEditingController controller;

  /// What sits behind an empty field. **Behind, never swapped for it** — a
  /// placeholder that is replaced by the field changes the row's height the
  /// moment somebody types, and everything below it jumps.
  final String hint;

  /// The fewest lines of room to leave. Past one, the field grows without
  /// limit as the text does.
  final int rows;

  /// Defaults to [Typo.body].
  final TextStyle? style;

  /// What the return key says.
  final TextInputAction action;

  /// Sentences for prose; none for a search box, where a capital arriving on
  /// its own matches nothing.
  final TextCapitalization capitalization;

  /// Whether the keyboard comes up on its own.
  final bool autofocus;

  /// Takes focus each time this notifies: a tap somewhere else that meant
  /// "I want to type here" (Today's Ask box, R0). For a field already built,
  /// where [autofocus] has had its one chance.
  final Listenable? focusWhen;

  final ValueChanged<String>? onChanged;

  /// When the keyboard's action key is pressed, for a one-line field whose
  /// words are kept only once they are finished - a name.
  final ValueChanged<String>? onSubmitted;

  @override
  State<Writing> createState() => _WritingState();
}

class _WritingState extends State<Writing> {
  /// Owned here, not built in `build`. A `FocusNode` created per frame is a new
  /// node every rebuild: focus is lost the moment anybody types, and the old one
  /// is never disposed.
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Redraws the placeholder as the field empties and fills.
    widget.controller.addListener(_redraw);
    widget.focusWhen?.addListener(_takeFocus);
  }

  void _takeFocus() {
    if (mounted) _focus.requestFocus();
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(Writing old) {
    super.didUpdateWidget(old);
    if (old.focusWhen != widget.focusWhen) {
      old.focusWhen?.removeListener(_takeFocus);
      widget.focusWhen?.addListener(_takeFocus);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_redraw);
    widget.focusWhen?.removeListener(_takeFocus);
    _focus.dispose();
    super.dispose();
  }

  /// The words, with [lead]'s mark before them when there is one.
  Widget _led(BuildContext context, GlyphSpec? lead, Widget words) {
    if (lead == null) return words;
    final Palette p = Skin.of(context);
    return Row(
      children: <Widget>[
        Glyph(lead, size: 18 * drawScale(context), color: p.inkSoft),
        const SizedBox(width: 10),
        Expanded(child: words),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final bool empty = widget.controller.text.isEmpty;
    final TextStyle style = (widget.style ?? Typo.body).copyWith(color: p.ink);
    final bool multi = widget.rows > 1;
    final bool overlaid = Overlay.maybeOf(context) != null;

    // **The whole well takes a tap, not only the line of text in it.** The
    // editable is as tall as what is typed, so in an empty three-row field it
    // is one line at the top of a box three rows high, and a tap anywhere
    // below that line hit nothing: the field looked ready and would not take
    // the keyboard. Found on the emulator on 26 Sep 2026, filling a card's
    // answer. A tap on the text itself still goes to the text, which wins the
    // gesture because it is deeper; this catches only the ground around it.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _focusWell,
      child: Squircle(
        radius: R.field,
        child: DecoratedBox(
          decoration: BoxDecoration(
            // **A well, not a panel.** `surfaceSunk` is the token for exactly
            // this and the field used `surface` — which reads correctly on a
            // screen, where the ground is darker, and vanishes inside a sheet,
            // where the ground *is* `surface`. A white field on a white sheet is
            // a text box nobody can see, and it only appeared once something took
            // text inside a sheet.
            //
            // **By night a lighter well, not a darker one** (ADR-0154): on
            // glass a near-black well read as a hole cut in the sheet. A field
            // a little lighter than what is around it is how a phone draws one
            // in the dark.
            color: p.isDark ? const Color(0x17FFFFFF) : p.surfaceSunk,
            border: p.isDark
                ? Border.all(color: const Color(0x26FFFFFF), width: M.hair * 2)
                : null,
            borderRadius: BorderRadius.circular(R.field),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 16,
              vertical: multi ? 14 : 0,
            ),
            child: ConstrainedBox(
              // The same minimum every row honours, so a field cannot become a
              // target smaller than a fingertip at the smallest type size.
              constraints: BoxConstraints(
                minHeight: multi
                    ? MediaQuery.textScalerOf(
                            context,
                          ).scale(style.fontSize ?? 16) *
                          (style.height ?? 1.4) *
                          widget.rows
                    : M.touch,
              ),
              child: _led(
                context,
                multi ? null : widget.lead,
                Stack(
                  alignment: multi ? Alignment.topLeft : Alignment.centerLeft,
                  children: [
                    if (empty)
                      IgnorePointer(
                        child: Text(
                          widget.hint,
                          style: style.copyWith(color: p.inkFaint),
                          maxLines: multi ? 3 : 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    EditableText(
                      controller: widget.controller,
                      focusNode: _focus,
                      style: style,
                      cursorColor: p.ink,
                      backgroundCursorColor: p.inkFaint,
                      onChanged: widget.onChanged,
                      onSubmitted: widget.onSubmitted,
                      textInputAction: multi ? null : widget.action,
                      keyboardType:
                          widget.keyboard ??
                          (multi
                              ? TextInputType.multiline
                              : TextInputType.text),
                      maxLines: multi ? null : 1,
                      textCapitalization: widget.capitalization,
                      autofocus: widget.autofocus,
                      selectionColor: p.link,
                      // Without these, selecting text on a phone offers no handles
                      // and no menu, which reads as a field that cannot be edited
                      // rather than as a missing feature.
                      //
                      // **Only when there is an `Overlay` to draw them in.** The
                      // handles live in one, this app installs no `Navigator` and so
                      // gets none for free, and an `EditableText` that asks for
                      // handles without one asserts the moment it takes focus. The
                      // app root provides one; a screen mounted bare by a test or by
                      // the camera does not, and degrades to a field with no handles
                      // rather than to a crash.
                      selectionControls: overlaid
                          ? cupertinoTextSelectionHandleControls
                          : null,
                      showSelectionHandles: overlaid,
                      enableInteractiveSelection: true,
                      rendererIgnoresPointer: false,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Focuses the field from a tap on the ground around its text, with the
  /// cursor at the end - where somebody tapping below what they wrote means
  /// to carry on.
  void _focusWell() {
    final TextEditingController c = widget.controller;
    if (!c.selection.isValid) {
      c.selection = TextSelection.collapsed(offset: c.text.length);
    }
    _focus.requestFocus();
  }
}

/// Clear space under the last thing on a screen.
///
/// One number, read from the inset the shell already worked out: the gesture
/// bar, plus the navigation bar when there is one, plus room to breathe. A
/// screen that adds `M.navRoom` itself is a screen that will be wrong on the
/// day it is shown without a bar.
double bottomRoom(BuildContext context) =>
    MediaQuery.paddingOf(context).bottom + M.bareRoom;

/// One figure: a number in the voice, its label beneath in a caption.
///
/// The number is always the core's — a recall, a count, a fraction it worked
/// out — and only the short label under it is written on the surface. Used on
/// the concept sheet and in You, so the two state a standing the same way.
class Figure extends StatelessWidget {
  const Figure({super.key, required this.value, required this.label});

  /// The figure, already formatted from a core number.
  final String value;

  /// What it counts. A caption, never a sentence.
  final String label;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: Typo.title(context).copyWith(color: p.ink)),
        const SizedBox(height: 2),
        Text(label, style: Typo.caption.copyWith(color: p.inkFaint)),
      ],
    );
  }
}

/// A block heading above a [Panel].
///
/// **A signpost, not a voice.** This used to be set in Fraunces at 22, which
/// made every `Next` and `Notes` on a screen a second and third headline
/// arguing with the first. It is now a small wide sans in soft ink: it names
/// the block for somebody scanning and gets out of the way of the one sentence
/// the screen exists to say. See [Typo.section].
class Heading extends StatelessWidget {
  const Heading(this.text, {super.key});

  /// The words. Already worded by the core where the core has an opinion.
  final String text;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Padding(
      // Aligned to the panel's own text inset rather than to an arbitrary 4, so
      // the label sits over the column of row titles below it.
      padding: const EdgeInsets.only(left: 2, bottom: 10),
      child: Semantics(
        header: true,
        // Sentence case and the soft ink since ADR-0118: "Notes", read as a
        // word, at a contrast a tired eye can resolve.
        label: text,
        excludeSemantics: true,
        child: Text(text, style: Typo.section.copyWith(color: p.inkSoft)),
      ),
    );
  }
}

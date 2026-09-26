/// The instrument pass (ADR-0054): the few new marks the graphite redesign
/// draws with.
///
/// **Every one of these is a picture of a number the core already has.** A
/// tick is one concept; a line is the forgetting curve run forward; a sigil is
/// a roadmap's own concepts, placed by the same hash the map uses. None of
/// them is decoration, and each says in its `Semantics` what it shows, because
/// a screen reader gets neither the colour nor the shape.
///
/// The one filled object on a screen is the [Capsule]. Nothing else here is
/// filled, so nothing competes with it.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import 'kit.dart';
import 'glyph.dart';
import 'metrics.dart';
import 'motion.dart';
import 'skin.dart';
import 'sky.dart' show hashToUnit;
import 'tokens.dart';
import 'type.dart';
import 'zone.dart';

/// The ground a floating [Capsule] stands on at the foot of a screen.
///
/// The list fades out under it rather than being cut off by it, and **only the
/// capsule takes a touch** — the fade is drawn, not hit-tested, so a row
/// half-hidden behind it can still be scrolled.
class CapsuleFoot extends StatelessWidget {
  const CapsuleFoot({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const <double>[0, 0.45],
                  colors: <Color>[p.ground.withValues(alpha: 0), p.ground],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(
            top: 28,
            // Above the navbar and the gesture bar, both of which the shell
            // has already folded into this inset.
            bottom: MediaQuery.paddingOf(context).bottom + 12,
          ),
          child: Measured(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: M.margin),
              child: child,
            ),
          ),
        ),
      ],
    );
  }
}

/// The census order: held first, forgetting after, untouched last.
const List<Heat> censusOrder = <Heat>[
  Heat.mastered,
  Heat.encoded,
  Heat.seen,
  Heat.cooling,
  Heat.unlit,
];

/// A count as a readout shows it: at least two digits, so a column of counts
/// lines up and "3" never reads as smaller than it is next to "12".
String padded(int n) => n.toString().padLeft(2, '0');

// ---------------------------------------------------------------------------
// Ticks
// ---------------------------------------------------------------------------

/// A ruler of ticks, one per concept.
///
/// **One tick is one real thing**, which is what makes it a scale rather than
/// a bar: a reader can count it. When there are more concepts than the width
/// can hold at a legible pitch, a tick stands for several and [Ticks.per] says
/// how many, so the legend can say so rather than the ruler quietly lying.
class Ticks extends StatelessWidget {
  const Ticks({
    super.key,
    required this.lit,
    required this.total,
    required this.label,
    this.height = 22,
    this.baseline = true,
  });

  /// The lit ticks, in order, each coloured by its temperature, or null for a
  /// tick that is lit in neutral ink — touched, but not one temperature.
  final List<Temperature?> lit;

  /// How many concepts the ruler stands for.
  final int total;

  /// What the ruler says, in words, for a screen reader.
  final String label;

  /// How tall a lit tick stands.
  final double height;

  /// Whether to draw the horizon line the ticks stand on.
  final bool baseline;

  /// The narrowest pitch a tick may have before two blur into one.
  static const double pitch = 3.0;

  /// How many concepts one tick stands for at [width].
  static int per(double width, int total) {
    final int room = math.max(1, (width / pitch).floor());
    return total <= room ? 1 : (total / room).ceil();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: SizedBox(
        height: height,
        child: TweenAnimationBuilder<double>(
          // **The one animation on Today, and it means something**: when the
          // counts change — after a review — the lit ticks rise out of the
          // horizon, so the reader sees that what they did is what moved them.
          // Keyed on the counts, so it runs on a change and never on a
          // rebuild. Under Reduce Motion it snaps (`D.census`, per the table).
          key: ValueKey<String>('${lit.length}/$total'),
          tween: Tween<double>(begin: 0.25, end: 1),
          duration: travel(context, D.census),
          curve: ease,
          builder: (BuildContext context, double rise, Widget? _) =>
              CustomPaint(
                size: Size.infinite,
                painter: _TicksPainter(
                  lit: lit,
                  total: total,
                  palette: p,
                  rise: rise,
                  baseline: baseline,
                ),
              ),
        ),
      ),
    );
  }
}

class _TicksPainter extends CustomPainter {
  _TicksPainter({
    required this.lit,
    required this.total,
    required this.palette,
    required this.rise,
    required this.baseline,
  });

  final List<Temperature?> lit;
  final int total;
  final Palette palette;
  final double rise;
  final bool baseline;

  final Paint _tick = Paint()..isAntiAlias = true;
  late final Paint _line = Paint()
    ..color = palette.inkFaint
    ..strokeWidth = M.hair * 2;

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0 || size.width <= 0) return;
    final int per = Ticks.per(size.width, total);
    final int ticks = (total / per).ceil();
    final double step = size.width / ticks;
    final double base = size.height;

    if (baseline) {
      canvas.drawLine(Offset(0, base), Offset(size.width, base), _line);
    }
    for (int i = 0; i < ticks; i++) {
      final int first = i * per;
      final double x = step * (i + 0.5);
      if (first < lit.length) {
        final Temperature? t = lit[first];
        _tick.color = t == null ? palette.inkSoft : palette.of(t);
        final double h = size.height * rise;
        canvas.drawRRect(
          RRect.fromLTRBR(
            x - 1,
            base - h,
            x + 1,
            base,
            const Radius.circular(1),
          ),
          _tick,
        );
      } else {
        _tick.color = palette.inkFaint.withValues(alpha: 0.5);
        canvas.drawRect(Rect.fromLTRB(x - 0.5, base - 6, x + 0.5, base), _tick);
      }
    }
  }

  @override
  bool shouldRepaint(_TicksPainter old) =>
      old.rise != rise ||
      old.total != total ||
      old.palette != palette ||
      old.lit.length != lit.length ||
      !_same(old.lit, lit);

  static bool _same(List<Temperature?> a, List<Temperature?> b) {
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The whole census as a ruler: lit ticks by temperature, then the unlit.
class CensusTicks extends StatelessWidget {
  const CensusTicks({
    super.key,
    required this.census,
    this.height = 22,
    this.baseline = true,
  });

  final Map<Heat, int> census;
  final double height;
  final bool baseline;

  @override
  Widget build(BuildContext context) {
    final List<Temperature?> lit = <Temperature?>[
      for (final Heat h in censusOrder)
        if (h != Heat.unlit)
          for (int i = 0; i < (census[h] ?? 0); i++) heatToken(h),
    ];
    final int total = census.values.fold<int>(0, (int a, int b) => a + b);
    return Ticks(
      lit: lit,
      total: total,
      height: height,
      baseline: baseline,
      label: _spoken(census),
    );
  }

  static String _spoken(Map<Heat, int> census) => [
    for (final Heat h in censusOrder)
      if ((census[h] ?? 0) > 0)
        '${census[h]} ${heatToken(h).word.toLowerCase()}',
  ].join(', ');
}

/// The words under a census ruler: each temperature present, counted, with its
/// pip — **the word travels with the colour** (I-35).
class CensusLegend extends StatelessWidget {
  const CensusLegend({
    super.key,
    required this.census,
    this.per = 1,
    this.after = const <Widget>[],
  });

  final Map<Heat, int> census;

  /// How many concepts one tick stands for, said when it is more than one.
  final int per;

  /// Entries a screen keys beneath the counts - on Today, the moon's share
  /// (ADR-0092). Drawn in the same run so they wrap with the counts rather
  /// than under them.
  final List<Widget> after;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final List<Heat> present = <Heat>[
      for (final Heat h in censusOrder)
        if ((census[h] ?? 0) > 0) h,
    ];
    if (present.isEmpty) return const SizedBox.shrink();
    final TextStyle style = Typo.instrument.copyWith(color: p.inkSoft);
    return ExcludeSemantics(
      // The ruler above already announced the same counts in words.
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          for (final Heat h in present)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Pip(heatToken(h), size: 6 * drawScale(context)),
                const SizedBox(width: 6),
                Text(
                  '${padded(census[h]!)} ${heatToken(h).word.toUpperCase()}',
                  style: style,
                ),
              ],
            ),
          if (per > 1)
            Text('ONE TICK = $per', style: style.copyWith(color: p.inkFaint)),
          ...after,
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// The fade line
// ---------------------------------------------------------------------------

/// What would still be held on each day between now and the exam, if nothing
/// more were studied.
///
/// **A floor, not a forecast** (ADR-0029, I-30). It is the forgetting curve
/// run forward over what is already known, so it can only fall, and the only
/// thing that ever lifts it is studying. That is what makes it the honest form
/// of urgency this product allows instead of a countdown.
///
/// Drawn in ink and nothing else. The line is a count of things held, not a
/// temperature, and a colour on it would claim one.
class FadeLine extends StatelessWidget {
  const FadeLine({super.key, required this.curve, required this.daysLeft});

  final List<CurvePoint> curve;
  final double daysLeft;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    if (curve.length < 2) return const SizedBox.shrink();
    final int now = curve.first.holding;
    final int then = curve.last.holding;
    final int faded = now - then;
    final int days = daysLeft.round();
    final TextStyle label = Typo.section.copyWith(color: p.inkFaint);

    return Semantics(
      label:
          'You hold $now things now. With no more study, $then would still be '
          'held in $days days.',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text('IF YOU STOPPED TODAY', style: label)),
              Text('$days DAYS OUT', style: label),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 64,
            child: CustomPaint(
              size: Size.infinite,
              painter: _FadePainter(curve: curve, palette: p),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${padded(now)} NOW',
                  style: Typo.instrument.copyWith(color: p.ink),
                ),
              ),
              Text(
                '${padded(then)} ON THE DAY',
                style: Typo.instrument.copyWith(color: p.inkSoft),
              ),
            ],
          ),
          if (faded > 0) ...<Widget>[
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text: '$faded',
                    style: Typo.numeral.copyWith(color: p.ink),
                  ),
                  TextSpan(
                    text:
                        ' of the $now things you know will have faded by then.',
                  ),
                ],
              ),
              style: Typo.sub.copyWith(color: p.inkSoft),
            ),
          ],
        ],
      ),
    );
  }
}

class _FadePainter extends CustomPainter {
  _FadePainter({required this.curve, required this.palette});

  final List<CurvePoint> curve;
  final Palette palette;

  late final Paint _base = Paint()
    ..color = palette.rule
    ..strokeWidth = 1;
  late final Paint _line = Paint()
    ..color = palette.inkSoft
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;
  late final Paint _dot = Paint()..color = palette.ink;
  late final Paint _hollow = Paint()
    ..color = palette.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;

  @override
  void paint(Canvas canvas, Size size) {
    final double last = curve.last.days <= 0 ? 1 : curve.last.days;
    final int top = math.max(1, curve.first.holding);
    const double pad = 5;
    final double w = size.width - pad * 2;
    final double h = size.height - pad * 2;
    Offset at(CurvePoint c) =>
        Offset(pad + w * (c.days / last), pad + h * (1 - c.holding / top));

    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(size.width, size.height - 0.5),
      _base,
    );

    // A smooth line through the points: midpoint quadratics, which pass near
    // every point and never overshoot above a real value — so the drawing can
    // never show a rise the numbers do not have.
    final List<Offset> pts = curve.map(at).toList(growable: false);
    final Path path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      final Offset mid = Offset(
        (pts[i - 1].dx + pts[i].dx) / 2,
        (pts[i - 1].dy + pts[i].dy) / 2,
      );
      path.quadraticBezierTo(pts[i - 1].dx, pts[i - 1].dy, mid.dx, mid.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    canvas.drawPath(path, _line);

    canvas.drawCircle(pts.first, 3.4, _dot);
    // What is left on the day, drawn hollow: a floor, not a thing held yet.
    canvas.drawCircle(pts.last, 3.2, _hollow);
  }

  @override
  bool shouldRepaint(_FadePainter old) =>
      old.palette != palette || old.curve != curve;
}

// ---------------------------------------------------------------------------
// Sigils and the neighbourhood of a concept
// ---------------------------------------------------------------------------

/// A roadmap's face: its own concepts, placed by the same hash the map uses,
/// with a thread from each to its nearest neighbour. **What the reader already
/// holds is lit in it**, so two roadmaps that overlap look like they overlap.
class Sigil extends StatelessWidget {
  const Sigil({
    super.key,
    required this.concepts,
    required this.heat,
    this.following = false,
  });

  /// Concept ids, in any order. Only the first 28 are drawn — past that a 40pt
  /// disc is texture, not a picture.
  final List<String> concepts;

  /// The reader's temperature for each concept they have touched.
  final Map<String, Heat> heat;

  /// Draws the ring that says this roadmap is followed.
  final bool following;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double side = 40 * drawScale(context);
    final int lit = concepts.where((String c) => heat.containsKey(c)).length;
    return Semantics(
      label: lit == 0
          ? '${concepts.length} concepts, none started'
          : '$lit of ${concepts.length} concepts already started',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: side,
        child: CustomPaint(
          painter: _SigilPainter(
            concepts: concepts,
            heat: heat,
            palette: p,
            following: following,
          ),
        ),
      ),
    );
  }
}

class _SigilPainter extends CustomPainter {
  _SigilPainter({
    required this.concepts,
    required this.heat,
    required this.palette,
    required this.following,
  });

  final List<String> concepts;
  final Map<String, Heat> heat;
  final Palette palette;
  final bool following;

  final Paint _fill = Paint()..isAntiAlias = true;
  final Paint _stroke = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final double r = size.width / 2;
    final Offset c = Offset(r, r);
    canvas.drawCircle(
      c,
      following ? r - 3 : r,
      _fill..color = palette.surfaceSunk,
    );
    if (following) {
      canvas.drawCircle(
        c,
        r - 0.8,
        _stroke
          ..color = palette.ink
          ..strokeWidth = 1.5,
      );
    }

    final List<String> ids = ([...concepts]..sort()).take(28).toList();
    final double reach = (following ? r - 3 : r) - 5;
    final List<Offset> at = <Offset>[
      for (final String id in ids)
        c +
            Offset.fromDirection(
              hashToUnit(id, 3) * 2 * math.pi,
              math.sqrt(hashToUnit(id, 11)) * reach,
            ),
    ];

    _stroke
      ..color = palette.inkFaint.withValues(alpha: 0.45)
      ..strokeWidth = 0.6;
    for (int j = 1; j < at.length; j++) {
      int best = 0;
      double d = double.infinity;
      for (int k = 0; k < j; k++) {
        final double dk = (at[j] - at[k]).distanceSquared;
        if (dk < d) {
          d = dk;
          best = k;
        }
      }
      canvas.drawLine(at[j], at[best], _stroke);
    }

    for (int i = 0; i < ids.length; i++) {
      final Heat? h = heat[ids[i]];
      if (h == null || h == Heat.unlit) {
        canvas.drawCircle(
          at[i],
          1.1,
          _stroke
            ..color = palette.inkFaint
            ..strokeWidth = 0.8,
        );
      } else {
        canvas.drawCircle(at[i], 1.9, _fill..color = palette.of(heatToken(h)));
      }
    }
  }

  @override
  bool shouldRepaint(_SigilPainter old) =>
      old.palette != palette ||
      old.following != following ||
      !identical(old.concepts, concepts) ||
      !identical(old.heat, heat);
}

/// One concept and what it stands on, drawn the way the map draws them.
///
/// Above a review question, so each card shows where it sits in what the reader
/// knows — and the prerequisites carry their own temperatures, so a cold one
/// under the card being asked is visible before anything says a word.
class Neighbourhood extends StatelessWidget {
  const Neighbourhood({super.key, required this.standsOn});

  /// The prerequisites, each with the reader's temperature for it.
  final List<(String, Heat)> standsOn;

  @override
  Widget build(BuildContext context) {
    if (standsOn.isEmpty) return const SizedBox.shrink();
    final Palette p = Skin.of(context);
    return ExcludeSemantics(
      child: SizedBox(
        width: 112,
        height: 58,
        child: CustomPaint(
          painter: _NeighbourPainter(
            heats: <Heat>[for (final (_, Heat h) in standsOn.take(3)) h],
            palette: p,
          ),
        ),
      ),
    );
  }
}

class _NeighbourPainter extends CustomPainter {
  _NeighbourPainter({required this.heats, required this.palette});

  final List<Heat> heats;
  final Palette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset centre = Offset(size.width / 2, size.height * 0.28);
    final List<Offset> below = <Offset>[
      for (int i = 0; i < heats.length; i++)
        Offset(
          heats.length == 1
              ? size.width / 2
              : 10 + (size.width - 20) * i / (heats.length - 1),
          size.height - 8,
        ),
    ];
    final Paint thread = Paint()
      ..color = palette.inkFaint.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (final Offset b in below) {
      canvas.drawLine(centre, b, thread);
    }
    for (int i = 0; i < heats.length; i++) {
      final Heat h = heats[i];
      if (h == Heat.unlit) {
        canvas.drawCircle(
          below[i],
          3,
          Paint()
            ..color = palette.inkFaint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
      } else {
        canvas.drawCircle(
          below[i],
          3.4,
          Paint()..color = palette.of(heatToken(h)),
        );
      }
    }
    // The concept being asked: a ring in ink, because until this card is
    // answered its temperature is the question.
    canvas.drawCircle(centre, 4.6, Paint()..color = palette.ground);
    canvas.drawCircle(
      centre,
      4.6,
      Paint()
        ..color = palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(_NeighbourPainter old) =>
      old.palette != palette || old.heats.length != heats.length;
}

// ---------------------------------------------------------------------------
// The capsule, and the ledger
// ---------------------------------------------------------------------------

/// **The one filled object on a screen**: the thing to do next, in ink, at
/// thumb height.
///
/// Solid ink rather than glass or a tint, because it is content-layer and it is
/// the single thing on the screen that asks to be pressed. Nothing else is
/// filled, so nothing competes with it (ADR-0054).
class Capsule extends StatefulWidget {
  const Capsule({
    super.key,
    required this.label,
    required this.onTap,
    this.detail,
    this.spoken,
  });

  /// How tall a capsule stands at 100% type. Scaled by `drawScale`, and
  /// public because two other things are measured against it: the key beside
  /// it is a square of the same side, and the foot has to know whether the
  /// verb still fits next to that square.
  static const double height = 52;

  /// The air inside a capsule, each side of the words. Public for the same
  /// reason: the width a verb needs is the verb plus this, twice.
  static const double pad = 22;

  /// A verb: *Begin review*, *Show answer*, *Start*.
  final String label;

  /// A readout at the trailing edge, in the instrument voice. Optional.
  final String? detail;

  /// What a screen reader hears, when the drawn detail is in capitals.
  final String? spoken;

  final VoidCallback onTap;

  @override
  State<Capsule> createState() => _CapsuleState();
}

class _CapsuleState extends State<Capsule> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    final String? detail = widget.detail;
    final TextStyle label = weighted(Typo.row, 600).copyWith(color: p.ground);

    return Semantics(
      button: true,
      label:
          widget.spoken ??
          (detail == null ? widget.label : '${widget.label}. $detail'),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedOpacity(
          duration: _down ? D.pressIn : D.pressOut,
          curve: ease,
          opacity: _down ? 0.78 : 1,
          child: Container(
            // The full width it is given, in every arrangement: a stacked
            // capsule that shrank to its words read as a badge, not a control.
            width: double.infinity,
            constraints: BoxConstraints(minHeight: Capsule.height * k),
            padding: const EdgeInsets.symmetric(
              horizontal: Capsule.pad,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              color: p.ink,
              borderRadius: BorderRadius.circular(R.chip),
            ),
            child: switch (detail) {
              null => Center(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: label,
                ),
              ),
              // **Stacked once the type is large**, at the same threshold the
              // grade row uses. Side by side, a verb and a readout at 200% on a
              // 360pt phone are wider than the capsule, and something has to
              // give — better the readout drops a line than the verb loses its
              // last letters.
              final String d when k >= 1.35 => Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: label,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    d,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Typo.instrument.copyWith(
                      color: p.ground.withValues(alpha: 0.72),
                    ),
                  ),
                ],
              ),
              final String d => Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: label,
                    ),
                  ),
                  const SizedBox(width: 12),
                  // At the trailing edge, where a readout is scanned for.
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        d,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Typo.instrument.copyWith(
                          color: p.ground.withValues(alpha: 0.72),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            },
          ),
        ),
      ),
    );
  }
}

/// The way in for something the reader brought, at the trailing edge of the
/// foot — **the same size, in the same place, on every kind of day** (ADR-0074).
///
/// ## Why it is a ring and never a fill
///
/// [Capsule] is the one filled object on a screen, and it is always the
/// reader's own queue. This is not that: it is a door for something *they*
/// arrived with, and the app is never asking for it. A control that grew louder
/// on a day with nothing due would be the app inventing work, which is the one
/// thing Today refuses — so this stays exactly as quiet when the queue is empty
/// as when it is full.
///
/// ## Why it does not move
///
/// Capture is the only thing in this app somebody does *while thinking about
/// something else*, often one-handed, often mid-sentence. That makes constant
/// position worth more than any amount of prominence: a control in the same
/// corner every time is found without looking, and one that migrates with the
/// state of the queue has to be hunted for at the exact moment a thought is
/// being lost.
///
/// The mark is the voice, because on a phone that is what this is mostly for —
/// and it carries a spoken label, because a glyph alone is a puzzle.
class CaptureKey extends StatefulWidget {
  const CaptureKey({super.key, required this.onTap, this.spoken});

  final VoidCallback onTap;

  /// What a screen reader hears. The glyph says nothing on its own.
  final String? spoken;

  @override
  State<CaptureKey> createState() => _CaptureKeyState();
}

class _CaptureKeyState extends State<CaptureKey> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    // Square, and the same height the capsule beside it stands at, so the two
    // read as one object at the foot rather than as a control and an ornament.
    final double side = Capsule.height * k;

    return Semantics(
      button: true,
      label: widget.spoken ?? 'Capture something',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedOpacity(
          duration: _down ? D.pressIn : D.pressOut,
          curve: ease,
          opacity: _down ? 0.78 : 1,
          child: Container(
            width: side,
            height: side,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              // The ground beneath it, so the list scrolling under the foot
              // never shows through the mark.
              color: p.ground,
              borderRadius: BorderRadius.circular(R.chip),
              border: Border.all(color: p.rule, width: M.hair * 2),
            ),
            child: Glyph(Glyphs.voice, size: 21 * k, color: p.ink),
          ),
        ),
      ),
    );
  }
}

/// Rows as type between hairlines, with no panel under them (ADR-0054).
///
/// **Space instead of another edge.** The filled rounded panel was a fence
/// around every group; a ledger is the rows themselves, separated by a
/// hairline, on the ground. A rule sits above the first row and below the last,
/// so a ledger is a bounded thing without being a box.
class Ledger extends StatelessWidget {
  const Ledger({super.key, required this.children});

  /// The rows. Usually [AppRow]s with `flat: true`.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Widget rule = Container(height: M.hair, color: p.rule);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        rule,
        for (int i = 0; i < children.length; i++) ...<Widget>[
          children[i],
          rule,
        ],
      ],
    );
  }
}

/// A section label with an optional readout at the trailing edge.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final String? t = trailing;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        header: true,
        label: t == null ? text : '$text, $t',
        excludeSemantics: true,
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                text.toUpperCase(),
                style: Typo.section.copyWith(color: p.inkFaint),
              ),
            ),
            if (t != null)
              Text(
                t.toUpperCase(),
                style: Typo.section.copyWith(color: p.inkFaint),
              ),
          ],
        ),
      ),
    );
  }
}

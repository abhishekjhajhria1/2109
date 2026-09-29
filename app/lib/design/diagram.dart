/// A concept's diagram, drawn where the core placed it (ADR-0097).
///
/// The core validates a bundle's diagram and lays it out (`brain_core::
/// diagram`): every box arrives with its centre, 0 to 1 each way. This draws
/// boxes at those places and arrows between them, and decides nothing about
/// where anything goes - so the phone and the browser draw one picture.
///
/// ## Ink, never temperature
///
/// A diagram is about the syllabus, not the reader, so it carries no colour at
/// all (ADR-0053): boxes are the sunk surface, words are ink, arrows are faint
/// ink. The boxes are widgets rather than painted text, so the reader's type
/// size reaches them and a screen reader hears them.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import 'skin.dart';
import 'tokens.dart';
import 'type.dart';

/// Draws [drawing]: a flow, a cycle, a tree or a table.
class DrawingView extends StatelessWidget {
  const DrawingView({super.key, required this.drawing});

  final Drawing drawing;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Widget body = drawing.kind == 'compare'
        ? _Table(drawing: drawing)
        : LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) =>
                _Boxes(drawing: drawing, width: box.maxWidth),
          );
    final String? caption = drawing.caption;
    return Semantics(
      label: spoken(drawing),
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ExcludeSemantics(child: body),
          if (caption != null) ...<Widget>[
            const SizedBox(height: 8),
            ExcludeSemantics(
              child: Text(
                caption,
                style: Typo.caption.copyWith(color: p.inkFaint),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// The diagram in words, in its own order, for somebody who cannot see it.
  static String spoken(Drawing d) {
    String label(String id) => d.boxes
        .firstWhere(
          (DrawingBox b) => b.id == id,
          orElse: () => DrawingBox(id: id, label: id, x: 0, y: 0),
        )
        .label;
    final String title = d.caption == null ? '' : '${d.caption}. ';
    switch (d.kind) {
      case 'compare':
        final List<String> heads = d.columns.skip(1).toList();
        final String rows = d.rows
            .map(
              (List<String> r) =>
                  '${r.first}: ${<String>[for (int i = 1; i < r.length; i++) '${i - 1 < heads.length ? heads[i - 1] : ''} ${r[i]}'].join(', ')}',
            )
            .join('. ');
        return '${title}A table comparing ${heads.join(' and ')}. $rows.';
      case 'cycle':
        return '${title}A cycle: ${d.boxes.map((DrawingBox b) => b.label).join(', then ')}, and back to ${d.boxes.first.label}.';
      default:
        final String arrows = d.arrows
            .map(
              (DrawingArrow a) =>
                  '${label(a.from)} leads to ${label(a.to)}${a.label == null ? '' : ' (${a.label})'}',
            )
            .join('. ');
        return '$title${d.kind == 'tree' ? 'A tree' : 'A flow'}: $arrows.';
    }
  }
}

/// Boxes and arrows: a flow, a tree or a cycle.
class _Boxes extends StatelessWidget {
  const _Boxes({required this.drawing, required this.width});

  final Drawing drawing;
  final double width;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double scale = MediaQuery.textScalerOf(
      context,
    ).scale(1).clamp(1.0, 2.0);
    final bool cycle = drawing.kind == 'cycle';
    // A box as wide as its row allows, never so wide it touches the next.
    final double boxWidth = cycle
        ? math.min(132.0, width * 0.36)
        : math.min(168.0, width / drawing.widest - 12);
    final double boxHeight = 30 + 16 * scale;
    final double rowHeight = boxHeight + 34;
    final double height = cycle
        ? math.max(260.0, width * 0.78) + (scale - 1) * 40
        : drawing.layers * rowHeight;

    Offset centre(DrawingBox b) =>
        Offset(b.x * width, cycle ? b.y * height : (b.y * height));

    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned.fill(
            child: CustomPaint(
              painter: _Arrows(
                drawing: drawing,
                centre: centre,
                box: Size(boxWidth, boxHeight),
                ink: p.inkFaint,
                ground: p.surface,
                labelStyle: Typo.caption.copyWith(color: p.inkSoft),
                cycle: cycle,
                height: height,
                width: width,
              ),
            ),
          ),
          for (final DrawingBox b in drawing.boxes)
            Positioned(
              left: (centre(b).dx - boxWidth / 2).clamp(0.0, width - boxWidth),
              top: (centre(b).dy - boxHeight / 2).clamp(
                0.0,
                height - boxHeight,
              ),
              width: boxWidth,
              height: boxHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.surfaceSunk,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.rule),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Center(
                    child: Text(
                      b.label,
                      style: Typo.caption.copyWith(color: p.ink, height: 1.2),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Arrows extends CustomPainter {
  _Arrows({
    required this.drawing,
    required this.centre,
    required this.box,
    required this.ink,
    required this.ground,
    required this.labelStyle,
    required this.cycle,
    required this.height,
    required this.width,
  });

  final Drawing drawing;
  final Offset Function(DrawingBox) centre;
  final Size box;
  final Color ink;
  final Color ground;
  final TextStyle labelStyle;
  final bool cycle;
  final double height;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint line = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..color = ink;
    final Paint head = Paint()
      ..isAntiAlias = true
      ..color = ink;
    final Map<String, DrawingBox> byId = <String, DrawingBox>{
      for (final DrawingBox b in drawing.boxes) b.id: b,
    };
    for (final DrawingArrow a in drawing.arrows) {
      final DrawingBox? from = byId[a.from];
      final DrawingBox? to = byId[a.to];
      if (from == null || to == null) continue;
      final Offset c1 = _clamped(centre(from));
      final Offset c2 = _clamped(centre(to));
      final Offset start = _edge(c1, c2);
      final Offset end = _edge(c2, c1);
      Offset tipDirection;
      Offset mid;
      if (cycle) {
        // Round the outside of the circle, bowing away from its middle.
        final Offset hub = Offset(width / 2, height / 2);
        final Offset chord = (start + end) / 2;
        final Offset out = chord - hub;
        final double len = out.distance == 0 ? 1 : out.distance;
        final Offset control = chord + out / len * 22;
        canvas.drawPath(
          Path()
            ..moveTo(start.dx, start.dy)
            ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy),
          line,
        );
        tipDirection = end - control;
        mid = control;
      } else {
        canvas.drawLine(start, end, line);
        tipDirection = end - start;
        mid = (start + end) / 2;
      }
      _tip(canvas, end, tipDirection, head);
      final String? label = a.label;
      if (label != null && label.isNotEmpty) _label(canvas, mid, label);
    }
  }

  /// Keeps a centre where its box was actually drawn.
  Offset _clamped(Offset c) => Offset(
    c.dx.clamp(box.width / 2, width - box.width / 2),
    c.dy.clamp(box.height / 2, height - box.height / 2),
  );

  /// Where the line from [from]'s centre towards [to] leaves [from]'s box.
  Offset _edge(Offset from, Offset to) {
    final Offset d = to - from;
    if (d.distance == 0) return from;
    final double hx = box.width / 2 + 3;
    final double hy = box.height / 2 + 3;
    final double t = math.min(
      d.dx.abs() < 1e-6 ? double.infinity : hx / d.dx.abs(),
      d.dy.abs() < 1e-6 ? double.infinity : hy / d.dy.abs(),
    );
    return from + d * math.min(t, 1.0);
  }

  void _tip(Canvas canvas, Offset at, Offset direction, Paint paint) {
    if (direction.distance == 0) return;
    final Offset u = direction / direction.distance;
    final Offset n = Offset(-u.dy, u.dx);
    const double length = 7;
    const double half = 3.6;
    canvas.drawPath(
      Path()
        ..moveTo(at.dx, at.dy)
        ..lineTo(
          at.dx - u.dx * length + n.dx * half,
          at.dy - u.dy * length + n.dy * half,
        )
        ..lineTo(
          at.dx - u.dx * length - n.dx * half,
          at.dy - u.dy * length - n.dy * half,
        )
        ..close(),
      paint,
    );
  }

  void _label(Canvas canvas, Offset at, String text) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: labelStyle),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: 140);
    final Rect chip = Rect.fromCenter(
      center: at,
      width: painter.width + 10,
      height: painter.height + 4,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(chip, const Radius.circular(6)),
      Paint()..color = ground,
    );
    painter.paint(canvas, chip.topLeft + const Offset(5, 2));
    painter.dispose();
  }

  @override
  bool shouldRepaint(_Arrows old) =>
      !identical(old.drawing, drawing) ||
      old.box != box ||
      old.width != width ||
      old.height != height ||
      old.ink != ink;
}

/// A comparison table: the first column heads each row.
class _Table extends StatelessWidget {
  const _Table({required this.drawing});

  final Drawing drawing;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final int n = drawing.columns.length;
    Widget cell(String text, {bool head = false, bool first = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          child: Text(
            text,
            style: (head || first ? weighted(Typo.caption, 600) : Typo.caption)
                .copyWith(color: head ? p.inkSoft : p.ink, height: 1.3),
          ),
        );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: p.rule),
        borderRadius: BorderRadius.circular(10),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Table(
          columnWidths: <int, TableColumnWidth>{
            0: const FlexColumnWidth(1.0),
            for (int i = 1; i < n; i++) i: const FlexColumnWidth(1.2),
          },
          border: TableBorder(
            horizontalInside: BorderSide(color: p.rule),
            verticalInside: BorderSide(color: p.ruleSoft),
          ),
          children: <TableRow>[
            TableRow(
              decoration: BoxDecoration(color: p.surfaceSunk),
              children: <Widget>[
                for (final String h in drawing.columns) cell(h, head: true),
              ],
            ),
            for (final List<String> row in drawing.rows)
              TableRow(
                children: <Widget>[
                  for (int i = 0; i < n; i++)
                    cell(i < row.length ? row[i] : '', first: i == 0),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

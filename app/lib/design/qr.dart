/// A QR code, drawn from the rows the core answers (ADR-0096).
///
/// The core encodes (`brain_qr`, `crates/link/src/qr.rs`); this only draws
/// squares. **Always dark on white, in both themes**: a phone's camera reads a
/// light code on a dark ground badly or not at all, so the code keeps its own
/// white card with the four-module quiet zone the standard asks for, whatever
/// the page around it is.
library;

import 'package:flutter/widgets.dart';

/// Draws [rows] - `1` dark, `0` light, top to bottom - as a square [size]
/// points across, quiet zone included.
class QrCode extends StatelessWidget {
  const QrCode({
    super.key,
    required this.rows,
    this.size = 232,
    required this.label,
  });

  final List<String> rows;
  final double size;

  /// What a screen reader hears: what the code opens, never the modules.
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: label,
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(painter: _QrPainter(rows)),
        ),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.rows);

  final List<String> rows;

  static const int _quiet = 4;
  static const Color _ink = Color(0xFF111214);
  static const Color _paper = Color(0xFFFFFFFF);

  @override
  void paint(Canvas canvas, Size size) {
    final int n = rows.length;
    final RRect card = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(14),
    );
    canvas.drawRRect(card, Paint()..color = _paper);
    if (n == 0) return;
    final double module = size.width / (n + 2 * _quiet);
    final Paint dark = Paint()
      ..color = _ink
      ..isAntiAlias = false;
    for (int y = 0; y < n; y++) {
      final String row = rows[y];
      for (int x = 0; x < row.length; x++) {
        if (row.codeUnitAt(x) != 0x31) continue;
        // A hair of overlap so no seam of white runs between two dark
        // modules at a fractional scale.
        canvas.drawRect(
          Rect.fromLTWH(
            (x + _quiet) * module,
            (y + _quiet) * module,
            module + 0.4,
            module + 0.4,
          ),
          dark,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => !identical(old.rows, rows);
}

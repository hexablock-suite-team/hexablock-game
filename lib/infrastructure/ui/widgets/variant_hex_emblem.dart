import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Inner glyph rendered inside a menu card's hexagonal emblem.
enum VariantHexEmblemGlyph { outline, horizontalBar, numberTwo, checkmark }

/// Crisp hexagonal emblem widget painted for each variant card on the Home
/// screen, with a clean hexagon outline fallback for unknown variants.
final class VariantHexEmblem extends StatelessWidget {
  final Color color;
  final VariantHexEmblemGlyph glyph;
  final double size;

  const VariantHexEmblem({
    super.key,
    required this.color,
    required this.glyph,
    this.size = 26.0,
  });

  @override
  Widget build(BuildContext context) {
    final textDirection = Directionality.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _VariantHexEmblemPainter(
          color: color,
          glyph: glyph,
          textDirection: textDirection,
        ),
      ),
    );
  }
}

final class _VariantHexEmblemPainter extends CustomPainter {
  final Color color;
  final VariantHexEmblemGlyph glyph;
  final TextDirection textDirection;

  const _VariantHexEmblemPainter({
    required this.color,
    required this.glyph,
    required this.textDirection,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (math.min(size.width, size.height) / 2.0) - 1.5;
    if (radius <= 0) return;

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final hexPath = Path();
    for (var i = 0; i < 6; i++) {
      final angle = (math.pi / 3.0) * i - (math.pi / 2.0);
      final point = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      if (i == 0) {
        hexPath.moveTo(point.dx, point.dy);
      } else {
        hexPath.lineTo(point.dx, point.dy);
      }
    }
    hexPath.close();
    canvas.drawPath(hexPath, strokePaint);

    switch (glyph) {
      case VariantHexEmblemGlyph.outline:
        break;
      case VariantHexEmblemGlyph.horizontalBar:
        final halfBar = radius * 0.45;
        canvas.drawLine(
          Offset(center.dx - halfBar, center.dy),
          Offset(center.dx + halfBar, center.dy),
          strokePaint..strokeWidth = 2.4,
        );
      case VariantHexEmblemGlyph.numberTwo:
        final painter = TextPainter(
          text: TextSpan(
            text: '2',
            style: TextStyle(
              color: color,
              fontSize: radius * 1.05,
              fontWeight: FontWeight.w800,
              height: 1.0,
            ),
          ),
          textDirection: textDirection,
        )..layout();
        try {
          painter.paint(
            canvas,
            Offset(
              center.dx - painter.width / 2.0,
              center.dy - painter.height / 2.0,
            ),
          );
        } finally {
          painter.dispose();
        }
      case VariantHexEmblemGlyph.checkmark:
        final checkPath = Path()
          ..moveTo(center.dx - radius * 0.34, center.dy + radius * 0.02)
          ..lineTo(center.dx - radius * 0.08, center.dy + radius * 0.28)
          ..lineTo(center.dx + radius * 0.36, center.dy - radius * 0.24);
        canvas.drawPath(checkPath, strokePaint..strokeWidth = 2.2);
    }
  }

  @override
  bool shouldRepaint(covariant _VariantHexEmblemPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.glyph != glyph ||
      oldDelegate.textDirection != textDirection;
}

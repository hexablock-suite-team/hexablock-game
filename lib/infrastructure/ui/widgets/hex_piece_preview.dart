import 'package:flutter/foundation.dart' show mapEquals;
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import 'hex_geometry.dart';

/// Reusable pointy-top mini polyhex preview widget for trays and piece pools.
final class HexPiecePreview extends StatelessWidget {
  final Map<Coord, Color> cells;
  final double maxHexSize;
  final double padding;

  const HexPiecePreview({
    super.key,
    required this.cells,
    this.maxHexSize = 18.0,
    this.padding = 4.0,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette =
        theme.extension<HexaPalette>() ??
        (theme.brightness == Brightness.dark
            ? HexaPalette.dark
            : HexaPalette.light);

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(
          constraints.maxWidth.isFinite ? constraints.maxWidth : 72.0,
          constraints.maxHeight.isFinite ? constraints.maxHeight : 72.0,
        );
        final geometry = HexGeometry.fitCoords(
          coords: cells.keys,
          viewportSize: size,
          padding: padding,
          maxHexSize: maxHexSize,
        );

        return CustomPaint(
          size: size,
          painter: _HexPiecePreviewPainter(
            geometry: geometry,
            cells: cells,
            hexOutline: palette.hexOutline,
          ),
        );
      },
    );
  }
}

final class _HexPiecePreviewPainter extends CustomPainter {
  final HexGeometry geometry;
  final Map<Coord, Color> cells;
  final Color hexOutline;

  const _HexPiecePreviewPainter({
    required this.geometry,
    required this.cells,
    required this.hexOutline,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (geometry.hexSize <= 0.0) return;

    final inset = (geometry.hexSize * 0.06).clamp(0.6, 1.8);
    final strokePaint = Paint()
      ..color = hexOutline
      ..style = PaintingStyle.stroke
      ..strokeWidth = (geometry.hexSize * 0.08).clamp(0.9, 1.8)
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()..style = PaintingStyle.fill;
    for (final entry in cells.entries) {
      final path = geometry.hexPath(entry.key, inset: inset);
      fillPaint.color = entry.value;
      canvas.drawPath(path, fillPaint);
      canvas.drawPath(path, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _HexPiecePreviewPainter oldDelegate) =>
      oldDelegate.geometry != geometry ||
      !mapEquals(oldDelegate.cells, cells) ||
      oldDelegate.hexOutline != hexOutline;
}

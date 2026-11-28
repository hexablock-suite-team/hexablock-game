import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import 'hex_geometry.dart';

/// Reusable, variant-agnostic pointy-top hexagonal board widget (`ADR-0005`,
/// `ADR-0008`).
///
/// Renders any regular hexagonal [radius] (or explicit [coords] list) with
/// responsive [LayoutBuilder] sizing, optional ghost [previewCellColors],
/// [highlightedCoords], and axial tap hit-testing via [onCellTap].
final class HexBoardWidget extends StatelessWidget {
  final int radius;
  final List<Coord> coords;
  final Map<Coord, Color> cellColors;
  final Map<Coord, Color> previewCellColors;
  final bool? previewIsValid;
  final Set<Coord> highlightedCoords;
  final double padding;
  final void Function(Coord coord)? onCellTap;
  final void Function(HexGeometry geometry)? onGeometryChanged;

  HexBoardWidget({
    super.key = const Key('hex_board'),
    required this.radius,
    Iterable<Coord>? coords,
    required this.cellColors,
    this.previewCellColors = const <Coord, Color>{},
    this.previewIsValid,
    this.highlightedCoords = const <Coord>{},
    this.padding = 8.0,
    this.onCellTap,
    this.onGeometryChanged,
  }) : coords = List<Coord>.unmodifiable(
         coords ?? HexagonShape(radius).cells(),
       );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette =
        theme.extension<HexaPalette>() ??
        (theme.brightness == Brightness.dark
            ? HexaPalette.dark
            : HexaPalette.light);
    final highlightColor = theme.colorScheme.tertiary;
    final previewBorderColor = previewIsValid == null
        ? null
        : (previewIsValid!
              ? theme.colorScheme.primary
              : theme.colorScheme.error);
    final coordSet = coords.toSet();

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final geometry = HexGeometry.fitRadius(
          radius: radius,
          viewportSize: size,
          padding: padding,
        );
        onGeometryChanged?.call(geometry);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: onCellTap == null
              ? null
              : (details) {
                  final coord = geometry.pixelToAxial(details.localPosition);
                  if (coordSet.contains(coord)) {
                    onCellTap!(coord);
                  }
                },
          child: CustomPaint(
            size: size,
            painter: _HexBoardPainter(
              geometry: geometry,
              coords: coords,
              cellColors: cellColors,
              previewCellColors: previewCellColors,
              previewBorderColor: previewBorderColor,
              highlightedCoords: highlightedCoords,
              emptyCellFill: palette.emptyCellFill,
              hexOutline: palette.hexOutline,
              highlightColor: highlightColor,
            ),
          ),
        );
      },
    );
  }
}

final class _HexBoardPainter extends CustomPainter {
  final HexGeometry geometry;
  final List<Coord> coords;
  final Map<Coord, Color> cellColors;
  final Map<Coord, Color> previewCellColors;
  final Color? previewBorderColor;
  final Set<Coord> highlightedCoords;
  final Color emptyCellFill;
  final Color hexOutline;
  final Color highlightColor;

  const _HexBoardPainter({
    required this.geometry,
    required this.coords,
    required this.cellColors,
    required this.previewCellColors,
    required this.previewBorderColor,
    required this.highlightedCoords,
    required this.emptyCellFill,
    required this.hexOutline,
    required this.highlightColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (geometry.hexSize <= 0.0) return;

    final inset = (geometry.hexSize * 0.06).clamp(1.0, 2.5);
    final strokeWidth = (geometry.hexSize * 0.07).clamp(1.1, 2.2);

    final emptyFillPaint = Paint()
      ..color = emptyCellFill
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..color = hexOutline
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round;

    final previewStrokePaint = previewBorderColor == null
        ? null
        : (Paint()
            ..color = previewBorderColor!
            ..style = PaintingStyle.stroke
            ..strokeWidth = (geometry.hexSize * 0.1).clamp(1.6, 2.8)
            ..strokeJoin = StrokeJoin.round);

    for (final coord in coords) {
      final path = geometry.hexPath(coord, inset: inset);
      final cellColor = cellColors[coord];
      if (cellColor != null) {
        final fillPaint = Paint()
          ..color = cellColor
          ..style = PaintingStyle.fill;
        canvas.drawPath(path, fillPaint);
      } else {
        canvas.drawPath(path, emptyFillPaint);
      }

      final previewColor = previewCellColors[coord];
      if (previewColor != null) {
        final previewPaint = Paint()
          ..color = previewColor
          ..style = PaintingStyle.fill;
        canvas.drawPath(path, previewPaint);
      }

      if (highlightedCoords.contains(coord)) {
        final highlightPaint = Paint()
          ..color = highlightColor.withValues(alpha: 0.45)
          ..style = PaintingStyle.fill;
        canvas.drawPath(path, highlightPaint);
      }

      canvas.drawPath(path, strokePaint);
      if (previewColor != null && previewStrokePaint != null) {
        canvas.drawPath(path, previewStrokePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HexBoardPainter oldDelegate) =>
      oldDelegate.geometry != geometry ||
      oldDelegate.coords != coords ||
      oldDelegate.cellColors != cellColors ||
      oldDelegate.previewCellColors != previewCellColors ||
      oldDelegate.previewBorderColor != previewBorderColor ||
      oldDelegate.highlightedCoords != highlightedCoords ||
      oldDelegate.emptyCellFill != emptyCellFill ||
      oldDelegate.hexOutline != hexOutline ||
      oldDelegate.highlightColor != highlightColor;
}

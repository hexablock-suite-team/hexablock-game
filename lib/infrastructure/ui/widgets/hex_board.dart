import 'package:flutter/foundation.dart'
    show listEquals, mapEquals, setEquals;
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import 'hex_geometry.dart';
import 'hex_paint_helpers.dart';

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
  final Map<Coord, String> cellLabels;
  final Map<Coord, Color> cellLabelColors;
  final Map<Coord, Color> previewCellColors;
  final bool? previewIsValid;
  final Set<Coord> highlightedCoords;
  final Color? emptyCellFillOverride;
  final Set<Coord> mutedOutlineCoords;
  final Color? mutedOutlineColor;
  final double padding;
  final void Function(Coord coord)? onCellTap;
  final void Function(HexGeometry geometry)? onGeometryChanged;

  HexBoardWidget({
    super.key = const Key('hex_board'),
    required this.radius,
    Iterable<Coord>? coords,
    required this.cellColors,
    this.cellLabels = const <Coord, String>{},
    this.cellLabelColors = const <Coord, Color>{},
    this.previewCellColors = const <Coord, Color>{},
    this.previewIsValid,
    this.highlightedCoords = const <Coord>{},
    this.emptyCellFillOverride,
    this.mutedOutlineCoords = const <Coord>{},
    this.mutedOutlineColor,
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
    final defaultLabelColor = theme.colorScheme.onSurface;
    final textDirection = Directionality.of(context);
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
          child: RepaintBoundary(
            child: CustomPaint(
              size: size,
              painter: _HexBoardPainter(
                geometry: geometry,
                coords: coords,
                cellColors: cellColors,
                cellLabels: cellLabels,
                cellLabelColors: cellLabelColors,
                defaultLabelColor: defaultLabelColor,
                textDirection: textDirection,
                previewCellColors: previewCellColors,
                previewBorderColor: previewBorderColor,
                highlightedCoords: highlightedCoords,
                emptyCellFill: emptyCellFillOverride ?? palette.emptyCellFill,
                hexOutline: palette.hexOutline,
                mutedOutlineCoords: mutedOutlineCoords,
                mutedOutlineColor: mutedOutlineColor,
                highlightColor: highlightColor,
              ),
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
  final Map<Coord, String> cellLabels;
  final Map<Coord, Color> cellLabelColors;
  final Color defaultLabelColor;
  final TextDirection textDirection;
  final Map<Coord, Color> previewCellColors;
  final Color? previewBorderColor;
  final Set<Coord> highlightedCoords;
  final Color emptyCellFill;
  final Color hexOutline;
  final Set<Coord> mutedOutlineCoords;
  final Color? mutedOutlineColor;
  final Color highlightColor;

  const _HexBoardPainter({
    required this.geometry,
    required this.coords,
    required this.cellColors,
    required this.cellLabels,
    required this.cellLabelColors,
    required this.defaultLabelColor,
    required this.textDirection,
    required this.previewCellColors,
    required this.previewBorderColor,
    required this.highlightedCoords,
    required this.emptyCellFill,
    required this.hexOutline,
    required this.mutedOutlineCoords,
    required this.mutedOutlineColor,
    required this.highlightColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (geometry.hexSize <= 0.0) return;

    final inset = hexCellInset(geometry.hexSize);
    final strokeWidth = hexCellStrokeWidth(geometry.hexSize);

    final emptyFillPaint = Paint()
      ..color = emptyCellFill
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..color = hexOutline
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round;

    final mutedStrokePaint = mutedOutlineColor == null
        ? null
        : (Paint()
            ..color = mutedOutlineColor!
            ..style = PaintingStyle.stroke
            ..strokeWidth = (strokeWidth * 0.85).clamp(0.75, 1.5)
            ..strokeJoin = StrokeJoin.round);

    final previewStrokePaint = previewBorderColor == null
        ? null
        : (Paint()
            ..color = previewBorderColor!
            ..style = PaintingStyle.stroke
            ..strokeWidth = (geometry.hexSize * 0.1).clamp(1.6, 2.8)
            ..strokeJoin = StrokeJoin.round);

    final fillPaint = Paint()..style = PaintingStyle.fill;
    final highlightFillColor = highlightColor.withValues(alpha: 0.45);

    void drawCell(Coord coord, {required bool isMuted}) {
      final path = geometry.hexPath(coord, inset: inset);
      final cellColor = cellColors[coord];
      if (cellColor != null) {
        fillPaint.color = cellColor;
        canvas.drawPath(path, fillPaint);
      } else {
        canvas.drawPath(path, emptyFillPaint);
      }

      final previewColor = previewCellColors[coord];
      if (previewColor != null) {
        fillPaint.color = previewColor;
        canvas.drawPath(path, fillPaint);
      }

      if (highlightedCoords.contains(coord)) {
        fillPaint.color = highlightFillColor;
        canvas.drawPath(path, fillPaint);
      }

      canvas.drawPath(
        path,
        isMuted && mutedStrokePaint != null ? mutedStrokePaint : strokePaint,
      );
      if (previewColor != null && previewStrokePaint != null) {
        canvas.drawPath(path, previewStrokePaint);
      }

      final label = cellLabels[coord];
      if (label != null && label.isNotEmpty) {
        paintHexCellLabel(
          canvas: canvas,
          center: geometry.axialToPixel(coord),
          hexSize: geometry.hexSize,
          label: label,
          color: cellLabelColors[coord] ?? defaultLabelColor,
          textDirection: textDirection,
        );
      }
    }

    if (mutedOutlineCoords.isEmpty || mutedStrokePaint == null) {
      for (final coord in coords) {
        drawCell(coord, isMuted: false);
      }
      return;
    }

    // Paint muted outer-canvas cells first so crisp active cell outlines sit
    // cleanly on top.
    for (final coord in coords) {
      if (mutedOutlineCoords.contains(coord)) {
        drawCell(coord, isMuted: true);
      }
    }
    for (final coord in coords) {
      if (!mutedOutlineCoords.contains(coord)) {
        drawCell(coord, isMuted: false);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HexBoardPainter oldDelegate) =>
      oldDelegate.geometry != geometry ||
      !listEquals(oldDelegate.coords, coords) ||
      !mapEquals(oldDelegate.cellColors, cellColors) ||
      !mapEquals(oldDelegate.cellLabels, cellLabels) ||
      !mapEquals(oldDelegate.cellLabelColors, cellLabelColors) ||
      oldDelegate.defaultLabelColor != defaultLabelColor ||
      oldDelegate.textDirection != textDirection ||
      !mapEquals(oldDelegate.previewCellColors, previewCellColors) ||
      oldDelegate.previewBorderColor != previewBorderColor ||
      !setEquals(oldDelegate.highlightedCoords, highlightedCoords) ||
      oldDelegate.emptyCellFill != emptyCellFill ||
      oldDelegate.hexOutline != hexOutline ||
      !setEquals(oldDelegate.mutedOutlineCoords, mutedOutlineCoords) ||
      oldDelegate.mutedOutlineColor != mutedOutlineColor ||
      oldDelegate.highlightColor != highlightColor;
}

import 'dart:math' as math;

import 'package:hexa/domain/domain.dart';
import 'package:material_ui/material_ui.dart';

/// Pure pointy-top hexagonal screen geometry helper implementing `ADR-0005`
/// (`+r` screen-down axial↔pixel projection, cube rounding, and viewport fit).
///
/// Lives exclusively in `lib/infrastructure/ui/` so pixel math stays out of
/// `lib/domain/`.
final class HexGeometry {
  static final double _sqrt3 = math.sqrt(3.0);

  /// Circumradius of a single hexagon in logical pixels.
  final double hexSize;

  /// Screen-space pixel center of axial coordinate `(0, 0)`.
  final Offset origin;

  const HexGeometry({required this.hexSize, required this.origin});

  /// Computes a centered [HexGeometry] fitting a regular `HexagonShape(radius)`
  /// inside [viewportSize] with uniform [padding].
  factory HexGeometry.fitRadius({
    required int radius,
    required Size viewportSize,
    double padding = 8.0,
  }) {
    final usableWidth = math.max(0.0, viewportSize.width - 2.0 * padding);
    final usableHeight = math.max(0.0, viewportSize.height - 2.0 * padding);
    final sizeByWidth = usableWidth / (_sqrt3 * (2 * radius + 1));
    final sizeByHeight = usableHeight / (3 * radius + 2);
    final hexSize = math.max(0.0, math.min(sizeByWidth, sizeByHeight));
    return HexGeometry(
      hexSize: hexSize,
      origin: Offset(viewportSize.width / 2.0, viewportSize.height / 2.0),
    );
  }

  /// Computes a centered [HexGeometry] fitting an arbitrary non-empty set of
  /// [coords] (e.g., a polyhex [Piece] or custom [IBoardShape]) inside
  /// [viewportSize], capped at [maxHexSize] when provided.
  factory HexGeometry.fitCoords({
    required Iterable<Coord> coords,
    required Size viewportSize,
    double padding = 4.0,
    double? maxHexSize,
  }) {
    final list = coords.toList(growable: false);
    if (list.isEmpty) {
      return HexGeometry(
        hexSize: 0.0,
        origin: Offset(viewportSize.width / 2.0, viewportSize.height / 2.0),
      );
    }

    final bounds = _unitBounds(list);
    final spanX = math.max(1e-6, bounds.maxX - bounds.minX);
    final spanY = math.max(1e-6, bounds.maxY - bounds.minY);
    final usableWidth = math.max(0.0, viewportSize.width - 2.0 * padding);
    final usableHeight = math.max(0.0, viewportSize.height - 2.0 * padding);
    var hexSize = math.max(0.0, math.min(usableWidth / spanX, usableHeight / spanY));
    if (maxHexSize != null) {
      hexSize = math.min(hexSize, maxHexSize);
    }

    final centerUnitX = (bounds.minX + bounds.maxX) / 2.0;
    final centerUnitY = (bounds.minY + bounds.maxY) / 2.0;
    return HexGeometry(
      hexSize: hexSize,
      origin: Offset(
        viewportSize.width / 2.0 - centerUnitX * hexSize,
        viewportSize.height / 2.0 - centerUnitY * hexSize,
      ),
    );
  }

  /// Projects axial [coord] to its screen-space pixel center (`ADR-0005`).
  Offset axialToPixel(Coord coord) {
    final x = origin.dx + hexSize * _sqrt3 * (coord.q + coord.r / 2.0);
    final y = origin.dy + hexSize * 1.5 * coord.r;
    return Offset(x, y);
  }

  /// Projects screen-space [pixel] to the nearest axial [Coord] using cube
  /// rounding (`ADR-0005`).
  Coord pixelToAxial(Offset pixel) {
    if (hexSize <= 0.0) {
      return const Coord(0, 0);
    }
    final dx = pixel.dx - origin.dx;
    final dy = pixel.dy - origin.dy;
    final qf = ((_sqrt3 / 3.0) * dx - (1.0 / 3.0) * dy) / hexSize;
    final rf = ((2.0 / 3.0) * dy) / hexSize;
    final sf = -qf - rf;

    var rq = qf.round();
    var rr = rf.round();
    final rs = sf.round();

    final dq = (rq - qf).abs();
    final dr = (rr - rf).abs();
    final ds = (rs - sf).abs();

    if (dq > dr && dq > ds) {
      rq = -rr - rs;
    } else if (dr > ds) {
      rr = -rq - rs;
    }
    return Coord(rq, rr);
  }

  /// Returns the 6 pointy-top polygon vertices for a hexagon centered at
  /// [center] with circumradius [radius].
  static List<Offset> hexVerticesAt(Offset center, double radius) {
    final r = math.max(0.0, radius);
    return List<Offset>.generate(6, (i) {
      final angle = (math.pi / 180.0) * (60.0 * i - 30.0);
      return Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * math.sin(angle),
      );
    }, growable: false);
  }

  /// Builds a closed pointy-top hexagon [Path] centered at [center] with
  /// circumradius [radius].
  static Path hexPathAt(Offset center, double radius) {
    final vertices = hexVerticesAt(center, radius);
    final path = Path()..moveTo(vertices[0].dx, vertices[0].dy);
    for (var i = 1; i < vertices.length; i++) {
      path.lineTo(vertices[i].dx, vertices[i].dy);
    }
    path.close();
    return path;
  }

  /// Returns the 6 pointy-top polygon vertices for [coord], optionally shrunk
  /// radially by [inset] pixels.
  List<Offset> hexVertices(Coord coord, {double inset = 0.0}) =>
      hexVerticesAt(axialToPixel(coord), hexSize - inset);

  /// Builds a closed pointy-top hexagon [Path] for [coord].
  Path hexPath(Coord coord, {double inset = 0.0}) =>
      hexPathAt(axialToPixel(coord), hexSize - inset);

  /// Total bounding [Size] of a regular `HexagonShape(radius)` at [hexSize].
  Size boardBoundingSize(int radius) =>
      Size(_sqrt3 * hexSize * (2 * radius + 1), hexSize * (3 * radius + 2));

  /// Tight bounding [Size] required to display [coords] at [hexSize] with
  /// uniform [padding].
  static Size coordsBoundingSize(
    Iterable<Coord> coords, {
    required double hexSize,
    double padding = 4.0,
  }) {
    final list = coords.toList(growable: false);
    if (list.isEmpty || hexSize <= 0.0) {
      return Size(padding * 2.0, padding * 2.0);
    }

    final bounds = _unitBounds(list);
    return Size(
      (bounds.maxX - bounds.minX) * hexSize + 2.0 * padding,
      (bounds.maxY - bounds.minY) * hexSize + 2.0 * padding,
    );
  }

  /// Unit-radius (`hexSize = 1`) axis-aligned bounding box of a non-empty
  /// [coords] set in pointy-top screen space.
  static ({double minX, double maxX, double minY, double maxY}) _unitBounds(
    Iterable<Coord> coords,
  ) {
    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    var minY = double.infinity;
    var maxY = double.negativeInfinity;
    final halfUnitWidth = _sqrt3 / 2.0;

    for (final coord in coords) {
      final cx = _sqrt3 * (coord.q + coord.r / 2.0);
      final cy = 1.5 * coord.r;
      minX = math.min(minX, cx - halfUnitWidth);
      maxX = math.max(maxX, cx + halfUnitWidth);
      minY = math.min(minY, cy - 1.0);
      maxY = math.max(maxY, cy + 1.0);
    }

    return (minX: minX, maxX: maxX, minY: minY, maxY: maxY);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HexGeometry &&
          other.hexSize == hexSize &&
          other.origin == origin;

  @override
  int get hashCode => Object.hash(hexSize, origin);
}

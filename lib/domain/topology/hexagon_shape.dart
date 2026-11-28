import 'board_shape.dart';
import 'coord.dart';

/// Regular hexagonal board shape defined by `max(|q|, |r|, |s|) <= radius`.
final class HexagonShape implements IBoardShape {
  final int radius;
  final List<Coord> _cells;

  HexagonShape(this.radius) : _cells = _buildCells(radius);

  static List<Coord> _buildCells(int radius) {
    if (radius < 0) {
      throw ArgumentError.value(radius, 'radius', 'Must be non-negative.');
    }
    final result = <Coord>[];
    for (var q = -radius; q <= radius; q++) {
      final rMin = (-radius > -q - radius) ? -radius : -q - radius;
      final rMax = (radius < -q + radius) ? radius : -q + radius;
      for (var r = rMin; r <= rMax; r++) {
        result.add(Coord(q, r));
      }
    }
    return List<Coord>.unmodifiable(result);
  }

  @override
  bool contains(Coord coord) =>
      coord.q.abs() <= radius &&
      coord.r.abs() <= radius &&
      coord.s.abs() <= radius;

  @override
  Iterable<Coord> cells() => _cells;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HexagonShape && other.radius == radius;

  @override
  int get hashCode => radius.hashCode;

  @override
  String toString() => 'HexagonShape(radius: $radius)';
}

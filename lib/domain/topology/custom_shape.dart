import 'board_shape.dart';
import 'coord.dart';

/// Arbitrary finite board shape defined by an explicit set of [Coord] positions.
final class CustomShape implements IBoardShape {
  final Set<Coord> _coords;

  CustomShape(Iterable<Coord> coords) : _coords = Set<Coord>.unmodifiable(coords);

  @override
  bool contains(Coord coord) => _coords.contains(coord);

  @override
  Iterable<Coord> cells() => _coords;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CustomShape &&
          other._coords.length == _coords.length &&
          other._coords.containsAll(_coords);

  @override
  int get hashCode => Object.hashAllUnordered(_coords);

  @override
  String toString() => 'CustomShape(${_coords.length} cells)';
}

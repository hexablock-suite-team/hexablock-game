import 'coord.dart';

/// Constant-coordinate axis along which a hexagonal [Line] runs.
enum LineAxis { q, r, s }

/// Ordered sequence of all [Coord] positions within a shape sharing a constant
/// axis coordinate (`q`, `r`, or `s`).
final class Line {
  final LineAxis axis;
  final int index;
  final List<Coord> coords;

  Line({
    required this.axis,
    required this.index,
    required Iterable<Coord> coords,
  }) : coords = List<Coord>.unmodifiable(coords);

  int get length => coords.length;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Line || other.axis != axis || other.index != index) {
      return false;
    }
    if (other.coords.length != coords.length) return false;
    for (var i = 0; i < coords.length; i++) {
      if (other.coords[i] != coords[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(axis, index, Object.hashAll(coords));

  @override
  String toString() => 'Line(${axis.name}=$index, $coords)';
}

import 'board_shape.dart';
import 'board_topology.dart';
import 'coord.dart';
import 'hex_direction.dart';
import 'line.dart';

/// Pointy-top hexagonal topology with screen-down `+r` and clockwise-positive
/// 60-degree rotations (ADR-0005).
final class HexTopology implements IBoardTopology {
  const HexTopology();

  @override
  int get directionCount => HexDirection.values.length;

  @override
  int get rotationSteps => 6;

  @override
  Coord neighbor(Coord coord, int dir) {
    RangeError.checkValueInInterval(dir, 0, directionCount - 1, 'dir');
    return coord + HexDirection.values[dir].delta;
  }

  @override
  Iterable<Coord> neighbors(Coord coord) => [
    for (final direction in HexDirection.values) coord + direction.delta,
  ];

  @override
  Coord rotate(Coord coord, int steps) {
    final normalized = steps % rotationSteps;
    var q = coord.q;
    var r = coord.r;
    for (var i = 0; i < normalized; i++) {
      final nextQ = -r;
      final nextR = q + r;
      q = nextQ;
      r = nextR;
    }
    return Coord(q, r);
  }

  @override
  Iterable<Line> lines(IBoardShape shape) {
    final qGroups = <int, List<Coord>>{};
    final rGroups = <int, List<Coord>>{};
    final sGroups = <int, List<Coord>>{};

    for (final coord in shape.cells()) {
      qGroups.putIfAbsent(coord.q, () => <Coord>[]).add(coord);
      rGroups.putIfAbsent(coord.r, () => <Coord>[]).add(coord);
      sGroups.putIfAbsent(coord.s, () => <Coord>[]).add(coord);
    }

    final result = <Line>[];
    _appendAxisLines(result, LineAxis.q, qGroups, (a, b) => a.r.compareTo(b.r));
    _appendAxisLines(result, LineAxis.r, rGroups, (a, b) => a.q.compareTo(b.q));
    _appendAxisLines(result, LineAxis.s, sGroups, (a, b) => a.q.compareTo(b.q));
    return List<Line>.unmodifiable(result);
  }

  static void _appendAxisLines(
    List<Line> out,
    LineAxis axis,
    Map<int, List<Coord>> groups,
    int Function(Coord a, Coord b) comparator,
  ) {
    final indices = groups.keys.toList()..sort();
    for (final index in indices) {
      final coords = groups[index]!..sort(comparator);
      out.add(Line(axis: axis, index: index, coords: coords));
    }
  }

  @override
  bool operator ==(Object other) => other is HexTopology;

  @override
  int get hashCode => (HexTopology).hashCode;
}

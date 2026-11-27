import 'package:hexa/domain/engine/random/seeded_random.dart';
import 'package:hexa/domain/topology/coord.dart';
import 'package:hexa/domain/topology/custom_shape.dart';
import 'package:hexa/domain/topology/hex_direction.dart';
import 'package:hexa/domain/topology/hex_topology.dart';
import 'package:hexa/domain/topology/hexagon_shape.dart';
import 'package:hexa/domain/topology/line.dart';
import 'package:test/test.dart';

void main() {
  group('Coord', () {
    test('should_compute_cube_s_and_arithmetic_when_created', () {
      // Given
      const a = Coord(2, -1);
      const b = Coord(-1, 3);

      // When
      final sum = a.add(b);
      final diff = a - b;
      final distance = a.distanceTo(b);

      // Then
      expect(a.s, equals(-1));
      expect(a.q + a.r + a.s, equals(0));
      expect(sum, equals(const Coord(1, 2)));
      expect(a + b, equals(sum));
      expect(diff, equals(const Coord(3, -4)));
      expect(distance, equals(4));
    });
  });

  group('HexTopology', () {
    const topology = HexTopology();

    test('should_expose_six_clockwise_pointy_top_directions_when_stepping_from_origin', () {
      // Given
      const origin = Coord(0, 0);

      // When
      final stepped = [
        for (var dir = 0; dir < topology.directionCount; dir++)
          topology.neighbor(origin, dir),
      ];

      // Then (ADR-0005: screen-down +r, clockwise from E)
      expect(topology.directionCount, equals(6));
      expect(topology.rotationSteps, equals(6));
      expect(
        stepped,
        equals(const [
          Coord(1, 0), // E
          Coord(0, 1), // SE
          Coord(-1, 1), // SW
          Coord(-1, 0), // W
          Coord(0, -1), // NW
          Coord(1, -1), // NE
        ]),
      );
      expect(
        HexDirection.values.map((d) => d.delta).toList(),
        equals(stepped),
      );
    });

    test('should_throw_range_error_when_direction_index_is_out_of_bounds', () {
      // Given
      const origin = Coord(0, 0);

      // When / Then
      expect(() => topology.neighbor(origin, -1), throwsRangeError);
      expect(() => topology.neighbor(origin, 6), throwsRangeError);
    });

    test('should_rotate_clockwise_by_60_degrees_per_positive_step_when_rotating', () {
      // Given
      const east = Coord(1, 0);

      // When / Then
      expect(topology.rotate(east, 0), equals(const Coord(1, 0)));
      expect(topology.rotate(east, 1), equals(const Coord(0, 1))); // SE
      expect(topology.rotate(east, 2), equals(const Coord(-1, 1))); // SW
      expect(topology.rotate(east, 3), equals(const Coord(-1, 0))); // W
      expect(topology.rotate(east, 4), equals(const Coord(0, -1))); // NW
      expect(topology.rotate(east, 5), equals(const Coord(1, -1))); // NE
      expect(topology.rotate(east, 6), equals(east));
      expect(topology.rotate(east, 7), equals(const Coord(0, 1))); // wraparound
      expect(topology.rotate(east, -1), equals(const Coord(1, -1))); // CCW -> NE
      expect(topology.rotate(east, -7), equals(const Coord(1, -1))); // CCW wrap
    });

    test('should_return_original_coord_when_rotated_six_times_by_60_degrees', () {
      // Given (seeded invariant loop)
      final rng = SeededRandom(42);
      final samples = List.generate(
        100,
        (_) => Coord(rng.nextInt(17) - 8, rng.nextInt(17) - 8),
      );

      // When / Then
      for (final coord in samples) {
        expect(topology.rotate(coord, 6), equals(coord));
        expect(topology.rotate(coord, -6), equals(coord));
        final steps = rng.nextInt(13) - 6;
        final roundTrip = topology.rotate(topology.rotate(coord, steps), -steps);
        expect(roundTrip, equals(coord));
      }
    });

    test('should_preserve_neighbor_symmetry_when_stepping_in_opposite_directions', () {
      // Given (seeded invariant loop)
      final rng = SeededRandom(101);
      final samples = List.generate(
        100,
        (_) => Coord(rng.nextInt(15) - 7, rng.nextInt(15) - 7),
      );

      // When / Then
      for (final a in samples) {
        final neighborsOfA = topology.neighbors(a).toList();
        expect(neighborsOfA.length, equals(6));
        for (var dir = 0; dir < 6; dir++) {
          final b = topology.neighbor(a, dir);
          expect(topology.neighbors(b), contains(a));
          expect(topology.neighbor(b, (dir + 3) % 6), equals(a));
        }
      }
    });

    test('should_enumerate_all_three_axes_in_monotonic_order_when_listing_lines', () {
      // Given
      final shape = HexagonShape(1);

      // When
      final lines = topology.lines(shape).toList();

      // Then
      expect(lines.length, equals(9));

      final qLines = lines.where((l) => l.axis == LineAxis.q).toList();
      final rLines = lines.where((l) => l.axis == LineAxis.r).toList();
      final sLines = lines.where((l) => l.axis == LineAxis.s).toList();

      expect(qLines.length, equals(3));
      expect(rLines.length, equals(3));
      expect(sLines.length, equals(3));

      expect(
        qLines.firstWhere((l) => l.index == 0).coords,
        equals(const [Coord(0, -1), Coord(0, 0), Coord(0, 1)]),
      );
      expect(
        rLines.firstWhere((l) => l.index == 0).coords,
        equals(const [Coord(-1, 0), Coord(0, 0), Coord(1, 0)]),
      );
      expect(
        sLines.firstWhere((l) => l.index == 0).coords,
        equals(const [Coord(-1, 1), Coord(0, 0), Coord(1, -1)]),
      );

      for (final cell in shape.cells()) {
        final occurrences = lines.where((l) => l.coords.contains(cell)).length;
        expect(occurrences, equals(3));
      }
    });

    test('should_group_arbitrary_custom_shape_cells_by_axis_when_listing_lines', () {
      // Given
      final shape = CustomShape({
        const Coord(0, 0),
        const Coord(0, 2),
        const Coord(2, 0),
      });

      // When
      final lines = topology.lines(shape).toList();

      // Then
      final qZero = lines.firstWhere(
        (l) => l.axis == LineAxis.q && l.index == 0,
      );
      expect(qZero.coords, equals(const [Coord(0, 0), Coord(0, 2)]));

      final rZero = lines.firstWhere(
        (l) => l.axis == LineAxis.r && l.index == 0,
      );
      expect(rZero.coords, equals(const [Coord(0, 0), Coord(2, 0)]));
    });
  });

  group('IBoardShape', () {
    test('should_generate_expected_cell_counts_when_creating_hexagon_shapes', () {
      // Given / When
      final r0 = HexagonShape(0);
      final r2 = HexagonShape(2);
      final r4 = HexagonShape(4);

      // Then (ADR-0005: 1 + 3*r*(r+1))
      expect(r0.cells().length, equals(1));
      expect(r2.cells().length, equals(19));
      expect(r4.cells().length, equals(61));
      expect(r2.contains(const Coord(2, -2)), isTrue);
      expect(r2.contains(const Coord(2, 1)), isFalse);
    });

    test('should_throw_argument_error_when_hexagon_radius_is_negative', () {
      // Given / When / Then
      expect(() => HexagonShape(-1), throwsArgumentError);
    });

    test('should_remain_immutable_when_source_set_of_custom_shape_is_mutated', () {
      // Given
      final coords = {const Coord(0, 0), const Coord(1, 0)};
      final shape = CustomShape(coords);

      // When
      coords.add(const Coord(9, 9));

      // Then
      expect(shape.contains(const Coord(0, 0)), isTrue);
      expect(shape.contains(const Coord(9, 9)), isFalse);
      expect(shape.cells().length, equals(2));
    });
  });
}

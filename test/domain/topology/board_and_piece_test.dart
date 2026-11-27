import 'package:hexa/domain/topology/coord.dart';
import 'package:hexa/domain/topology/hex_board.dart';
import 'package:hexa/domain/topology/hex_topology.dart';
import 'package:hexa/domain/topology/piece.dart';
import 'package:test/test.dart';

import '../../_support/builders/board_builder.dart';
import '../../_support/builders/piece_builder.dart';
import '../../_support/fakes/fake_cell.dart';

void main() {
  group('Piece', () {
    const topology = HexTopology();

    test('should_throw_argument_error_when_piece_has_no_cells', () {
      // Given / When / Then
      expect(() => Piece<FakeCell>(const {}), throwsArgumentError);
    });

    test('should_rotate_offsets_clockwise_and_return_identity_when_rotated_six_steps', () {
      // Given
      final piece = PieceBuilder<FakeCell>()
          .cell(0, 0, const FakeCell('center'))
          .cell(1, 0, const FakeCell('arm'))
          .build();

      // When
      final rotatedOnce = piece.rotate(1, topology);
      final rotatedSix = piece.rotate(6, topology);

      // Then
      expect(
        rotatedOnce.cells,
        equals({
          const Coord(0, 0): const FakeCell('center'),
          const Coord(0, 1): const FakeCell('arm'),
        }),
      );
      expect(rotatedSix, equals(piece));
      // Immutability: original untouched
      expect(piece.cells[const Coord(1, 0)], equals(const FakeCell('arm')));
    });

    test('should_translate_relative_offsets_to_origin_when_translating', () {
      // Given
      final piece = PieceBuilder<FakeCell>()
          .cell(0, 0, const FakeCell('A'))
          .cell(1, -1, const FakeCell('B'))
          .build();

      // When
      final translated = piece.translate(const Coord(2, 1)).toList();

      // Then
      expect(
        translated,
        unorderedEquals(const [
          (Coord(2, 1), FakeCell('A')),
          (Coord(3, 0), FakeCell('B')),
        ]),
      );
    });

    test('should_produce_equal_copy_when_copy_is_called', () {
      // Given
      final piece = PieceBuilder<FakeCell>()
          .cell(0, 0, const FakeCell('A'))
          .build();

      // When
      final copy = piece.copy();

      // Then
      expect(copy, equals(piece));
      expect(identical(copy, piece), isFalse);
    });
  });

  group('Board and HexBoard', () {
    test('should_report_empty_state_correctly_when_board_has_no_cells', () {
      // Given
      final board = BoardBuilder.hex<FakeCell>(radius: 2).buildHex();

      // When / Then
      expect(board.occupiedCount, equals(0));
      expect(board.isFull, isFalse);
      expect(board.isEmpty(const Coord(0, 0)), isTrue);
      expect(board.isEmpty(const Coord(5, 5)), isFalse);
      expect(board.get(const Coord(0, 0)), isNull);
    });

    test('should_report_full_state_and_reject_placements_when_board_is_full', () {
      // Given
      final board = BoardBuilder.hex<FakeCell>(radius: 1)
          .filledWith((c) => FakeCell('${c.q},${c.r}'))
          .buildHex();
      final single = PieceBuilder<FakeCell>()
          .cell(0, 0, const FakeCell('X'))
          .build();

      // When / Then
      expect(board.isFull, isTrue);
      expect(board.occupiedCount, equals(7));
      for (final coord in board.shape.cells()) {
        expect(board.canPlace(single, coord), isFalse);
      }
    });

    test('should_preserve_original_board_immutability_when_updating_and_removing_cells', () {
      // Given
      final initial = BoardBuilder.hex<FakeCell>(radius: 2).buildHex();

      // When
      final HexBoard<FakeCell> withA = initial.withCell(
        const Coord(0, 0),
        const FakeCell('A'),
      );
      final HexBoard<FakeCell> withoutA = withA.without(const Coord(0, 0));

      // Then
      expect(initial.get(const Coord(0, 0)), isNull);
      expect(withA.get(const Coord(0, 0)), equals(const FakeCell('A')));
      expect(withoutA.get(const Coord(0, 0)), isNull);
      expect(withoutA, equals(initial));
    });

    test('should_throw_argument_error_when_cell_coordinate_is_out_of_bounds', () {
      // Given
      final board = BoardBuilder.hex<FakeCell>(radius: 1).buildHex();

      // When / Then
      expect(
        () => board.withCell(const Coord(2, 0), const FakeCell('A')),
        throwsArgumentError,
      );
      expect(
        () => board.without(const Coord(2, 0)),
        throwsArgumentError,
      );
      expect(
        () => HexBoard<FakeCell>.hexagon(
          radius: 1,
          cells: {const Coord(2, 0): const FakeCell('A')},
        ),
        throwsArgumentError,
      );
    });

    test('should_place_piece_when_it_fits_exactly_on_the_board_edge', () {
      // Given (radius 1 hex; (1, 0) and (0, 1) are both on the outer edge)
      final board = BoardBuilder.hex<FakeCell>(radius: 1).buildHex();
      final piece = PieceBuilder<FakeCell>()
          .cell(0, 0, const FakeCell('P1'))
          .cell(-1, 1, const FakeCell('P2'))
          .build();

      // When
      final canPlace = board.canPlace(piece, const Coord(1, 0));
      final HexBoard<FakeCell> placed = board.place(piece, const Coord(1, 0));

      // Then
      expect(canPlace, isTrue);
      expect(board.occupiedCount, equals(0));
      expect(placed.get(const Coord(1, 0)), equals(const FakeCell('P1')));
      expect(placed.get(const Coord(0, 1)), equals(const FakeCell('P2')));
    });

    test('should_reject_placement_when_piece_overflows_edge_or_overlaps_occupied_cell', () {
      // Given
      final board = BoardBuilder.hex<FakeCell>(radius: 1)
          .withCell(const Coord(0, 0), const FakeCell('existing'))
          .buildHex();
      final armPiece = PieceBuilder<FakeCell>()
          .cell(0, 0, const FakeCell('A'))
          .cell(1, 0, const FakeCell('B'))
          .build();

      // When / Then — overflows edge at (1, 0) -> (2, 0) is out of bounds
      expect(board.canPlace(armPiece, const Coord(1, 0)), isFalse);
      expect(() => board.place(armPiece, const Coord(1, 0)), throwsStateError);

      // When / Then — overlaps occupied (0, 0)
      expect(board.canPlace(armPiece, const Coord(-1, 0)), isFalse);
      expect(() => board.place(armPiece, const Coord(-1, 0)), throwsStateError);
    });

    test('should_filter_neighbors_to_in_bounds_and_delegate_lines_when_queried', () {
      // Given
      final board = BoardBuilder.hex<FakeCell>(radius: 1).buildHex();

      // When
      final centerNeighbors = board.neighbors(const Coord(0, 0)).toList();
      final cornerNeighbors = board.neighbors(const Coord(1, 0)).toList();
      final lines = board.lines().toList();

      // Then
      expect(centerNeighbors.length, equals(6));
      expect(cornerNeighbors.length, equals(3));
      expect(
        cornerNeighbors,
        unorderedEquals(const [Coord(0, 1), Coord(0, 0), Coord(1, -1)]),
      );
      expect(lines.length, equals(9));
    });

    test('should_preserve_hex_board_type_when_copied', () {
      // Given
      final board = BoardBuilder.hex<FakeCell>(radius: 2)
          .withCell(const Coord(0, 0), const FakeCell('A'))
          .buildHex();

      // When
      final HexBoard<FakeCell> copy = board.copy();

      // Then
      expect(copy, equals(board));
      expect(identical(copy, board), isFalse);
    });
  });
}

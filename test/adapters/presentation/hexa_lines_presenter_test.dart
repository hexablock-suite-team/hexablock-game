import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:test/test.dart';

import '../../_support/builders/board_builder.dart';
import '../../_support/builders/piece_builder.dart';

void main() {
  group('HexaLinesPresenter placement preview', () {
    const presenter = HexaLinesPresenter();

    test(
      'should_return_valid_placement_preview_when_piece_fits_on_empty_cells',
      () {
        // Given
        final board = BoardBuilder.hex<HexColor>(radius: 2).buildHex();
        final piece = PieceBuilder<HexColor>()
            .cell(0, 0, HexColor.cyan)
            .cell(1, 0, HexColor.cyan)
            .build();
        final state = LinesState(
          board: board,
          tray: <Piece<HexColor>?>[piece, null, null],
        );

        // When
        final preview = presenter.previewPlacement(state, 0, const Coord(0, 0));
        final boardView = presenter.present(state);

        // Then
        expect(preview.isValid, isTrue);
        expect(preview.cells, <Coord, HexColor>{
          const Coord(0, 0): HexColor.cyan,
          const Coord(1, 0): HexColor.cyan,
        });
        expect(
          preview.coords,
          unorderedEquals(const <Coord>[Coord(0, 0), Coord(1, 0)]),
        );
        expect(presenter.canPlace(state, 0, const Coord(0, 0)), isTrue);
        expect(
          presenter.previewCoords(state, 0, const Coord(0, 0)),
          unorderedEquals(const <Coord>[Coord(0, 0), Coord(1, 0)]),
        );
        expect(boardView.previewPlacement(0, const Coord(0, 0)), preview);
      },
    );

    test(
      'should_return_invalid_placement_preview_when_target_overlaps_occupied_cell',
      () {
        // Given
        final board = BoardBuilder.hex<HexColor>(
          radius: 2,
        ).withCell(const Coord(1, 0), HexColor.red).buildHex();
        final piece = PieceBuilder<HexColor>()
            .cell(0, 0, HexColor.green)
            .cell(1, 0, HexColor.green)
            .build();
        final state = LinesState(
          board: board,
          tray: <Piece<HexColor>?>[piece, null, null],
        );

        // When
        final preview = presenter.previewPlacement(state, 0, const Coord(0, 0));
        final boardView = presenter.present(state);

        // Then
        expect(preview.isValid, isFalse);
        expect(preview.cells, <Coord, HexColor>{
          const Coord(0, 0): HexColor.green,
          const Coord(1, 0): HexColor.green,
        });
        expect(presenter.canPlace(state, 0, const Coord(0, 0)), isFalse);
        expect(boardView.canPlace(0, const Coord(0, 0)), isFalse);
        expect(boardView.previewPlacement(0, const Coord(0, 0)), preview);
      },
    );

    test(
      'should_return_invalid_placement_preview_when_piece_overflows_board_bounds',
      () {
        // Given — Radius-2 board where (2, 0) is on the right edge and (3, 0) is out of bounds
        final board = BoardBuilder.hex<HexColor>(radius: 2).buildHex();
        final piece = PieceBuilder<HexColor>()
            .cell(0, 0, HexColor.blue)
            .cell(1, 0, HexColor.blue)
            .build();
        final state = LinesState(
          board: board,
          tray: <Piece<HexColor>?>[piece, null, null],
        );

        // When
        final preview = presenter.previewPlacement(state, 0, const Coord(2, 0));
        final boardView = presenter.present(state);

        // Then
        expect(preview.isValid, isFalse);
        expect(preview.cells, <Coord, HexColor>{
          const Coord(2, 0): HexColor.blue,
          const Coord(3, 0): HexColor.blue,
        });
        expect(presenter.canPlace(state, 0, const Coord(2, 0)), isFalse);
        expect(boardView.previewPlacement(0, const Coord(2, 0)), preview);
      },
    );

    test(
      'should_return_empty_invalid_preview_when_slot_is_empty_or_out_of_range',
      () {
        // Given
        final board = BoardBuilder.hex<HexColor>(radius: 2).buildHex();
        final piece = PieceBuilder<HexColor>()
            .cell(0, 0, HexColor.yellow)
            .build();
        final state = LinesState(
          board: board,
          tray: <Piece<HexColor>?>[piece, null, null],
        );
        final boardView = presenter.present(state);

        // When
        final emptySlotPreview = presenter.previewPlacement(
          state,
          1,
          const Coord(0, 0),
        );
        final negativeSlotPreview = presenter.previewPlacement(
          state,
          -1,
          const Coord(0, 0),
        );
        final overflowSlotPreview = presenter.previewPlacement(
          state,
          3,
          const Coord(0, 0),
        );

        // Then
        for (final preview in <HexaLinesPlacementPreview>[
          emptySlotPreview,
          negativeSlotPreview,
          overflowSlotPreview,
        ]) {
          expect(preview.isValid, isFalse);
          expect(preview.isEmpty, isTrue);
          expect(preview.cells, isEmpty);
          expect(preview.coords, isEmpty);
        }
        expect(presenter.canPlace(state, 1, const Coord(0, 0)), isFalse);
        expect(presenter.previewCoords(state, 1, const Coord(0, 0)), isEmpty);
        expect(boardView.previewPlacement(1, const Coord(0, 0)).isEmpty, isTrue);
        expect(
          boardView.previewPlacement(-1, const Coord(0, 0)).isEmpty,
          isTrue,
        );
      },
    );

    test(
      'should_populate_last_cleared_coords_from_line_cleared_events_when_presenting_state',
      () {
        // Given
        final board = BoardBuilder.hex<HexColor>(radius: 2).buildHex();
        final state = LinesState(
          board: board,
          tray: const <Piece<HexColor>?>[null, null, null],
          streak: 1,
        );
        final qLine = Line(
          axis: LineAxis.q,
          index: 0,
          coords: const <Coord>[Coord(0, -1), Coord(0, 0), Coord(0, 1)],
        );
        final rLine = Line(
          axis: LineAxis.r,
          index: 0,
          coords: const <Coord>[Coord(-1, 0), Coord(0, 0), Coord(1, 0)],
        );

        // When
        final withCleared = presenter.present(
          state,
          lastEvents: <IDomainEvent>[
            const PiecePlaced(slotIndex: 0, origin: Coord(0, 0), cellCount: 1),
            LineCleared(qLine),
            LineCleared(rLine),
          ],
        );
        final withoutCleared = presenter.present(state);

        // Then
        expect(
          withCleared.lastClearedCoords,
          <Coord>{
            const Coord(0, -1),
            const Coord(0, 0),
            const Coord(0, 1),
            const Coord(-1, 0),
            const Coord(1, 0),
          },
        );
        expect(withoutCleared.lastClearedCoords, isEmpty);
        expect(withCleared == withoutCleared, isFalse);
      },
    );
  });
}

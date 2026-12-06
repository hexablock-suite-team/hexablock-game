import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:test/test.dart';

import '../../_support/mothers/hexa_lines_mother.dart';

void main() {
  group('HexaLinesPresenter placement preview', () {
    const presenter = HexaLinesPresenter();

    test(
      'should_return_valid_placement_preview_when_piece_fits_on_empty_cells',
      () {
        // Given
        final state = HexaLinesMother.state(
          boardRadius: 2,
          tray: <Piece<HexColor>?>[
            HexaLinesMother.horizontalBar2(HexColor.cyan),
            null,
            null,
          ],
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
        final state = HexaLinesMother.state(
          boardRadius: 2,
          cells: <Coord, HexColor>{const Coord(1, 0): HexColor.red},
          tray: <Piece<HexColor>?>[
            HexaLinesMother.horizontalBar2(HexColor.green),
            null,
            null,
          ],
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
        final state = HexaLinesMother.state(
          boardRadius: 2,
          tray: <Piece<HexColor>?>[
            HexaLinesMother.horizontalBar2(HexColor.blue),
            null,
            null,
          ],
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
        final state = HexaLinesMother.state(
          boardRadius: 2,
          tray: <Piece<HexColor>?>[
            HexaLinesMother.monomino(HexColor.yellow),
            null,
            null,
          ],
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
        final state = HexaLinesMother.state(
          boardRadius: 2,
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

    test(
      'should_report_resolution_feedback_only_when_events_include_line_cleared',
      () {
        // Given
        final line = Line(
          axis: LineAxis.q,
          index: 0,
          coords: const <Coord>[Coord(0, -1), Coord(0, 0), Coord(0, 1)],
        );

        // When / Then
        expect(
          presenter.hasResolutionFeedback(const <IDomainEvent>[
            PiecePlaced(slotIndex: 0, origin: Coord(0, 0), cellCount: 1),
          ]),
          isFalse,
        );
        expect(
          presenter.hasResolutionFeedback(<IDomainEvent>[
            const PiecePlaced(slotIndex: 0, origin: Coord(0, 0), cellCount: 1),
            LineCleared(line),
          ]),
          isTrue,
        );
      },
    );

    test(
      'should_validate_piece_placement_using_domain_board_rules_when_checking_can_place',
      () {
        // Given
        final linesState = HexaLinesMother.state(
          boardRadius: 4,
          cells: <Coord, HexColor>{const Coord(0, 0): HexColor.blue},
          tray: <Piece<HexColor>?>[
            HexaLinesMother.monomino(HexColor.cyan),
            null,
            HexaLinesMother.horizontalBar2(HexColor.red),
          ],
          streak: 2,
        );

        // When
        final view = presenter.present(linesState);

        // Then
        expect(view.boardRadius, 4);
        expect(view.streak, 2);
        expect(view.occupiedCells, <Coord, HexColor>{
          const Coord(0, 0): HexColor.blue,
        });
        // Valid empty cell
        expect(presenter.canPlace(linesState, 0, const Coord(1, 0)), isTrue);
        expect(view.canPlace(0, const Coord(1, 0)), isTrue);
        // Overlapping occupied cell
        expect(presenter.canPlace(linesState, 0, const Coord(0, 0)), isFalse);
        expect(view.canPlace(0, const Coord(0, 0)), isFalse);
        // Empty tray slot & out-of-range slot index
        expect(presenter.canPlace(linesState, 1, const Coord(1, 0)), isFalse);
        expect(view.canPlace(1, const Coord(1, 0)), isFalse);
        expect(view.canPlace(-1, const Coord(1, 0)), isFalse);
        expect(view.canPlace(3, const Coord(1, 0)), isFalse);
        // Overflowing right edge of radius-4 board (q=4, r=0 plus offset (1,0) -> (5,0) out of bounds)
        expect(presenter.canPlace(linesState, 2, const Coord(4, 0)), isFalse);
        expect(view.canPlace(2, const Coord(4, 0)), isFalse);
        // Exact edge fit (q=3, r=0 plus offset (1,0) -> (4,0) inside bounds)
        expect(presenter.canPlace(linesState, 2, const Coord(3, 0)), isTrue);
        expect(view.canPlace(2, const Coord(3, 0)), isTrue);
      },
    );
  });
}

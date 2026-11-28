import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/infrastructure/ui/game/hexa_lines_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_geometry.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_progress_repository.dart';
import '../_support/robots/game_robot.dart';

final Piece<HexColor> _singleCellPiece = Piece<HexColor>(<Coord, HexColor>{
  const Coord(0, 0): HexColor.cyan,
});

final Piece<HexColor> _twoCellBarPiece = Piece<HexColor>(<Coord, HexColor>{
  const Coord(0, 0): HexColor.blue,
  const Coord(1, 0): HexColor.blue,
});

VariantUiRegistry _catalogUiRegistry(
  List<Piece<HexColor>> catalog, {
  int boardRadius = 4,
}) {
  final factory = HexaLinesFactory(boardRadius: boardRadius, catalog: catalog);
  return VariantUiRegistry()..register(HexaLinesUiAdapter(factory: factory));
}

extension _HexaLinesDragRobot on GameRobot {
  Finder get draggedPieceOverlay =>
      find.byKey(const Key('dragged_piece_overlay'));

  Offset boardCellGlobalCenter(Coord coord) {
    final board = readHexBoard();
    final rect = tester.getRect(hexBoard);
    final geometry = HexGeometry.fitRadius(
      radius: board.radius,
      viewportSize: rect.size,
      padding: board.padding,
    );
    return rect.topLeft + geometry.axialToPixel(coord);
  }

  Offset pointerPositionForBoardCell(Coord coord) =>
      boardCellGlobalCenter(coord) - HexaLinesUiAdapter.dragTouchOffset;

  /// Starts a drag gesture from tray [slotIndex] and moves the pointer so the
  /// upward-offset piece anchor hovers over axial [targetCoord].
  Future<TestGesture> startDragToBoardCell(
    int slotIndex,
    Coord targetCoord,
  ) async {
    final start = tester.getCenter(traySlot(slotIndex));
    final gesture = await tester.startGesture(start);
    await tester.pump();
    await gesture.moveTo(pointerPositionForBoardCell(targetCoord));
    await tester.pump();
    return gesture;
  }

  /// Drags tray [slotIndex] onto axial [targetCoord] and releases the pointer.
  Future<void> dragPieceToBoardCell(int slotIndex, Coord targetCoord) async {
    final gesture = await startDragToBoardCell(slotIndex, targetCoord);
    await gesture.up();
    await tester.pump();
  }
}

void main() {
  group('HexaLines drag-and-drop placement', () {
    testWidgets(
      'should_render_upward_offset_piece_and_valid_ghost_preview_when_dragging_occupied_slot_over_board',
      (tester) async {
        // Given
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _catalogUiRegistry(<Piece<HexColor>>[_singleCellPiece]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        const targetCoord = Coord(0, 0);
        final targetCellGlobal = robot.boardCellGlobalCenter(targetCoord);
        final pointerGlobal = robot.pointerPositionForBoardCell(targetCoord);

        // When — Drag tray slot 0 so its upward-offset anchor hovers over (0, 0)
        final gesture = await robot.startDragToBoardCell(0, targetCoord);

        // Then — Floating piece renders strictly above the pointer by the upward offset
        expect(robot.draggedPieceOverlay, findsOneWidget);
        final overlayCenter = tester.getCenter(robot.draggedPieceOverlay);
        expect(overlayCenter.dx, closeTo(targetCellGlobal.dx, 1.5));
        expect(overlayCenter.dy, lessThan(pointerGlobal.dy));
        expect(
          pointerGlobal.dy - overlayCenter.dy,
          closeTo(-HexaLinesUiAdapter.dragTouchOffset.dy, 1.5),
        );

        // And — Live valid translucent ghost preview snaps onto (0, 0)
        final board = robot.readHexBoard();
        expect(board.previewIsValid, isTrue);
        expect(board.previewCellColors.keys, <Coord>[targetCoord]);
        expect(board.previewCellColors[targetCoord]!.a, lessThan(1.0));

        // Clean up active pointer gesture and settle snap-back animation
        await gesture.cancel();
        await tester.pumpAndSettle();
        expect(robot.draggedPieceOverlay, findsNothing);
      },
    );

    testWidgets(
      'should_render_invalid_ghost_preview_when_dragging_over_occupied_cell_or_overhanging_edge',
      (tester) async {
        // Given — Radius-2 board with a 2-cell horizontal bar already at (0, 0) & (1, 0)
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _catalogUiRegistry(
            <Piece<HexColor>>[_twoCellBarPiece],
            boardRadius: 2,
          ),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await robot.dragPieceToBoardCell(0, const Coord(0, 0));
        expect(
          robot.readHexBoard().cellColors.keys,
          unorderedEquals(const <Coord>[Coord(0, 0), Coord(1, 0)]),
        );

        // When — Drag slot 1 over occupied (0, 0)
        final gesture = await robot.startDragToBoardCell(1, const Coord(0, 0));

        // Then — Invalid ghost preview shown over both overlapping cells
        var board = robot.readHexBoard();
        expect(board.previewIsValid, isFalse);
        expect(
          board.previewCellColors.keys,
          unorderedEquals(const <Coord>[Coord(0, 0), Coord(1, 0)]),
        );
        expect(board.previewCellColors[const Coord(0, 0)]!.a, lessThan(1.0));

        // When — Move drag to right edge (2, 0) so (3, 0) overflows out-of-bounds
        await gesture.moveTo(
          robot.pointerPositionForBoardCell(const Coord(2, 0)),
        );
        await tester.pump();

        // Then — Invalid ghost preview shown on the on-board cell (2, 0) only
        board = robot.readHexBoard();
        expect(board.previewIsValid, isFalse);
        expect(board.previewCellColors.keys, const <Coord>[Coord(2, 0)]);

        // When — Move drag to empty valid cells (-1, 1) and (0, 1)
        await gesture.moveTo(
          robot.pointerPositionForBoardCell(const Coord(-1, 1)),
        );
        await tester.pump();

        // Then — Ghost preview switches to valid across both target cells
        board = robot.readHexBoard();
        expect(board.previewIsValid, isTrue);
        expect(
          board.previewCellColors.keys,
          unorderedEquals(const <Coord>[Coord(-1, 1), Coord(0, 1)]),
        );

        await gesture.cancel();
        await tester.pumpAndSettle();
        expect(robot.draggedPieceOverlay, findsNothing);
      },
    );

    testWidgets(
      'should_place_piece_update_score_and_trigger_line_clear_highlight_when_valid_drag_released',
      (tester) async {
        // Given — Radius-2 board with single-cell pieces
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _catalogUiRegistry(
            <Piece<HexColor>>[_singleCellPiece],
            boardRadius: 2,
          ),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // When — Drag first two pieces onto line q=2: (2, -2) and (2, -1)
        await robot.dragPieceToBoardCell(0, const Coord(2, -2));
        await robot.dragPieceToBoardCell(1, const Coord(2, -1));

        // Then — Both placed, tray slots 0 & 1 emptied, score is 2, no overlay left
        expect(robot.draggedPieceOverlay, findsNothing);
        expect(robot.readHexBoard().previewCellColors, isEmpty);
        expect(robot.readHexBoard().previewIsValid, isNull);
        expect(robot.trayPiecePreview(0), findsNothing);
        expect(robot.trayPiecePreview(1), findsNothing);
        expect(robot.trayPiecePreview(2), findsOneWidget);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('2')),
          findsOneWidget,
        );

        // When — Drag slot 2 onto (2, 0) to complete line q=2 and empty the tray
        await robot.dragPieceToBoardCell(2, const Coord(2, 0));

        // Then — Line cleared, highlight active, score updated (2 + 1 + 10 = 13), tray refilled
        expect(robot.draggedPieceOverlay, findsNothing);
        expect(robot.readHexBoard().previewCellColors, isEmpty);
        expect(
          robot.readHexBoard().highlightedCoords,
          <Coord>{
            const Coord(2, -2),
            const Coord(2, -1),
            const Coord(2, 0),
          },
        );
        expect(robot.readHexBoard().cellColors, isEmpty);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('13')),
          findsOneWidget,
        );
        expect(robot.trayPiecePreview(0), findsOneWidget);
        expect(robot.trayPiecePreview(1), findsOneWidget);
        expect(robot.trayPiecePreview(2), findsOneWidget);

        // Flush pending highlight timer cleanly
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump();
        expect(robot.readHexBoard().highlightedCoords, isEmpty);
      },
    );

    testWidgets(
      'should_snap_back_and_show_rejection_without_mutating_state_when_invalid_occupied_drag_released',
      (tester) async {
        // Given — Board with (0, 0) already occupied
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _catalogUiRegistry(<Piece<HexColor>>[_singleCellPiece]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await robot.dragPieceToBoardCell(0, const Coord(0, 0));

        // When — Drag slot 1 onto occupied cell (0, 0) and release
        final slotCenter = tester.getCenter(robot.traySlot(1));
        await robot.dragPieceToBoardCell(1, const Coord(0, 0));

        // Then — Piece animates smoothly back toward tray slot 1 before settling
        expect(robot.draggedPieceOverlay, findsOneWidget);
        final startDist =
            (tester.getCenter(robot.draggedPieceOverlay) - slotCenter).distance;
        await tester.pump(const Duration(milliseconds: 90));
        expect(robot.draggedPieceOverlay, findsOneWidget);
        final midDist =
            (tester.getCenter(robot.draggedPieceOverlay) - slotCenter).distance;
        expect(midDist, lessThan(startDist));

        await tester.pumpAndSettle();

        // And — Overlay clears, rejection banner shown, state unchanged (UC-004 A1)
        expect(robot.draggedPieceOverlay, findsNothing);
        expect(robot.readHexBoard().previewCellColors, isEmpty);
        expect(robot.readHexBoard().previewIsValid, isNull);
        expect(robot.rejectionBanner, findsOneWidget);
        expect(find.text('That piece cannot be placed there.'), findsOneWidget);
        expect(robot.trayPiecePreview(1), findsOneWidget);
        expect(robot.readHexBoard().cellColors.length, 1);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('1')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_snap_back_and_show_spanish_rejection_when_overhanging_edge_drag_released',
      (tester) async {
        // Given — Radius-2 board with 2-cell piece in Spanish locale
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _catalogUiRegistry(
            <Piece<HexColor>>[_twoCellBarPiece],
            boardRadius: 2,
          ),
          locale: const Locale('es'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // When — Drag slot 0 onto right edge (2, 0) where second cell overflows (3, 0)
        await robot.dragPieceToBoardCell(0, const Coord(2, 0));
        await tester.pumpAndSettle();

        // Then — Spanish rejection banner shown, board remains empty, piece stays in slot 0
        expect(robot.draggedPieceOverlay, findsNothing);
        expect(robot.readHexBoard().previewCellColors, isEmpty);
        expect(robot.rejectionBanner, findsOneWidget);
        expect(find.text('Esa pieza no se puede colocar ahí.'), findsOneWidget);
        expect(robot.trayPiecePreview(0), findsOneWidget);
        expect(robot.readHexBoard().cellColors, isEmpty);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('0')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_snap_back_without_rejection_or_mutation_when_drag_released_outside_board',
      (tester) async {
        // Given
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _catalogUiRegistry(<Piece<HexColor>>[_singleCellPiece]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        final slotCenter = tester.getCenter(robot.traySlot(0));

        // When — Drag slot 0 over the board, then move far outside the board and release
        final gesture = await robot.startDragToBoardCell(0, const Coord(0, 0));
        expect(robot.readHexBoard().previewCellColors, isNotEmpty);

        await gesture.moveTo(const Offset(4.0, 4.0));
        await tester.pump();
        expect(robot.readHexBoard().previewCellColors, isEmpty);
        expect(robot.readHexBoard().previewIsValid, isNull);

        await gesture.up();
        await tester.pump();

        // Then — Smooth snap-back animates back toward slot 0 and settles cleanly
        expect(robot.draggedPieceOverlay, findsOneWidget);
        final startDist =
            (tester.getCenter(robot.draggedPieceOverlay) - slotCenter).distance;
        await tester.pump(const Duration(milliseconds: 90));
        expect(robot.draggedPieceOverlay, findsOneWidget);
        final midDist =
            (tester.getCenter(robot.draggedPieceOverlay) - slotCenter).distance;
        expect(midDist, lessThan(startDist));

        await tester.pumpAndSettle();

        expect(robot.draggedPieceOverlay, findsNothing);
        expect(robot.rejectionBanner, findsNothing);
        expect(robot.trayPiecePreview(0), findsOneWidget);
        expect(robot.readHexBoard().cellColors, isEmpty);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('0')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_cancel_snap_back_animation_and_start_new_drag_cleanly_when_dragged_mid_flight',
      (tester) async {
        // Given
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _catalogUiRegistry(<Piece<HexColor>>[_singleCellPiece]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // Start a drag of slot 0 outside the board and release so snap-back begins
        final firstGesture = await robot.startDragToBoardCell(
          0,
          const Coord(0, 0),
        );
        await firstGesture.moveTo(const Offset(4.0, 4.0));
        await tester.pump();
        await firstGesture.up();
        await tester.pump(const Duration(milliseconds: 60));
        expect(robot.draggedPieceOverlay, findsOneWidget);

        // When — Immediately drag slot 1 onto valid board cell (0, 0) while slot 0 is mid-snap-back
        await robot.dragPieceToBoardCell(1, const Coord(0, 0));

        // Then — Previous snap-back cancelled cleanly and slot 1 placed with no lingering overlay
        expect(robot.draggedPieceOverlay, findsNothing);
        expect(
          robot.readHexBoard().cellColors.containsKey(const Coord(0, 0)),
          isTrue,
        );
        expect(robot.trayPiecePreview(0), findsOneWidget);
        expect(robot.trayPiecePreview(1), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'should_suppress_drag_gestures_during_line_clear_resolution_window_when_is_resolving_active',
      (tester) async {
        // Given — Radius-2 board poised to clear line q=2 on the 3rd drag
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _catalogUiRegistry(
            <Piece<HexColor>>[_singleCellPiece],
            boardRadius: 2,
          ),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await robot.dragPieceToBoardCell(0, const Coord(2, -2));
        await robot.dragPieceToBoardCell(1, const Coord(2, -1));
        await robot.dragPieceToBoardCell(2, const Coord(2, 0));
        expect(robot.readHexBoard().highlightedCoords, isNotEmpty);

        // When — Inside the ~280ms resolution lock window, try dragging slot 0 to (0, 0)
        await tester.pump(const Duration(milliseconds: 100));
        final lockedGesture = await robot.startDragToBoardCell(
          0,
          const Coord(0, 0),
        );

        // Then — Drag overlay and ghost preview are suppressed while isResolving is true (UC-004 A2)
        expect(robot.draggedPieceOverlay, findsNothing);
        expect(robot.readHexBoard().previewCellColors, isEmpty);

        await lockedGesture.up();
        await tester.pump();
        expect(
          robot.readHexBoard().cellColors.containsKey(const Coord(0, 0)),
          isFalse,
        );
        expect(robot.trayPiecePreview(0), findsOneWidget);

        // When — Advance past highlight window and drag slot 0 onto (0, 0)
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump();
        expect(robot.readHexBoard().highlightedCoords, isEmpty);

        await robot.dragPieceToBoardCell(0, const Coord(0, 0));

        // Then — Drag placement succeeds once input unlocks
        expect(
          robot.readHexBoard().cellColors.containsKey(const Coord(0, 0)),
          isTrue,
        );
        expect(robot.trayPiecePreview(0), findsNothing);
      },
    );

    testWidgets(
      'should_support_tap_to_select_and_tap_to_place_alongside_drag_and_drop_when_mixed_inputs_used',
      (tester) async {
        // Given
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _catalogUiRegistry(<Piece<HexColor>>[_singleCellPiece]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // When — Mix drag-and-drop (slot 0), tap-to-place (slot 1), and drag-and-drop (slot 2)
        await robot.dragPieceToBoardCell(0, const Coord(0, 0));
        await robot.placePieceByTap(1, const Coord(1, 0));
        await robot.dragPieceToBoardCell(2, const Coord(-1, 1));

        // Then — All 3 cells placed, score is 3, and tray refills together
        expect(
          robot.readHexBoard().cellColors.keys,
          unorderedEquals(const <Coord>[
            Coord(0, 0),
            Coord(1, 0),
            Coord(-1, 1),
          ]),
        );
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('3')),
          findsOneWidget,
        );
        expect(robot.trayPiecePreview(0), findsOneWidget);
        expect(robot.trayPiecePreview(1), findsOneWidget);
        expect(robot.trayPiecePreview(2), findsOneWidget);
      },
    );
  });
}

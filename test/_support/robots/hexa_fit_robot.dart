import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/game/hexa_fit_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_board.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_geometry.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_piece_preview.dart';
import 'package:material_ui/material_ui.dart';

import 'home_robot.dart';

/// Thin Widget Robot for playing a Hexa Fit **Level** on the shared game
/// screen (`ADR-0004`). Pieces are addressed by `PieceId` value.
final class HexaFitRobot {
  final WidgetTester tester;
  final HomeRobot home;

  HexaFitRobot(this.tester) : home = HomeRobot(tester);

  Finder get board => find.byType(HexBoardWidget);

  Finder poolPiece(int pieceId) =>
      find.byKey(Key('hexa_fit_pool_piece_$pieceId'));

  Finder get rotateClockwiseButton =>
      find.byKey(const Key('hexa_fit_rotate_cw_button'));

  Finder get rotateCounterClockwiseButton =>
      find.byKey(const Key('hexa_fit_rotate_ccw_button'));

  Finder get rejectionBanner => find.byKey(const Key('game_rejection_banner'));

  Finder get resultOverlay => find.byKey(const Key('game_over_overlay'));

  Finder get resultTitle => find.byKey(const Key('game_over_title'));

  Finder get resultHomeButton => find.byKey(const Key('game_over_home_button'));

  /// Offsets of pool piece [pieceId] in its current orientation.
  Set<Coord> poolPieceOffsets(int pieceId) => tester
      .widget<HexPiecePreview>(
        find.descendant(
          of: poolPiece(pieceId),
          matching: find.byType(HexPiecePreview),
        ),
      )
      .cells
      .keys
      .toSet();

  /// Fill color painted on board cell [coord].
  Color? boardCellColor(Coord coord) =>
      tester.widget<HexBoardWidget>(board).cellColors[coord];

  Offset _boardCellCenter(Coord coord) {
    final widget = tester.widget<HexBoardWidget>(board);
    final rect = tester.getRect(board);
    final geometry = HexGeometry.fitRadius(
      radius: widget.radius,
      viewportSize: rect.size,
      padding: widget.padding,
    );
    return rect.topLeft + geometry.axialToPixel(coord);
  }

  Future<void> openLevel(String levelId) async {
    await home.tapVariant('hexa_fit');
    await home.tapLevel(levelId);
  }

  Future<void> tapPoolPiece(int pieceId) async {
    await tester.tap(poolPiece(pieceId));
    await tester.pumpAndSettle();
  }

  Future<void> tapRotateCounterClockwise() async {
    await tester.tap(rotateCounterClockwiseButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapBoardCell(Coord coord) async {
    await tester.tapAt(_boardCellCenter(coord));
    await tester.pumpAndSettle();
  }

  /// Drags pool piece [pieceId] so its `(0,0)` anchor hovers over [target],
  /// returning the in-flight gesture so the drag preview can be inspected.
  Future<TestGesture> startDrag(int pieceId, Coord target) async {
    final gesture = await tester.startGesture(
      tester.getCenter(poolPiece(pieceId)),
    );
    await tester.pump();
    await gesture.moveTo(
      _boardCellCenter(target) - HexaFitUiAdapter.dragTouchOffset,
    );
    await tester.pump();
    return gesture;
  }

  /// Drags pool piece [pieceId] onto [target] and drops it.
  Future<void> dragToBoard(int pieceId, Coord target) async {
    final gesture = await startDrag(pieceId, target);
    await gesture.up();
    await tester.pumpAndSettle();
  }
}

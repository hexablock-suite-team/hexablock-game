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

  Finder get hudLevel => find.byKey(const Key('game_hud_level_value'));

  Finder get hudTime => find.byKey(const Key('game_hud_time_value'));

  Finder get hudMoves => find.byKey(const Key('game_hud_moves_value'));

  /// Filled star icons of the victory screen (one per star earned).
  Finder get resultFilledStars => find.descendant(
    of: find.byKey(const Key('level_result_stars')),
    matching: find.byIcon(Icons.star_rounded),
  );

  Finder get resultTime => find.byKey(const Key('level_result_time_value'));

  Finder get resultMoves => find.byKey(const Key('level_result_moves_value'));

  Finder get resultNewRecordBadge =>
      find.byKey(const Key('level_result_new_record_badge'));

  Finder get resultAllLevelsCompleted =>
      find.byKey(const Key('level_result_all_completed'));

  Finder get nextLevelButton => find.byKey(const Key('level_next_button'));

  Finder get retryButton => find.byKey(const Key('level_retry_button'));

  Finder get levelsButton => find.byKey(const Key('level_levels_button'));

  /// Text shown by a HUD or result value [finder].
  String textOf(Finder finder) => tester.widget<Text>(finder).data!;

  /// Color of the text shown by a HUD or result value [finder].
  Color? colorOf(Finder finder) => tester.widget<Text>(finder).style?.color;

  /// Covers the fixture **Shape** exactly: domino #0 at (0,0), monomino #1 at
  /// (0,1).
  Future<void> solveFixtureLevel() async {
    await dragToBoard(0, const Coord(0, 0));
    await dragToBoard(1, const Coord(0, 1));
  }

  /// Scrolls [finder] into view (the result overlay scrolls on small
  /// screens) and taps it.
  Future<void> tapAndSettle(Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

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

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

  Finder get piecePool => find.byKey(const Key('hexa_fit_piece_pool'));

  Finder get piecePoolScroll =>
      find.byKey(const Key('hexa_fit_piece_pool_scroll'));

  Finder poolPiece(int pieceId) =>
      find.byKey(Key('hexa_fit_pool_piece_$pieceId'));

  Finder get rotateClockwiseButton =>
      find.byKey(const Key('hexa_fit_rotate_cw_button'));

  Finder get rotateCounterClockwiseButton =>
      find.byKey(const Key('hexa_fit_rotate_ccw_button'));

  /// Whether a Material button found by [finder] is currently enabled.
  bool isButtonEnabled(Finder finder) =>
      tester.widget<ButtonStyleButton>(finder).onPressed != null;

  Future<void> tapRotateClockwise() async {
    await tester.tap(rotateClockwiseButton);
    await tester.pumpAndSettle();
  }

  Finder get rejectionBanner => find.byKey(const Key('game_rejection_banner'));

  Finder get resultOverlay => find.byKey(const Key('game_over_overlay'));

  Finder get resultTitle => find.byKey(const Key('game_over_title'));

  Finder get hudLevel => find.byKey(const Key('game_appbar_level_subtitle'));

  Finder get hudTime => find.byKey(const Key('game_hud_time_value'));

  Finder get hudMoves => find.byKey(const Key('game_hud_moves_value'));

  Finder get hudStars => find.byKey(const Key('game_hud_stars'));

  Finder get hudFilledStars => find.descendant(
    of: hudStars,
    matching: find.byIcon(Icons.star_rounded),
  );

  Finder get hudOutlinedStars => find.descendant(
    of: hudStars,
    matching: find.byIcon(Icons.star_border_rounded),
  );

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

  /// Text shown by a HUD or result value [finder] (supports both plain and
  /// rich [Text] widgets).
  String textOf(Finder finder) {
    final widget = tester.widget<Text>(finder);
    return widget.data ?? widget.textSpan!.toPlainText();
  }

  /// Primary color of the text shown by a HUD or result value [finder].
  Color? colorOf(Finder finder) {
    final widget = tester.widget<Text>(finder);
    final span = widget.textSpan;
    if (span is TextSpan) {
      final firstChild = span.children?.firstOrNull;
      return widget.style?.color ??
          span.style?.color ??
          (firstChild is TextSpan ? firstChild.style?.color : null);
    }
    return widget.style?.color;
  }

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

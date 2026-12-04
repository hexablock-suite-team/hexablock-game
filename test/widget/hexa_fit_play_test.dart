import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/game/game_screen.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_board.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_clock.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fixtures/fit_level_document.dart';
import '../_support/robots/hexa_fit_robot.dart';

// Fixture level: Shape (0,0) (1,0) (0,1); pool #0 domino (0,0)-(1,0),
// #1 monomino. Solution: #0 at (0,0), #1 at (0,1).
final _east = {const Coord(0, 0), const Coord(1, 0)};
final _southEast = {const Coord(0, 0), const Coord(0, 1)};

Future<HexaFitRobot> _openFirstLevel(
  WidgetTester tester, {
  FakeProgressRepository? progress,
  Locale locale = const Locale('en'),
  ThemeMode? themeMode,
  String? levelDocument,
}) async {
  final robot = HexaFitRobot(tester);
  await robot.home.pumpApp(
    progressRepository: progress ?? FakeProgressRepository(),
    levelDocument: levelDocument ?? numberedFitLevelDocument(2),
    clock: FakeClock(),
    locale: locale,
    themeMode: themeMode,
  );
  await robot.openLevel('fit_1');
  return robot;
}

/// Level with 7 monominoes covering a radius-1 hexagon (7 cells), overflowing
/// a narrow portrait piece pool so horizontal carousel scrolling activates.
String _sevenPieceFitLevelDocument() => fitLevelDocument([
  {
    'levelId': 'fit_1',
    'order': 1,
    'shape': const [
      [0, 0],
      [1, 0],
      [1, -1],
      [0, -1],
      [-1, 0],
      [-1, 1],
      [0, 1],
    ],
    'pieces': [
      for (var i = 0; i < 7; i++)
        const [
          [0, 0],
        ],
    ],
    'par': const {'moves': 7, 'seconds': 60},
    'solution': const <Object?>[],
  },
]);

void main() {
  group('Hexa Fit play', () {
    testWidgets(
      'should_show_redo_button_and_replay_rotation_when_redo_is_tapped_after_undo',
      (tester) async {
        // Given — a selected and rotated pool piece, then undone
        final robot = await _openFirstLevel(tester);
        final undo = find.byKey(const Key('game_undo_button'));
        final redo = find.byKey(const Key('game_redo_button'));
        expect(redo, findsOneWidget);
        expect(tester.widget<IconButton>(redo).onPressed, isNull);
        await robot.tapPoolPiece(0); // select only
        await robot.tapPoolPiece(0); // second tap rotates 60° CW
        await robot.tapAndSettle(undo);
        expect(robot.poolPieceOffsets(0), _east);
        // Undo back to 0 moves keeps the currently selected piece active for Rotate buttons
        expect(robot.isButtonEnabled(robot.rotateClockwiseButton), isTrue);

        // When
        await robot.tapAndSettle(redo);

        // Then
        expect(robot.poolPieceOffsets(0), _southEast);
        expect(tester.widget<IconButton>(redo).onPressed, isNull);
      },
    );

    testWidgets(
      'should_select_on_first_tap_rotate_on_second_tap_and_enable_rotate_buttons_when_interacting_with_pool',
      (tester) async {
        // Given — level starts with no piece selected and disabled always-visible Rotate buttons
        final robot = await _openFirstLevel(tester);
        expect(robot.rotateCounterClockwiseButton, findsOneWidget);
        expect(robot.rotateClockwiseButton, findsOneWidget);
        expect(find.text('Rotate left'), findsOneWidget);
        expect(find.text('Rotate right'), findsOneWidget);
        expect(robot.isButtonEnabled(robot.rotateCounterClockwiseButton), isFalse);
        expect(robot.isButtonEnabled(robot.rotateClockwiseButton), isFalse);
        expect(robot.textOf(robot.hudMoves), '0 / 3');

        // When — First tap on unselected piece #0 selects it without rotating or spending a move
        await robot.tapPoolPiece(0);

        // Then
        expect(robot.poolPieceOffsets(0), _east);
        expect(robot.textOf(robot.hudMoves), '0 / 3');
        expect(robot.isButtonEnabled(robot.rotateCounterClockwiseButton), isTrue);
        expect(robot.isButtonEnabled(robot.rotateClockwiseButton), isTrue);

        // When — Second tap on already-selected piece #0 rotates 60° CW
        await robot.tapPoolPiece(0);

        // Then
        expect(robot.poolPieceOffsets(0), _southEast);
        expect(robot.textOf(robot.hudMoves), '1 / 3');

        // When — Tap Rotate left button to rotate 60° CCW back to east
        await robot.tapRotateCounterClockwise();

        // Then
        expect(robot.poolPieceOffsets(0), _east);
        expect(robot.textOf(robot.hudMoves), '2 / 3');

        // When — Tap Rotate right button to rotate 60° CW again
        await robot.tapRotateClockwise();

        // Then
        expect(robot.poolPieceOffsets(0), _southEast);
        expect(robot.textOf(robot.hudMoves), '3 / 3');

        // When — Place selected piece #0 on the board
        await robot.dragToBoard(0, const Coord(0, 0));

        // Then — Selection clears and Rotate buttons become disabled again
        expect(robot.isButtonEnabled(robot.rotateCounterClockwiseButton), isFalse);
        expect(robot.isButtonEnabled(robot.rotateClockwiseButton), isFalse);
      },
    );

    for (final mode in const <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
      testWidgets(
        mode == ThemeMode.light
            ? 'should_render_high_contrast_shape_fill_and_softened_outlines_when_in_light_theme'
            : 'should_render_high_contrast_shape_fill_and_softened_outlines_when_in_dark_theme',
        (tester) async {
          // Given / When
          final robot = await _openFirstLevel(tester, themeMode: mode);
          final board = tester.widget<HexBoardWidget>(robot.board);
          final tokens = HexaUiTokens.of(tester.element(robot.board));
          final colors = Theme.of(tester.element(robot.board)).colorScheme;

          // Then — Playable Shape cells use high-contrast fitShapeEmptyFill,
          // outer non-Shape cells blend into surface with softened muted outlines
          expect(board.emptyCellFillOverride, tokens.fitShapeEmptyFill);
          expect(board.mutedOutlineColor, tokens.mutedHexOutline);
          expect(board.mutedOutlineCoords.contains(const Coord(0, 0)), isFalse);
          expect(board.mutedOutlineCoords.contains(const Coord(1, 0)), isFalse);
          expect(board.mutedOutlineCoords.contains(const Coord(0, 1)), isFalse);
          expect(board.mutedOutlineCoords.contains(const Coord(-1, 0)), isTrue);
          expect(board.cellColors[const Coord(-1, 0)], colors.surface);
          expect(board.cellColors[const Coord(0, 0)], isNull);
        },
      );
    }

    testWidgets(
      'should_scroll_backgroundless_piece_pool_horizontally_and_pick_up_on_upward_drag_when_pieces_overflow',
      (tester) async {
        // Given — Narrow portrait phone with 7 pieces overflowing the horizontal pool
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final robot = await _openFirstLevel(
          tester,
          levelDocument: _sevenPieceFitLevelDocument(),
        );

        // Then — No outer box background on Piece Pool and horizontal carousel is active
        expect(tester.widget(robot.piecePool), isNot(isA<Container>()));
        expect(robot.piecePoolScroll, findsOneWidget);
        final scrollView = tester.widget<SingleChildScrollView>(
          robot.piecePoolScroll,
        );
        expect(scrollView.scrollDirection, Axis.horizontal);
        final piece6Before = tester.getTopLeft(robot.poolPiece(6)).dx;
        expect(piece6Before, greaterThan(360.0));

        // When — Swipe left horizontally across the piece pool
        await tester.drag(robot.piecePoolScroll, const Offset(-260, 0));
        await tester.pumpAndSettle();

        // Then — Pool scrolled smoothly to bring piece #6 into view without placing any piece
        final piece6After = tester.getTopLeft(robot.poolPiece(6)).dx;
        expect(piece6After, lessThan(piece6Before));
        expect(piece6After, lessThan(360.0));
        expect(robot.textOf(robot.hudMoves), '0 / 7');

        // When — Drag visible piece #6 upward onto the board center (0, 0)
        await robot.dragToBoard(6, const Coord(0, 0));

        // Then — Upward drag picked up and placed piece #6 cleanly
        expect(robot.poolPiece(6), findsNothing);
        expect(robot.boardCellColor(const Coord(0, 0)), isNotNull);
        expect(robot.textOf(robot.hudMoves), '1 / 7');
      },
    );

    testWidgets(
      'should_complete_level_and_unlock_the_next_when_pieces_are_rotated_placed_removed_and_shape_covered',
      (tester) async {
        // Given — level 1 opened from the level list
        final progress = FakeProgressRepository();
        final robot = await _openFirstLevel(tester, progress: progress);
        expect(find.byType(GameScreen), findsOneWidget);
        expect(robot.poolPiece(0), findsOneWidget);
        expect(robot.poolPiece(1), findsOneWidget);
        expect(robot.poolPieceOffsets(0), _east);

        // When — first tap selects, second tap rotates 60° clockwise, Rotate left rotates back
        await robot.tapPoolPiece(0);
        expect(robot.poolPieceOffsets(0), _east);
        await robot.tapPoolPiece(0);

        // Then
        expect(robot.poolPieceOffsets(0), _southEast);
        expect(robot.rotateCounterClockwiseButton, findsOneWidget);

        // When
        await robot.tapRotateCounterClockwise();

        // Then
        expect(robot.poolPieceOffsets(0), _east);

        // When — drag the monomino in, then tap it to send it back
        await robot.dragToBoard(1, const Coord(0, 1));

        // Then
        expect(robot.poolPiece(1), findsNothing);
        final monoColor = robot.boardCellColor(const Coord(0, 1));
        expect(monoColor, isNotNull);

        // When
        await robot.tapBoardCell(const Coord(0, 1));

        // Then
        expect(robot.poolPiece(1), findsOneWidget);
        expect(robot.boardCellColor(const Coord(0, 1)), isNot(monoColor));

        // When — cover the Shape exactly
        await robot.dragToBoard(0, const Coord(0, 0));
        await robot.dragToBoard(1, const Coord(0, 1));

        // Then — each piece keeps a distinct color and the level is won
        expect(
          robot.boardCellColor(const Coord(0, 0)),
          robot.boardCellColor(const Coord(1, 0)),
        );
        expect(
          robot.boardCellColor(const Coord(0, 0)),
          isNot(robot.boardCellColor(const Coord(0, 1))),
        );
        expect(robot.resultOverlay, findsOneWidget);
        expect(tester.widget<Text>(robot.resultTitle).data, 'Victory!');
        expect(
          progress.snapshot['hexa_fit']!.levelRecords['fit_1']!.stars,
          greaterThanOrEqualTo(1),
        );

        // When — back to the level list
        await robot.tapAndSettle(robot.levelsButton);

        // Then
        expect(
          robot.home.levelStatus('fit_1', LevelStatus.completed),
          findsOneWidget,
        );
        expect(
          robot.home.levelStatus('fit_2', LevelStatus.available),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_show_invalid_preview_then_localized_rejection_and_keep_piece_in_pool_when_dropped_off_shape',
      (tester) async {
        // Given
        final robot = await _openFirstLevel(tester);

        // When — the domino's east cell would hang off the Shape
        final gesture = await robot.startDrag(0, const Coord(1, 0));

        // Then
        final board = tester.widget<HexBoardWidget>(robot.board);
        expect(board.previewIsValid, isFalse);

        // When
        await gesture.up();
        await tester.pumpAndSettle();

        // Then
        expect(robot.rejectionBanner, findsOneWidget);
        expect(
          find.text('That piece does not fit inside the shape.'),
          findsOneWidget,
        );
        expect(robot.poolPiece(0), findsOneWidget);
        expect(robot.boardCellColor(const Coord(1, 0)), isNull);
      },
    );

    testWidgets(
      'should_show_spanish_overlap_rejection_when_piece_is_dropped_on_a_placed_piece',
      (tester) async {
        // Given — the domino covers (0,0) and (1,0)
        final robot = await _openFirstLevel(tester, locale: const Locale('es'));
        await robot.dragToBoard(0, const Coord(0, 0));

        // When
        await robot.dragToBoard(1, const Coord(1, 0));

        // Then
        expect(
          find.text('Esa pieza se superpone con otra pieza.'),
          findsOneWidget,
        );
        expect(robot.poolPiece(1), findsOneWidget);
      },
    );

    testWidgets(
      'should_start_a_fresh_attempt_when_level_is_left_mid_play_and_reopened',
      (tester) async {
        // Given — one piece placed, then the player leaves
        final robot = await _openFirstLevel(tester);
        await robot.dragToBoard(1, const Coord(0, 1));
        await tester.tap(find.byKey(const Key('game_back_button')));
        await tester.pumpAndSettle();

        // When
        await robot.home.tapLevel('fit_1');

        // Then
        expect(robot.poolPiece(0), findsOneWidget);
        expect(robot.poolPiece(1), findsOneWidget);
        expect(find.byType(GameScreen), findsOneWidget);
        expect(robot.boardCellColor(const Coord(0, 1)), isNull);
      },
    );
  });
}
